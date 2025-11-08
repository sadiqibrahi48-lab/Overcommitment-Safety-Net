;; Regret Minimizer Contract
;; Optimizes task deferrals using cost-of-delay analysis

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-invalid-urgency (err u304))
(define-constant err-task-already-deferred (err u305))
(define-constant err-task-completed (err u306))
(define-constant err-unauthorized (err u307))
(define-constant err-invalid-impact (err u308))

;; Data Variables
(define-data-var task-counter uint u0)
(define-data-var deferral-counter uint u0)
(define-data-var decision-counter uint u0)
(define-data-var total-cost-saved uint u0)
(define-data-var optimization-enabled bool true)

;; Data Maps
(define-map cost-tasks
  { task-id: uint }
  {
    name: (string-ascii 50),
    base-value: uint,
    urgency-coefficient: uint,
    weekly-cost: uint,
    current-delay: uint,
    status: (string-ascii 20),
    owner: principal,
    created-at: uint,
    deferred: bool
  }
)

(define-map deferral-decisions
  { decision-id: uint }
  {
    task-id: uint,
    original-deadline: uint,
    new-deadline: uint,
    cost-of-delay: uint,
    impact-score: uint,
    reason: (string-ascii 200),
    decided-at: uint,
    decided-by: principal,
    executed: bool
  }
)

(define-map task-dependencies
  { task-id: uint, dependent-task-id: uint }
  {
    dependency-type: (string-ascii 20),
    impact-multiplier: uint
  }
)

(define-map impact-analysis
  { task-id: uint }
  {
    business-impact: uint,
    technical-impact: uint,
    stakeholder-impact: uint,
    total-impact: uint,
    analyzed-at: uint
  }
)

(define-map optimization-history
  { optimization-id: uint }
  {
    tasks-analyzed: uint,
    tasks-deferred: uint,
    total-cost-saved: uint,
    executed-at: uint
  }
)

(define-data-var optimization-counter uint u0)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (calculate-cost-of-delay (base-value uint) (urgency uint) (weeks uint))
  (let
    (
      (weekly-impact (* base-value urgency))
      (total-cost (* weekly-impact weeks))
    )
    (/ total-cost u100)
  )
)

(define-private (calculate-impact-score (business uint) (technical uint) (stakeholder uint))
  (/ (+ (+ business technical) stakeholder) u3)
)

(define-private (is-deferrable (task-id uint))
  (match (map-get? cost-tasks { task-id: task-id })
    task (and 
           (not (get deferred task))
           (not (is-eq (get status task) "completed"))
         )
    false
  )
)

;; Public Functions

;; Register task with cost parameters
(define-public (register-cost-task 
    (name (string-ascii 50)) 
    (base-value uint) 
    (urgency-coefficient uint) 
    (weekly-cost uint))
  (let
    (
      (task-id (+ (var-get task-counter) u1))
    )
    (asserts! (> base-value u0) err-invalid-value)
    (asserts! (and (> urgency-coefficient u0) (<= urgency-coefficient u10)) err-invalid-urgency)
    (asserts! (> weekly-cost u0) err-invalid-value)
    
    (map-set cost-tasks
      { task-id: task-id }
      {
        name: name,
        base-value: base-value,
        urgency-coefficient: urgency-coefficient,
        weekly-cost: weekly-cost,
        current-delay: u0,
        status: "pending",
        owner: tx-sender,
        created-at: stacks-block-height,
        deferred: false
      }
    )
    
    (var-set task-counter task-id)
    (ok task-id)
  )
)

