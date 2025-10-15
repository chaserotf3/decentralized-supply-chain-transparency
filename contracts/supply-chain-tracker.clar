;; Supply Chain Tracker Contract
;; Manages comprehensive supply chain tracking from origin to consumer

;; ===== CONSTANTS =====
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_STAGE (err u103))
(define-constant ERR_INVALID_QUANTITY (err u104))
(define-constant ERR_INVALID_STAKEHOLDER (err u105))

;; ===== DATA VARIABLES =====
(define-data-var product-id-nonce uint u0)
(define-data-var event-id-nonce uint u0)
(define-data-var stakeholder-id-nonce uint u0)

;; ===== DATA MAPS =====

;; Product Registry
(define-map products
    { product-id: uint }
    {
        sku: (string-ascii 50),
        name: (string-ascii 100),
        origin-location: (string-ascii 100),
        origin-timestamp: uint,
        current-stage: uint,
        current-location: (string-ascii 100),
        quantity: uint,
        owner-stakeholder: uint,
        is-active: bool
    }
)

;; Supply Chain Stages
(define-map supply-stages
    { stage-id: uint }
    {
        stage-name: (string-ascii 50),
        description: (string-ascii 200),
        required-compliance: (list 5 (string-ascii 50)),
        is-active: bool
    }
)

;; Supply Chain Events
(define-map supply-events
    { event-id: uint }
    {
        product-id: uint,
        from-stage: uint,
        to-stage: uint,
        stakeholder-id: uint,
        location: (string-ascii 100),
        timestamp: uint,
        quantity-moved: uint,
        compliance-data: (string-ascii 500),
        event-type: (string-ascii 30)
    }
)

;; Stakeholder Registry
(define-map stakeholders
    { stakeholder-id: uint }
    {
        name: (string-ascii 100),
        stakeholder-type: (string-ascii 30),
        location: (string-ascii 100),
        certifications: (list 10 (string-ascii 50)),
        reputation-score: uint,
        wallet-address: principal,
        is-verified: bool
    }
)

;; Quality Gates
(define-map quality-gates
    { gate-id: uint }
    {
        stage-id: uint,
        compliance-requirement: (string-ascii 100),
        required-documentation: (string-ascii 200),
        automated-check: bool,
        gate-status: (string-ascii 20)
    }
)

;; Product Locations
(define-map product-locations
    { product-id: uint }
    {
        current-location: (string-ascii 100),
        gps-coordinates: (string-ascii 50),
        last-updated: uint,
        tracked-by: uint
    }
)

;; ===== PRIVATE FUNCTIONS =====

(define-private (is-authorized-stakeholder (stakeholder-id uint))
    (match (map-get? stakeholders { stakeholder-id: stakeholder-id })
        stakeholder-data (get is-verified stakeholder-data)
        false
    )
)

(define-private (validate-stage-transition (from-stage uint) (to-stage uint))
    (and
        (is-some (map-get? supply-stages { stage-id: from-stage }))
        (is-some (map-get? supply-stages { stage-id: to-stage }))
        (<= from-stage to-stage)
    )
)

(define-private (increment-product-nonce)
    (let ((current-nonce (var-get product-id-nonce)))
        (var-set product-id-nonce (+ current-nonce u1))
        (+ current-nonce u1)
    )
)

(define-private (increment-event-nonce)
    (let ((current-nonce (var-get event-id-nonce)))
        (var-set event-id-nonce (+ current-nonce u1))
        (+ current-nonce u1)
    )
)

(define-private (increment-stakeholder-nonce)
    (let ((current-nonce (var-get stakeholder-id-nonce)))
        (var-set stakeholder-id-nonce (+ current-nonce u1))
        (+ current-nonce u1)
    )
)

;; ===== PUBLIC FUNCTIONS =====

