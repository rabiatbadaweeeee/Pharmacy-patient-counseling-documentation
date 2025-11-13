;; Pharmacy Patient Counseling Documentation Manager
;; Document patient counseling, record education provided, track refusals, ensure compliance, and optimize pharmaceutical care

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-SESSION (err u101))
(define-constant ERR-SESSION-EXISTS (err u102))
(define-constant ERR-INVALID-REFUSAL (err u103))
(define-constant ERR-INVALID-PHARMACIST (err u104))
(define-constant ERR-INVALID-PATIENT (err u105))
(define-constant ERR-INVALID-PRESCRIPTION (err u106))
(define-constant ERR-NOT-FOUND (err u107))
(define-constant ERR-INVALID-CONTENT (err u108))

;; Data Variables
(define-data-var session-counter uint u0)
(define-data-var refusal-counter uint u0)
(define-data-var content-counter uint u0)
(define-data-var total-counseling-sessions uint u0)
(define-data-var total-refusals uint u0)

;; Data Maps

;; Pharmacist registration and authorization
(define-map pharmacists
  principal
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    active: bool,
    sessions-completed: uint,
    registered-at: uint
  }
)

;; Counseling session records
(define-map counseling-sessions
  uint
  {
    patient-id: (string-ascii 100),
    prescription-id: (string-ascii 100),
    pharmacist: principal,
    session-date: uint,
    duration-minutes: uint,
    medication-name: (string-ascii 100),
    topics-covered: (list 10 (string-ascii 50)),
    patient-questions: (string-ascii 500),
    materials-provided: (list 5 (string-ascii 50)),
    completed: bool,
    notes: (string-ascii 500)
  }
)

;; Refusal documentation
(define-map counseling-refusals
  uint
  {
    patient-id: (string-ascii 100),
    prescription-id: (string-ascii 100),
    pharmacist: principal,
    refusal-date: uint,
    refusal-reason: (string-ascii 200),
    patient-acknowledged: bool,
    witness: (optional principal),
    notes: (string-ascii 300)
  }
)

;; Patient counseling history
(define-map patient-history
  (string-ascii 100)
  {
    total-sessions: uint,
    total-refusals: uint,
    last-counseling-date: uint,
    compliance-rate: uint
  }
)

;; Prescription counseling status
(define-map prescription-counseling
  (string-ascii 100)
  {
    session-id: (optional uint),
    refusal-id: (optional uint),
    counseling-required: bool,
    counseling-completed: bool,
    counseling-offered: bool
  }
)

;; Education content library
(define-map education-content
  uint
  {
    title: (string-ascii 100),
    category: (string-ascii 50),
    description: (string-ascii 300),
    created-by: principal,
    created-at: uint,
    usage-count: uint
  }
)

;; Session to prescription mapping
(define-map session-prescriptions
  { prescription-id: (string-ascii 100) }
  { session-id: uint }
)

;; Public Functions

;; Register a pharmacist
(define-public (register-pharmacist (name (string-ascii 100)) (license-number (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set pharmacists tx-sender
      {
        name: name,
        license-number: license-number,
        active: true,
        sessions-completed: u0,
        registered-at: block-height
      }
    ))
  )
)

;; Document a counseling session
(define-public (document-counseling-session
  (patient-id (string-ascii 100))
  (prescription-id (string-ascii 100))
  (duration-minutes uint)
  (medication-name (string-ascii 100))
  (topics-covered (list 10 (string-ascii 50)))
  (patient-questions (string-ascii 500))
  (materials-provided (list 5 (string-ascii 50)))
  (notes (string-ascii 500))
)
  (let
    (
      (session-id (+ (var-get session-counter) u1))
      (pharmacist-data (unwrap! (map-get? pharmacists tx-sender) ERR-INVALID-PHARMACIST))
    )
    (asserts! (get active pharmacist-data) ERR-NOT-AUTHORIZED)
    (asserts! (> (len patient-id) u0) ERR-INVALID-PATIENT)
    (asserts! (> (len prescription-id) u0) ERR-INVALID-PRESCRIPTION)
    
    ;; Store counseling session
    (map-set counseling-sessions session-id
      {
        patient-id: patient-id,
        prescription-id: prescription-id,
        pharmacist: tx-sender,
        session-date: block-height,
        duration-minutes: duration-minutes,
        medication-name: medication-name,
        topics-covered: topics-covered,
        patient-questions: patient-questions,
        materials-provided: materials-provided,
        completed: true,
        notes: notes
      }
    )
    
    ;; Update prescription counseling status
    (map-set prescription-counseling prescription-id
      {
        session-id: (some session-id),
        refusal-id: none,
        counseling-required: true,
        counseling-completed: true,
        counseling-offered: true
      }
    )
    
    ;; Update session mapping
    (map-set session-prescriptions { prescription-id: prescription-id } { session-id: session-id })
    
    ;; Update patient history
    (update-patient-history patient-id true)
    
    ;; Update pharmacist stats
    (map-set pharmacists tx-sender
      (merge pharmacist-data { sessions-completed: (+ (get sessions-completed pharmacist-data) u1) })
    )
    
    ;; Update counters
    (var-set session-counter session-id)
    (var-set total-counseling-sessions (+ (var-get total-counseling-sessions) u1))
    
    (ok session-id)
  )
)

