;; title: disturbance-slashing
;; version: 1.0.0
;; summary: Clawback mechanism for carbon credits based on verified disturbance events
;; description: This contract implements automatic credit slashing upon detection of
;;              disturbance events such as anchor scarring, eutrophication, or seagrass
;;              die-off, ensuring the integrity of blue carbon markets.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-severity (err u303))
(define-constant err-already-processed (err u304))
(define-constant err-invalid-percentage (err u305))
(define-constant err-no-credits-to-slash (err u306))
(define-constant err-report-expired (err u307))

;; Disturbance type constants
(define-constant disturbance-anchor-scar u1)
(define-constant disturbance-eutrophication u2)
(define-constant disturbance-dredging u3)
(define-constant disturbance-disease u4)
(define-constant disturbance-storm-damage u5)

;; Severity levels and slash percentages
(define-constant severity-minor u1)      ;; 10% slash
(define-constant severity-moderate u2)   ;; 30% slash
(define-constant severity-major u3)      ;; 60% slash
(define-constant severity-critical u4)   ;; 100% slash

(define-constant slash-minor u10)
(define-constant slash-moderate u30)
(define-constant slash-major u60)
(define-constant slash-critical u100)

(define-constant report-validity-blocks u2880) ;; ~20 days

;; Data Variables
(define-data-var disturbance-nonce uint u0)
(define-data-var total-credits-slashed uint u0)
(define-data-var slashing-active bool true)

;; Data Maps
(define-map disturbance-reports
  { report-id: uint }
  {
    plot-id: uint,
    reporter: principal,
    disturbance-type: uint,
    severity: uint,
    affected-area-percent: uint,
    evidence-hash: (string-ascii 64),
    satellite-confirmation-hash: (optional (string-ascii 64)),
    report-height: uint,
    verified: bool,
    processed: bool,
    slash-amount: uint
  }
)

(define-map authorized-reporters
  { reporter: principal }
  {
    authorized: bool,
    reporter-type: (string-ascii 30),
    reports-submitted: uint,
    reports-verified: uint
  }
)

(define-map plot-disturbances
  { plot-id: uint }
  {
    total-reports: uint,
    verified-reports: uint,
    total-slashed: uint,
    last-disturbance-height: uint,
    report-ids: (list 50 uint)
  }
)

(define-map credit-slash-history
  { plot-id: uint, holder: principal }
  {
    total-slashed: uint,
    slash-events: (list 20 uint)
  }
)

;; Private Functions

(define-private (is-reporter-authorized (reporter principal))
  (default-to false
    (get authorized (map-get? authorized-reporters { reporter: reporter }))
  )
)

(define-private (calculate-slash-percentage (severity uint))
  (if (is-eq severity severity-critical)
    slash-critical
    (if (is-eq severity severity-major)
      slash-major
      (if (is-eq severity severity-moderate)
        slash-moderate
        slash-minor
      )
    )
  )
)

(define-private (is-valid-severity (severity uint))
  (and (>= severity severity-minor) (<= severity severity-critical))
)

(define-private (is-report-valid (report-height uint))
  (< (- stacks-block-height report-height) report-validity-blocks)
)

(define-private (calculate-slash-amount (total-credits uint) (severity uint) (affected-percent uint))
  (let
    (
      (base-slash-percent (calculate-slash-percentage severity))
      (adjusted-slash-percent (/ (* base-slash-percent affected-percent) u100))
    )
    (/ (* total-credits adjusted-slash-percent) u100)
  )
)

;; Read-Only Functions

(define-read-only (get-disturbance-report (report-id uint))
  (map-get? disturbance-reports { report-id: report-id })
)

(define-read-only (get-plot-disturbance-info (plot-id uint))
  (map-get? plot-disturbances { plot-id: plot-id })
)

(define-read-only (get-reporter-info (reporter principal))
  (map-get? authorized-reporters { reporter: reporter })
)

(define-read-only (get-slash-history (plot-id uint) (holder principal))
  (map-get? credit-slash-history { plot-id: plot-id, holder: holder })
)

(define-read-only (get-total-credits-slashed)
  (ok (var-get total-credits-slashed))
)

(define-read-only (is-slashing-active)
  (ok (var-get slashing-active))
)

(define-read-only (calculate-potential-slash 
  (total-credits uint) 
  (severity uint) 
  (affected-percent uint)
)
  (ok (calculate-slash-amount total-credits severity affected-percent))
)

(define-read-only (is-authorized-reporter (reporter principal))
  (ok (is-reporter-authorized reporter))
)

;; Public Functions

