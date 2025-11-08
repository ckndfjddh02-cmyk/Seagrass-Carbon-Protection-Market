;; title: seagrass-plot-registry
;; version: 1.0.0
;; summary: Registry for seagrass meadow plots with species, density, and coverage tracking
;; description: This contract manages the registration and tracking of seagrass meadow plots,
;;              including geographical coordinates, species composition, density measurements,
;;              and historical coverage data for blue carbon credit systems.

;;Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-coordinates (err u104))
(define-constant err-invalid-density (err u105))
(define-constant err-invalid-coverage (err u106))

;; Plot status constants
(define-constant status-active u1)
(define-constant status-inactive u2)
(define-constant status-under-review u3)
(define-constant status-suspended u4)

;; Data Variables
(define-data-var plot-nonce uint u0)
(define-data-var registry-paused bool false)

;; Data Maps
(define-map plots
  { plot-id: uint }
  {
    owner: principal,
    latitude: int,
    longitude: int,
    area-hectares: uint,
    species-primary: (string-ascii 50),
    species-secondary: (optional (string-ascii 50)),
    density-score: uint,
    historical-coverage-percent: uint,
    current-coverage-percent: uint,
    registration-height: uint,
    last-updated: uint,
    status: uint,
    verified: bool
  }
)

(define-map plot-managers
  { plot-id: uint, manager: principal }
  { authorized: bool }
)

(define-map owner-plots
  { owner: principal }
  { plot-ids: (list 100 uint) }
)

(define-map species-catalog
  { species-name: (string-ascii 50) }
  { 
    scientific-name: (string-ascii 100),
    carbon-sequestration-rate: uint,
    registered: bool
  }
)

;; Private Functions

(define-private (is-valid-coordinate (coord int))
  (and (>= coord -180000000) (<= coord 180000000))
)

(define-private (is-valid-density (density uint))
  (and (>= density u0) (<= density u100))
)

(define-private (is-valid-coverage (coverage uint))
  (and (>= coverage u0) (<= coverage u100))
)

;; Read-Only Functions

(define-read-only (get-plot (plot-id uint))
  (map-get? plots { plot-id: plot-id })
)

(define-read-only (get-plot-owner (plot-id uint))
  (match (map-get? plots { plot-id: plot-id })
    plot (ok (get owner plot))
    (err err-not-found)
  )
)

(define-read-only (get-owner-plots (owner principal))
  (default-to 
    { plot-ids: (list) }
    (map-get? owner-plots { owner: owner })
  )
)

(define-read-only (is-plot-manager (plot-id uint) (manager principal))
  (default-to 
    false
    (get authorized (map-get? plot-managers { plot-id: plot-id, manager: manager }))
  )
)

(define-read-only (get-species-info (species-name (string-ascii 50)))
  (map-get? species-catalog { species-name: species-name })
)

(define-read-only (get-plot-count)
  (ok (var-get plot-nonce))
)

(define-read-only (is-registry-paused)
  (ok (var-get registry-paused))
)

(define-read-only (get-plot-status (plot-id uint))
  (match (map-get? plots { plot-id: plot-id })
    plot (ok (get status plot))
    (err err-not-found)
  )
)

;; Public Functions

(define-public (register-plot 
  (latitude int)
  (longitude int)
  (area-hectares uint)
  (species-primary (string-ascii 50))
  (species-secondary (optional (string-ascii 50)))
  (density-score uint)
  (historical-coverage-percent uint)
  (current-coverage-percent uint)
)
  (let
    (
      (plot-id (+ (var-get plot-nonce) u1))
      (current-plots (get plot-ids (get-owner-plots tx-sender)))
    )
    (asserts! (not (var-get registry-paused)) err-unauthorized)
    (asserts! (is-valid-coordinate latitude) err-invalid-coordinates)
    (asserts! (is-valid-coordinate longitude) err-invalid-coordinates)
    (asserts! (is-valid-density density-score) err-invalid-density)
    (asserts! (is-valid-coverage historical-coverage-percent) err-invalid-coverage)
    (asserts! (is-valid-coverage current-coverage-percent) err-invalid-coverage)
    
    (map-set plots
      { plot-id: plot-id }
      {
        owner: tx-sender,
        latitude: latitude,
        longitude: longitude,
        area-hectares: area-hectares,
        species-primary: species-primary,
        species-secondary: species-secondary,
        density-score: density-score,
        historical-coverage-percent: historical-coverage-percent,
        current-coverage-percent: current-coverage-percent,
        registration-height: stacks-block-height,
        last-updated: stacks-block-height,
        status: status-active,
        verified: false
      }
    )
    
    (map-set owner-plots
      { owner: tx-sender }
      { plot-ids: (unwrap-panic (as-max-len? (append current-plots plot-id) u100)) }
    )
    
    (var-set plot-nonce plot-id)
    (ok plot-id)
  )
)

(define-public (update-plot-density (plot-id uint) (new-density uint))
  (let
    (
      (plot (unwrap! (map-get? plots { plot-id: plot-id }) err-not-found))
    )
    (asserts! (or 
      (is-eq tx-sender (get owner plot))
      (is-plot-manager plot-id tx-sender)
    ) err-unauthorized)
    (asserts! (is-valid-density new-density) err-invalid-density)
    
    (map-set plots
      { plot-id: plot-id }
      (merge plot { 
        density-score: new-density,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (update-plot-coverage (plot-id uint) (new-coverage uint))
  (let
    (
      (plot (unwrap! (map-get? plots { plot-id: plot-id }) err-not-found))
    )
    (asserts! (or 
      (is-eq tx-sender (get owner plot))
      (is-plot-manager plot-id tx-sender)
    ) err-unauthorized)
    (asserts! (is-valid-coverage new-coverage) err-invalid-coverage)
    
    (map-set plots
      { plot-id: plot-id }
      (merge plot { 
        current-coverage-percent: new-coverage,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (add-plot-manager (plot-id uint) (manager principal))
  (let
    (
      (plot (unwrap! (map-get? plots { plot-id: plot-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner plot)) err-owner-only)
    (map-set plot-managers
      { plot-id: plot-id, manager: manager }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (remove-plot-manager (plot-id uint) (manager principal))
  (let
    (
      (plot (unwrap! (map-get? plots { plot-id: plot-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner plot)) err-owner-only)
    (map-set plot-managers
      { plot-id: plot-id, manager: manager }
      { authorized: false }
    )
    (ok true)
  )
)

(define-public (verify-plot (plot-id uint))
  (let
    (
      (plot (unwrap! (map-get? plots { plot-id: plot-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set plots
      { plot-id: plot-id }
      (merge plot { verified: true, status: status-active })
    )
    (ok true)
  )
)

(define-public (update-plot-status (plot-id uint) (new-status uint))
  (let
    (
      (plot (unwrap! (map-get? plots { plot-id: plot-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set plots
      { plot-id: plot-id }
      (merge plot { status: new-status, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

(define-public (register-species 
  (species-name (string-ascii 50))
  (scientific-name (string-ascii 100))
  (carbon-rate uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set species-catalog
      { species-name: species-name }
      {
        scientific-name: scientific-name,
        carbon-sequestration-rate: carbon-rate,
        registered: true
      }
    )
    (ok true)
  )
)

(define-public (toggle-registry-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set registry-paused (not (var-get registry-paused)))
    (ok (var-get registry-paused))
  )
)

