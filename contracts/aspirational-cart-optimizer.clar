;; title: aspirational-cart-optimizer
;; version: 1.0.0
;; summary: Maximizes purchase of produce you'll never actually cook
;; description: Smart contract that tracks user purchasing patterns and health aspirations,
;;              recommending excessive quantities of vegetables based on optimistic meal planning.

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-USER-NOT-FOUND (err u101))
(define-constant ERR-INVALID-QUANTITY (err u102))
(define-constant ERR-ITEM-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-GOAL (err u105))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-ASPIRATION-MULTIPLIER u10)
(define-constant BASE-REALITY-SCORE u50)
(define-constant VEGETABLES-PER-GOAL u3)

;; Data variables
(define-data-var total-users uint u0)
(define-data-var total-purchases uint u0)
(define-data-var aspiration-coefficient uint u150) ;; 150% aspiration by default

;; User profile structure
(define-map user-profiles
  { user-id: uint }
  {
    username: (string-ascii 50),
    health-goals: uint,
    total-purchases: uint,
    total-spent: uint,
    reality-score: uint,
    aspiration-level: uint,
    created-at: uint
  }
)

;; Purchase history
(define-map purchase-history
  { user-id: uint, purchase-id: uint }
  {
    item-name: (string-ascii 50),
    quantity: uint,
    unit-price: uint,
    total-cost: uint,
    aspiration-factor: uint,
    purchase-date: uint,
    expected-usage: uint,
    actual-usage: uint
  }
)

;; Shopping cart optimization
(define-map shopping-carts
  { user-id: uint }
  {
    items-count: uint,
    total-value: uint,
    aspiration-bonus: uint,
    optimization-score: uint,
    last-updated: uint
  }
)

;; Nutritional goals tracking
(define-map nutritional-goals
  { user-id: uint, goal-type: (string-ascii 20) }
  {
    target-value: uint,
    current-value: uint,
    aspiration-multiplier: uint,
    achievement-rate: uint
  }
)

;; User purchase counters
(define-map user-purchase-counter
  { user-id: uint }
  { counter: uint }
)

;; Public functions

