;; Insight Latency Optimizer
;; Reduces time-to-lesson with predictive reframing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-processed (err u204))

;; Insight quality thresholds
(define-constant quality-threshold-low u30)
(define-constant quality-threshold-medium u60)
(define-constant quality-threshold-high u85)

;; Data Variables
(define-data-var insight-counter uint u0)
(define-data-var reframe-counter uint u0)
(define-data-var optimization-factor uint u75) ;; Default optimization intensity
(define-data-var total-latency-reduction uint u0)

;; Data Maps

;; Stores insight records
(define-map insights
  { insight-id: uint }
  {
    creator: principal,
    source-hash: (buff 32),
    insight-text: (string-utf8 500),
    quality-score: uint,
    processing-time: uint,
    created-at: uint,
    category: (string-ascii 50),
    is-validated: bool,
    validation-count: uint
  }
)

;; Stores reframing operations
(define-map reframes
  { reframe-id: uint }
  {
    insight-id: uint,
    original-perspective: (string-utf8 200),
    reframed-perspective: (string-utf8 200),
    latency-reduction: uint,
    reframe-type: (string-ascii 30),
    timestamp: uint
  }
)

;; Maps source hashes to insight IDs
(define-map hash-to-insight
  { source-hash: (buff 32) }
  { insight-id: uint }
)

;; User insight statistics
(define-map user-insights
  { user: principal }
  { 
    total-insights: uint,
    avg-quality: uint,
    total-validations: uint
  }
)

;; Insight validation tracking
(define-map insight-validators
  { insight-id: uint, validator: principal }
  { validated: bool, timestamp: uint }
)

;; Category performance metrics
(define-map category-metrics
  { category: (string-ascii 50) }
  {
    total-insights: uint,
    avg-processing-time: uint,
    avg-quality: uint,
    total-reframes: uint
  }
)

;; Read-only functions

(define-read-only (get-insight (insight-id uint))
  (map-get? insights { insight-id: insight-id })
)

(define-read-only (get-reframe (reframe-id uint))
  (map-get? reframes { reframe-id: reframe-id })
)

(define-read-only (get-insight-by-hash (source-hash (buff 32)))
  (match (map-get? hash-to-insight { source-hash: source-hash })
    entry (map-get? insights { insight-id: (get insight-id entry) })
    none
  )
)

(define-read-only (get-user-insights (user principal))
  (default-to
    { total-insights: u0, avg-quality: u0, total-validations: u0 }
    (map-get? user-insights { user: user })
  )
)

(define-read-only (get-category-metrics (category (string-ascii 50)))
  (default-to
    { total-insights: u0, avg-processing-time: u0, avg-quality: u0, total-reframes: u0 }
    (map-get? category-metrics { category: category })
  )
)

(define-read-only (get-total-insights)
  (var-get insight-counter)
)

(define-read-only (get-total-reframes)
  (var-get reframe-counter)
)

(define-read-only (get-optimization-factor)
  (var-get optimization-factor)
)

(define-read-only (get-total-latency-reduction)
  (var-get total-latency-reduction)
)

(define-read-only (has-validated (insight-id uint) (validator principal))
  (is-some (map-get? insight-validators { insight-id: insight-id, validator: validator }))
)

(define-read-only (calculate-quality-tier (quality-score uint))
  (if (>= quality-score quality-threshold-high)
    "high"
    (if (>= quality-score quality-threshold-medium)
      "medium"
      (if (>= quality-score quality-threshold-low)
        "low"
        "unrated"
      )
    )
  )
)

(define-read-only (estimate-processing-time (complexity uint))
  ;; Estimates processing time based on complexity and optimization factor
  (let
    (
      (base-time (* complexity u10))
      (optimized-time (/ (* base-time (- u100 (var-get optimization-factor))) u100))
    )
    optimized-time
  )
)

;; Public functions

(define-public (generate-insight
  (source-hash (buff 32))
  (insight-text (string-utf8 500))
  (category (string-ascii 50))
  (processing-time uint))
  (let
    (
      (insight-id (+ (var-get insight-counter) u1))
      (quality-score (calculate-initial-quality processing-time (len insight-text)))
      (existing-insight (map-get? hash-to-insight { source-hash: source-hash }))
    )
    ;; Ensure insight doesn't already exist for this source
    (asserts! (is-none existing-insight) err-already-processed)
    (asserts! (> (len insight-text) u10) err-invalid-input)
    
    ;; Store insight
    (map-set insights
      { insight-id: insight-id }
      {
        creator: tx-sender,
        source-hash: source-hash,
        insight-text: insight-text,
        quality-score: quality-score,
        processing-time: processing-time,
        created-at: stacks-block-height,
        category: category,
        is-validated: false,
        validation-count: u0
      }
    )
    
    ;; Map hash to insight
    (map-set hash-to-insight
      { source-hash: source-hash }
      { insight-id: insight-id }
    )
    
    ;; Update counters and stats
    (var-set insight-counter insight-id)
    (update-user-stats tx-sender quality-score)
    (update-category-stats category processing-time quality-score)
    
    (ok insight-id)
  )
)