;; Update task status
(define-public (update-cost-task-status (task-id uint) (new-status (string-ascii 20)))
  (let
    (
      (task (unwrap! (map-get? cost-tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-eq (get owner task) tx-sender) err-unauthorized)
    (asserts! (not (is-eq (get status task) "completed")) err-task-completed)
    
    (map-set cost-tasks
      { task-id: task-id }
      (merge task { status: new-status })
    )
    
    (ok true)
  )
)

;; Create deferral decision
(define-public (create-deferral-decision
    (task-id uint)
    (original-deadline uint)
    (new-deadline uint)
    (impact-score uint)
    (reason (string-ascii 200)))
  (let
    (
      (decision-id (+ (var-get decision-counter) u1))
      (task (unwrap! (map-get? cost-tasks { task-id: task-id }) err-not-found))
      (weeks-delay (/ (- new-deadline original-deadline) u1008)) ;; Approximate blocks per week
      (cost (calculate-cost-of-delay 
              (get base-value task) 
              (get urgency-coefficient task) 
              weeks-delay))
    )
    (asserts! (is-deferrable task-id) err-task-already-deferred)
    (asserts! (> new-deadline original-deadline) err-invalid-value)
    (asserts! (and (>= impact-score u0) (<= impact-score u100)) err-invalid-impact)
    
    (map-set deferral-decisions
      { decision-id: decision-id }
      {
        task-id: task-id,
        original-deadline: original-deadline,
        new-deadline: new-deadline,
        cost-of-delay: cost,
        impact-score: impact-score,
        reason: reason,
        decided-at: stacks-block-height,
        decided-by: tx-sender,
        executed: false
      }
    )
    
    (var-set decision-counter decision-id)
    (ok { decision-id: decision-id, cost-of-delay: cost })
  )
)

;; Execute deferral decision
(define-public (execute-deferral (decision-id uint))
  (let
    (
      (decision (unwrap! (map-get? deferral-decisions { decision-id: decision-id }) err-not-found))
      (task (unwrap! (map-get? cost-tasks { task-id: (get task-id decision) }) err-not-found))
      (delay-weeks (/ (- (get new-deadline decision) (get original-deadline decision)) u1008))
    )
    (asserts! (is-owner) err-owner-only)
    (asserts! (not (get executed decision)) err-already-exists)
    
    ;; Update task as deferred
    (map-set cost-tasks
      { task-id: (get task-id decision) }
      (merge task { 
        deferred: true,
        current-delay: delay-weeks,
        status: "deferred"
      })
    )
    
    ;; Mark decision as executed
    (map-set deferral-decisions
      { decision-id: decision-id }
      (merge decision { executed: true })
    )
    
    (ok true)
  )
)

;; Analyze task impact
(define-public (analyze-impact 
    (task-id uint) 
    (business-impact uint) 
    (technical-impact uint) 
    (stakeholder-impact uint))
  (let
    (
      (task (unwrap! (map-get? cost-tasks { task-id: task-id }) err-not-found))
      (total (calculate-impact-score business-impact technical-impact stakeholder-impact))
    )
    (asserts! (and (<= business-impact u100) (<= technical-impact u100) (<= stakeholder-impact u100)) 
              err-invalid-impact)
    
    (map-set impact-analysis
      { task-id: task-id }
      {
        business-impact: business-impact,
        technical-impact: technical-impact,
        stakeholder-impact: stakeholder-impact,
        total-impact: total,
        analyzed-at: stacks-block-height
      }
    )
    
    (ok total)
  )
)

;; Add task dependency
(define-public (add-dependency 
    (task-id uint) 
    (dependent-task-id uint) 
    (dependency-type (string-ascii 20)) 
    (impact-multiplier uint))
  (let
    (
      (task (unwrap! (map-get? cost-tasks { task-id: task-id }) err-not-found))
      (dependent (unwrap! (map-get? cost-tasks { task-id: dependent-task-id }) err-not-found))
    )
    (asserts! (not (is-eq task-id dependent-task-id)) err-invalid-value)
    
    (map-set task-dependencies
      { task-id: task-id, dependent-task-id: dependent-task-id }
      {
        dependency-type: dependency-type,
        impact-multiplier: impact-multiplier
      }
    )
    
    (ok true)
  )
)

;; Record optimization run
(define-public (record-optimization (tasks-analyzed uint) (tasks-deferred uint) (cost-saved uint))
  (let
    (
      (optimization-id (+ (var-get optimization-counter) u1))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set optimization-history
      { optimization-id: optimization-id }
      {
        tasks-analyzed: tasks-analyzed,
        tasks-deferred: tasks-deferred,
        total-cost-saved: cost-saved,
        executed-at: stacks-block-height
      }
    )
    
    (var-set optimization-counter optimization-id)
    (var-set total-cost-saved (+ (var-get total-cost-saved) cost-saved))
    (ok optimization-id)
  )
)

;; Toggle optimization feature
(define-public (set-optimization-enabled (enabled bool))
  (begin
    (asserts! (is-owner) err-owner-only)
    (var-set optimization-enabled enabled)
    (ok true)
  )
)

;; Update task delay
(define-public (update-task-delay (task-id uint) (new-delay uint))
  (let
    (
      (task (unwrap! (map-get? cost-tasks { task-id: task-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set cost-tasks
      { task-id: task-id }
      (merge task { current-delay: new-delay })
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get task details
(define-read-only (get-cost-task (task-id uint))
  (map-get? cost-tasks { task-id: task-id })
)

;; Get deferral decision
(define-read-only (get-decision (decision-id uint))
  (map-get? deferral-decisions { decision-id: decision-id })
)

;; Get impact analysis
(define-read-only (get-impact (task-id uint))
  (map-get? impact-analysis { task-id: task-id })
)

;; Get task dependency
(define-read-only (get-dependency (task-id uint) (dependent-task-id uint))
  (map-get? task-dependencies { task-id: task-id, dependent-task-id: dependent-task-id })
)

;; Get optimization record
(define-read-only (get-optimization (optimization-id uint))
  (map-get? optimization-history { optimization-id: optimization-id })
)

;; Get statistics
(define-read-only (get-stats)
  (ok {
    total-tasks: (var-get task-counter),
    total-decisions: (var-get decision-counter),
    total-deferrals: (var-get deferral-counter),
    total-cost-saved: (var-get total-cost-saved),
    optimization-enabled: (var-get optimization-enabled),
    optimizations-run: (var-get optimization-counter)
  })
)

;; Calculate potential cost for task
(define-read-only (calculate-task-cost (task-id uint) (weeks uint))
  (match (map-get? cost-tasks { task-id: task-id })
    task (ok (calculate-cost-of-delay 
               (get base-value task) 
               (get urgency-coefficient task) 
               weeks))
    err-not-found
  )
)

;; Check if task can be deferred
(define-read-only (can-defer-task (task-id uint))
  (ok (is-deferrable task-id))
)

;; title: regret-minimizer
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

