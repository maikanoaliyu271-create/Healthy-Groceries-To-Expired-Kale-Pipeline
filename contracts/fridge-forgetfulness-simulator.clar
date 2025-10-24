;; title: fridge-forgetfulness-simulator
;; version: 1.0.0
;; summary: Simulates items migrating to the back until invisible
;; description: Smart contract that simulates the natural migration of items to the back 
;;              of the fridge until they become invisible and eventually expire.

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ITEM-NOT-FOUND (err u201))
(define-constant ERR-FRIDGE-FULL (err u202))
(define-constant ERR-INVALID-ZONE (err u203))
(define-constant ERR-ALREADY-EXPIRED (err u204))
(define-constant ERR-USER-NOT-FOUND (err u205))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-FRIDGE-CAPACITY u50)
(define-constant FRONT-ZONE-VISIBILITY u100)
(define-constant MIDDLE-ZONE-VISIBILITY u75)
(define-constant BACK-ZONE-VISIBILITY u25)
(define-constant INVISIBLE-THRESHOLD u10)
(define-constant DECAY-RATE u5)
(define-constant BLOCKS-PER-DAY u144) ;; Approximate blocks per day

;; Data variables
(define-data-var total-fridges uint u0)
(define-data-var total-items uint u0)
(define-data-var total-expired uint u0)
(define-data-var compost-value uint u0)

;; Fridge zones (1=front, 2=middle, 3=back, 4=invisible)
(define-map fridge-zones
  { zone-id: uint }
  {
    name: (string-ascii 20),
    visibility-factor: uint,
    decay-multiplier: uint,
    max-capacity: uint
  }
)

;; User fridge state
(define-map user-fridges
  { user-id: uint }
  {
    total-items: uint,
    items-front: uint,
    items-middle: uint,
    items-back: uint,
    items-invisible: uint,
    last-cleaned: uint,
    forgetfulness-score: uint
  }
)

;; Item storage in fridge
(define-map fridge-items
  { user-id: uint, item-id: uint }
  {
    item-name: (string-ascii 50),
    initial-freshness: uint,
    current-freshness: uint,
    current-zone: uint,
    visibility-level: uint,
    days-in-fridge: uint,
    expiration-date: uint,
    is-expired: bool,
    discovery-attempts: uint,
    compost-potential: uint
  }
)

;; Item movement history
(define-map item-movements
  { user-id: uint, item-id: uint, movement-id: uint }
  {
    from-zone: uint,
    to-zone: uint,
    movement-date: uint,
    visibility-change: int,
    reason: (string-ascii 30)
  }
)

;; User item counters
(define-map user-item-counter
  { user-id: uint }
  { counter: uint }
)

;; Item movement counters
(define-map item-movement-counter
  { user-id: uint, item-id: uint }
  { counter: uint }
)

;; Initialize fridge zones
(map-set fridge-zones { zone-id: u1 } { name: "front", visibility-factor: FRONT-ZONE-VISIBILITY, decay-multiplier: u1, max-capacity: u15 })
(map-set fridge-zones { zone-id: u2 } { name: "middle", visibility-factor: MIDDLE-ZONE-VISIBILITY, decay-multiplier: u2, max-capacity: u20 })
(map-set fridge-zones { zone-id: u3 } { name: "back", visibility-factor: BACK-ZONE-VISIBILITY, decay-multiplier: u3, max-capacity: u15 })
(map-set fridge-zones { zone-id: u4 } { name: "invisible", visibility-factor: u0, decay-multiplier: u5, max-capacity: u10 })

;; Public functions

;; Initialize user's virtual fridge
(define-public (create-fridge (user-id uint))
  (begin
    (map-set user-fridges
      { user-id: user-id }
      {
        total-items: u0,
        items-front: u0,
        items-middle: u0,
        items-back: u0,
        items-invisible: u0,
        last-cleaned: stacks-block-height,
        forgetfulness-score: u50
      }
    )
    (map-set user-item-counter { user-id: user-id } { counter: u0 })
    (var-set total-fridges (+ (var-get total-fridges) u1))
    (ok true)
  )
)

