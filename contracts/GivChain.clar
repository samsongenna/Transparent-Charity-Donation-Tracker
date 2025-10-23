(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_CHARITY_NOT_FOUND (err u101))
(define-constant ERR_DONOR_NOT_FOUND (err u102))
(define-constant ERR_BENEFICIARY_NOT_FOUND (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_DONATION_NOT_FOUND (err u106))
(define-constant ERR_ALREADY_EXISTS (err u107))
(define-constant ERR_INVALID_STATUS (err u108))
(define-constant ERR_FUNDS_ALREADY_ALLOCATED (err u109))
(define-constant ERR_MATCHING_CAMPAIGN_NOT_FOUND (err u110))
(define-constant ERR_MATCHING_CAMPAIGN_EXHAUSTED (err u111))
(define-constant ERR_MATCHING_CAMPAIGN_INACTIVE (err u112))

(define-data-var contract-owner principal tx-sender)
(define-data-var next-charity-id uint u1)
(define-data-var next-donation-id uint u1)
(define-data-var next-matching-campaign-id uint u1)

(define-map charities
  { charity-id: uint }
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    wallet: principal,
    registration-block: uint,
    active: bool,
    total-received: uint,
    total-allocated: uint,
    total-spent: uint
  }
)

(define-map donors
  { donor: principal }
  {
    name: (string-ascii 64),
    registration-block: uint,
    total-donated: uint,
    donation-count: uint
  }
)

(define-map donations
  { donation-id: uint }
  {
    donor: principal,
    charity-id: uint,
    beneficiary: (string-ascii 64),
    amount: uint,
    donation-block: uint,
    allocated: bool,
    spent: bool,
    allocation-block: (optional uint),
    spend-block: (optional uint),
    spend-description: (optional (string-ascii 256))
  }
)

(define-map charity-beneficiaries
  { charity-id: uint, beneficiary: (string-ascii 64) }
  {
    total-allocated: uint,
    total-spent: uint,
    active: bool
  }
)

(define-map donor-charity-totals
  { donor: principal, charity-id: uint }
  { total-amount: uint, donation-count: uint }
)

(define-map matching-campaigns
  { campaign-id: uint }
  {
    charity-id: uint,
    sponsor: principal,
    sponsor-name: (string-ascii 64),
    matching-ratio: uint,
    total-pool: uint,
    remaining-pool: uint,
    start-block: uint,
    end-block: (optional uint),
    active: bool,
    total-matched: uint,
    donations-matched: uint
  }
)

(define-map donation-matches
  { donation-id: uint }
  {
    campaign-id: uint,
    matched-amount: uint,
    match-block: uint
  }
)

(define-public (register-charity (name (string-ascii 64)) (description (string-ascii 256)) (wallet principal))
  (let ((charity-id (var-get next-charity-id)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? charities { charity-id: charity-id })) ERR_ALREADY_EXISTS)
    (map-set charities 
      { charity-id: charity-id }
      {
        name: name,
        description: description,
        wallet: wallet,
        registration-block: stacks-block-height,
        active: true,
        total-received: u0,
        total-allocated: u0,
        total-spent: u0
      }
    )
    (var-set next-charity-id (+ charity-id u1))
    (print { event: "charity-registered", charity-id: charity-id, name: name, wallet: wallet })
    (ok charity-id)
  )
)

(define-public (register-donor (name (string-ascii 64)))
  (begin
    (asserts! (is-none (map-get? donors { donor: tx-sender })) ERR_ALREADY_EXISTS)
    (map-set donors
      { donor: tx-sender }
      {
        name: name,
        registration-block: stacks-block-height,
        total-donated: u0,
        donation-count: u0
      }
    )
    (print { event: "donor-registered", donor: tx-sender, name: name })
    (ok true)
  )
)

