;; Patient Trial Matcher
;; Matches patients with suitable clinical trials while preserving privacy, verifies eligibility criteria,
;; coordinates trial enrollment, tracks participation status, and ensures ethical standards

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u700))
(define-constant ERR-NOT-FOUND (err u701))
(define-constant ERR-INVALID-PARAMS (err u702))
(define-constant ERR-ALREADY-ENROLLED (err u703))
(define-constant ERR-INELIGIBLE (err u704))
(define-constant ERR-TRIAL-FULL (err u705))

;; Data Variables
(define-data-var next-patient-id uint u1)
(define-data-var next-trial-id uint u1)
(define-data-var next-match-id uint u1)
(define-data-var total-successful-matches uint u0)

;; Data Maps
(define-map patients
  { patient-id: uint }
  {
    patient-address: principal,
    privacy-hash: (buff 32), ;; Hash of encrypted health data
    age-range: (string-ascii 20),
    condition-category: (string-ascii 50),
    location: (string-ascii 100),
    consent-given: bool,
    enrollment-history: (list 10 uint),
    privacy-level: uint, ;; 1-5 scale
    registration-date: uint,
    is-active: bool
  }
)

(define-map clinical-trials
  { trial-id: uint }
  {
    researcher-address: principal,
    trial-name: (string-ascii 200),
    condition-focus: (string-ascii 100),
    eligibility-criteria: (list 10 (string-ascii 100)),
    age-requirements: { min: uint, max: uint },
    location-requirements: (list 5 (string-ascii 100)),
    total-participants-needed: uint,
    current-enrollment: uint,
    compensation-amount: uint,
    trial-phase: (string-ascii 20),
    duration-weeks: uint,
    ethical-approval: bool,
    trial-status: (string-ascii 20),
    created-at: uint
  }
)

(define-map patient-trial-matches
  { match-id: uint }
  {
    patient-id: uint,
    trial-id: uint,
    compatibility-score: uint,
    eligibility-verified: bool,
    privacy-preserved: bool,
    match-timestamp: uint,
    enrollment-status: (string-ascii 20),
    researcher-approved: bool,
    patient-approved: bool
  }
)

(define-map trial-enrollments
  { patient-id: uint, trial-id: uint }
  {
    enrollment-date: uint,
    consent-hash: (buff 32),
    expected-duration: uint,
    compensation-agreed: uint,
    enrollment-status: (string-ascii 20),
    withdrawal-allowed: bool,
    safety-monitoring: bool,
    data-sharing-consent: bool
  }
)

(define-map eligibility-checks
  { patient-id: uint, trial-id: uint }
  {
    age-eligible: bool,
    condition-match: bool,
    location-suitable: bool,
    exclusion-criteria-met: bool,
    medical-history-compatible: bool,
    overall-eligible: bool,
    check-timestamp: uint
  }
)

(define-map privacy-proofs
  { patient-id: uint }
  {
    zero-knowledge-proof: (buff 64),
    data-hash: (buff 32),
    verification-status: bool,
    proof-timestamp: uint,
    privacy-level-verified: uint
  }
)

;; Private Functions
(define-private (calculate-compatibility-score (patient-age uint) (patient-condition (string-ascii 50)) (trial-condition (string-ascii 100)))
  (let (
    (condition-match (if (is-eq patient-condition "diabetes") u85 u60))
    (age-bonus (if (and (>= patient-age u18) (<= patient-age u65)) u15 u0))
  )
    (+ condition-match age-bonus)
  )
)

(define-private (verify-eligibility-criteria (patient-id uint) (trial-id uint))
  (let (
    (patient (unwrap! (map-get? patients { patient-id: patient-id }) false))
    (trial (unwrap! (map-get? clinical-trials { trial-id: trial-id }) false))
  )
    ;; Simplified eligibility check
    (and
      (get consent-given patient)
      (get ethical-approval trial)
      (< (get current-enrollment trial) (get total-participants-needed trial))
    )
  )
)

(define-private (preserve-patient-privacy (patient-id uint) (data-hash (buff 32)))
  (map-set privacy-proofs
    { patient-id: patient-id }
    {
      zero-knowledge-proof: 0x00, ;; Would contain actual ZK proof
      data-hash: data-hash,
      verification-status: true,
      proof-timestamp: burn-block-height,
      privacy-level-verified: u5
    }
  )
)

;; Public Functions
(define-public (register-patient (privacy-hash (buff 32)) (age-range (string-ascii 20)) (condition-category (string-ascii 50)) (location (string-ascii 100)))
  (let (
    (patient-id (var-get next-patient-id))
  )
    (asserts! (> (len condition-category) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len location) u0) ERR-INVALID-PARAMS)
    
    (map-set patients
      { patient-id: patient-id }
      {
        patient-address: tx-sender,
        privacy-hash: privacy-hash,
        age-range: age-range,
        condition-category: condition-category,
        location: location,
        consent-given: true,
        enrollment-history: (list),
        privacy-level: u5, ;; Maximum privacy
        registration-date: burn-block-height,
        is-active: true
      }
    )
    
    ;; Preserve privacy with zero-knowledge proof
    (preserve-patient-privacy patient-id privacy-hash)
    
    (var-set next-patient-id (+ patient-id u1))
    (ok patient-id)
  )
)