;; Add item to fridge (starts in front zone)
(define-public (add-item 
  (user-id uint) 
  (item-name (string-ascii 50)) 
  (freshness-days uint))
  (let (
    (fridge-data (unwrap! (map-get? user-fridges { user-id: user-id }) ERR-USER-NOT-FOUND))
    (item-counter (default-to u0 (get counter (map-get? user-item-counter { user-id: user-id }))))
    (item-id (+ item-counter u1))
    (expiration-block (+ stacks-block-height (* freshness-days BLOCKS-PER-DAY)))
    (item-compost-value (calculate-compost-potential item-name freshness-days))
  )
    (asserts! (< (get total-items fridge-data) MAX-FRIDGE-CAPACITY) ERR-FRIDGE-FULL)
    (asserts! (> freshness-days u0) ERR-INVALID-ZONE)
    
    ;; Add item to fridge
    (map-set fridge-items
      { user-id: user-id, item-id: item-id }
      {
        item-name: item-name,
        initial-freshness: freshness-days,
        current-freshness: freshness-days,
        current-zone: u1, ;; Start in front zone
        visibility-level: FRONT-ZONE-VISIBILITY,
        days-in-fridge: u0,
        expiration-date: expiration-block,
        is-expired: false,
        discovery-attempts: u0,
        compost-potential: item-compost-value
      }
    )
    
    ;; Update fridge state
    (map-set user-fridges
      { user-id: user-id }
      (merge fridge-data {
        total-items: (+ (get total-items fridge-data) u1),
        items-front: (+ (get items-front fridge-data) u1)
      })
    )
    
    ;; Initialize movement counter
    (map-set item-movement-counter { user-id: user-id, item-id: item-id } { counter: u0 })
    
    ;; Update counters
    (map-set user-item-counter { user-id: user-id } { counter: item-id })
    (var-set total-items (+ (var-get total-items) u1))
    
    (ok item-id)
  )
)

;; Simulate time passing and item migration
(define-public (simulate-time-passage (user-id uint) (days-passed uint))
  (let (
    (fridge-data (unwrap! (map-get? user-fridges { user-id: user-id }) ERR-USER-NOT-FOUND))
    (items-in-fridge (get total-items fridge-data))
  )
    ;; Process each item in the fridge
    (if (> items-in-fridge u0)
      (begin
        (try! (process-items-aging user-id items-in-fridge days-passed))
        (try! (simulate-item-migration user-id items-in-fridge))
        (try! (update-fridge-state user-id))
        (ok true)
      )
      (ok false)
    )
  )
)

;; Attempt to find an item (affects visibility)
(define-public (search-for-item (user-id uint) (item-id uint))
  (let (
    (item-data (unwrap! (map-get? fridge-items { user-id: user-id, item-id: item-id }) ERR-ITEM-NOT-FOUND))
    (current-zone (get current-zone item-data))
    (visibility (get visibility-level item-data))
    (discovery-attempts (get discovery-attempts item-data))
  )
    (asserts! (not (get is-expired item-data)) ERR-ALREADY-EXPIRED)
    
    (let (
      (search-success (> visibility (mod (+ stacks-block-height item-id) u100)))
      (new-attempts (+ discovery-attempts u1))
    )
      ;; Update item discovery attempts
      (map-set fridge-items
        { user-id: user-id, item-id: item-id }
        (merge item-data { discovery-attempts: new-attempts })
      )
      
      ;; If found and in back zones, move to front
      (if (and search-success (> current-zone u1))
        (begin
          (try! (move-item-to-zone user-id item-id u1 "rediscovered"))
          (ok { found: true, moved-to-front: true })
        )
        (ok { found: search-success, moved-to-front: false })
      )
    )
  )
)

;; Remove expired items and convert to compost
(define-public (clean-fridge (user-id uint))
  (let (
    (fridge-data (unwrap! (map-get? user-fridges { user-id: user-id }) ERR-USER-NOT-FOUND))
    (items-in-fridge (get total-items fridge-data))
  )
    (if (> items-in-fridge u0)
      (let (
        (compost-generated (process-expired-items user-id items-in-fridge))
      )
        (map-set user-fridges
          { user-id: user-id }
          (merge fridge-data { last-cleaned: stacks-block-height })
        )
        (var-set compost-value (+ (var-get compost-value) compost-generated))
        (ok compost-generated)
      )
      (ok u0)
    )
  )
)

;; Read-only functions

;; Get fridge state
(define-read-only (get-fridge-state (user-id uint))
  (map-get? user-fridges { user-id: user-id })
)

;; Get item details
(define-read-only (get-item-status (user-id uint) (item-id uint))
  (map-get? fridge-items { user-id: user-id, item-id: item-id })
)

;; Get item movement history
(define-read-only (get-item-movement (user-id uint) (item-id uint) (movement-id uint))
  (map-get? item-movements { user-id: user-id, item-id: item-id, movement-id: movement-id })
)