(define-public (apply-reframe
  (insight-id uint)
  (original-perspective (string-utf8 200))
  (reframed-perspective (string-utf8 200))
  (reframe-type (string-ascii 30)))
  (let
    (
      (insight (unwrap! (map-get? insights { insight-id: insight-id }) err-not-found))
      (reframe-id (+ (var-get reframe-counter) u1))
      (latency-reduction (calculate-latency-reduction 
        (get processing-time insight)
        (len reframed-perspective)))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get creator insight)) err-unauthorized)
    (asserts! (and (> (len original-perspective) u0) (> (len reframed-perspective) u0)) err-invalid-input)
    
    ;; Store reframe
    (map-set reframes
      { reframe-id: reframe-id }
      {
        insight-id: insight-id,
        original-perspective: original-perspective,
        reframed-perspective: reframed-perspective,
        latency-reduction: latency-reduction,
        reframe-type: reframe-type,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update counters
    (var-set reframe-counter reframe-id)
    (var-set total-latency-reduction 
      (+ (var-get total-latency-reduction) latency-reduction))
    
    ;; Update category metrics
    (increment-category-reframes (get category insight))
    
    (ok reframe-id)
  )
)

(define-public (validate-insight (insight-id uint))
  (let
    (
      (insight (unwrap! (map-get? insights { insight-id: insight-id }) err-not-found))
      (already-validated (has-validated insight-id tx-sender))
    )
    ;; Can't validate own insight
    (asserts! (not (is-eq tx-sender (get creator insight))) err-unauthorized)
    ;; Can't validate twice
    (asserts! (not already-validated) err-already-processed)
    
    ;; Record validation
    (map-set insight-validators
      { insight-id: insight-id, validator: tx-sender }
      { validated: true, timestamp: stacks-block-height }
    )
    
    ;; Update insight validation count and status
    (let
      (
        (new-validation-count (+ (get validation-count insight) u1))
        (is-now-validated (>= new-validation-count u3))
      )
      (map-set insights
        { insight-id: insight-id }
        (merge insight {
          validation-count: new-validation-count,
          is-validated: is-now-validated
        })
      )
      
      ;; Update creator stats
      (if is-now-validated
        (increment-user-validations (get creator insight))
        true
      )
      
      (ok new-validation-count)
    )
  )
)

(define-public (update-optimization-factor (new-factor uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= new-factor u25) (<= new-factor u100)) err-invalid-input)
    (var-set optimization-factor new-factor)
    (ok true)
  )
)

;; Private helper functions

(define-private (calculate-initial-quality (processing-time uint) (text-length uint))
  ;; Quality inversely proportional to processing time, proportional to text length
  (let
    (
      (time-factor (if (> processing-time u0) (/ u1000 processing-time) u50))
      (length-factor (/ text-length u5))
      (raw-score (+ time-factor length-factor))
    )
    (if (> raw-score u100) u100 raw-score)
  )
)

(define-private (calculate-latency-reduction (original-time uint) (reframe-length uint))
  ;; Calculate how much the reframe reduces time-to-insight
  (let
    (
      (optimization (var-get optimization-factor))
      (efficiency-gain (/ (* reframe-length optimization) u100))
    )
    (if (> efficiency-gain original-time)
      original-time
      efficiency-gain
    )
  )
)

(define-private (update-user-stats (user principal) (quality uint))
  (let
    (
      (current-stats (get-user-insights user))
      (new-total (+ (get total-insights current-stats) u1))
      (new-avg (/ (+ (* (get avg-quality current-stats) (get total-insights current-stats)) quality) new-total))
    )
    (map-set user-insights
      { user: user }
      {
        total-insights: new-total,
        avg-quality: new-avg,
        total-validations: (get total-validations current-stats)
      }
    )
  )
)

(define-private (update-category-stats (category (string-ascii 50)) (processing-time uint) (quality uint))
  (let
    (
      (current-metrics (get-category-metrics category))
      (new-total (+ (get total-insights current-metrics) u1))
      (new-avg-time (/ (+ (* (get avg-processing-time current-metrics) (get total-insights current-metrics)) processing-time) new-total))
      (new-avg-quality (/ (+ (* (get avg-quality current-metrics) (get total-insights current-metrics)) quality) new-total))
    )
    (map-set category-metrics
      { category: category }
      {
        total-insights: new-total,
        avg-processing-time: new-avg-time,
        avg-quality: new-avg-quality,
        total-reframes: (get total-reframes current-metrics)
      }
    )
  )
)

(define-private (increment-category-reframes (category (string-ascii 50)))
  (let
    (
      (current-metrics (get-category-metrics category))
    )
    (map-set category-metrics
      { category: category }
      (merge current-metrics {
        total-reframes: (+ (get total-reframes current-metrics) u1)
      })
    )
  )
)

(define-private (increment-user-validations (user principal))
  (let
    (
      (current-stats (get-user-insights user))
    )
    (map-set user-insights
      { user: user }
      (merge current-stats {
        total-validations: (+ (get total-validations current-stats) u1)
      })
    )
    true
  )
)

;; title: insight-latency-optimizer
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

