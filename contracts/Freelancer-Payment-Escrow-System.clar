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

(define-constant err-deadline-passed (err u110))
(define-constant err-invalid-penalty (err u111))

(define-constant err-dispute-exists (err u112))
(define-constant err-dispute-not-found (err u113))
(define-constant err-not-arbitrator (err u114))
(define-constant err-dispute-resolved (err u115))
(define-constant err-invalid-resolution (err u116))

(define-constant err-invalid-buffer (err u117))
(define-constant err-buffer-exceeded (err u118))
(define-constant err-milestone-not-approved (err u119))

(define-constant err-amendment-exists (err u120))
(define-constant err-amendment-not-found (err u121))
(define-constant err-amendment-not-pending (err u122))
(define-constant err-milestone-in-use (err u123))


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



(define-map milestone-deadlines
  { project-id: uint, milestone-id: uint }
  {
    deadline: uint,
    penalty-rate: uint,
    late-days: uint
  }
)


(define-private (zip-three (list-a (list 10 (string-ascii 200))) (list-b (list 10 uint)) (list-c (list 10 uint)))
  (map combine-three-lists list-a list-b list-c)
)

(define-private (combine-three-lists (a (string-ascii 200)) (b uint) (c uint))
  { description: a, amount: b, deadline: c }
)