;; Calculate item visibility based on zone
(define-read-only (calculate-visibility (zone-id uint) (days-in-zone uint))
  (let (
    (zone-data (unwrap! (map-get? fridge-zones { zone-id: zone-id }) u0))
    (base-visibility (get visibility-factor zone-data))
    (decay-factor (get decay-multiplier zone-data))
    (time-decay (* days-in-zone DECAY-RATE decay-factor))
  )
    (if (> base-visibility time-decay)
      (- base-visibility time-decay)
      u0
    )
  )
)

;; Check if item should expire
(define-read-only (is-item-expired (user-id uint) (item-id uint))
  (match (map-get? fridge-items { user-id: user-id, item-id: item-id })
    item-data (>= stacks-block-height (get expiration-date item-data))
    false
  )
)

;; Get total system statistics
(define-read-only (get-system-stats)
  {
    total-fridges: (var-get total-fridges),
    total-items: (var-get total-items),
    total-expired: (var-get total-expired),
    compost-value: (var-get compost-value)
  }
)

;; Get zone information
(define-read-only (get-zone-info (zone-id uint))
  (map-get? fridge-zones { zone-id: zone-id })
)

;; Private functions

;; Calculate compost potential based on item type and freshness
(define-private (calculate-compost-potential (item-name (string-ascii 50)) (freshness-days uint))
  (let (
    (base-compost-value u10)
    (freshness-multiplier (/ freshness-days u7)) ;; Higher freshness = more compost value
  )
    (+ base-compost-value freshness-multiplier)
  )
)

;; Move item to specific zone
(define-private (move-item-to-zone (user-id uint) (item-id uint) (target-zone uint) (reason (string-ascii 30)))
  (let (
    (item-data (unwrap! (map-get? fridge-items { user-id: user-id, item-id: item-id }) ERR-ITEM-NOT-FOUND))
    (current-zone (get current-zone item-data))
    (zone-data (unwrap! (map-get? fridge-zones { zone-id: target-zone }) ERR-INVALID-ZONE))
    (new-visibility (get visibility-factor zone-data))
    (movement-counter (default-to u0 (get counter (map-get? item-movement-counter { user-id: user-id, item-id: item-id }))))
    (movement-id (+ movement-counter u1))
  )
    (asserts! (<= target-zone u4) ERR-INVALID-ZONE)
    
    ;; Record the movement
    (map-set item-movements
      { user-id: user-id, item-id: item-id, movement-id: movement-id }
      {
        from-zone: current-zone,
        to-zone: target-zone,
        movement-date: stacks-block-height,
        visibility-change: (- (to-int new-visibility) (to-int (get visibility-level item-data))),
        reason: reason
      }
    )
    
    ;; Update item location and visibility
    (map-set fridge-items
      { user-id: user-id, item-id: item-id }
      (merge item-data {
        current-zone: target-zone,
        visibility-level: new-visibility
      })
    )
    
    ;; Update movement counter
    (map-set item-movement-counter { user-id: user-id, item-id: item-id } { counter: movement-id })
    
    (ok true)
  )
)