;; Record counseling refusal
(define-public (record-counseling-refusal
  (patient-id (string-ascii 100))
  (prescription-id (string-ascii 100))
  (refusal-reason (string-ascii 200))
  (patient-acknowledged bool)
  (witness (optional principal))
  (notes (string-ascii 300))
)
  (let
    (
      (refusal-id (+ (var-get refusal-counter) u1))
      (pharmacist-data (unwrap! (map-get? pharmacists tx-sender) ERR-INVALID-PHARMACIST))
    )
    (asserts! (get active pharmacist-data) ERR-NOT-AUTHORIZED)
    (asserts! (> (len patient-id) u0) ERR-INVALID-PATIENT)
    (asserts! (> (len prescription-id) u0) ERR-INVALID-PRESCRIPTION)
    
    ;; Store refusal documentation
    (map-set counseling-refusals refusal-id
      {
        patient-id: patient-id,
        prescription-id: prescription-id,
        pharmacist: tx-sender,
        refusal-date: block-height,
        refusal-reason: refusal-reason,
        patient-acknowledged: patient-acknowledged,
        witness: witness,
        notes: notes
      }
    )
    
    ;; Update prescription counseling status
    (map-set prescription-counseling prescription-id
      {
        session-id: none,
        refusal-id: (some refusal-id),
        counseling-required: true,
        counseling-completed: false,
        counseling-offered: true
      }
    )
    
    ;; Update patient history
    (update-patient-history patient-id false)
    
    ;; Update counters
    (var-set refusal-counter refusal-id)
    (var-set total-refusals (+ (var-get total-refusals) u1))
    
    (ok refusal-id)
  )
)

;; Add education content to library
(define-public (add-education-content
  (title (string-ascii 100))
  (category (string-ascii 50))
  (description (string-ascii 300))
)
  (let
    (
      (content-id (+ (var-get content-counter) u1))
      (pharmacist-data (unwrap! (map-get? pharmacists tx-sender) ERR-INVALID-PHARMACIST))
    )
    (asserts! (get active pharmacist-data) ERR-NOT-AUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-CONTENT)
    
    (map-set education-content content-id
      {
        title: title,
        category: category,
        description: description,
        created-by: tx-sender,
        created-at: block-height,
        usage-count: u0
      }
    )
    
    (var-set content-counter content-id)
    (ok content-id)
  )
)

;; Deactivate pharmacist
(define-public (deactivate-pharmacist (pharmacist principal))
  (let
    (
      (pharmacist-data (unwrap! (map-get? pharmacists pharmacist) ERR-INVALID-PHARMACIST))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set pharmacists pharmacist
      (merge pharmacist-data { active: false })
    ))
  )
)

;; Read-only Functions

;; Get counseling session details
(define-read-only (get-counseling-session (session-id uint))
  (map-get? counseling-sessions session-id)
)

;; Get refusal details
(define-read-only (get-counseling-refusal (refusal-id uint))
  (map-get? counseling-refusals refusal-id)
)

;; Get patient history
(define-read-only (get-patient-history (patient-id (string-ascii 100)))
  (map-get? patient-history patient-id)
)

;; Get prescription counseling status
(define-read-only (get-prescription-status (prescription-id (string-ascii 100)))
  (map-get? prescription-counseling prescription-id)
)

;; Verify compliance for prescription
(define-read-only (verify-prescription-compliance (prescription-id (string-ascii 100)))
  (match (map-get? prescription-counseling prescription-id)
    status (ok (get counseling-offered status))
    (ok false)
  )
)

;; Get pharmacist details
(define-read-only (get-pharmacist (pharmacist principal))
  (map-get? pharmacists pharmacist)
)

;; Get education content
(define-read-only (get-education-content (content-id uint))
  (map-get? education-content content-id)
)

;; Calculate compliance rate for patient
(define-read-only (calculate-patient-compliance (patient-id (string-ascii 100)))
  (match (map-get? patient-history patient-id)
    history
      (let
        (
          (total (+ (get total-sessions history) (get total-refusals history)))
        )
        (if (> total u0)
          (ok (/ (* (get total-sessions history) u100) total))
          (ok u0)
        )
      )
    (ok u0)
  )
)

;; Get total statistics
(define-read-only (get-total-statistics)
  (ok {
    total-sessions: (var-get total-counseling-sessions),
    total-refusals: (var-get total-refusals),
    session-counter: (var-get session-counter),
    refusal-counter: (var-get refusal-counter),
    content-counter: (var-get content-counter)
  })
)

;; Calculate overall compliance rate
(define-read-only (calculate-overall-compliance-rate)
  (let
    (
      (sessions-count (var-get total-counseling-sessions))
      (refusals-count (var-get total-refusals))
      (total (+ sessions-count refusals-count))
    )
    (if (> total u0)
      (ok (/ (* sessions-count u100) total))
      (ok u0)
    )
  )
)

;; Private Functions

;; Update patient counseling history
(define-private (update-patient-history (patient-id (string-ascii 100)) (counseling-completed bool))
  (let
    (
      (current-history (default-to
        { total-sessions: u0, total-refusals: u0, last-counseling-date: u0, compliance-rate: u0 }
        (map-get? patient-history patient-id)
      ))
    )
    (map-set patient-history patient-id
      {
        total-sessions: (if counseling-completed
          (+ (get total-sessions current-history) u1)
          (get total-sessions current-history)
        ),
        total-refusals: (if counseling-completed
          (get total-refusals current-history)
          (+ (get total-refusals current-history) u1)
        ),
        last-counseling-date: block-height,
        compliance-rate: (calculate-compliance-rate
          (if counseling-completed
            (+ (get total-sessions current-history) u1)
            (get total-sessions current-history)
          )
          (if counseling-completed
            (get total-refusals current-history)
            (+ (get total-refusals current-history) u1)
          )
        )
      }
    )
  )
)

;; Calculate compliance rate helper
(define-private (calculate-compliance-rate (sessions uint) (refusals uint))
  (let
    (
      (total (+ sessions refusals))
    )
    (if (> total u0)
      (/ (* sessions u100) total)
      u0
    )
  )
)


;; title: counseling-documentation-manager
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