(define-private (create-milestone-with-deadline 
  (milestone-data { description: (string-ascii 200), amount: uint, deadline: uint }) 
  (acc { project-id: uint, milestone-id: uint, penalty-rate: uint, current-block: uint }))
  (let
    (
      (milestone-id (+ (get milestone-id acc) u1))
      (project-id (get project-id acc))
      (absolute-deadline (+ (get current-block acc) (get deadline milestone-data)))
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
    
    (map-set milestone-deadlines
      { project-id: project-id, milestone-id: milestone-id }
      {
        deadline: absolute-deadline,
        penalty-rate: (get penalty-rate acc),
        late-days: u0
      }
    )
    
    { project-id: project-id, milestone-id: (+ (get milestone-id acc) u1), penalty-rate: (get penalty-rate acc), current-block: (get current-block acc) }
  )
)

(define-public (approve-milestone-with-deadline (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (deadline-info (unwrap! (map-get? milestone-deadlines { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (funds (unwrap! (map-get? project-funds { project-id: project-id }) err-not-found))
      (milestone-amount (get amount milestone))
      (current-block stacks-block-height)
      (deadline (get deadline deadline-info))
      (penalty-rate (get penalty-rate deadline-info))
      (late-days (if (> current-block deadline) (- current-block deadline) u0))
      (penalty-amount (/ (* milestone-amount penalty-rate late-days) u1000))
      (final-amount (- milestone-amount penalty-amount))
    )
    (asserts! (is-eq tx-sender (get employer project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    (asserts! (get completed milestone) err-not-found)
    (asserts! (not (get approved milestone)) err-milestone-completed)
    (asserts! (>= (get balance funds) milestone-amount) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? final-amount tx-sender (get freelancer project))))
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { approved: true })
    )
    
    (map-set milestone-deadlines
      { project-id: project-id, milestone-id: milestone-id }
      (merge deadline-info { late-days: late-days })
    )
    
    (map-set project-funds
      { project-id: project-id }
      { balance: (- (get balance funds) milestone-amount) }
    )
    
    (let
      (
        (new-released-amount (+ (get released-amount project) final-amount))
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
    
    (ok { paid-amount: final-amount, penalty-amount: penalty-amount, late-days: late-days })
  )
)

(define-read-only (get-milestone-deadline (project-id uint) (milestone-id uint))
  (map-get? milestone-deadlines { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (check-milestone-status (project-id uint) (milestone-id uint))
  (match (map-get? milestone-deadlines { project-id: project-id, milestone-id: milestone-id })
    deadline-info (ok {
      deadline: (get deadline deadline-info),
      current-block: stacks-block-height,
      is-late: (> stacks-block-height (get deadline deadline-info)),
      blocks-overdue: (if (> stacks-block-height (get deadline deadline-info)) 
                        (- stacks-block-height (get deadline deadline-info)) 
                        u0)
    })
    err-not-found
  )
)

(define-map freelancer-reputation
  { freelancer: principal }
  {
    total-projects: uint,
    completed-projects: uint,
    total-earned: uint,
    total-milestones: uint,
    on-time-milestones: uint,
    average-rating: uint,
    last-updated: uint
  }
)

(define-map project-ratings
  { project-id: uint }
  {
    employer-rating: (optional uint),
    feedback: (optional (string-ascii 200)),
    rated-at: (optional uint)
  }
)

(define-public (rate-freelancer (project-id uint) (rating uint) (feedback (string-ascii 200)))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (existing-rating (map-get? project-ratings { project-id: project-id }))
    )
    (asserts! (is-eq tx-sender (get employer project)) err-unauthorized)
    (asserts! (is-eq (get status project) "completed") err-project-not-active)
    (asserts! (<= rating u5) err-invalid-amount)
    (asserts! (>= rating u1) err-invalid-amount)
    (asserts! (is-none (get employer-rating (default-to { employer-rating: none, feedback: none, rated-at: none } existing-rating))) err-project-exists)
    
    (map-set project-ratings
      { project-id: project-id }
      {
        employer-rating: (some rating),
        feedback: (some feedback),
        rated-at: (some stacks-block-height)
      }
    )
    
    (let
      (
        (freelancer (get freelancer project))
        (current-rep (default-to 
          { total-projects: u0, completed-projects: u0, total-earned: u0, total-milestones: u0, on-time-milestones: u0, average-rating: u0, last-updated: u0 }
          (map-get? freelancer-reputation { freelancer: freelancer })))
        (new-total-projects (+ (get total-projects current-rep) u1))
        (current-total-rating (* (get average-rating current-rep) (get total-projects current-rep)))
        (new-average-rating (if (> new-total-projects u0) (/ (+ current-total-rating rating) new-total-projects) u0))
      )
      (map-set freelancer-reputation
        { freelancer: freelancer }
        (merge current-rep {
          total-projects: new-total-projects,
          average-rating: new-average-rating,
          last-updated: stacks-block-height
        })
      )
    )
    
    (ok true)
  )
)

(define-read-only (get-freelancer-reputation (freelancer principal))
  (map-get? freelancer-reputation { freelancer: freelancer })
)

(define-read-only (get-project-rating (project-id uint))
  (map-get? project-ratings { project-id: project-id })
)

(define-read-only (calculate-reputation-score (freelancer principal))
  (match (map-get? freelancer-reputation { freelancer: freelancer })
    reputation (ok {
      completion-rate: (if (> (get total-projects reputation) u0) (/ (* (get completed-projects reputation) u100) (get total-projects reputation)) u0),
      on-time-rate: (if (> (get total-milestones reputation) u0) (/ (* (get on-time-milestones reputation) u100) (get total-milestones reputation)) u0),
      average-rating: (get average-rating reputation),
      total-earned: (get total-earned reputation),
      project-count: (get completed-projects reputation),
      reputation-score: (+ 
        (/ (* (get average-rating reputation) u20) u1)
        (if (> (get total-projects reputation) u0) (/ (* (get completed-projects reputation) u100) (get total-projects reputation)) u0)
        (if (> (get total-milestones reputation) u0) (/ (* (get on-time-milestones reputation) u80) (get total-milestones reputation)) u0)
      )
    })
    err-not-found
  )
)


(define-map disputes
  { project-id: uint }
  {
    raised-by: principal,
    arbitrator: (optional principal),
    reason: (string-ascii 200),
    employer-evidence: (optional (string-ascii 200)),
    freelancer-evidence: (optional (string-ascii 200)),
    resolution: (optional (string-ascii 200)),
    resolution-type: (optional (string-ascii 20)),
    arbitration-fee: uint,
    status: (string-ascii 20),
    created-at: uint,
    resolved-at: (optional uint)
  }
)

(define-map arbitrators
  { arbitrator: principal }
  {
    total-cases: uint,
    successful-resolutions: uint,
    arbitration-fee: uint,
    active: bool
  }
)

(define-public (register-arbitrator (arbitration-fee uint))
  (begin
    (asserts! (> arbitration-fee u0) err-invalid-amount)
    (map-set arbitrators
      { arbitrator: tx-sender }
      {
        total-cases: u0,
        successful-resolutions: u0,
        arbitration-fee: arbitration-fee,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (raise-dispute (project-id uint) (reason (string-ascii 200)))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (existing-dispute (map-get? disputes { project-id: project-id }))
    )
    (asserts! (is-none existing-dispute) err-dispute-exists)
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    (asserts! (or (is-eq tx-sender (get employer project)) (is-eq tx-sender (get freelancer project))) err-unauthorized)
    
    (map-set disputes
      { project-id: project-id }
      {
        raised-by: tx-sender,
        arbitrator: none,
        reason: reason,
        employer-evidence: none,
        freelancer-evidence: none,
        resolution: none,
        resolution-type: none,
        arbitration-fee: u0,
        status: "pending",
        created-at: stacks-block-height,
        resolved-at: none
      }
    )
    (ok true)
  )
)

(define-public (assign-arbitrator (project-id uint) (arbitrator principal))
  (let
    (
      (dispute (unwrap! (map-get? disputes { project-id: project-id }) err-dispute-not-found))
      (arbitrator-info (unwrap! (map-get? arbitrators { arbitrator: arbitrator }) err-not-found))
    )
    (asserts! (is-eq (get status dispute) "pending") err-dispute-resolved)
    (asserts! (get active arbitrator-info) err-unauthorized)
    
    (map-set disputes
      { project-id: project-id }
      (merge dispute {
        arbitrator: (some arbitrator),
        arbitration-fee: (get arbitration-fee arbitrator-info),
        status: "arbitration"
      })
    )
    (ok true)
  )
)

(define-public (resolve-dispute (project-id uint) (resolution-type (string-ascii 20)) (resolution (string-ascii 200)))
  (let
    (
      (dispute (unwrap! (map-get? disputes { project-id: project-id }) err-dispute-not-found))
      (arbitrator-address (unwrap! (get arbitrator dispute) err-not-arbitrator))
      (arbitrator-info (unwrap! (map-get? arbitrators { arbitrator: arbitrator-address }) err-not-found))
    )
    (asserts! (is-eq tx-sender arbitrator-address) err-not-arbitrator)
    (asserts! (is-eq (get status dispute) "arbitration") err-dispute-resolved)
    
    (map-set disputes
      { project-id: project-id }
      (merge dispute {
        resolution: (some resolution),
        resolution-type: (some resolution-type),
        status: "resolved",
        resolved-at: (some stacks-block-height)
      })
    )
    
    (map-set arbitrators
      { arbitrator: arbitrator-address }
      (merge arbitrator-info {
        total-cases: (+ (get total-cases arbitrator-info) u1),
        successful-resolutions: (+ (get successful-resolutions arbitrator-info) u1)
      })
    )
    (ok true)
  )
)

(define-read-only (get-dispute (project-id uint))
  (map-get? disputes { project-id: project-id })
)

(define-read-only (get-arbitrator (arbitrator principal))
  (map-get? arbitrators { arbitrator: arbitrator })
)

(define-map withdrawal-buffers
  { project-id: uint }
  {
    buffer-percentage: uint,
    total-withdrawn: uint,
    locked-until-completion: uint
  }
)

(define-map milestone-withdrawals
  { project-id: uint, milestone-id: uint }
  { withdrawn-amount: uint }
)

(define-public (set-withdrawal-buffer (project-id uint) (buffer-percentage uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get employer project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    (asserts! (<= buffer-percentage u100) err-invalid-buffer)
    
    (map-set withdrawal-buffers
      { project-id: project-id }
      {
        buffer-percentage: buffer-percentage,
        total-withdrawn: u0,
        locked-until-completion: u0
      }
    )
    (ok true)
  )
)

(define-public (withdraw-from-milestone (project-id uint) (milestone-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (buffer-config (unwrap! (map-get? withdrawal-buffers { project-id: project-id }) err-not-found))
      (milestone-amount (get amount milestone))
      (buffer-amount (/ (* milestone-amount (get buffer-percentage buffer-config)) u100))
      (withdrawable-amount (- milestone-amount buffer-amount))
      (previous-withdrawal (default-to { withdrawn-amount: u0 } (map-get? milestone-withdrawals { project-id: project-id, milestone-id: milestone-id })))
      (total-withdrawn-from-milestone (+ (get withdrawn-amount previous-withdrawal) amount))
    )
    (asserts! (is-eq tx-sender (get freelancer project)) err-unauthorized)
    (asserts! (get approved milestone) err-milestone-not-approved)
    (asserts! (<= total-withdrawn-from-milestone withdrawable-amount) err-buffer-exceeded)
    
    (try! (as-contract (stx-transfer? amount tx-sender (get freelancer project))))
    
    (map-set milestone-withdrawals
      { project-id: project-id, milestone-id: milestone-id }
      { withdrawn-amount: total-withdrawn-from-milestone }
    )
    
    (map-set withdrawal-buffers
      { project-id: project-id }
      (merge buffer-config {
        total-withdrawn: (+ (get total-withdrawn buffer-config) amount),
        locked-until-completion: (+ (get locked-until-completion buffer-config) buffer-amount)
      })
    )
    
    (ok { withdrawn: amount, remaining-withdrawable: (- withdrawable-amount total-withdrawn-from-milestone) })
  )
)

(define-read-only (get-withdrawal-buffer (project-id uint))
  (map-get? withdrawal-buffers { project-id: project-id })
)

(define-read-only (get-milestone-withdrawal (project-id uint) (milestone-id uint))
  (map-get? milestone-withdrawals { project-id: project-id, milestone-id: milestone-id })
)

(define-map milestone-amendments
  { project-id: uint, milestone-id: uint, amendment-id: uint }
  {
    proposed-by: principal,
    new-description: (string-ascii 200),
    new-amount: uint,
    old-amount: uint,
    status: (string-ascii 20),
    proposed-at: uint,
    resolved-at: (optional uint)
  }
)

(define-map amendment-counters
  { project-id: uint, milestone-id: uint }
  { count: uint }
)

(define-public (propose-milestone-amendment (project-id uint) (milestone-id uint) (new-description (string-ascii 200)) (new-amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (current-counter (default-to { count: u0 } (map-get? amendment-counters { project-id: project-id, milestone-id: milestone-id })))
      (amendment-id (+ (get count current-counter) u1))
    )
    (asserts! (is-eq (get status project) "active") err-project-not-active)
    (asserts! (not (get completed milestone)) err-milestone-completed)
    (asserts! (or (is-eq tx-sender (get employer project)) (is-eq tx-sender (get freelancer project))) err-unauthorized)
    (asserts! (> new-amount u0) err-invalid-amount)
    
    (map-set milestone-amendments
      { project-id: project-id, milestone-id: milestone-id, amendment-id: amendment-id }
      {
        proposed-by: tx-sender,
        new-description: new-description,
        new-amount: new-amount,
        old-amount: (get amount milestone),
        status: "pending",
        proposed-at: stacks-block-height,
        resolved-at: none
      }
    )
    
    (map-set amendment-counters
      { project-id: project-id, milestone-id: milestone-id }
      { count: amendment-id }
    )
    
    (ok amendment-id)
  )
)

(define-public (approve-amendment (project-id uint) (milestone-id uint) (amendment-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (amendment (unwrap! (map-get? milestone-amendments { project-id: project-id, milestone-id: milestone-id, amendment-id: amendment-id }) err-amendment-not-found))
    )
    (asserts! (is-eq (get status amendment) "pending") err-amendment-not-pending)
    (asserts! (not (is-eq tx-sender (get proposed-by amendment))) err-unauthorized)
    (asserts! (or (is-eq tx-sender (get employer project)) (is-eq tx-sender (get freelancer project))) err-unauthorized)
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone {
        description: (get new-description amendment),
        amount: (get new-amount amendment)
      })
    )
    
    (map-set milestone-amendments
      { project-id: project-id, milestone-id: milestone-id, amendment-id: amendment-id }
      (merge amendment {
        status: "approved",
        resolved-at: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

(define-read-only (get-milestone-amendment (project-id uint) (milestone-id uint) (amendment-id uint))
  (map-get? milestone-amendments { project-id: project-id, milestone-id: milestone-id, amendment-id: amendment-id })
)

(define-read-only (get-amendment-count (project-id uint) (milestone-id uint))
  (map-get? amendment-counters { project-id: project-id, milestone-id: milestone-id })
)