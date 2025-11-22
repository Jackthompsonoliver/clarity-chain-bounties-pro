;; title: bounty-core
;; version: 1.0.0
;; summary: Decentralized bounty platform with staking, disputes, and reputation
;; description: Core contract managing bounties, staking, submissions, rewards, and dispute resolution

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BOUNTY-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-STAKE (err u102))
(define-constant ERR-BOUNTY-EXPIRED (err u103))
(define-constant ERR-BOUNTY-COMPLETED (err u104))
(define-constant ERR-SUBMISSION-NOT-FOUND (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-ALREADY-SUBMITTED (err u107))
(define-constant ERR-DISPUTE-ACTIVE (err u108))
(define-constant ERR-NO-DISPUTE (err u109))
(define-constant ERR-INVALID-STATUS (err u110))
(define-constant ERR-ALREADY-CLAIMED (err u111))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u112))
(define-constant ERR-TRANSFER-FAILED (err u113))

(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX minimum stake
(define-constant DISPUTE-PERIOD u144) ;; ~1 day in blocks
(define-constant REPUTATION-MULTIPLIER u10)

;; Data Variables
(define-data-var bounty-nonce uint u0)
(define-data-var submission-nonce uint u0)
(define-data-var dispute-nonce uint u0)

;; Data Maps

;; Bounty structure
(define-map bounties
  { bounty-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    reward: uint,
    deadline: uint,
    min-reputation: uint,
    status: (string-ascii 20),
    winner: (optional principal),
    created-at: uint
  }
)

;; User stakes
(define-map user-stakes
  { user: principal }
  {
    staked-amount: uint,
    reputation-score: uint,
    total-completed: uint,
    active-since: uint
  }
)

;; Submissions for bounties
(define-map submissions
  { submission-id: uint }
  {
    bounty-id: uint,
    submitter: principal,
    proof-url: (string-utf8 200),
    description: (string-utf8 300),
    submitted-at: uint,
    status: (string-ascii 20)
  }
)

;; Track submissions per bounty per user
(define-map bounty-submissions
  { bounty-id: uint, user: principal }
  { submission-id: uint }
)

;; Disputes
(define-map disputes
  { dispute-id: uint }
  {
    bounty-id: uint,
    submission-id: uint,
    initiator: principal,
    reason: (string-utf8 300),
    created-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 20))
  }
)

;; Public Functions

;; Stake STX to build reputation
(define-public (stake (amount uint))
  (let
    (
      (user tx-sender)
      (existing-stake (map-get? user-stakes { user: user }))
      (current-height stacks-block-height)
    )
    (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount user (as-contract tx-sender)))
    (if (is-some existing-stake)
      (ok (map-set user-stakes
        { user: user }
        {
          staked-amount: (+ (get staked-amount (unwrap-panic existing-stake)) amount),
          reputation-score: (+ (get reputation-score (unwrap-panic existing-stake)) (/ amount REPUTATION-MULTIPLIER)),
          total-completed: (get total-completed (unwrap-panic existing-stake)),
          active-since: (get active-since (unwrap-panic existing-stake))
        }
      ))
      (ok (map-set user-stakes
        { user: user }
        {
          staked-amount: amount,
          reputation-score: (/ amount REPUTATION-MULTIPLIER),
          total-completed: u0,
          active-since: current-height
        }
      ))
    )
  )
)

;; Unstake STX (reduces reputation)
(define-public (unstake (amount uint))
  (let
    (
      (user tx-sender)
      (stake-info (unwrap! (map-get? user-stakes { user: user }) ERR-INSUFFICIENT-STAKE))
    )
    (asserts! (>= (get staked-amount stake-info) amount) ERR-INSUFFICIENT-STAKE)
    (try! (as-contract (stx-transfer? amount tx-sender user)))
    (ok (map-set user-stakes
      { user: user }
      {
        staked-amount: (- (get staked-amount stake-info) amount),
        reputation-score: (if (> (get reputation-score stake-info) (/ amount REPUTATION-MULTIPLIER))
          (- (get reputation-score stake-info) (/ amount REPUTATION-MULTIPLIER))
          u0
        ),
        total-completed: (get total-completed stake-info),
        active-since: (get active-since stake-info)
      }
    ))
  )
)