;; Process aging for all items
(define-private (process-items-aging (user-id uint) (max-items uint) (days-passed uint))
  (let (
    (item-list (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
    (processing-context { user-id: user-id, days-passed: days-passed, max-items: max-items, processed: u0 })
  )
    (begin
      (fold process-single-item-aging item-list processing-context)
      (ok true)
    )
  )
)

;; Process single item aging
(define-private (process-single-item-aging 
  (item-offset uint) 
  (context { user-id: uint, days-passed: uint, max-items: uint, processed: uint }))
  (if (< (get processed context) (get max-items context))
    (match (map-get? fridge-items { user-id: (get user-id context), item-id: item-offset })
      item-data
        (let (
          (new-days (+ (get days-in-fridge item-data) (get days-passed context)))
          (freshness-loss (* (get days-passed context) DECAY-RATE))
          (new-freshness (if (> (get current-freshness item-data) freshness-loss)
            (- (get current-freshness item-data) freshness-loss)
            u0))
          (is-now-expired (>= stacks-block-height (get expiration-date item-data)))
        )
          (map-set fridge-items
            { user-id: (get user-id context), item-id: item-offset }
            (merge item-data {
              days-in-fridge: new-days,
              current-freshness: new-freshness,
              is-expired: is-now-expired
            })
          )
          { 
            user-id: (get user-id context),
            days-passed: (get days-passed context),
            max-items: (get max-items context),
            processed: (+ (get processed context) u1)
          }
        )
      context
    )
    context
  )
)

;; Simulate natural item migration to back zones
(define-private (simulate-item-migration (user-id uint) (max-items-count uint))
  (let (
    (migration-context { user-id: user-id, max-items: max-items-count, migrated: u0 })
    (item-list (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
  )
    (begin
      (fold process-item-migration item-list migration-context)
      (ok true)
    )
  )
)

;; Process migration for single item
(define-private (process-item-migration 
  (item-offset uint) 
  (context { user-id: uint, max-items: uint, migrated: uint }))
  (if (< (get migrated context) (get max-items context))
    (match (map-get? fridge-items { user-id: (get user-id context), item-id: item-offset })
      item-data
        (let (
          (current-zone (get current-zone item-data))
          (days-in-fridge (get days-in-fridge item-data))
          (migration-probability (+ u10 (* days-in-fridge u5))) ;; Increases over time
          (should-migrate (< (mod (+ stacks-block-height item-offset days-in-fridge) u100) migration-probability))
        )
          (if (and should-migrate (< current-zone u4) (not (get is-expired item-data)))
            (let (
              (target-zone (+ current-zone u1))
            )
              (unwrap-panic (move-item-to-zone (get user-id context) item-offset target-zone "natural-migration"))
              { 
                user-id: (get user-id context),
                max-items: (get max-items context),
                migrated: (+ (get migrated context) u1)
              }
            )
            { 
              user-id: (get user-id context),
              max-items: (get max-items context),
              migrated: (+ (get migrated context) u1)
            }
          )
        )
      context
    )
    context
  )
)

;; Update fridge zone counts
(define-private (update-fridge-state (user-id uint))
  (let (
    (fridge-data (unwrap! (map-get? user-fridges { user-id: user-id }) ERR-USER-NOT-FOUND))
    (items-count (get total-items fridge-data))
    (zone-counts (count-items-per-zone user-id items-count))
  )
    (map-set user-fridges
      { user-id: user-id }
      (merge fridge-data {
        items-front: (get front zone-counts),
        items-middle: (get middle zone-counts),
        items-back: (get back zone-counts),
        items-invisible: (get invisible zone-counts)
      })
    )
    (ok true)
  )
)

;; Count items per zone
(define-private (count-items-per-zone (user-id uint) (max-items-count uint))
  (let (
    (counting-context { user-id: user-id, max-items: max-items-count, front: u0, middle: u0, back: u0, invisible: u0, counted: u0 })
    (item-list (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
  )
    (fold count-single-item item-list counting-context)
  )
)

;; Count single item in zone
(define-private (count-single-item 
  (item-offset uint) 
  (context { user-id: uint, max-items: uint, front: uint, middle: uint, back: uint, invisible: uint, counted: uint }))
  (if (< (get counted context) (get max-items context))
    (match (map-get? fridge-items { user-id: (get user-id context), item-id: item-offset })
      item-data
        (let (
          (zone (get current-zone item-data))
        )
          (if (is-eq zone u1)
            (merge context { front: (+ (get front context) u1), counted: (+ (get counted context) u1) })
            (if (is-eq zone u2)
              (merge context { middle: (+ (get middle context) u1), counted: (+ (get counted context) u1) })
              (if (is-eq zone u3)
                (merge context { back: (+ (get back context) u1), counted: (+ (get counted context) u1) })
                (merge context { invisible: (+ (get invisible context) u1), counted: (+ (get counted context) u1) })
              )
            )
          )
        )
      (merge context { counted: (+ (get counted context) u1) })
    )
    context
  )
)

;; Process expired items and generate compost
(define-private (process-expired-items (user-id uint) (max-items-count uint))
  (let (
    (processing-context { user-id: user-id, max-items: max-items-count, compost-generated: u0, processed: u0 })
    (item-list (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
  )
    (get compost-generated (fold process-single-expired-item item-list processing-context))
  )
)

;; Process single expired item
(define-private (process-single-expired-item 
  (item-offset uint) 
  (context { user-id: uint, max-items: uint, compost-generated: uint, processed: uint }))
  (if (< (get processed context) (get max-items context))
    (match (map-get? fridge-items { user-id: (get user-id context), item-id: item-offset })
      item-data
        (if (get is-expired item-data)
          (let (
            (item-compost-val (get compost-potential item-data))
          )
            ;; Remove expired item
            (map-delete fridge-items { user-id: (get user-id context), item-id: item-offset })
            (var-set total-expired (+ (var-get total-expired) u1))
            { 
              user-id: (get user-id context),
              max-items: (get max-items context),
              compost-generated: (+ (get compost-generated context) item-compost-val),
              processed: (+ (get processed context) u1)
            }
          )
          { 
            user-id: (get user-id context),
            max-items: (get max-items context),
            compost-generated: (get compost-generated context),
            processed: (+ (get processed context) u1)
          }
        )
      context
    )
    context
  )
)

