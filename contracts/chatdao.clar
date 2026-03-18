;; ChatDAO - Decentralized Chatbot Network Smart Contract
;; A peer-to-peer network for hosting AI assistants with tokenized governance

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-PROPOSAL-EXPIRED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-NODE-INACTIVE (err u107))
(define-constant ERR-INSUFFICIENT-STAKE (err u108))
(define-constant ERR-INVALID-RATING (err u109))
(define-constant ERR-PROPOSAL-NOT-READY (err u110))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Network constants
(define-constant MIN-STAKE u1000000) ;; 1 CHAT token minimum stake
(define-constant PROPOSAL-DURATION u1440) ;; 1440 blocks (~10 days)
(define-constant VOTING-QUORUM u30) ;; 30% quorum required
(define-constant MAX-RATING u5) ;; 5-star rating system
(define-constant REWARD-POOL-PERCENTAGE u70) ;; 70% of fees go to reward pool

;; Data structures
(define-map nodes 
    { node-id: principal }
    {
        owner: principal,
        name: (string-ascii 50),
        description: (string-ascii 200),
        specialty: (string-ascii 100),
        stake-amount: uint,
        reputation-score: uint,
        total-interactions: uint,
        active: bool,
        created-at: uint,
        last-active: uint
    }
)

(define-map node-balances
    { node-id: principal }
    { balance: uint }
)

(define-map governance-proposals
    { proposal-id: uint }
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposal-type: (string-ascii 50),
        new-value: uint,
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        created-at: uint,
        expires-at: uint,
        executed: bool
    }
)

(define-map proposal-votes
    { proposal-id: uint, voter: principal }
    { vote: bool, voting-power: uint }
)

(define-map interactions
    { interaction-id: uint }
    {
        user: principal,
        node-id: principal,
        rating: uint,
        timestamp: uint,
        reward-amount: uint,
        rated: bool
    }
)

(define-map user-stats
    { user: principal }
    {
        total-interactions: uint,
        total-spent: uint,
        reputation: uint
    }
)

;; Global state variables
(define-data-var next-proposal-id uint u1)
(define-data-var next-interaction-id uint u1)
(define-data-var total-staked uint u0)
(define-data-var reward-pool uint u0)
(define-data-var total-nodes uint u0)
(define-data-var network-reputation uint u100)

;; Token management (simplified - using STX for this demo)
(define-private (transfer-tokens (amount uint) (from principal) (to principal))
    (stx-transfer? amount from to)
)

;; Node management functions
(define-public (register-node (name (string-ascii 50)) (description (string-ascii 200)) (specialty (string-ascii 100)) (stake uint))
    (let (
        (node-exists (is-some (map-get? nodes { node-id: tx-sender })))
    )
        (asserts! (not node-exists) ERR-ALREADY-EXISTS)
        (asserts! (>= stake MIN-STAKE) ERR-INSUFFICIENT-STAKE)
        (try! (transfer-tokens stake tx-sender (as-contract tx-sender)))
        
        (map-set nodes
            { node-id: tx-sender }
            {
                owner: tx-sender,
                name: name,
                description: description,
                specialty: specialty,
                stake-amount: stake,
                reputation-score: u100,
                total-interactions: u0,
                active: true,
                created-at: stacks-block-height,
                last-active: stacks-block-height
            }
        )
        
        (map-set node-balances
            { node-id: tx-sender }
            { balance: u0 }
        )
        
        (var-set total-staked (+ (var-get total-staked) stake))
        (var-set total-nodes (+ (var-get total-nodes) u1))
        
        (ok true)
    )
)

(define-public (update-node-info (name (string-ascii 50)) (description (string-ascii 200)) (specialty (string-ascii 100)))
    (let (
        (node-data (unwrap! (map-get? nodes { node-id: tx-sender }) ERR-NOT-FOUND))
    )
        (asserts! (get active node-data) ERR-NODE-INACTIVE)
        
        (map-set nodes
            { node-id: tx-sender }
            (merge node-data {
                name: name,
                description: description,
                specialty: specialty,
                last-active: stacks-block-height
            })
        )
        
        (ok true)
    )
)

(define-public (deactivate-node)
    (let (
        (node-data (unwrap! (map-get? nodes { node-id: tx-sender }) ERR-NOT-FOUND))
    )
        (asserts! (get active node-data) ERR-NODE-INACTIVE)
        
        (map-set nodes
            { node-id: tx-sender }
            (merge node-data { active: false })
        )
        
        ;; Return staked tokens
        (try! (as-contract (transfer-tokens (get stake-amount node-data) tx-sender (get owner node-data))))
        
        (var-set total-staked (- (var-get total-staked) (get stake-amount node-data)))
        (var-set total-nodes (- (var-get total-nodes) u1))
        
        (ok true)
    )
)