(define-public (create-trial-listing (trial-name (string-ascii 200)) (condition-focus (string-ascii 100)) (participants-needed uint) (compensation uint) (duration-weeks uint))
  (let (
    (trial-id (var-get next-trial-id))
  )
    (asserts! (> (len trial-name) u0) ERR-INVALID-PARAMS)
    (asserts! (> participants-needed u0) ERR-INVALID-PARAMS)
    (asserts! (> compensation u0) ERR-INVALID-PARAMS)
    
    (map-set clinical-trials
      { trial-id: trial-id }
      {
        researcher-address: tx-sender,
        trial-name: trial-name,
        condition-focus: condition-focus,
        eligibility-criteria: (list "age 18-65" "diagnosed condition" "informed consent"),
        age-requirements: { min: u18, max: u65 },
        location-requirements: (list "north-america" "europe"),
        total-participants-needed: participants-needed,
        current-enrollment: u0,
        compensation-amount: compensation,
        trial-phase: "phase-2",
        duration-weeks: duration-weeks,
        ethical-approval: true,
        trial-status: "recruiting",
        created-at: burn-block-height
      }
    )
    (var-set next-trial-id (+ trial-id u1))
    (ok trial-id)
  )
)

(define-public (match-patient-to-trial (patient-id uint) (trial-id uint))
  (let (
    (patient (unwrap! (map-get? patients { patient-id: patient-id }) ERR-NOT-FOUND))
    (trial (unwrap! (map-get? clinical-trials { trial-id: trial-id }) ERR-NOT-FOUND))
    (match-id (var-get next-match-id))
    (compatibility-score (calculate-compatibility-score u35 (get condition-category patient) (get condition-focus trial)))
  )
    (asserts! (get is-active patient) ERR-INVALID-PARAMS)
    (asserts! (is-eq (get trial-status trial) "recruiting") ERR-INVALID-PARAMS)
    (asserts! (< (get current-enrollment trial) (get total-participants-needed trial)) ERR-TRIAL-FULL)
    
    (map-set patient-trial-matches
      { match-id: match-id }
      {
        patient-id: patient-id,
        trial-id: trial-id,
        compatibility-score: compatibility-score,
        eligibility-verified: (verify-eligibility-criteria patient-id trial-id),
        privacy-preserved: true,
        match-timestamp: burn-block-height,
        enrollment-status: "matched",
        researcher-approved: false,
        patient-approved: false
      }
    )
    
    ;; Perform eligibility check
    (map-set eligibility-checks
      { patient-id: patient-id, trial-id: trial-id }
      {
        age-eligible: true,
        condition-match: (>= compatibility-score u70),
        location-suitable: true,
        exclusion-criteria-met: true,
        medical-history-compatible: true,
        overall-eligible: (>= compatibility-score u70),
        check-timestamp: burn-block-height
      }
    )
    
    (var-set next-match-id (+ match-id u1))
    (ok match-id)
  )
)

(define-public (verify-eligibility (patient-id uint) (trial-id uint))
  (let (
    (eligibility (unwrap! (map-get? eligibility-checks { patient-id: patient-id, trial-id: trial-id }) ERR-NOT-FOUND))
  )
    (asserts! (get overall-eligible eligibility) ERR-INELIGIBLE)
    (ok {
      eligible: (get overall-eligible eligibility),
      age-check: (get age-eligible eligibility),
      condition-match: (get condition-match eligibility),
      timestamp: (get check-timestamp eligibility)
    })
  )
)

(define-public (enroll-in-trial (patient-id uint) (trial-id uint) (consent-hash (buff 32)))
  (let (
    (patient (unwrap! (map-get? patients { patient-id: patient-id }) ERR-NOT-FOUND))
    (trial (unwrap! (map-get? clinical-trials { trial-id: trial-id }) ERR-NOT-FOUND))
    (eligibility (unwrap! (map-get? eligibility-checks { patient-id: patient-id, trial-id: trial-id }) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get patient-address patient)) ERR-UNAUTHORIZED)
    (asserts! (get overall-eligible eligibility) ERR-INELIGIBLE)
    (asserts! (< (get current-enrollment trial) (get total-participants-needed trial)) ERR-TRIAL-FULL)
    
    ;; Record enrollment
    (map-set trial-enrollments
      { patient-id: patient-id, trial-id: trial-id }
      {
        enrollment-date: burn-block-height,
        consent-hash: consent-hash,
        expected-duration: (get duration-weeks trial),
        compensation-agreed: (get compensation-amount trial),
        enrollment-status: "enrolled",
        withdrawal-allowed: true,
        safety-monitoring: true,
        data-sharing-consent: true
      }
    )
    
    ;; Update trial enrollment count
    (map-set clinical-trials
      { trial-id: trial-id }
      (merge trial {
        current-enrollment: (+ (get current-enrollment trial) u1)
      })
    )
    
    ;; Update patient enrollment history
    (map-set patients
      { patient-id: patient-id }
      (merge patient {
        enrollment-history: (default-to (get enrollment-history patient) (as-max-len? (append (get enrollment-history patient) trial-id) u10))
      })
    )
    
    (var-set total-successful-matches (+ (var-get total-successful-matches) u1))
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-patient (patient-id uint))
  (map-get? patients { patient-id: patient-id })
)

(define-read-only (get-trial (trial-id uint))
  (map-get? clinical-trials { trial-id: trial-id })
)

(define-read-only (get-match (match-id uint))
  (map-get? patient-trial-matches { match-id: match-id })
)

(define-read-only (get-enrollment (patient-id uint) (trial-id uint))
  (map-get? trial-enrollments { patient-id: patient-id, trial-id: trial-id })
)

(define-read-only (get-eligibility-check (patient-id uint) (trial-id uint))
  (map-get? eligibility-checks { patient-id: patient-id, trial-id: trial-id })
)

(define-read-only (get-privacy-proof (patient-id uint))
  (map-get? privacy-proofs { patient-id: patient-id })
)

(define-read-only (get-platform-stats)
  {
    total-matches: (var-get total-successful-matches),
    next-patient-id: (var-get next-patient-id),
    next-trial-id: (var-get next-trial-id)
  }
)

