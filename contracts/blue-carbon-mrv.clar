;; title: blue-carbon-mrv
;; version: 1.0.0
;; summary: MRV system for blue carbon credit issuance from seagrass meadows
;; description: This contract handles carbon credit issuance through validated measurements,
;;              integrating satellite imagery and field survey data from authorized oracles.
;;              Credits are issued based on verified biomass and soil carbon sequestration.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-insufficient-balance (err u205))
(define-constant err-oracle-not-authorized (err u206))
(define-constant err-measurement-expired (err u207))
(define-constant err-credits-locked (err u208))

;; Credit conversion: 1 tonne CO2e = 1000 credits
(define-constant credits-per-tonne u1000)
(define-constant measurement-validity-blocks u1440) ;; ~10 days
(define-constant credit-lock-period u4320) ;; ~30 days

;; Data Variables
(define-data-var credit-nonce uint u0)
(define-data-var measurement-nonce uint u0)
(define-data-var total-credits-issued uint u0)
(define-data-var issuance-paused bool false)

;; Data Maps
(define-map credits
  { credit-id: uint }
  {
    holder: principal,
    amount: uint,
    plot-id: uint,
    issuance-height: uint,
    measurement-id: uint,
    locked-until: uint,
    active: bool
  }
)

(define-map credit-balances
  { holder: principal }
  { balance: uint }
)

(define-map measurements
  { measurement-id: uint }
  {
    plot-id: uint,
    oracle: principal,
    biomass-carbon-tonnes: uint,
    soil-carbon-tonnes: uint,
    total-carbon-tonnes: uint,
    satellite-data-hash: (string-ascii 64),
    field-survey-hash: (optional (string-ascii 64)),
    measurement-height: uint,
    verified: bool,
    processed: bool
  }
)

(define-map authorized-oracles
  { oracle: principal }
  { 
    authorized: bool,
    oracle-type: (string-ascii 20),
    reputation-score: uint
  }
)

(define-map plot-credits
  { plot-id: uint }
  {
    total-issued: uint,
    last-issuance-height: uint,
    measurement-ids: (list 50 uint)
  }
)

(define-map holder-credits
  { holder: principal }
  { credit-ids: (list 100 uint) }
)

;; Private Functions

(define-private (is-oracle-authorized (oracle principal))
  (default-to false
    (get authorized (map-get? authorized-oracles { oracle: oracle }))
  )
)

(define-private (calculate-credits (carbon-tonnes uint))
  (* carbon-tonnes credits-per-tonne)
)

(define-private (is-measurement-valid (measurement-height uint))
  (< (- stacks-block-height measurement-height) measurement-validity-blocks)
)

;; Read-Only Functions

(define-read-only (get-credit (credit-id uint))
  (map-get? credits { credit-id: credit-id })
)

(define-read-only (get-credit-balance (holder principal))
  (default-to u0
    (get balance (map-get? credit-balances { holder: holder }))
  )
)

(define-read-only (get-measurement (measurement-id uint))
  (map-get? measurements { measurement-id: measurement-id })
)

(define-read-only (get-plot-credit-info (plot-id uint))
  (map-get? plot-credits { plot-id: plot-id })
)

(define-read-only (get-total-credits-issued)
  (ok (var-get total-credits-issued))
)

(define-read-only (is-oracle (oracle principal))
  (ok (is-oracle-authorized oracle))
)

(define-read-only (get-oracle-info (oracle principal))
  (map-get? authorized-oracles { oracle: oracle })
)

(define-read-only (get-holder-credits (holder principal))
  (default-to
    { credit-ids: (list) }
    (map-get? holder-credits { holder: holder })
  )
)

;; Public Functions

(define-public (submit-measurement
  (plot-id uint)
  (biomass-carbon-tonnes uint)
  (soil-carbon-tonnes uint)
  (satellite-data-hash (string-ascii 64))
  (field-survey-hash (optional (string-ascii 64)))
)
  (let
    (
      (measurement-id (+ (var-get measurement-nonce) u1))
      (total-carbon (+ biomass-carbon-tonnes soil-carbon-tonnes))
      (existing-plot-data (default-to 
        { total-issued: u0, last-issuance-height: u0, measurement-ids: (list) }
        (map-get? plot-credits { plot-id: plot-id })
      ))
    )
    (asserts! (is-oracle-authorized tx-sender) err-oracle-not-authorized)
    (asserts! (> total-carbon u0) err-invalid-amount)
    
    (map-set measurements
      { measurement-id: measurement-id }
      {
        plot-id: plot-id,
        oracle: tx-sender,
        biomass-carbon-tonnes: biomass-carbon-tonnes,
        soil-carbon-tonnes: soil-carbon-tonnes,
        total-carbon-tonnes: total-carbon,
        satellite-data-hash: satellite-data-hash,
        field-survey-hash: field-survey-hash,
        measurement-height: stacks-block-height,
        verified: false,
        processed: false
      }
    )
    
    (map-set plot-credits
      { plot-id: plot-id }
      (merge existing-plot-data {
        measurement-ids: (unwrap-panic (as-max-len? 
          (append (get measurement-ids existing-plot-data) measurement-id) u50))
      })
    )
    
    (var-set measurement-nonce measurement-id)
    (ok measurement-id)
  )
)

