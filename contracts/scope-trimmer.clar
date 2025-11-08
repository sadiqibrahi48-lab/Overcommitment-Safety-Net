;; Scope Trimmer Contract
;; Detects capacity overruns and suggests MVP scope reductions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-complexity (err u103))
(define-constant err-invalid-priority (err u104))
(define-constant err-capacity-exceeded (err u105))
(define-constant err-invalid-task-id (err u106))
(define-constant err-task-completed (err u107))
(define-constant err-invalid-status (err u108))

;; Data Variables
(define-data-var total-capacity uint u100)
(define-data-var current-workload uint u0)
(define-data-var task-counter uint u0)
(define-data-var mvp-threshold uint u80)
(define-data-var emergency-mode bool false)

;; Data Maps
(define-map tasks
  { task-id: uint }
  {
    name: (string-ascii 50),
    complexity: uint,
    priority: uint,
    status: (string-ascii 20),
    owner: principal,
    created-at: uint,
    in-mvp: bool
  }
)

(define-map task-dependencies
  { task-id: uint, dependency-id: uint }
  { required: bool }
)

(define-map capacity-alerts
  { alert-id: uint }
  {
    workload: uint,
    capacity: uint,
    timestamp: uint,
    resolved: bool
  }
)

(define-data-var alert-counter uint u0)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (calculate-utilization)
  (let
    (
      (workload (var-get current-workload))
      (capacity (var-get total-capacity))
    )
    (if (> capacity u0)
      (/ (* workload u100) capacity)
      u0
    )
  )
)

(define-private (is-overcommitted)
  (let
    (
      (utilization (calculate-utilization))
      (threshold (var-get mvp-threshold))
    )
    (>= utilization threshold)
  )
)

(define-private (update-workload (complexity uint) (add bool))
  (if add
    (var-set current-workload (+ (var-get current-workload) complexity))
    (var-set current-workload (- (var-get current-workload) complexity))
  )
)

;; Public Functions

;; Register a new task
(define-public (register-task (name (string-ascii 50)) (complexity uint) (priority uint))
  (let
    (
      (new-task-id (+ (var-get task-counter) u1))
      (new-workload (+ (var-get current-workload) complexity))
    )
    (asserts! (and (> complexity u0) (<= complexity u100)) err-invalid-complexity)
    (asserts! (and (> priority u0) (<= priority u10)) err-invalid-priority)
    
    (map-set tasks
      { task-id: new-task-id }
      {
        name: name,
        complexity: complexity,
        priority: priority,
        status: "pending",
        owner: tx-sender,
        created-at: stacks-block-height,
        in-mvp: false
      }
    )
    
    (var-set task-counter new-task-id)
    (update-workload complexity true)
    
    ;; Check if overcommitted and trigger alert
    (if (is-overcommitted)
      (begin
        (var-set emergency-mode true)
        (ok { task-id: new-task-id, alert: "capacity-exceeded" })
      )
      (ok { task-id: new-task-id, alert: "none" })
    )
  )
)

;; Update task status
(define-public (update-task-status (task-id uint) (new-status (string-ascii 20)))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-eq (get owner task) tx-sender) err-owner-only)
    (asserts! (not (is-eq (get status task) "completed")) err-task-completed)
    
    (map-set tasks
      { task-id: task-id }
      (merge task { status: new-status })
    )
    
    ;; If task is completed, reduce workload
    (if (is-eq new-status "completed")
      (update-workload (get complexity task) false)
      true
    )
    
    (ok true)
  )
)

;; Mark task as part of MVP
(define-public (add-to-mvp (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set tasks
      { task-id: task-id }
      (merge task { in-mvp: true })
    )
    
    (ok true)
  )
)

;; Remove task from MVP
(define-public (remove-from-mvp (task-id uint))
  (let
    (
      (task (unwrap! (map-get? tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set tasks
      { task-id: task-id }
      (merge task { in-mvp: false })
    )
    
    (ok true)
  )
)

;; Adjust total capacity
(define-public (set-capacity (new-capacity uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (> new-capacity u0) err-invalid-complexity)
    
    (var-set total-capacity new-capacity)
    
    ;; Check if adjustment resolves overcommitment
    (if (not (is-overcommitted))
      (var-set emergency-mode false)
      true
    )
    
    (ok true)
  )
)

;; Set MVP threshold percentage
(define-public (set-mvp-threshold (threshold uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (and (> threshold u0) (<= threshold u100)) err-invalid-priority)
    
    (var-set mvp-threshold threshold)
    (ok true)
  )
)

;; Create capacity alert
(define-public (create-alert)
  (let
    (
      (alert-id (+ (var-get alert-counter) u1))
    )
    (asserts! (is-overcommitted) err-capacity-exceeded)
    
    (map-set capacity-alerts
      { alert-id: alert-id }
      {
        workload: (var-get current-workload),
        capacity: (var-get total-capacity),
        timestamp: stacks-block-height,
        resolved: false
      }
    )
    
    (var-set alert-counter alert-id)
    (ok alert-id)
  )
)

;; Resolve capacity alert
(define-public (resolve-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? capacity-alerts { alert-id: alert-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set capacity-alerts
      { alert-id: alert-id }
      (merge alert { resolved: true })
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get task details
(define-read-only (get-task (task-id uint))
  (map-get? tasks { task-id: task-id })
)

;; Get current capacity status
(define-read-only (get-capacity-status)
  (ok {
    total-capacity: (var-get total-capacity),
    current-workload: (var-get current-workload),
    utilization: (calculate-utilization),
    overcommitted: (is-overcommitted),
    emergency-mode: (var-get emergency-mode)
  })
)

;; Get MVP threshold
(define-read-only (get-mvp-threshold)
  (ok (var-get mvp-threshold))
)

;; Get total task count
(define-read-only (get-task-count)
  (ok (var-get task-counter))
)

;; Get alert details
(define-read-only (get-alert (alert-id uint))
  (map-get? capacity-alerts { alert-id: alert-id })
)

;; Get alert count
(define-read-only (get-alert-count)
  (ok (var-get alert-counter))
)

;; Check if task is in MVP
(define-read-only (is-task-in-mvp (task-id uint))
  (match (map-get? tasks { task-id: task-id })
    task (ok (get in-mvp task))
    err-not-found
  )
)

;; title: scope-trimmer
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

