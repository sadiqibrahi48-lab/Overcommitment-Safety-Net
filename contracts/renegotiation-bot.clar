;; Renegotiation Bot Contract
;; Automates stakeholder communication for timeline adjustments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-delay (err u203))
(define-constant err-invalid-stakeholder (err u204))
(define-constant err-message-sent (err u205))
(define-constant err-invalid-template (err u206))
(define-constant err-unauthorized (err u207))

;; Data Variables
(define-data-var stakeholder-counter uint u0)
(define-data-var message-counter uint u0)
(define-data-var template-counter uint u0)
(define-data-var negotiation-counter uint u0)
(define-data-var auto-send-enabled bool true)

;; Data Maps
(define-map stakeholders
  { stakeholder-id: uint }
  {
    name: (string-ascii 50),
    role: (string-ascii 30),
    priority: uint,
    contact: (string-ascii 100),
    active: bool,
    registered-by: principal,
    registered-at: uint
  }
)

(define-map message-templates
  { template-id: uint }
  {
    name: (string-ascii 50),
    content: (string-ascii 500),
    urgency: (string-ascii 20),
    created-by: principal,
    created-at: uint,
    active: bool
  }
)

(define-map negotiation-messages
  { message-id: uint }
  {
    stakeholder-id: uint,
    template-id: uint,
    original-timeline: uint,
    new-timeline: uint,
    delay-blocks: uint,
    reason: (string-ascii 200),
    sent-at: uint,
    acknowledged: bool,
    sent-by: principal
  }
)

(define-map stakeholder-responses
  { message-id: uint }
  {
    approved: bool,
    response-text: (string-ascii 300),
    responded-at: uint,
    responded-by: principal
  }
)

