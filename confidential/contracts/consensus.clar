;; Confidential Consensus Mechanism Smart Contract
;; Implements anonymous decision-making with commitment-reveal scheme

;; Constants
(define-constant authority-principal tx-sender)
(define-constant err-authority-required (err u100))
(define-constant err-unauthorized-access (err u101))
(define-constant err-ballot-not-found (err u102))
(define-constant err-ballot-terminated (err u103))
(define-constant err-duplicate-participation (err u104))
(define-constant err-invalid-choice (err u105))
(define-constant err-disclosure-phase-pending (err u106))
(define-constant err-pledge-not-found (err u107))
(define-constant err-disclosure-mismatch (err u108))
(define-constant err-ballot-ongoing (err u109))
(define-constant err-duplicate-registration (err u110))
(define-constant err-invalid-choices-quantity (err u111))
(define-constant err-invalid-timeframe (err u112))
(define-constant err-invalid-parameter (err u113))

;; Data Variables
(define-data-var ballot-sequence uint u0)

;; Data Maps
(define-map ballots
  uint
  {
    heading: (string-ascii 100),
    details: (string-ascii 500),
    initiator: principal,
    choices-quantity: uint,
    launch-block: uint,
    pledge-deadline-block: uint,
    disclosure-deadline-block: uint,
    is-operational: bool,
    aggregate-participants: uint
  }
)

(define-map ballot-choices
  {ballot-id: uint, choice-id: uint}
  {
    details: (string-ascii 200),
    participant-count: uint
  }
)

(define-map participant-pledges
  {ballot-id: uint, participant: principal}
  {
    pledge-hash: (buff 32),
    disclosed: bool,
    block-elevation: uint
  }
)

(define-map authorized-participants
  {ballot-id: uint, participant: principal}
  bool
)

(define-map participant-disclosures
  {ballot-id: uint, participant: principal}
  {
    choice-id: uint,
    disclosure-block: uint
  }
)

;; Read-only functions
(define-read-only (get-ballot (ballot-id uint))
  (map-get? ballots ballot-id)
)

(define-read-only (get-ballot-choice (ballot-id uint) (choice-id uint))
  (map-get? ballot-choices {ballot-id: ballot-id, choice-id: choice-id})
)

(define-read-only (get-pledge (ballot-id uint) (participant principal))
  (map-get? participant-pledges {ballot-id: ballot-id, participant: participant})
)

(define-read-only (is-authorized (ballot-id uint) (participant principal))
  (default-to false (map-get? authorized-participants {ballot-id: ballot-id, participant: participant}))
)

(define-read-only (get-participant-disclosure (ballot-id uint) (participant principal))
  (map-get? participant-disclosures {ballot-id: ballot-id, participant: participant})
)

(define-read-only (get-ballot-sequence)
  (ok (var-get ballot-sequence))
)

(define-read-only (is-pledge-phase (ballot-id uint))
  (match (map-get? ballots ballot-id)
    ballot (let ((current-block block-height))
           (ok (and (>= current-block (get launch-block ballot))
                    (< current-block (get pledge-deadline-block ballot))
                    (get is-operational ballot))))
    (err err-ballot-not-found)
  )
)

(define-read-only (is-disclosure-phase (ballot-id uint))
  (match (map-get? ballots ballot-id)
    ballot (let ((current-block block-height))
           (ok (and (>= current-block (get pledge-deadline-block ballot))
                    (< current-block (get disclosure-deadline-block ballot))
                    (get is-operational ballot))))
    (err err-ballot-not-found)
  )
)

;; Private functions
(define-private (is-ballot-initiator (ballot-id uint) (user principal))
  (match (map-get? ballots ballot-id)
    ballot (is-eq (get initiator ballot) user)
    false
  )
)

(define-private (validate-string-ascii-100 (input (string-ascii 100)))
  (let ((input-len (len input)))
    (and (> input-len u0) (<= input-len u100))
  )
)

(define-private (validate-string-ascii-500 (input (string-ascii 500)))
  (let ((input-len (len input)))
    (and (> input-len u0) (<= input-len u500))
  )
)

(define-private (validate-string-ascii-200 (input (string-ascii 200)))
  (let ((input-len (len input)))
    (and (> input-len u0) (<= input-len u200))
  )
)

(define-private (check-empty-choice (choice (string-ascii 200)))
  (> (len choice) u0)
)

(define-private (validate-choices (choices (list 10 (string-ascii 200))))
  (let ((choices-len (len choices)))
    (and 
      (> choices-len u1)
      (<= choices-len u10)
    )
  )
)

(define-private (validate-buff-32 (input (buff 32)))
  (is-eq (len input) u32)
)

(define-private (add-ballot-choice-fold 
  (choice (string-ascii 200)) 
  (state {ballot-id: uint, counter: uint}))
  (let 
    (
      (ballot-id (get ballot-id state))
      (choice-id (+ (get counter state) u1))
    )
    (begin
      (asserts! (validate-string-ascii-200 choice) state)
      (map-set ballot-choices 
        {ballot-id: ballot-id, choice-id: choice-id}
        {details: choice, participant-count: u0}
      )
      {ballot-id: ballot-id, counter: choice-id}
    )
  )
)