(define-public (donate (charity-id uint) (beneficiary (string-ascii 64)) (amount uint))
  (let (
    (donation-id (var-get next-donation-id))
    (charity (unwrap! (map-get? charities { charity-id: charity-id }) ERR_CHARITY_NOT_FOUND))
    (donor-info (unwrap! (map-get? donors { donor: tx-sender }) ERR_DONOR_NOT_FOUND))
    (current-block stacks-block-height)
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (get active charity) ERR_INVALID_STATUS)
    
    (try! (stx-transfer? amount tx-sender (get wallet charity)))
    
    (map-set donations
      { donation-id: donation-id }
      {
        donor: tx-sender,
        charity-id: charity-id,
        beneficiary: beneficiary,
        amount: amount,
        donation-block: current-block,
        allocated: false,
        spent: false,
        allocation-block: none,
        spend-block: none,
        spend-description: none
      }
    )
    
    (map-set charities
      { charity-id: charity-id }
      (merge charity { total-received: (+ (get total-received charity) amount) })
    )
    
    (map-set donors
      { donor: tx-sender }
      (merge donor-info {
        total-donated: (+ (get total-donated donor-info) amount),
        donation-count: (+ (get donation-count donor-info) u1)
      })
    )
    
    (let ((donor-charity-total (default-to { total-amount: u0, donation-count: u0 }
                                           (map-get? donor-charity-totals { donor: tx-sender, charity-id: charity-id }))))
      (map-set donor-charity-totals
        { donor: tx-sender, charity-id: charity-id }
        {
          total-amount: (+ (get total-amount donor-charity-total) amount),
          donation-count: (+ (get donation-count donor-charity-total) u1)
        }
      )
    )
    
    (let ((beneficiary-info (default-to { total-allocated: u0, total-spent: u0, active: true }
                                        (map-get? charity-beneficiaries { charity-id: charity-id, beneficiary: beneficiary }))))
      (map-set charity-beneficiaries
        { charity-id: charity-id, beneficiary: beneficiary }
        (merge beneficiary-info { active: true })
      )
    )
    
    (var-set next-donation-id (+ donation-id u1))
    (print { event: "donation-made", donation-id: donation-id, donor: tx-sender, charity-id: charity-id, beneficiary: beneficiary, amount: amount })
    (ok donation-id)
  )
)

(define-public (allocate-funds (donation-id uint))
  (let (
    (donation (unwrap! (map-get? donations { donation-id: donation-id }) ERR_DONATION_NOT_FOUND))
    (charity (unwrap! (map-get? charities { charity-id: (get charity-id donation) }) ERR_CHARITY_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get wallet charity)) ERR_NOT_AUTHORIZED)
    (asserts! (not (get allocated donation)) ERR_FUNDS_ALREADY_ALLOCATED)
    
    (map-set donations
      { donation-id: donation-id }
      (merge donation { allocated: true, allocation-block: (some stacks-block-height) })
    )
    
    (map-set charities
      { charity-id: (get charity-id donation) }
      (merge charity { total-allocated: (+ (get total-allocated charity) (get amount donation)) })
    )
    
    (let ((beneficiary-info (unwrap! (map-get? charity-beneficiaries 
                                                { charity-id: (get charity-id donation), beneficiary: (get beneficiary donation) })
                                     ERR_BENEFICIARY_NOT_FOUND)))
      (map-set charity-beneficiaries
        { charity-id: (get charity-id donation), beneficiary: (get beneficiary donation) }
        (merge beneficiary-info { total-allocated: (+ (get total-allocated beneficiary-info) (get amount donation)) })
      )
    )
    
    (print { event: "funds-allocated", donation-id: donation-id, charity-id: (get charity-id donation), beneficiary: (get beneficiary donation), amount: (get amount donation) })
    (ok true)
  )
)

(define-public (spend-funds (donation-id uint) (description (string-ascii 256)))
  (let (
    (donation (unwrap! (map-get? donations { donation-id: donation-id }) ERR_DONATION_NOT_FOUND))
    (charity (unwrap! (map-get? charities { charity-id: (get charity-id donation) }) ERR_CHARITY_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get wallet charity)) ERR_NOT_AUTHORIZED)
    (asserts! (get allocated donation) ERR_INVALID_STATUS)
    (asserts! (not (get spent donation)) ERR_INVALID_STATUS)
    
    (map-set donations
      { donation-id: donation-id }
      (merge donation { 
        spent: true, 
        spend-block: (some stacks-block-height),
        spend-description: (some description)
      })
    )
    
    (map-set charities
      { charity-id: (get charity-id donation) }
      (merge charity { total-spent: (+ (get total-spent charity) (get amount donation)) })
    )
    
    (let ((beneficiary-info (unwrap! (map-get? charity-beneficiaries 
                                                { charity-id: (get charity-id donation), beneficiary: (get beneficiary donation) })
                                     ERR_BENEFICIARY_NOT_FOUND)))
      (map-set charity-beneficiaries
        { charity-id: (get charity-id donation), beneficiary: (get beneficiary donation) }
        (merge beneficiary-info { total-spent: (+ (get total-spent beneficiary-info) (get amount donation)) })
      )
    )
    
    (print { event: "funds-spent", donation-id: donation-id, charity-id: (get charity-id donation), beneficiary: (get beneficiary donation), amount: (get amount donation), description: description })
    (ok true)
  )
)