;; Register Product
(define-public (register-product 
    (sku (string-ascii 50))
    (name (string-ascii 100))
    (origin-location (string-ascii 100))
    (initial-quantity uint)
    (owner-stakeholder uint))
    (let ((product-id (increment-product-nonce)))
        (if (is-authorized-stakeholder owner-stakeholder)
            (begin
                (map-set products
                    { product-id: product-id }
                    {
                        sku: sku,
                        name: name,
                        origin-location: origin-location,
                        origin-timestamp: stacks-block-height,
                        current-stage: u1,
                        current-location: origin-location,
                        quantity: initial-quantity,
                        owner-stakeholder: owner-stakeholder,
                        is-active: true
                    }
                )
                (map-set product-locations
                    { product-id: product-id }
                    {
                        current-location: origin-location,
                        gps-coordinates: "",
                        last-updated: stacks-block-height,
                        tracked-by: owner-stakeholder
                    }
                )
                (ok product-id)
            )
            ERR_INVALID_STAKEHOLDER
        )
    )
)

;; Register Stakeholder
(define-public (register-stakeholder
    (name (string-ascii 100))
    (stakeholder-type (string-ascii 30))
    (location (string-ascii 100))
    (wallet-address principal))
    (let ((stakeholder-id (increment-stakeholder-nonce)))
        (map-set stakeholders
            { stakeholder-id: stakeholder-id }
            {
                name: name,
                stakeholder-type: stakeholder-type,
                location: location,
                certifications: (list),
                reputation-score: u50,
                wallet-address: wallet-address,
                is-verified: false
            }
        )
        (ok stakeholder-id)
    )
)

;; Verify Stakeholder (Admin Function)
(define-public (verify-stakeholder (stakeholder-id uint))
    (if (is-eq tx-sender CONTRACT_OWNER)
        (match (map-get? stakeholders { stakeholder-id: stakeholder-id })
            stakeholder-data
            (begin
                (map-set stakeholders
                    { stakeholder-id: stakeholder-id }
                    (merge stakeholder-data { is-verified: true })
                )
                (ok true)
            )
            ERR_NOT_FOUND
        )
        ERR_UNAUTHORIZED
    )
)

;; Create Supply Stage
(define-public (create-supply-stage
    (stage-id uint)
    (stage-name (string-ascii 50))
    (description (string-ascii 200))
    (required-compliance (list 5 (string-ascii 50))))
    (if (is-eq tx-sender CONTRACT_OWNER)
        (if (is-none (map-get? supply-stages { stage-id: stage-id }))
            (begin
                (map-set supply-stages
                    { stage-id: stage-id }
                    {
                        stage-name: stage-name,
                        description: description,
                        required-compliance: required-compliance,
                        is-active: true
                    }
                )
                (ok stage-id)
            )
            ERR_ALREADY_EXISTS
        )
        ERR_UNAUTHORIZED
    )
)

;; Track Supply Chain Event
(define-public (track-event
    (product-id uint)
    (from-stage uint)
    (to-stage uint)
    (location (string-ascii 100))
    (quantity-moved uint)
    (compliance-data (string-ascii 500))
    (event-type (string-ascii 30)))
    (let ((event-id (increment-event-nonce)))
        (match (map-get? products { product-id: product-id })
            product-data
            (if (and 
                    (get is-active product-data)
                    (validate-stage-transition from-stage to-stage)
                    (> quantity-moved u0))
                (begin
                    ;; Update product stage and location
                    (map-set products
                        { product-id: product-id }
                        (merge product-data 
                            { 
                                current-stage: to-stage,
                                current-location: location
                            }
                        )
                    )
                    ;; Update product location tracking
                    (map-set product-locations
                        { product-id: product-id }
                        {
                            current-location: location,
                            gps-coordinates: "",
                            last-updated: stacks-block-height,
                            tracked-by: (get owner-stakeholder product-data)
                        }
                    )
                    ;; Record event
                    (map-set supply-events
                        { event-id: event-id }
                        {
                            product-id: product-id,
                            from-stage: from-stage,
                            to-stage: to-stage,
                            stakeholder-id: (get owner-stakeholder product-data),
                            location: location,
                            timestamp: stacks-block-height,
                            quantity-moved: quantity-moved,
                            compliance-data: compliance-data,
                            event-type: event-type
                        }
                    )
                    (ok event-id)
                )
                ERR_INVALID_STAGE
            )
            ERR_NOT_FOUND
        )
    )
)

