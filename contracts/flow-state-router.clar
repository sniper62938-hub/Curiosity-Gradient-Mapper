;; Flow State Router Contract
;; Reroutes effort to maintain tolerable challenge levels by analyzing user capacity,
;; current difficulty ratings, and performance metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-route-not-found (err u201))
(define-constant err-invalid-difficulty (err u202))
(define-constant err-invalid-capacity (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-session-not-found (err u205))
(define-constant err-already-active (err u206))

;; Flow state thresholds
(define-constant min-flow-score u40)
(define-constant max-flow-score u80)
(define-constant optimal-challenge-min u45)
(define-constant optimal-challenge-max u75)

;; Data Variables
(define-data-var route-counter uint u0)
(define-data-var session-counter uint u0)
(define-data-var global-flow-average uint u50)

;; Data Maps
(define-map learning-routes
  { route-id: uint }
  {
    creator: principal,
    name: (string-ascii 64),
    description: (string-utf8 256),
    difficulty-level: uint,
    estimated-time: uint,
    prerequisite-score: uint,
    completion-count: uint,
    average-success-rate: uint,
    active: bool,
    created-at: uint
  }
)

(define-map user-capacity
  { user: principal }
  {
    current-capacity: uint,
    skill-level: uint,
    focus-duration: uint,
    fatigue-level: uint,
    last-assessment: uint,
    total-sessions: uint
  }
)

(define-map flow-sessions
  { session-id: uint }
  {
    user: principal,
    route-id: uint,
    challenge-score: uint,
    skill-score: uint,
    flow-score: uint,
    duration: uint,
    completed: bool,
    success: bool,
    started-at: uint,
    ended-at: uint
  }
)

(define-map user-routes
  { user: principal, route-id: uint }
  {
    attempts: uint,
    completions: uint,
    average-flow-score: uint,
    best-performance: uint,
    last-attempt: uint
  }
)

(define-map route-adjustments
  { route-id: uint, user: principal }
  {
    difficulty-modifier: int,
    recommended: bool,
    reason: (string-ascii 128)
  }
)

;; Read-only functions

(define-read-only (get-route (route-id uint))
  (ok (map-get? learning-routes { route-id: route-id }))
)

(define-read-only (get-user-capacity-data (user principal))
  (ok (map-get? user-capacity { user: user }))
)

(define-read-only (get-flow-session (session-id uint))
  (ok (map-get? flow-sessions { session-id: session-id }))
)

(define-read-only (get-user-route-stats (user principal) (route-id uint))
  (ok (map-get? user-routes { user: user, route-id: route-id }))
)

(define-read-only (calculate-flow-score (challenge uint) (skill uint))
  (let
    (
      (difference (if (>= challenge skill)
        (- challenge skill)
        (- skill challenge)
      ))
      (balance-factor (if (<= difference u20) u100 (- u100 difference)))
    )
    (ok (/ (+ challenge skill balance-factor) u3))
  )
)

(define-read-only (is-in-flow-state (challenge uint) (skill uint))
  (let
    (
      (flow-score (unwrap-panic (calculate-flow-score challenge skill)))
    )
    (ok (and (>= flow-score min-flow-score) (<= flow-score max-flow-score)))
  )
)

(define-read-only (get-route-recommendation (user principal) (route-id uint))
  (ok (map-get? route-adjustments { route-id: route-id, user: user }))
)

(define-read-only (get-global-flow-average)
  (ok (var-get global-flow-average))
)

(define-read-only (assess-optimal-challenge (user-skill uint))
  (let
    (
      (lower-bound (+ user-skill optimal-challenge-min))
      (upper-bound (+ user-skill optimal-challenge-max))
    )
    (ok { min-difficulty: lower-bound, max-difficulty: upper-bound })
  )
)

;; Public functions

(define-public (create-route (name (string-ascii 64)) (description (string-utf8 256)) 
                            (difficulty uint) (estimated-time uint) (prerequisite uint))
  (let
    (
      (new-route-id (+ (var-get route-counter) u1))
    )
    (asserts! (<= difficulty u100) err-invalid-difficulty)
    (asserts! (<= prerequisite u100) err-invalid-difficulty)
    
    (map-set learning-routes
      { route-id: new-route-id }
      {
        creator: tx-sender,
        name: name,
        description: description,
        difficulty-level: difficulty,
        estimated-time: estimated-time,
        prerequisite-score: prerequisite,
        completion-count: u0,
        average-success-rate: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set route-counter new-route-id)
    (ok new-route-id)
  )
)

(define-public (update-user-capacity (capacity uint) (skill uint) (focus uint) (fatigue uint))
  (let
    (
      (current-data (default-to
        { current-capacity: u50, skill-level: u0, focus-duration: u0, 
          fatigue-level: u0, last-assessment: u0, total-sessions: u0 }
        (map-get? user-capacity { user: tx-sender })
      ))
    )
    (asserts! (<= capacity u100) err-invalid-capacity)
    (asserts! (<= skill u100) err-invalid-capacity)
    (asserts! (<= fatigue u100) err-invalid-capacity)
    
    (map-set user-capacity
      { user: tx-sender }
      {
        current-capacity: capacity,
        skill-level: skill,
        focus-duration: focus,
        fatigue-level: fatigue,
        last-assessment: stacks-block-height,
        total-sessions: (+ (get total-sessions current-data) u1)
      }
    )
    
    (ok true)
  )
)

(define-public (start-flow-session (route-id uint) (challenge-score uint) (skill-score uint))
  (let
    (
      (route-data (unwrap! (map-get? learning-routes { route-id: route-id }) err-route-not-found))
      (new-session-id (+ (var-get session-counter) u1))
      (flow-score (unwrap-panic (calculate-flow-score challenge-score skill-score)))
    )
    (asserts! (get active route-data) err-unauthorized)
    (asserts! (<= challenge-score u100) err-invalid-difficulty)
    (asserts! (<= skill-score u100) err-invalid-difficulty)
    
    (map-set flow-sessions
      { session-id: new-session-id }
      {
        user: tx-sender,
        route-id: route-id,
        challenge-score: challenge-score,
        skill-score: skill-score,
        flow-score: flow-score,
        duration: u0,
        completed: false,
        success: false,
        started-at: stacks-block-height,
        ended-at: u0
      }
    )
    
    (var-set session-counter new-session-id)
    (ok new-session-id)
  )
)

(define-public (complete-flow-session (session-id uint) (duration uint) (success bool))
  (let
    (
      (session-data (unwrap! (map-get? flow-sessions { session-id: session-id }) err-session-not-found))
      (route-id (get route-id session-data))
      (route-data (unwrap! (map-get? learning-routes { route-id: route-id }) err-route-not-found))
      (user-route-data (default-to
        { attempts: u0, completions: u0, average-flow-score: u0, best-performance: u0, last-attempt: u0 }
        (map-get? user-routes { user: tx-sender, route-id: route-id })
      ))
    )
    (asserts! (is-eq tx-sender (get user session-data)) err-unauthorized)
    (asserts! (not (get completed session-data)) err-already-active)
    
    ;; Update session
    (map-set flow-sessions
      { session-id: session-id }
      (merge session-data {
        duration: duration,
        completed: true,
        success: success,
        ended-at: stacks-block-height
      })
    )
    
    ;; Update user-route stats
    (map-set user-routes
      { user: tx-sender, route-id: route-id }
      {
        attempts: (+ (get attempts user-route-data) u1),
        completions: (if success (+ (get completions user-route-data) u1) (get completions user-route-data)),
        average-flow-score: (/ (+ (get average-flow-score user-route-data) (get flow-score session-data)) u2),
        best-performance: (if (> (get flow-score session-data) (get best-performance user-route-data))
          (get flow-score session-data)
          (get best-performance user-route-data)
        ),
        last-attempt: stacks-block-height
      }
    )
    
    ;; Update route completion stats
    (if success
      (map-set learning-routes
        { route-id: route-id }
        (merge route-data {
          completion-count: (+ (get completion-count route-data) u1)
        })
      )
      true
    )
    
    (ok true)
  )
)

(define-public (adjust-route-difficulty (route-id uint) (user principal) (modifier int) (recommended bool) (reason (string-ascii 128)))
  (let
    (
      (route-data (unwrap! (map-get? learning-routes { route-id: route-id }) err-route-not-found))
    )
    (asserts! (is-eq tx-sender (get creator route-data)) err-unauthorized)
    
    (map-set route-adjustments
      { route-id: route-id, user: user }
      {
        difficulty-modifier: modifier,
        recommended: recommended,
        reason: reason
      }
    )
    
    (ok true)
  )
)

(define-public (deactivate-route (route-id uint))
  (let
    (
      (route-data (unwrap! (map-get? learning-routes { route-id: route-id }) err-route-not-found))
    )
    (asserts! (is-eq tx-sender (get creator route-data)) err-unauthorized)
    
    (map-set learning-routes
      { route-id: route-id }
      (merge route-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (update-global-flow-average (new-average uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-average u100) err-invalid-capacity)
    
    (var-set global-flow-average new-average)
    (ok true)
  )
)

;; title: flow-state-router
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