(define-public (submit-disturbance-report
  (plot-id uint)
  (disturbance-type uint)
  (severity uint)
  (affected-area-percent uint)
  (evidence-hash (string-ascii 64))
  (satellite-confirmation-hash (optional (string-ascii 64)))
)
  (let
    (
      (report-id (+ (var-get disturbance-nonce) u1))
      (existing-plot-data (default-to
        { total-reports: u0, verified-reports: u0, total-slashed: u0, 
          last-disturbance-height: u0, report-ids: (list) }
        (map-get? plot-disturbances { plot-id: plot-id })
      ))
      (reporter-info (default-to
        { authorized: false, reporter-type: "", reports-submitted: u0, reports-verified: u0 }
        (map-get? authorized-reporters { reporter: tx-sender })
      ))
    )
    (asserts! (is-reporter-authorized tx-sender) err-unauthorized)
    (asserts! (is-valid-severity severity) err-invalid-severity)
    (asserts! (and (> affected-area-percent u0) (<= affected-area-percent u100)) err-invalid-percentage)
    
    (map-set disturbance-reports
      { report-id: report-id }
      {
        plot-id: plot-id,
        reporter: tx-sender,
        disturbance-type: disturbance-type,
        severity: severity,
        affected-area-percent: affected-area-percent,
        evidence-hash: evidence-hash,
        satellite-confirmation-hash: satellite-confirmation-hash,
        report-height: stacks-block-height,
        verified: false,
        processed: false,
        slash-amount: u0
      }
    )
    
    (map-set plot-disturbances
      { plot-id: plot-id }
      (merge existing-plot-data {
        total-reports: (+ (get total-reports existing-plot-data) u1),
        report-ids: (unwrap-panic (as-max-len? 
          (append (get report-ids existing-plot-data) report-id) u50))
      })
    )
    
    (map-set authorized-reporters
      { reporter: tx-sender }
      (merge reporter-info {
        reports-submitted: (+ (get reports-submitted reporter-info) u1)
      })
    )
    
    (var-set disturbance-nonce report-id)
    (ok report-id)
  )
)

(define-public (verify-disturbance-report (report-id uint))
  (let
    (
      (report (unwrap! (map-get? disturbance-reports { report-id: report-id }) err-not-found))
      (plot-id (get plot-id report))
      (plot-data (unwrap! (map-get? plot-disturbances { plot-id: plot-id }) err-not-found))
      (reporter (get reporter report))
      (reporter-info (unwrap! (map-get? authorized-reporters { reporter: reporter }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get verified report)) err-already-processed)
    (asserts! (is-report-valid (get report-height report)) err-report-expired)
    
    (map-set disturbance-reports
      { report-id: report-id }
      (merge report { verified: true })
    )
    
    (map-set plot-disturbances
      { plot-id: plot-id }
      (merge plot-data {
        verified-reports: (+ (get verified-reports plot-data) u1),
        last-disturbance-height: stacks-block-height
      })
    )
    
    (map-set authorized-reporters
      { reporter: reporter }
      (merge reporter-info {
        reports-verified: (+ (get reports-verified reporter-info) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (execute-slash
  (report-id uint)
  (credit-holder principal)
  (holder-total-credits uint)
)
  (let
    (
      (report (unwrap! (map-get? disturbance-reports { report-id: report-id }) err-not-found))
      (plot-id (get plot-id report))
      (slash-amount (calculate-slash-amount 
        holder-total-credits 
        (get severity report) 
        (get affected-area-percent report)
      ))
      (plot-data (unwrap! (map-get? plot-disturbances { plot-id: plot-id }) err-not-found))
      (existing-slash-history (default-to
        { total-slashed: u0, slash-events: (list) }
        (map-get? credit-slash-history { plot-id: plot-id, holder: credit-holder })
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get slashing-active) err-unauthorized)
    (asserts! (get verified report) err-unauthorized)
    (asserts! (not (get processed report)) err-already-processed)
    (asserts! (> slash-amount u0) err-no-credits-to-slash)
    
    (map-set disturbance-reports
      { report-id: report-id }
      (merge report { 
        processed: true,
        slash-amount: slash-amount
      })
    )
    
    (map-set plot-disturbances
      { plot-id: plot-id }
      (merge plot-data {
        total-slashed: (+ (get total-slashed plot-data) slash-amount)
      })
    )
    
    (map-set credit-slash-history
      { plot-id: plot-id, holder: credit-holder }
      {
        total-slashed: (+ (get total-slashed existing-slash-history) slash-amount),
        slash-events: (unwrap-panic (as-max-len? 
          (append (get slash-events existing-slash-history) report-id) u20))
      }
    )
    
    (var-set total-credits-slashed (+ (var-get total-credits-slashed) slash-amount))
    (ok slash-amount)
  )
)

(define-public (authorize-reporter 
  (reporter principal) 
  (reporter-type (string-ascii 30))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters
      { reporter: reporter }
      {
        authorized: true,
        reporter-type: reporter-type,
        reports-submitted: u0,
        reports-verified: u0
      }
    )
    (ok true)
  )
)

(define-public (revoke-reporter (reporter principal))
  (let
    (
      (reporter-info (unwrap! (map-get? authorized-reporters { reporter: reporter }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters
      { reporter: reporter }
      (merge reporter-info { authorized: false })
    )
    (ok true)
  )
)

(define-public (toggle-slashing)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set slashing-active (not (var-get slashing-active)))
    (ok (var-get slashing-active))
  )
)

(define-public (update-report-severity (report-id uint) (new-severity uint))
  (let
    (
      (report (unwrap! (map-get? disturbance-reports { report-id: report-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get processed report)) err-already-processed)
    (asserts! (is-valid-severity new-severity) err-invalid-severity)
    
    (map-set disturbance-reports
      { report-id: report-id }
      (merge report { severity: new-severity })
    )
    (ok true)
  )
)