;; Create user profile with health goals
(define-public (create-profile (user-id uint) (username (string-ascii 50)) (health-goals uint))
  (begin
    (asserts! (> health-goals u0) ERR-INVALID-GOAL)
    (asserts! (<= health-goals u10) ERR-INVALID-GOAL)
    (map-set user-profiles
      { user-id: user-id }
      {
        username: username,
        health-goals: health-goals,
        total-purchases: u0,
        total-spent: u0,
        reality-score: BASE-REALITY-SCORE,
        aspiration-level: (* health-goals u20), ;; Higher goals = higher aspiration
        created-at: stacks-block-height
      }
    )
    (map-set user-purchase-counter { user-id: user-id } { counter: u0 })
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Add purchase to history with aspiration calculation
(define-public (record-purchase 
  (user-id uint) 
  (item-name (string-ascii 50)) 
  (quantity uint) 
  (unit-price uint)
  (expected-usage uint))
  (let (
    (user-data (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-USER-NOT-FOUND))
    (purchase-counter (default-to u0 (get counter (map-get? user-purchase-counter { user-id: user-id }))))
    (purchase-id (+ purchase-counter u1))
    (aspiration-factor (calculate-aspiration-factor (get aspiration-level user-data) quantity expected-usage))
    (total-cost (* quantity unit-price))
  )
    (asserts! (> quantity u0) ERR-INVALID-QUANTITY)
    (asserts! (> unit-price u0) ERR-INVALID-QUANTITY)
    
    ;; Record the purchase
    (map-set purchase-history
      { user-id: user-id, purchase-id: purchase-id }
      {
        item-name: item-name,
        quantity: quantity,
        unit-price: unit-price,
        total-cost: total-cost,
        aspiration-factor: aspiration-factor,
        purchase-date: stacks-block-height,
        expected-usage: expected-usage,
        actual-usage: u0 ;; Will be updated later
      }
    )
    
    ;; Update user profile
    (map-set user-profiles
      { user-id: user-id }
      (merge user-data {
        total-purchases: (+ (get total-purchases user-data) u1),
        total-spent: (+ (get total-spent user-data) total-cost)
      })
    )
    
    ;; Update purchase counter
    (map-set user-purchase-counter { user-id: user-id } { counter: purchase-id })
    (var-set total-purchases (+ (var-get total-purchases) u1))
    
    (ok purchase-id)
  )
)

;; Update actual usage after consumption
(define-public (update-usage (user-id uint) (purchase-id uint) (actual-usage uint))
  (let (
    (purchase-data (unwrap! (map-get? purchase-history { user-id: user-id, purchase-id: purchase-id }) ERR-ITEM-NOT-FOUND))
  )
    (map-set purchase-history
      { user-id: user-id, purchase-id: purchase-id }
      (merge purchase-data { actual-usage: actual-usage })
    )
    (try! (update-reality-score user-id))
    (ok true)
  )
)

;; Set nutritional goal
(define-public (set-nutritional-goal 
  (user-id uint) 
  (goal-type (string-ascii 20)) 
  (target-value uint))
  (let (
    (user-exists (is-some (map-get? user-profiles { user-id: user-id })))
    (aspiration-mult (var-get aspiration-coefficient))
  )
    (asserts! user-exists ERR-USER-NOT-FOUND)
    (asserts! (> target-value u0) ERR-INVALID-GOAL)
    
    (map-set nutritional-goals
      { user-id: user-id, goal-type: goal-type }
      {
        target-value: target-value,
        current-value: u0,
        aspiration-multiplier: aspiration-mult,
        achievement-rate: u0
      }
    )
    (ok true)
  )
)

;; Optimize shopping cart based on aspirations
(define-public (optimize-cart (user-id uint) (base-items uint) (base-value uint))
  (let (
    (user-data (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-USER-NOT-FOUND))
    (aspiration-bonus (/ (* base-value (get aspiration-level user-data)) u100))
    (optimized-items (+ base-items (/ (get health-goals user-data) u2)))
    (optimization-score (calculate-optimization-score (get aspiration-level user-data) base-items))
  )
    (map-set shopping-carts
      { user-id: user-id }
      {
        items-count: optimized-items,
        total-value: (+ base-value aspiration-bonus),
        aspiration-bonus: aspiration-bonus,
        optimization-score: optimization-score,
        last-updated: stacks-block-height
      }
    )
    (ok optimization-score)
  )
)

;; Read-only functions

;; Get user profile
(define-read-only (get-user-profile (user-id uint))
  (map-get? user-profiles { user-id: user-id })
)

;; Get purchase history
(define-read-only (get-purchase (user-id uint) (purchase-id uint))
  (map-get? purchase-history { user-id: user-id, purchase-id: purchase-id })
)

;; Get shopping cart
(define-read-only (get-shopping-cart (user-id uint))
  (map-get? shopping-carts { user-id: user-id })
)

;; Get nutritional goal
(define-read-only (get-nutritional-goal (user-id uint) (goal-type (string-ascii 20)))
  (map-get? nutritional-goals { user-id: user-id, goal-type: goal-type })
)

;; Calculate reality vs aspiration gap
(define-read-only (get-reality-gap (user-id uint))
  (match (map-get? user-profiles { user-id: user-id })
    user-data (some (- (get aspiration-level user-data) (get reality-score user-data)))
    none
  )
)

;; Get total statistics
(define-read-only (get-stats)
  {
    total-users: (var-get total-users),
    total-purchases: (var-get total-purchases),
    aspiration-coefficient: (var-get aspiration-coefficient)
  }
)

;; Private functions

;; Helper function: min
(define-private (min (a uint) (b uint))
  (if (< a b) a b)
)

;; Helper function: max
(define-private (max (a uint) (b uint))
  (if (> a b) a b)
)

;; Calculate aspiration factor based on quantity vs expected usage
(define-private (calculate-aspiration-factor (aspiration-level uint) (quantity uint) (expected-usage uint))
  (let (
    (usage-ratio (if (> expected-usage u0) (/ quantity expected-usage) u1))
    (base-factor (min usage-ratio MAX-ASPIRATION-MULTIPLIER))
    (adjusted-factor (/ (* base-factor aspiration-level) u100))
  )
    (max adjusted-factor u1)
  )
)

;; Calculate optimization score
(define-private (calculate-optimization-score (aspiration-level uint) (base-items uint))
  (let (
    (optimization-bonus (/ (* aspiration-level base-items) u200))
    (base-score u75)
  )
    (+ base-score optimization-bonus)
  )
)

;; Update reality score based on actual vs expected usage
(define-private (update-reality-score (user-id uint))
  (let (
    (user-data (unwrap! (map-get? user-profiles { user-id: user-id }) ERR-USER-NOT-FOUND))
    (purchase-counter (default-to u0 (get counter (map-get? user-purchase-counter { user-id: user-id }))))
  )
    (if (> purchase-counter u0)
      (let (
        (reality-score (calculate-user-reality-score user-id purchase-counter))
      )
        (map-set user-profiles
          { user-id: user-id }
          (merge user-data { reality-score: reality-score })
        )
        (ok true)
      )
      (ok false)
    )
  )
)

;; Calculate user's reality score based on purchase history
(define-private (calculate-user-reality-score (user-id uint) (user-total-purchases uint))
  (let (
    (sample-size (min user-total-purchases u10)) ;; Check last 10 purchases max
    (reality-sum (fold calculate-purchase-reality 
      (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) 
      { user-id: user-id, total: u0, count: u0, max-check: sample-size }))
  )
    (if (> (get count reality-sum) u0)
      (/ (get total reality-sum) (get count reality-sum))
      BASE-REALITY-SCORE
    )
  )
)

;; Helper function for fold operation
(define-private (calculate-purchase-reality 
  (purchase-offset uint) 
  (acc { user-id: uint, total: uint, count: uint, max-check: uint }))
  (if (< (get count acc) (get max-check acc))
    (match (map-get? purchase-history { user-id: (get user-id acc), purchase-id: purchase-offset })
      purchase-data 
        (let (
          (expected (get expected-usage purchase-data))
          (actual (get actual-usage purchase-data))
          (reality-score (if (and (> expected u0) (> actual u0))
            (min (/ (* actual u100) expected) u100)
            u0))
        )
          (if (> reality-score u0)
            {
              user-id: (get user-id acc),
              total: (+ (get total acc) reality-score),
              count: (+ (get count acc) u1),
              max-check: (get max-check acc)
            }
            acc
          )
        )
      acc
    )
    acc
  )
)