(define-public (deactivate-charity (charity-id uint))
  (let ((charity (unwrap! (map-get? charities { charity-id: charity-id }) ERR_CHARITY_NOT_FOUND)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_NOT_AUTHORIZED)
    (map-set charities
      { charity-id: charity-id }
      (merge charity { active: false })
    )
    (print { event: "charity-deactivated", charity-id: charity-id })
    (ok true)
  )
)

(define-read-only (get-charity (charity-id uint))
  (map-get? charities { charity-id: charity-id })
)

(define-read-only (get-donor (donor principal))
  (map-get? donors { donor: donor })
)

(define-read-only (get-donation (donation-id uint))
  (map-get? donations { donation-id: donation-id })
)

(define-read-only (get-beneficiary-info (charity-id uint) (beneficiary (string-ascii 64)))
  (map-get? charity-beneficiaries { charity-id: charity-id, beneficiary: beneficiary })
)

(define-read-only (get-donor-charity-total (donor principal) (charity-id uint))
  (map-get? donor-charity-totals { donor: donor, charity-id: charity-id })
)

(define-read-only (get-contract-info)
  {
    owner: (var-get contract-owner),
    next-charity-id: (var-get next-charity-id),
    next-donation-id: (var-get next-donation-id),
    current-block: stacks-block-height
  }
)

(define-read-only (get-charity-stats (charity-id uint))
  (let ((charity (unwrap! (map-get? charities { charity-id: charity-id }) ERR_CHARITY_NOT_FOUND)))
    (ok {
      total-received: (get total-received charity),
      total-allocated: (get total-allocated charity),
      total-spent: (get total-spent charity),
      unallocated: (- (get total-received charity) (get total-allocated charity)),
      allocated-unspent: (- (get total-allocated charity) (get total-spent charity)),
      active: (get active charity)
    })
  )
)

(define-public (create-matching-campaign (charity-id uint) (sponsor-name (string-ascii 64)) (matching-ratio uint) (pool-amount uint) (end-block (optional uint)))
  (let (
    (campaign-id (var-get next-matching-campaign-id))
    (charity (unwrap! (map-get? charities { charity-id: charity-id }) ERR_CHARITY_NOT_FOUND))
  )
    (asserts! (> pool-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> matching-ratio u0) ERR_INVALID_AMOUNT)
    (asserts! (get active charity) ERR_INVALID_STATUS)
    
    (try! (stx-transfer? pool-amount tx-sender (as-contract tx-sender)))
    
    (map-set matching-campaigns
      { campaign-id: campaign-id }
      {
        charity-id: charity-id,
        sponsor: tx-sender,
        sponsor-name: sponsor-name,
        matching-ratio: matching-ratio,
        total-pool: pool-amount,
        remaining-pool: pool-amount,
        start-block: stacks-block-height,
        end-block: end-block,
        active: true,
        total-matched: u0,
        donations-matched: u0
      }
    )
    
    (var-set next-matching-campaign-id (+ campaign-id u1))
    (print { event: "matching-campaign-created", campaign-id: campaign-id, charity-id: charity-id, sponsor: tx-sender, sponsor-name: sponsor-name, matching-ratio: matching-ratio, pool-amount: pool-amount })
    (ok campaign-id)
  )
)

(define-public (donate-with-matching (charity-id uint) (beneficiary (string-ascii 64)) (amount uint) (campaign-id (optional uint)))
  (let (
    (donation-id (var-get next-donation-id))
    (charity (unwrap! (map-get? charities { charity-id: charity-id }) ERR_CHARITY_NOT_FOUND))
    (donor-info (unwrap! (map-get? donors { donor: tx-sender }) ERR_DONOR_NOT_FOUND))
    (current-block stacks-block-height)
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (get active charity) ERR_INVALID_STATUS)
    
    (try! (stx-transfer? amount tx-sender (get wallet charity)))
    
    (let (
      (matched-amount
        (match campaign-id
          cid
          (match (try-apply-matching cid amount (get wallet charity))
            matched matched
            error-val u0
          )
          u0
        )
      )
      (total-received-amount (+ amount matched-amount))
    )
      (map-set donations
        { donation-id: donation-id }
        {
          donor: tx-sender,
          charity-id: charity-id,
          beneficiary: beneficiary,
          amount: total-received-amount,
          donation-block: current-block,
          allocated: false,
          spent: false,
          allocation-block: none,
          spend-block: none,
          spend-description: none
        }
      )
      
      (map-set charities
        { charity-id: charity-id }
        (merge charity { total-received: (+ (get total-received charity) total-received-amount) })
      )
      
      (map-set donors
        { donor: tx-sender }
        (merge donor-info {
          total-donated: (+ (get total-donated donor-info) amount),
          donation-count: (+ (get donation-count donor-info) u1)
        })
      )
      
      (let ((donor-charity-total (default-to { total-amount: u0, donation-count: u0 }
                                             (map-get? donor-charity-totals { donor: tx-sender, charity-id: charity-id }))))
        (map-set donor-charity-totals
          { donor: tx-sender, charity-id: charity-id }
          {
            total-amount: (+ (get total-amount donor-charity-total) amount),
            donation-count: (+ (get donation-count donor-charity-total) u1)
          }
        )
      )
      
      (let ((beneficiary-info (default-to { total-allocated: u0, total-spent: u0, active: true }
                                          (map-get? charity-beneficiaries { charity-id: charity-id, beneficiary: beneficiary }))))
        (map-set charity-beneficiaries
          { charity-id: charity-id, beneficiary: beneficiary }
          (merge beneficiary-info { active: true })
        )
      )
      
      (match campaign-id
        cid
        (if (> matched-amount u0)
          (map-set donation-matches
            { donation-id: donation-id }
            {
              campaign-id: cid,
              matched-amount: matched-amount,
              match-block: current-block
            }
          )
          false
        )
        false
      )
      
      (var-set next-donation-id (+ donation-id u1))
      (print { event: "donation-made", donation-id: donation-id, donor: tx-sender, charity-id: charity-id, beneficiary: beneficiary, amount: amount, matched-amount: matched-amount, total-amount: total-received-amount })
      (ok donation-id)
    )
  )
)

(define-private (try-apply-matching (campaign-id uint) (donation-amount uint) (charity-wallet principal))
  (match (map-get? matching-campaigns { campaign-id: campaign-id })
    campaign
    (if (and
          (get active campaign)
          (> (get remaining-pool campaign) u0)
          (match (get end-block campaign)
            end-blk (< stacks-block-height end-blk)
            true
          )
        )
      (let (
        (potential-match (* donation-amount (get matching-ratio campaign)))
        (actual-match (if (<= potential-match (get remaining-pool campaign))
                        potential-match
                        (get remaining-pool campaign)))
      )
        (if (> actual-match u0)
          (match (as-contract (stx-transfer? actual-match tx-sender charity-wallet))
            success
            (begin
              (map-set matching-campaigns
                { campaign-id: campaign-id }
                (merge campaign {
                  remaining-pool: (- (get remaining-pool campaign) actual-match),
                  total-matched: (+ (get total-matched campaign) actual-match),
                  donations-matched: (+ (get donations-matched campaign) u1),
                  active: (> (- (get remaining-pool campaign) actual-match) u0)
                })
              )
              (print { event: "donation-matched", campaign-id: campaign-id, matched-amount: actual-match, remaining-pool: (- (get remaining-pool campaign) actual-match) })
              (ok actual-match)
            )
            error-val
            (err u0)
          )
          (err u0)
        )
      )
      (err u0)
    )
    (err u0)
  )
)

(define-public (deactivate-matching-campaign (campaign-id uint))
  (let ((campaign (unwrap! (map-get? matching-campaigns { campaign-id: campaign-id }) ERR_MATCHING_CAMPAIGN_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get sponsor campaign)) ERR_NOT_AUTHORIZED)
    (asserts! (get active campaign) ERR_MATCHING_CAMPAIGN_INACTIVE)
    
    (let ((refund-amount (get remaining-pool campaign)))
      (if (> refund-amount u0)
        (try! (as-contract (stx-transfer? refund-amount tx-sender (get sponsor campaign))))
        true
      )
    )
    
    (map-set matching-campaigns
      { campaign-id: campaign-id }
      (merge campaign { active: false, remaining-pool: u0 })
    )
    
    (print { event: "matching-campaign-deactivated", campaign-id: campaign-id })
    (ok true)
  )
)

(define-read-only (get-matching-campaign (campaign-id uint))
  (map-get? matching-campaigns { campaign-id: campaign-id })
)

(define-read-only (get-donation-match (donation-id uint))
  (map-get? donation-matches { donation-id: donation-id })
)

(define-read-only (get-matching-campaign-stats (campaign-id uint))
  (let ((campaign (unwrap! (map-get? matching-campaigns { campaign-id: campaign-id }) ERR_MATCHING_CAMPAIGN_NOT_FOUND)))
    (ok {
      sponsor: (get sponsor campaign),
      sponsor-name: (get sponsor-name campaign),
      matching-ratio: (get matching-ratio campaign),
      total-pool: (get total-pool campaign),
      remaining-pool: (get remaining-pool campaign),
      total-matched: (get total-matched campaign),
      donations-matched: (get donations-matched campaign),
      utilization-rate: (if (> (get total-pool campaign) u0)
                          (/ (* (get total-matched campaign) u100) (get total-pool campaign))
                          u0),
      active: (get active campaign)
    })
  )
)