(define-public (verify-measurement (measurement-id uint))
  (let
    (
      (measurement (unwrap! (map-get? measurements { measurement-id: measurement-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-measurement-valid (get measurement-height measurement)) err-measurement-expired)
    
    (map-set measurements
      { measurement-id: measurement-id }
      (merge measurement { verified: true })
    )
    (ok true)
  )
)

(define-public (issue-credits (measurement-id uint) (recipient principal))
  (let
    (
      (measurement (unwrap! (map-get? measurements { measurement-id: measurement-id }) err-not-found))
      (credit-id (+ (var-get credit-nonce) u1))
      (credit-amount (calculate-credits (get total-carbon-tonnes measurement)))
      (plot-id (get plot-id measurement))
      (existing-balance (get-credit-balance recipient))
      (existing-plot-data (unwrap! (map-get? plot-credits { plot-id: plot-id }) err-not-found))
      (holder-credit-list (get credit-ids (get-holder-credits recipient)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get issuance-paused)) err-unauthorized)
    (asserts! (get verified measurement) err-unauthorized)
    (asserts! (not (get processed measurement)) err-already-exists)
    (asserts! (> credit-amount u0) err-invalid-amount)
    
    (map-set credits
      { credit-id: credit-id }
      {
        holder: recipient,
        amount: credit-amount,
        plot-id: plot-id,
        issuance-height: stacks-block-height,
        measurement-id: measurement-id,
        locked-until: (+ stacks-block-height credit-lock-period),
        active: true
      }
    )
    
    (map-set credit-balances
      { holder: recipient }
      { balance: (+ existing-balance credit-amount) }
    )
    
    (map-set measurements
      { measurement-id: measurement-id }
      (merge measurement { processed: true })
    )
    
    (map-set plot-credits
      { plot-id: plot-id }
      (merge existing-plot-data {
        total-issued: (+ (get total-issued existing-plot-data) credit-amount),
        last-issuance-height: stacks-block-height
      })
    )
    
    (map-set holder-credits
      { holder: recipient }
      { credit-ids: (unwrap-panic (as-max-len? (append holder-credit-list credit-id) u100)) }
    )
    
    (var-set credit-nonce credit-id)
    (var-set total-credits-issued (+ (var-get total-credits-issued) credit-amount))
    (ok credit-id)
  )
)

(define-public (transfer-credits (credit-id uint) (recipient principal))
  (let
    (
      (credit (unwrap! (map-get? credits { credit-id: credit-id }) err-not-found))
      (sender-balance (get-credit-balance tx-sender))
      (recipient-balance (get-credit-balance recipient))
    )
    (asserts! (is-eq tx-sender (get holder credit)) err-unauthorized)
    (asserts! (get active credit) err-unauthorized)
    (asserts! (>= stacks-block-height (get locked-until credit)) err-credits-locked)
    (asserts! (>= sender-balance (get amount credit)) err-insufficient-balance)
    
    (map-set credits
      { credit-id: credit-id }
      (merge credit { holder: recipient })
    )
    
    (map-set credit-balances
      { holder: tx-sender }
      { balance: (- sender-balance (get amount credit)) }
    )
    
    (map-set credit-balances
      { holder: recipient }
      { balance: (+ recipient-balance (get amount credit)) }
    )
    
    (ok true)
  )
)

(define-public (authorize-oracle (oracle principal) (oracle-type (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-oracles
      { oracle: oracle }
      {
        authorized: true,
        oracle-type: oracle-type,
        reputation-score: u100
      }
    )
    (ok true)
  )
)

(define-public (revoke-oracle (oracle principal))
  (let
    (
      (oracle-info (unwrap! (map-get? authorized-oracles { oracle: oracle }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-oracles
      { oracle: oracle }
      (merge oracle-info { authorized: false })
    )
    (ok true)
  )
)

(define-public (update-oracle-reputation (oracle principal) (new-score uint))
  (let
    (
      (oracle-info (unwrap! (map-get? authorized-oracles { oracle: oracle }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-amount)
    (map-set authorized-oracles
      { oracle: oracle }
      (merge oracle-info { reputation-score: new-score })
    )
    (ok true)
  )
)

(define-public (toggle-issuance-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set issuance-paused (not (var-get issuance-paused)))
    (ok (var-get issuance-paused))
  )
)