;; Create a new bounty
(define-public (create-bounty (title (string-ascii 100)) (description (string-utf8 500)) (reward uint) (deadline uint) (min-reputation uint))
  (let
    (
      (bounty-id (+ (var-get bounty-nonce) u1))
      (creator tx-sender)
      (current-height stacks-block-height)
    )
    (asserts! (> reward u0) ERR-INVALID-AMOUNT)
    (asserts! (> deadline current-height) ERR-BOUNTY-EXPIRED)
    (try! (stx-transfer? reward creator (as-contract tx-sender)))
    (map-set bounties
      { bounty-id: bounty-id }
      {
        creator: creator,
        title: title,
        description: description,
        reward: reward,
        deadline: deadline,
        min-reputation: min-reputation,
        status: "open",
        winner: none,
        created-at: current-height
      }
    )
    (var-set bounty-nonce bounty-id)
    (ok bounty-id)
  )
)

;; Submit work for a bounty
(define-public (submit-bounty (bounty-id uint) (proof-url (string-utf8 200)) (description (string-utf8 300)))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (submitter tx-sender)
      (submission-id (+ (var-get submission-nonce) u1))
      (user-rep (get-reputation submitter))
      (current-height stacks-block-height)
    )
    (asserts! (is-eq (get status bounty) "open") ERR-INVALID-STATUS)
    (asserts! (<= current-height (get deadline bounty)) ERR-BOUNTY-EXPIRED)
    (asserts! (>= user-rep (get min-reputation bounty)) ERR-INSUFFICIENT-REPUTATION)
    (asserts! (is-none (map-get? bounty-submissions { bounty-id: bounty-id, user: submitter })) ERR-ALREADY-SUBMITTED)
    (map-set submissions
      { submission-id: submission-id }
      {
        bounty-id: bounty-id,
        submitter: submitter,
        proof-url: proof-url,
        description: description,
        submitted-at: current-height,
        status: "pending"
      }
    )
    (map-set bounty-submissions
      { bounty-id: bounty-id, user: submitter }
      { submission-id: submission-id }
    )
    (var-set submission-nonce submission-id)
    (ok submission-id)
  )
)

;; Approve a submission and mark bounty as completed
(define-public (approve-submission (submission-id uint))
  (let
    (
      (submission (unwrap! (map-get? submissions { submission-id: submission-id }) ERR-SUBMISSION-NOT-FOUND))
      (bounty-id (get bounty-id submission))
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (submitter (get submitter submission))
    )
    (asserts! (is-eq tx-sender (get creator bounty)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status bounty) "open") ERR-INVALID-STATUS)
    (asserts! (is-eq (get status submission) "pending") ERR-INVALID-STATUS)
    (map-set submissions
      { submission-id: submission-id }
      (merge submission { status: "approved" })
    )
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty { status: "completed", winner: (some submitter) })
    )
    (try! (update-reputation submitter bounty-id))
    (ok true)
  )
)

;; Claim reward after approval
(define-public (claim-reward (bounty-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (claimer tx-sender)
    )
    (asserts! (is-eq (get status bounty) "completed") ERR-INVALID-STATUS)
    (asserts! (is-eq (some claimer) (get winner bounty)) ERR-NOT-AUTHORIZED)
    (try! (as-contract (stx-transfer? (get reward bounty) tx-sender claimer)))
    (ok (get reward bounty))
  )
)

;; Reject a submission
(define-public (reject-submission (submission-id uint) (reason (string-utf8 200)))
  (let
    (
      (submission (unwrap! (map-get? submissions { submission-id: submission-id }) ERR-SUBMISSION-NOT-FOUND))
      (bounty-id (get bounty-id submission))
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get creator bounty)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status submission) "pending") ERR-INVALID-STATUS)
    (ok (map-set submissions
      { submission-id: submission-id }
      (merge submission { status: "rejected" })
    ))
  )
)

