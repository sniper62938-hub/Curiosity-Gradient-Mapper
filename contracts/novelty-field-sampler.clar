;; Novelty Field Sampler Contract
;; Estimates local curiosity density across topics by tracking engagement patterns,
;; novelty scores, and topic interconnectedness

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-topic-not-found (err u101))
(define-constant err-invalid-score (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-engagement (err u105))

;; Data Variables
(define-data-var topic-counter uint u0)
(define-data-var total-engagement uint u0)
(define-data-var novelty-threshold uint u50)

;; Data Maps
(define-map topics
  { topic-id: uint }
  {
    creator: principal,
    name: (string-ascii 64),
    description: (string-utf8 256),
    curiosity-score: uint,
    novelty-score: uint,
    engagement-count: uint,
    total-engagement-time: uint,
    creation-height: uint,
    last-updated: uint,
    active: bool
  }
)

(define-map user-engagements
  { user: principal, topic-id: uint }
  {
    engagement-count: uint,
    total-time: uint,
    last-engagement: uint,
    contribution-score: uint
  }
)

(define-map topic-connections
  { from-topic: uint, to-topic: uint }
  { connection-strength: uint, shared-users: uint }
)

(define-map user-interests
  { user: principal }
  { topics-explored: (list 50 uint), preferred-difficulty: uint }
)

;; Read-only functions

(define-read-only (get-topic (topic-id uint))
  (ok (map-get? topics { topic-id: topic-id }))
)

(define-read-only (get-topic-counter)
  (ok (var-get topic-counter))
)

(define-read-only (get-user-engagement (user principal) (topic-id uint))
  (ok (map-get? user-engagements { user: user, topic-id: topic-id }))
)

(define-read-only (get-curiosity-density (topic-id uint))
  (let
    (
      (topic-data (unwrap! (map-get? topics { topic-id: topic-id }) err-topic-not-found))
      (curiosity (get curiosity-score topic-data))
      (novelty (get novelty-score topic-data))
      (engagement (get engagement-count topic-data))
    )
    (ok (/ (* (+ curiosity novelty) engagement) u100))
  )
)

(define-read-only (get-novelty-threshold)
  (ok (var-get novelty-threshold))
)

(define-read-only (get-topic-connection (from-topic uint) (to-topic uint))
  (ok (map-get? topic-connections { from-topic: from-topic, to-topic: to-topic }))
)

(define-read-only (calculate-local-density (topic-id uint))
  (let
    (
      (topic-data (unwrap! (map-get? topics { topic-id: topic-id }) err-topic-not-found))
      (base-score (get curiosity-score topic-data))
      (novelty (get novelty-score topic-data))
      (engagement (get engagement-count topic-data))
      (time-factor (/ (get total-engagement-time topic-data) u60))
    )
    (ok (/ (+ (* base-score u2) (* novelty u3) (* engagement u1) time-factor) u7))
  )
)

(define-read-only (get-user-interests-data (user principal))
  (ok (map-get? user-interests { user: user }))
)

(define-read-only (is-topic-active (topic-id uint))
  (match (map-get? topics { topic-id: topic-id })
    topic-data (ok (get active topic-data))
    err-topic-not-found
  )
)

;; Public functions

(define-public (register-topic (name (string-ascii 64)) (description (string-utf8 256)) (initial-novelty uint))
  (let
    (
      (new-topic-id (+ (var-get topic-counter) u1))
    )
    (asserts! (<= initial-novelty u100) err-invalid-score)
    (asserts! (is-none (map-get? topics { topic-id: new-topic-id })) err-already-exists)
    
    (map-set topics
      { topic-id: new-topic-id }
      {
        creator: tx-sender,
        name: name,
        description: description,
        curiosity-score: u0,
        novelty-score: initial-novelty,
        engagement-count: u0,
        total-engagement-time: u0,
        creation-height: stacks-block-height,
        last-updated: stacks-block-height,
        active: true
      }
    )
    
    (var-set topic-counter new-topic-id)
    (ok new-topic-id)
  )
)

(define-public (record-engagement (topic-id uint) (engagement-time uint))
  (let
    (
      (topic-data (unwrap! (map-get? topics { topic-id: topic-id }) err-topic-not-found))
      (current-engagement (default-to 
        { engagement-count: u0, total-time: u0, last-engagement: u0, contribution-score: u0 }
        (map-get? user-engagements { user: tx-sender, topic-id: topic-id })
      ))
    )
    (asserts! (get active topic-data) err-unauthorized)
    (asserts! (> engagement-time u0) err-invalid-engagement)
    
    ;; Update user engagement
    (map-set user-engagements
      { user: tx-sender, topic-id: topic-id }
      {
        engagement-count: (+ (get engagement-count current-engagement) u1),
        total-time: (+ (get total-time current-engagement) engagement-time),
        last-engagement: stacks-block-height,
        contribution-score: (+ (get contribution-score current-engagement) (/ engagement-time u10))
      }
    )
    
    ;; Update topic data
    (map-set topics
      { topic-id: topic-id }
      (merge topic-data {
        engagement-count: (+ (get engagement-count topic-data) u1),
        total-engagement-time: (+ (get total-engagement-time topic-data) engagement-time),
        last-updated: stacks-block-height
      })
    )
    
    (var-set total-engagement (+ (var-get total-engagement) u1))
    (ok true)
  )
)

(define-public (update-curiosity-score (topic-id uint) (new-score uint))
  (let
    (
      (topic-data (unwrap! (map-get? topics { topic-id: topic-id }) err-topic-not-found))
    )
    (asserts! (is-eq tx-sender (get creator topic-data)) err-unauthorized)
    (asserts! (<= new-score u100) err-invalid-score)
    
    (map-set topics
      { topic-id: topic-id }
      (merge topic-data {
        curiosity-score: new-score,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (create-topic-connection (from-topic uint) (to-topic uint) (strength uint))
  (let
    (
      (from-data (unwrap! (map-get? topics { topic-id: from-topic }) err-topic-not-found))
      (to-data (unwrap! (map-get? topics { topic-id: to-topic }) err-topic-not-found))
      (existing-connection (map-get? topic-connections { from-topic: from-topic, to-topic: to-topic }))
    )
    (asserts! (<= strength u100) err-invalid-score)
    
    (map-set topic-connections
      { from-topic: from-topic, to-topic: to-topic }
      {
        connection-strength: strength,
        shared-users: (if (is-some existing-connection)
          (+ (get shared-users (unwrap-panic existing-connection)) u1)
          u1
        )
      }
    )
    
    (ok true)
  )
)

(define-public (deactivate-topic (topic-id uint))
  (let
    (
      (topic-data (unwrap! (map-get? topics { topic-id: topic-id }) err-topic-not-found))
    )
    (asserts! (is-eq tx-sender (get creator topic-data)) err-unauthorized)
    
    (map-set topics
      { topic-id: topic-id }
      (merge topic-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (update-user-interests (topics-list (list 50 uint)) (difficulty uint))
  (begin
    (asserts! (<= difficulty u100) err-invalid-score)
    
    (map-set user-interests
      { user: tx-sender }
      {
        topics-explored: topics-list,
        preferred-difficulty: difficulty
      }
    )
    
    (ok true)
  )
)

(define-public (set-novelty-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-threshold u100) err-invalid-score)
    
    (var-set novelty-threshold new-threshold)
    (ok true)
  )
)

;; title: novelty-field-sampler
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