(define-public (stake-additional-tokens (amount uint))
    (let (
        (node-data (unwrap! (map-get? nodes { node-id: tx-sender }) ERR-NOT-FOUND))
    )
        (asserts! (get active node-data) ERR-NODE-INACTIVE)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (try! (transfer-tokens amount tx-sender (as-contract tx-sender)))
        
        (map-set nodes
            { node-id: tx-sender }
            (merge node-data {
                stake-amount: (+ (get stake-amount node-data) amount),
                last-active: stacks-block-height
            })
        )
        
        (var-set total-staked (+ (var-get total-staked) amount))
        
        (ok true)
    )
)

;; Interaction and rating system
(define-public (submit-interaction (node-id principal) (fee uint))
    (let (
        (interaction-id (var-get next-interaction-id))
        (node-data (unwrap! (map-get? nodes { node-id: node-id }) ERR-NOT-FOUND))
        (user-data (default-to { total-interactions: u0, total-spent: u0, reputation: u100 }
                                (map-get? user-stats { user: tx-sender })))
    )
        (asserts! (get active node-data) ERR-NODE-INACTIVE)
        (asserts! (> fee u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer fee to contract
        (try! (transfer-tokens fee tx-sender (as-contract tx-sender)))
        
        ;; Add to reward pool
        (var-set reward-pool (+ (var-get reward-pool) (/ (* fee REWARD-POOL-PERCENTAGE) u100)))
        
        ;; Record interaction
        (map-set interactions
            { interaction-id: interaction-id }
            {
                user: tx-sender,
                node-id: node-id,
                rating: u0,
                timestamp: stacks-block-height,
                reward-amount: u0,
                rated: false
            }
        )
        
        ;; Update user stats
        (map-set user-stats
            { user: tx-sender }
            {
                total-interactions: (+ (get total-interactions user-data) u1),
                total-spent: (+ (get total-spent user-data) fee),
                reputation: (get reputation user-data)
            }
        )
        
        ;; Update node stats
        (map-set nodes
            { node-id: node-id }
            (merge node-data {
                total-interactions: (+ (get total-interactions node-data) u1),
                last-active: stacks-block-height
            })
        )
        
        (var-set next-interaction-id (+ interaction-id u1))
        
        (ok interaction-id)
    )
)

(define-public (rate-interaction (interaction-id uint) (rating uint))
    (let (
        (interaction-data (unwrap! (map-get? interactions { interaction-id: interaction-id }) ERR-NOT-FOUND))
        (node-data (unwrap! (map-get? nodes { node-id: (get node-id interaction-data) }) ERR-NOT-FOUND))
        (node-balance (default-to { balance: u0 } (map-get? node-balances { node-id: (get node-id interaction-data) })))
    )
        (asserts! (is-eq tx-sender (get user interaction-data)) ERR-NOT-AUTHORIZED)
        (asserts! (not (get rated interaction-data)) ERR-ALREADY-EXISTS)
        (asserts! (and (>= rating u1) (<= rating MAX-RATING)) ERR-INVALID-RATING)
        
        (let (
            (reward-multiplier (if (>= rating u4) u150 (if (>= rating u3) u100 u50)))
            (base-reward (/ (var-get reward-pool) (var-get total-nodes)))
            (final-reward (/ (* base-reward reward-multiplier) u100))
            (new-reputation (calculate-new-reputation (get reputation-score node-data) rating))
        )
            ;; Update interaction
            (map-set interactions
                { interaction-id: interaction-id }
                (merge interaction-data {
                    rating: rating,
                    reward-amount: final-reward,
                    rated: true
                })
            )
            
            ;; Update node reputation and balance
            (map-set nodes
                { node-id: (get node-id interaction-data) }
                (merge node-data {
                    reputation-score: new-reputation
                })
            )
            
            (map-set node-balances
                { node-id: (get node-id interaction-data) }
                { balance: (+ (get balance node-balance) final-reward) }
            )
            
            ;; Reduce reward pool
            (var-set reward-pool (- (var-get reward-pool) final-reward))
            
            (ok final-reward)
        )
    )
)

;; Helper function for reputation calculation
(define-private (calculate-new-reputation (current-reputation uint) (new-rating uint))
    (let (
        (rating-impact (if (>= new-rating u4) u5 (if (>= new-rating u3) u0 (- u0 u5))))
        (new-rep (+ current-reputation rating-impact))
    )
        (if (> new-rep u200) u200 (if (< new-rep u0) u0 new-rep))
    )
)

;; Reward claiming
(define-public (claim-rewards)
    (let (
        (node-balance (unwrap! (map-get? node-balances { node-id: tx-sender }) ERR-NOT-FOUND))
        (claimable-amount (get balance node-balance))
    )
        (asserts! (> claimable-amount u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer rewards to node owner
        (try! (as-contract (transfer-tokens claimable-amount tx-sender tx-sender)))
        
        ;; Reset balance
        (map-set node-balances
            { node-id: tx-sender }
            { balance: u0 }
        )
        
        (ok claimable-amount)
    )
)

;; Governance functions
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) 
                               (proposal-type (string-ascii 50)) (new-value uint))
    (let (
        (proposal-id (var-get next-proposal-id))
        (node-data (unwrap! (map-get? nodes { node-id: tx-sender }) ERR-NOT-FOUND))
    )
        (asserts! (get active node-data) ERR-NODE-INACTIVE)
        (asserts! (>= (get reputation-score node-data) u75) ERR-NOT-AUTHORIZED)
        
        (map-set governance-proposals
            { proposal-id: proposal-id }
            {
                proposer: tx-sender,
                title: title,
                description: description,
                proposal-type: proposal-type,
                new-value: new-value,
                votes-for: u0,
                votes-against: u0,
                total-votes: u0,
                created-at: stacks-block-height,
                expires-at: (+ stacks-block-height PROPOSAL-DURATION),
                executed: false
            }
        )
        
        (var-set next-proposal-id (+ proposal-id u1))
        
        (ok proposal-id)
    )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
    (let (
        (proposal-data (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
        (node-data (unwrap! (map-get? nodes { node-id: tx-sender }) ERR-NOT-FOUND))
        (existing-vote (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender }))
        (voting-power (get stake-amount node-data))
    )
        (asserts! (get active node-data) ERR-NODE-INACTIVE)
        (asserts! (< stacks-block-height (get expires-at proposal-data)) ERR-PROPOSAL-EXPIRED)
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        
        ;; Record vote
        (map-set proposal-votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote, voting-power: voting-power }
        )
        
        ;; Update proposal vote counts
        (let (
            (new-votes-for (if vote (+ (get votes-for proposal-data) voting-power) (get votes-for proposal-data)))
            (new-votes-against (if vote (get votes-against proposal-data) (+ (get votes-against proposal-data) voting-power)))
            (new-total-votes (+ (get total-votes proposal-data) voting-power))
        )
            (map-set governance-proposals
                { proposal-id: proposal-id }
                (merge proposal-data {
                    votes-for: new-votes-for,
                    votes-against: new-votes-against,
                    total-votes: new-total-votes
                })
            )
        )
        
        (ok true)
    )
)

(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal-data (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
        (total-stake (var-get total-staked))
        (required-quorum (/ (* total-stake VOTING-QUORUM) u100))
    )
        (asserts! (>= stacks-block-height (get expires-at proposal-data)) ERR-PROPOSAL-NOT-READY)
        (asserts! (not (get executed proposal-data)) ERR-ALREADY-EXISTS)
        (asserts! (>= (get total-votes proposal-data) required-quorum) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> (get votes-for proposal-data) (get votes-against proposal-data)) ERR-NOT-AUTHORIZED)
        
        ;; Mark as executed
        (map-set governance-proposals
            { proposal-id: proposal-id }
            (merge proposal-data { executed: true })
        )
        
        ;; Execute proposal based on type (simplified implementation)
        ;; In a real implementation, this would handle different proposal types
        
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-node-info (node-id principal))
    (map-get? nodes { node-id: node-id })
)

(define-read-only (get-node-balance (node-id principal))
    (map-get? node-balances { node-id: node-id })
)

(define-read-only (get-proposal-details (proposal-id uint))
    (map-get? governance-proposals { proposal-id: proposal-id })
)

(define-read-only (get-interaction-details (interaction-id uint))
    (map-get? interactions { interaction-id: interaction-id })
)

(define-read-only (get-user-stats (user principal))
    (map-get? user-stats { user: user })
)

(define-read-only (get-network-stats)
    {
        total-nodes: (var-get total-nodes),
        total-staked: (var-get total-staked),
        reward-pool: (var-get reward-pool),
        network-reputation: (var-get network-reputation)
    }
)

(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
    (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

;; Admin functions (for contract owner only)
(define-public (update-network-parameters (min-stake uint) (quorum uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        ;; Implementation would update network parameters
        (ok true)
    )
)

(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        ;; Emergency pause functionality
        (ok true)
    )
)

;; title: chatdao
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

