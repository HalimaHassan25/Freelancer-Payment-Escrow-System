(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-project-exists (err u104))
(define-constant err-project-completed (err u105))
(define-constant err-milestone-completed (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-invalid-milestone (err u108))
(define-constant err-project-not-active (err u109))

(define-data-var project-counter uint u0)

(define-map projects
  { project-id: uint }
  {
    employer: principal,
    freelancer: principal,
    total-amount: uint,
    released-amount: uint,
    milestone-count: uint,
    completed-milestones: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map milestones
  { project-id: uint, milestone-id: uint }
  {
    amount: uint,
    description: (string-ascii 200),
    completed: bool,
    approved: bool,
    completed-at: (optional uint)
  }
)

(define-map project-funds
  { project-id: uint }
  { balance: uint }
)

(define-public (create-project (freelancer principal) (total-amount uint) (milestone-descriptions (list 10 (string-ascii 200))) (milestone-amounts (list 10 uint)))
  (let
    (
      (project-id (+ (var-get project-counter) u1))
      (milestone-count (len milestone-descriptions))
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (is-eq (len milestone-descriptions) (len milestone-amounts)) err-invalid-milestone)
    (asserts! (is-eq (fold + milestone-amounts u0) total-amount) err-invalid-amount)
    
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    (map-set projects
      { project-id: project-id }
      {
        employer: tx-sender,
        freelancer: freelancer,
        total-amount: total-amount,
        released-amount: u0,
        milestone-count: milestone-count,
        completed-milestones: u0,
        status: "active",
        created-at: stacks-block-height
      }
    )
    
    (map-set project-funds
      { project-id: project-id }
      { balance: total-amount }
    )
    
    (var-set project-counter project-id)
    
    (fold create-milestone-helper (zip milestone-descriptions milestone-amounts) { project-id: project-id, milestone-id: u0 })
    
    (ok project-id)
  )
)

(define-private (create-milestone-helper (milestone-data { description: (string-ascii 200), amount: uint }) (acc { project-id: uint, milestone-id: uint }))
  (let
    (
      (milestone-id (+ (get milestone-id acc) u1))
      (project-id (get project-id acc))
    )
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      {
        amount: (get amount milestone-data),
        description: (get description milestone-data),
        completed: false,
        approved: false,
        completed-at: none
      }
    )
    { project-id: project-id, milestone-id: milestone-id }
  )
)

(define-private (zip (list-a (list 10 (string-ascii 200))) (list-b (list 10 uint)))
  (map combine-lists list-a list-b)
)

(define-private (combine-lists (a (string-ascii 200)) (b uint))
  { description: a, amount: b }
)

(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get freelancer project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    (asserts! (not (get completed milestone)) err-milestone-completed)
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone {
        completed: true,
        completed-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

(define-public (approve-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (funds (unwrap! (map-get? project-funds { project-id: project-id }) err-not-found))
      (milestone-amount (get amount milestone))
    )
    (asserts! (is-eq tx-sender (get employer project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    (asserts! (get completed milestone) err-not-found)
    (asserts! (not (get approved milestone)) err-milestone-completed)
    (asserts! (>= (get balance funds) milestone-amount) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? milestone-amount tx-sender (get freelancer project))))
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { approved: true })
    )
    
    (map-set project-funds
      { project-id: project-id }
      { balance: (- (get balance funds) milestone-amount) }
    )
    
    (let
      (
        (new-released-amount (+ (get released-amount project) milestone-amount))
        (new-completed-milestones (+ (get completed-milestones project) u1))
        (is-project-complete (is-eq new-completed-milestones (get milestone-count project)))
      )
      (map-set projects
        { project-id: project-id }
        (merge project {
          released-amount: new-released-amount,
          completed-milestones: new-completed-milestones,
          status: (if is-project-complete "completed" "active")
        })
      )
    )
    
    (ok true)
  )
)

(define-public (cancel-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (funds (unwrap! (map-get? project-funds { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get employer project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    
    (try! (as-contract (stx-transfer? (get balance funds) tx-sender (get employer project))))
    
    (map-set projects
      { project-id: project-id }
      (merge project { status: "cancelled" })
    )
    
    (map-set project-funds
      { project-id: project-id }
      { balance: u0 }
    )
    
    (ok true)
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-project-funds (project-id uint))
  (map-get? project-funds { project-id: project-id })
)

(define-read-only (get-project-counter)
  (var-get project-counter)
)

(define-read-only (get-project-progress (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (ok {
      completed-milestones: (get completed-milestones project),
      total-milestones: (get milestone-count project),
      released-amount: (get released-amount project),
      total-amount: (get total-amount project),
      progress-percentage: (/ (* (get completed-milestones project) u100) (get milestone-count project))
    })
    err-not-found
  )
)