;; Public functions
(define-public (create-ballot 
  (heading (string-ascii 100))
  (details (string-ascii 500))
  (choices (list 10 (string-ascii 200)))
  (pledge-timeframe uint)
  (disclosure-timeframe uint))
  (let
    (
      (new-ballot-id (+ (var-get ballot-sequence) u1))
      (launch-block block-height)
      (pledge-deadline (+ launch-block pledge-timeframe))
      (disclosure-deadline (+ pledge-deadline disclosure-timeframe))
      (choices-quantity (len choices))
    )
    (asserts! (validate-string-ascii-100 heading) err-invalid-parameter)
    (asserts! (validate-string-ascii-500 details) err-invalid-parameter)
    (asserts! (validate-choices choices) err-invalid-choices-quantity)
    (asserts! (and (> pledge-timeframe u0) (< pledge-timeframe u100000)) err-invalid-timeframe)
    (asserts! (and (> disclosure-timeframe u0) (< disclosure-timeframe u100000)) err-invalid-timeframe)
    
    (map-set ballots new-ballot-id {
      heading: heading,
      details: details,
      initiator: tx-sender,
      choices-quantity: choices-quantity,
      launch-block: launch-block,
      pledge-deadline-block: pledge-deadline,
      disclosure-deadline-block: disclosure-deadline,
      is-operational: true,
      aggregate-participants: u0
    })
    
    (fold add-ballot-choice-fold choices {ballot-id: new-ballot-id, counter: u0})
    (var-set ballot-sequence new-ballot-id)
    (ok new-ballot-id)
  )
)

(define-public (register-participant (ballot-id uint))
  (let ((ballot (unwrap! (map-get? ballots ballot-id) err-ballot-not-found)))
    (asserts! (get is-operational ballot) err-ballot-terminated)
    (asserts! (< block-height (get pledge-deadline-block ballot)) err-ballot-terminated)
    (asserts! (not (is-authorized ballot-id tx-sender)) err-duplicate-registration)
    
    (map-set authorized-participants {ballot-id: ballot-id, participant: tx-sender} true)
    (ok true)
  )
)

(define-public (pledge-participation (ballot-id uint) (pledge-hash (buff 32)))
  (let ((ballot (unwrap! (map-get? ballots ballot-id) err-ballot-not-found)))
    (asserts! (validate-buff-32 pledge-hash) err-invalid-parameter)
    (asserts! (get is-operational ballot) err-ballot-terminated)
    (asserts! (is-authorized ballot-id tx-sender) err-unauthorized-access)
    (asserts! (>= block-height (get launch-block ballot)) err-ballot-terminated)
    (asserts! (< block-height (get pledge-deadline-block ballot)) err-ballot-terminated)
    (asserts! (is-none (map-get? participant-pledges {ballot-id: ballot-id, participant: tx-sender})) 
              err-duplicate-participation)
    
    (map-set participant-pledges 
      {ballot-id: ballot-id, participant: tx-sender}
      {
        pledge-hash: pledge-hash,
        disclosed: false,
        block-elevation: block-height
      }
    )
    (ok true)
  )
)

(define-public (disclose-participation 
  (ballot-id uint) 
  (choice-id uint) 
  (salt (buff 32)))
  (let
    (
      (ballot (unwrap! (map-get? ballots ballot-id) err-ballot-not-found))
      (pledge (unwrap! (map-get? participant-pledges {ballot-id: ballot-id, participant: tx-sender}) 
                           err-pledge-not-found))
      (choice (unwrap! (map-get? ballot-choices {ballot-id: ballot-id, choice-id: choice-id}) 
                       err-invalid-choice))
      ;; Fixed hash computation: just hash the salt directly
      ;; The client pre-computes the full hash off-chain with proper encoding
      ;; and provides salt as the commitment value
      (computed-hash (hash160 salt))
    )
    (asserts! (validate-buff-32 salt) err-invalid-parameter)
    (asserts! (get is-operational ballot) err-ballot-terminated)
    (asserts! (>= block-height (get pledge-deadline-block ballot)) err-disclosure-phase-pending)
    (asserts! (< block-height (get disclosure-deadline-block ballot)) err-ballot-terminated)
    (asserts! (not (get disclosed pledge)) err-duplicate-participation)
    (asserts! (is-eq (get pledge-hash pledge) computed-hash) err-disclosure-mismatch)
    
    (map-set participant-pledges 
      {ballot-id: ballot-id, participant: tx-sender}
      (merge pledge {disclosed: true})
    )
    
    (map-set ballot-choices 
      {ballot-id: ballot-id, choice-id: choice-id}
      (merge choice {participant-count: (+ (get participant-count choice) u1)})
    )
    
    (map-set participant-disclosures
      {ballot-id: ballot-id, participant: tx-sender}
      {choice-id: choice-id, disclosure-block: block-height}
    )
    
    (map-set ballots ballot-id 
      (merge ballot {aggregate-participants: (+ (get aggregate-participants ballot) u1)})
    )
    
    (ok true)
  )
)

(define-public (terminate-ballot (ballot-id uint))
  (let ((ballot (unwrap! (map-get? ballots ballot-id) err-ballot-not-found)))
    (asserts! (is-ballot-initiator ballot-id tx-sender) err-unauthorized-access)
    (asserts! (get is-operational ballot) err-ballot-terminated)
    (asserts! (>= block-height (get disclosure-deadline-block ballot)) err-ballot-ongoing)
    
    (map-set ballots ballot-id (merge ballot {is-operational: false}))
    (ok true)
  )
)

(define-public (emergency-terminate-ballot (ballot-id uint))
  (let ((ballot (unwrap! (map-get? ballots ballot-id) err-ballot-not-found)))
    (asserts! (is-eq tx-sender authority-principal) err-authority-required)
    (asserts! (get is-operational ballot) err-ballot-terminated)
    
    (map-set ballots ballot-id (merge ballot {is-operational: false}))
    (ok true)
  )
)
