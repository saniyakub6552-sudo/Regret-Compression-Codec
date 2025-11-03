;; Memory Deduplication Layer
;; Detects near-duplicate bad decisions and consolidates references

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var memory-counter uint u0)
(define-data-var pattern-counter uint u0)
(define-data-var deduplication-threshold uint u80) ;; 80% similarity threshold

;; Data Maps

;; Stores individual memory records
(define-map memories
  { memory-id: uint }
  {
    owner: principal,
    content-hash: (buff 32),
    category: (string-ascii 50),
    timestamp: uint,
    severity: uint,
    pattern-ref: (optional uint),
    is-deduplicated: bool
  }
)

;; Stores consolidated pattern references
(define-map patterns
  { pattern-id: uint }
  {
    pattern-hash: (buff 32),
    category: (string-ascii 50),
    occurrence-count: uint,
    first-seen: uint,
    last-seen: uint,
    representative-memory: uint
  }
)

;; Maps content hashes to memory IDs for quick lookup
(define-map hash-to-memory
  { content-hash: (buff 32) }
  { memory-id: uint }
)

;; Tracks user memory counts
(define-map user-memory-count
  { user: principal }
  { count: uint }
)

;; Category statistics
(define-map category-stats
  { category: (string-ascii 50) }
  { count: uint, pattern-count: uint }
)

;; Read-only functions

(define-read-only (get-memory (memory-id uint))
  (map-get? memories { memory-id: memory-id })
)

(define-read-only (get-pattern (pattern-id uint))
  (map-get? patterns { pattern-id: pattern-id })
)

(define-read-only (get-memory-by-hash (content-hash (buff 32)))
  (match (map-get? hash-to-memory { content-hash: content-hash })
    entry (map-get? memories { memory-id: (get memory-id entry) })
    none
  )
)

(define-read-only (get-user-memory-count (user principal))
  (default-to 
    { count: u0 }
    (map-get? user-memory-count { user: user })
  )
)

(define-read-only (get-category-stats (category (string-ascii 50)))
  (default-to
    { count: u0, pattern-count: u0 }
    (map-get? category-stats { category: category })
  )
)

(define-read-only (get-total-memories)
  (var-get memory-counter)
)

(define-read-only (get-total-patterns)
  (var-get pattern-counter)
)

(define-read-only (get-deduplication-threshold)
  (var-get deduplication-threshold)
)

(define-read-only (calculate-similarity (hash1 (buff 32)) (hash2 (buff 32)))
  ;; Simplified similarity calculation - returns approximation
  ;; In production, would compare byte-by-byte
  (if (is-eq hash1 hash2)
    u100
    u50
  )
)

;; Public functions

(define-public (register-memory 
  (content-hash (buff 32))
  (category (string-ascii 50))
  (severity uint))
  (let
    (
      (memory-id (+ (var-get memory-counter) u1))
      (current-time stacks-block-height)
      (existing-memory (map-get? hash-to-memory { content-hash: content-hash }))
    )
    ;; Check if memory already exists
    (asserts! (is-none existing-memory) err-already-exists)
    (asserts! (and (>= severity u1) (<= severity u10)) err-invalid-input)
    
    ;; Try to find matching pattern
    (let
      (
        (pattern-match (find-matching-pattern content-hash category))
      )
      ;; Store memory
      (map-set memories
        { memory-id: memory-id }
        {
          owner: tx-sender,
          content-hash: content-hash,
          category: category,
          timestamp: current-time,
          severity: severity,
          pattern-ref: pattern-match,
          is-deduplicated: (is-some pattern-match)
        }
      )
      
      ;; Map hash to memory ID
      (map-set hash-to-memory
        { content-hash: content-hash }
        { memory-id: memory-id }
      )
      
      ;; Update counters
      (var-set memory-counter memory-id)
      (update-user-count tx-sender)
      (update-category-stats category (is-some pattern-match))
      
      ;; Create pattern
      (begin
        (create-pattern-for-memory memory-id content-hash category current-time)
        (ok memory-id)
      )
    )
  )
)

(define-public (link-to-pattern (memory-id uint) (pattern-id uint))
  (let
    (
      (memory (unwrap! (map-get? memories { memory-id: memory-id }) err-not-found))
      (pattern (unwrap! (map-get? patterns { pattern-id: pattern-id }) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq tx-sender (get owner memory)) err-unauthorized)
    
    ;; Update memory with pattern reference
    (map-set memories
      { memory-id: memory-id }
      (merge memory { pattern-ref: (some pattern-id), is-deduplicated: true })
    )
    
    ;; Update pattern occurrence count
    (map-set patterns
      { pattern-id: pattern-id }
      (merge pattern { 
        occurrence-count: (+ (get occurrence-count pattern) u1),
        last-seen: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (update-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= new-threshold u50) (<= new-threshold u100)) err-invalid-input)
    (var-set deduplication-threshold new-threshold)
    (ok true)
  )
)

;; Private helper functions

(define-private (find-matching-pattern (content-hash (buff 32)) (category (string-ascii 50)))
  ;; Simplified pattern matching - in production would iterate through patterns
  ;; and calculate similarity scores
  none
)

(define-private (update-pattern (pattern-id uint) (current-time uint))
  (match (map-get? patterns { pattern-id: pattern-id })
    pattern (begin
      (map-set patterns
        { pattern-id: pattern-id }
        (merge pattern { 
          occurrence-count: (+ (get occurrence-count pattern) u1),
          last-seen: current-time
        })
      )
      (ok true)
    )
    (err err-not-found)
  )
)

(define-private (create-pattern-for-memory
  (memory-id uint) 
  (content-hash (buff 32)) 
  (category (string-ascii 50))
  (current-time uint))
  (let
    (
      (pattern-id (+ (var-get pattern-counter) u1))
    )
    (map-set patterns
      { pattern-id: pattern-id }
      {
        pattern-hash: content-hash,
        category: category,
        occurrence-count: u1,
        first-seen: current-time,
        last-seen: current-time,
        representative-memory: memory-id
      }
    )
    (var-set pattern-counter pattern-id)
    true
  )
)

(define-private (update-user-count (user principal))
  (let
    (
      (current-count (get count (get-user-memory-count user)))
    )
    (map-set user-memory-count
      { user: user }
      { count: (+ current-count u1) }
    )
  )
)

(define-private (update-category-stats (category (string-ascii 50)) (is-pattern bool))
  (let
    (
      (current-stats (get-category-stats category))
      (new-count (+ (get count current-stats) u1))
      (new-pattern-count (if is-pattern 
        (+ (get pattern-count current-stats) u1)
        (get pattern-count current-stats)))
    )
    (map-set category-stats
      { category: category }
      { count: new-count, pattern-count: new-pattern-count }
    )
  )
)

;; title: memory-deduplication-layer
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