;; Update Product Location
(define-public (update-location
    (product-id uint)
    (new-location (string-ascii 100))
    (gps-coordinates (string-ascii 50)))
    (match (map-get? products { product-id: product-id })
        product-data
        (if (get is-active product-data)
            (begin
                (map-set products
                    { product-id: product-id }
                    (merge product-data { current-location: new-location })
                )
                (map-set product-locations
                    { product-id: product-id }
                    {
                        current-location: new-location,
                        gps-coordinates: gps-coordinates,
                        last-updated: stacks-block-height,
                        tracked-by: (get owner-stakeholder product-data)
                    }
                )
                (ok true)
            )
            ERR_NOT_FOUND
        )
        ERR_NOT_FOUND
    )
)

;; Transfer Product Ownership
(define-public (transfer-ownership
    (product-id uint)
    (new-owner-stakeholder uint)
    (transfer-location (string-ascii 100)))
    (match (map-get? products { product-id: product-id })
        product-data
        (if (and 
                (get is-active product-data)
                (is-authorized-stakeholder new-owner-stakeholder))
            (begin
                (map-set products
                    { product-id: product-id }
                    (merge product-data 
                        { 
                            owner-stakeholder: new-owner-stakeholder,
                            current-location: transfer-location
                        }
                    )
                )
                (track-event 
                    product-id 
                    (get current-stage product-data)
                    (get current-stage product-data)
                    transfer-location
                    (get quantity product-data)
                    "Ownership transfer"
                    "TRANSFER"
                )
            )
            ERR_INVALID_STAKEHOLDER
        )
        ERR_NOT_FOUND
    )
)

;; Complete Product Journey
(define-public (complete-journey (product-id uint))
    (match (map-get? products { product-id: product-id })
        product-data
        (begin
            (map-set products
                { product-id: product-id }
                (merge product-data { is-active: false })
            )
            (ok true)
        )
        ERR_NOT_FOUND
    )
)

;; ===== READ-ONLY FUNCTIONS =====

;; Get Product Details
(define-read-only (get-product (product-id uint))
    (map-get? products { product-id: product-id })
)

;; Get Product Location
(define-read-only (get-product-location (product-id uint))
    (map-get? product-locations { product-id: product-id })
)

;; Get Stakeholder Details
(define-read-only (get-stakeholder (stakeholder-id uint))
    (map-get? stakeholders { stakeholder-id: stakeholder-id })
)

;; Get Supply Stage
(define-read-only (get-supply-stage (stage-id uint))
    (map-get? supply-stages { stage-id: stage-id })
)

;; Get Supply Event
(define-read-only (get-supply-event (event-id uint))
    (map-get? supply-events { event-id: event-id })
)

;; Get Current Product Count
(define-read-only (get-product-count)
    (var-get product-id-nonce)
)

;; Get Current Event Count  
(define-read-only (get-event-count)
    (var-get event-id-nonce)
)

;; Get Current Stakeholder Count
(define-read-only (get-stakeholder-count)
    (var-get stakeholder-id-nonce)
)

;; Check if Product is Active
(define-read-only (is-product-active (product-id uint))
    (match (map-get? products { product-id: product-id })
        product-data (get is-active product-data)
        false
    )
)

;; Get Product Journey Stage
(define-read-only (get-current-stage (product-id uint))
    (match (map-get? products { product-id: product-id })
        product-data (some (get current-stage product-data))
        none
    )
)

;; title: supply-chain-tracker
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