(define-map negotiation-history
  { negotiation-id: uint }
  {
    stakeholder-id: uint,
    original-date: uint,
    new-date: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (calculate-delay (original uint) (new uint))
  (if (> new original)
    (- new original)
    u0
  )
)

(define-private (is-valid-stakeholder (stakeholder-id uint))
  (is-some (map-get? stakeholders { stakeholder-id: stakeholder-id }))
)

(define-private (is-valid-template (template-id uint))
  (is-some (map-get? message-templates { template-id: template-id }))
)

;; Public Functions

;; Register a new stakeholder
(define-public (register-stakeholder (name (string-ascii 50)) (role (string-ascii 30)) (priority uint) (contact (string-ascii 100)))
  (let
    (
      (stakeholder-id (+ (var-get stakeholder-counter) u1))
    )
    (asserts! (and (> priority u0) (<= priority u10)) err-invalid-stakeholder)
    
    (map-set stakeholders
      { stakeholder-id: stakeholder-id }
      {
        name: name,
        role: role,
        priority: priority,
        contact: contact,
        active: true,
        registered-by: tx-sender,
        registered-at: stacks-block-height
      }
    )
    
    (var-set stakeholder-counter stakeholder-id)
    (ok stakeholder-id)
  )
)

;; Update stakeholder status
(define-public (update-stakeholder-status (stakeholder-id uint) (active bool))
  (let
    (
      (stakeholder (unwrap! (map-get? stakeholders { stakeholder-id: stakeholder-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set stakeholders
      { stakeholder-id: stakeholder-id }
      (merge stakeholder { active: active })
    )
    
    (ok true)
  )
)

;; Create message template
(define-public (create-template (name (string-ascii 50)) (content (string-ascii 500)) (urgency (string-ascii 20)))
  (let
    (
      (template-id (+ (var-get template-counter) u1))
    )
    (map-set message-templates
      { template-id: template-id }
      {
        name: name,
        content: content,
        urgency: urgency,
        created-by: tx-sender,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (var-set template-counter template-id)
    (ok template-id)
  )
)

;; Deactivate template
(define-public (deactivate-template (template-id uint))
  (let
    (
      (template (unwrap! (map-get? message-templates { template-id: template-id }) err-not-found))
    )
    (asserts! (is-eq (get created-by template) tx-sender) err-unauthorized)
    
    (map-set message-templates
      { template-id: template-id }
      (merge template { active: false })
    )
    
    (ok true)
  )
)

;; Send negotiation message
(define-public (send-negotiation-message 
    (stakeholder-id uint) 
    (template-id uint) 
    (original-timeline uint) 
    (new-timeline uint) 
    (reason (string-ascii 200)))
  (let
    (
      (message-id (+ (var-get message-counter) u1))
      (delay (calculate-delay original-timeline new-timeline))
    )
    (asserts! (is-valid-stakeholder stakeholder-id) err-invalid-stakeholder)
    (asserts! (is-valid-template template-id) err-invalid-template)
    (asserts! (> new-timeline original-timeline) err-invalid-delay)
    
    (map-set negotiation-messages
      { message-id: message-id }
      {
        stakeholder-id: stakeholder-id,
        template-id: template-id,
        original-timeline: original-timeline,
        new-timeline: new-timeline,
        delay-blocks: delay,
        reason: reason,
        sent-at: stacks-block-height,
        acknowledged: false,
        sent-by: tx-sender
      }
    )
    
    (var-set message-counter message-id)
    (ok message-id)
  )
)

;; Acknowledge message
(define-public (acknowledge-message (message-id uint))
  (let
    (
      (message (unwrap! (map-get? negotiation-messages { message-id: message-id }) err-not-found))
    )
    (map-set negotiation-messages
      { message-id: message-id }
      (merge message { acknowledged: true })
    )
    
    (ok true)
  )
)

;; Submit stakeholder response
(define-public (submit-response (message-id uint) (approved bool) (response-text (string-ascii 300)))
  (let
    (
      (message (unwrap! (map-get? negotiation-messages { message-id: message-id }) err-not-found))
    )
    (asserts! (not (get acknowledged message)) err-message-sent)
    
    (map-set stakeholder-responses
      { message-id: message-id }
      {
        approved: approved,
        response-text: response-text,
        responded-at: stacks-block-height,
        responded-by: tx-sender
      }
    )
    
    ;; Mark message as acknowledged
    (map-set negotiation-messages
      { message-id: message-id }
      (merge message { acknowledged: true })
    )
    
    (ok true)
  )
)

;; Create negotiation record
(define-public (create-negotiation (stakeholder-id uint) (original-date uint) (new-date uint))
  (let
    (
      (negotiation-id (+ (var-get negotiation-counter) u1))
    )
    (asserts! (is-valid-stakeholder stakeholder-id) err-invalid-stakeholder)
    (asserts! (> new-date original-date) err-invalid-delay)
    
    (map-set negotiation-history
      { negotiation-id: negotiation-id }
      {
        stakeholder-id: stakeholder-id,
        original-date: original-date,
        new-date: new-date,
        status: "pending",
        created-at: stacks-block-height
      }
    )
    
    (var-set negotiation-counter negotiation-id)
    (ok negotiation-id)
  )
)

;; Update negotiation status
(define-public (update-negotiation-status (negotiation-id uint) (status (string-ascii 20)))
  (let
    (
      (negotiation (unwrap! (map-get? negotiation-history { negotiation-id: negotiation-id }) err-not-found))
    )
    (asserts! (is-owner) err-owner-only)
    
    (map-set negotiation-history
      { negotiation-id: negotiation-id }
      (merge negotiation { status: status })
    )
    
    (ok true)
  )
)

;; Toggle auto-send feature
(define-public (set-auto-send (enabled bool))
  (begin
    (asserts! (is-owner) err-owner-only)
    (var-set auto-send-enabled enabled)
    (ok true)
  )
)

;; Read-only Functions

;; Get stakeholder details
(define-read-only (get-stakeholder (stakeholder-id uint))
  (map-get? stakeholders { stakeholder-id: stakeholder-id })
)

;; Get message template
(define-read-only (get-template (template-id uint))
  (map-get? message-templates { template-id: template-id })
)

;; Get negotiation message
(define-read-only (get-message (message-id uint))
  (map-get? negotiation-messages { message-id: message-id })
)

;; Get stakeholder response
(define-read-only (get-response (message-id uint))
  (map-get? stakeholder-responses { message-id: message-id })
)

;; Get negotiation record
(define-read-only (get-negotiation (negotiation-id uint))
  (map-get? negotiation-history { negotiation-id: negotiation-id })
)

;; Get counters
(define-read-only (get-stats)
  (ok {
    total-stakeholders: (var-get stakeholder-counter),
    total-messages: (var-get message-counter),
    total-templates: (var-get template-counter),
    total-negotiations: (var-get negotiation-counter),
    auto-send-enabled: (var-get auto-send-enabled)
  })
)

;; Check if auto-send is enabled
(define-read-only (is-auto-send-enabled)
  (ok (var-get auto-send-enabled))
)

;; title: renegotiation-bot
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