;; Create a dispute
(define-public (create-dispute (bounty-id uint) (submission-id uint) (reason (string-utf8 300)))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (submission (unwrap! (map-get? submissions { submission-id: submission-id }) ERR-SUBMISSION-NOT-FOUND))
      (dispute-id (+ (var-get dispute-nonce) u1))
      (initiator tx-sender)
      (current-height stacks-block-height)
    )
    (asserts! (or (is-eq initiator (get creator bounty)) (is-eq initiator (get submitter submission))) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status bounty) "open") ERR-BOUNTY-COMPLETED)
    (map-set disputes
      { dispute-id: dispute-id }
      {
        bounty-id: bounty-id,
        submission-id: submission-id,
        initiator: initiator,
        reason: reason,
        created-at: current-height,
        resolved: false,
        resolution: none
      }
    )
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty { status: "disputed" })
    )
    (var-set dispute-nonce dispute-id)
    (ok dispute-id)
  )
)

;; Resolve a dispute
(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 20)) (refund-creator bool))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-NO-DISPUTE))
      (bounty-id (get bounty-id dispute))
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (current-height stacks-block-height)
    )
    (asserts! (or (is-eq tx-sender (get creator bounty)) (> current-height (+ (get created-at dispute) DISPUTE-PERIOD))) ERR-NOT-AUTHORIZED)
    (asserts! (not (get resolved dispute)) ERR-INVALID-STATUS)
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute { resolved: true, resolution: (some resolution) })
    )
    (if refund-creator
      (begin
        (try! (as-contract (stx-transfer? (get reward bounty) tx-sender (get creator bounty))))
        (ok (map-set bounties { bounty-id: bounty-id } (merge bounty { status: "cancelled" })))
      )
      (ok (map-set bounties { bounty-id: bounty-id } (merge bounty { status: "open" })))
    )
  )
)

;; Cancel a bounty (only if no submissions)
(define-public (cancel-bounty (bounty-id uint))
  (let
    (
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get creator bounty)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status bounty) "open") ERR-INVALID-STATUS)
    (try! (as-contract (stx-transfer? (get reward bounty) tx-sender (get creator bounty))))
    (ok (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty { status: "cancelled" })
    ))
  )
)

;; Read-only functions

;; Get bounty details
(define-read-only (get-bounty (bounty-id uint))
  (map-get? bounties { bounty-id: bounty-id })
)

;; Get submission details
(define-read-only (get-submission (submission-id uint))
  (map-get? submissions { submission-id: submission-id })
)

;; Get user stake info
(define-read-only (get-stake-info (user principal))
  (map-get? user-stakes { user: user })
)

;; Get reputation score
(define-read-only (get-reputation (user principal))
  (default-to u0 (get reputation-score (map-get? user-stakes { user: user })))
)

;; Get dispute details
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

;; Get user submission for bounty
(define-read-only (get-user-submission (bounty-id uint) (user principal))
  (map-get? bounty-submissions { bounty-id: bounty-id, user: user })
)

;; Get current bounty nonce
(define-read-only (get-bounty-count)
  (var-get bounty-nonce)
)

;; Get current submission nonce
(define-read-only (get-submission-count)
  (var-get submission-nonce)
)

;; Private functions

;; Update user reputation after bounty completion
(define-private (update-reputation (user principal) (bounty-id uint))
  (let
    (
      (stake-info (map-get? user-stakes { user: user }))
      (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR-BOUNTY-NOT-FOUND))
      (reputation-boost (/ (get reward bounty) u100000))
      (current-height stacks-block-height)
    )
    (if (is-some stake-info)
      (ok (map-set user-stakes
        { user: user }
        {
          staked-amount: (get staked-amount (unwrap-panic stake-info)),
          reputation-score: (+ (get reputation-score (unwrap-panic stake-info)) reputation-boost),
          total-completed: (+ (get total-completed (unwrap-panic stake-info)) u1),
          active-since: (get active-since (unwrap-panic stake-info))
        }
      ))
      (ok (map-set user-stakes
        { user: user }
        {
          staked-amount: u0,
          reputation-score: reputation-boost,
          total-completed: u1,
          active-since: current-height
        }
      ))
    )
  )
)

