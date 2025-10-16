;; Preservation Process Coordinator Smart Contract
;; Coordinate cryogenic preservation processes and cellular damage prevention

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u500))
(define-constant ERR_INVALID_CLIENT (err u501))
(define-constant ERR_PRESERVATION_FAILED (err u502))
(define-constant ERR_INSUFFICIENT_FUNDING (err u503))
(define-constant ERR_FACILITY_UNAVAILABLE (err u504))
(define-constant ERR_INVALID_TEMPERATURE (err u505))
(define-constant CRYOGENIC_TEMPERATURE u77) ;; -196C in Kelvin offset
(define-constant MIN_PRESERVATION_COST u200000) ;; $200k minimum
(define-constant MAX_STORAGE_CAPACITY u1000)
(define-constant VIABILITY_THRESHOLD u9500) ;; 95% minimum viability

;; Data Variables
(define-data-var total-preservations uint u0)
(define-data-var total-facilities uint u0)
(define-data-var active-storage-units uint u0)
(define-data-var system-temperature uint CRYOGENIC_TEMPERATURE)
(define-data-var preservation-active bool true)

;; Data Maps - Preservation Clients
(define-map preservation-clients
  { client-id: uint }
  {
    client: principal,
    full-name: (string-ascii 100),
    age: uint,
    medical-condition: (string-ascii 200),
    preservation-type: (string-ascii 50),
    consent-verified: bool,
    family-contact: principal,
    preservation-cost: uint,
    insurance-coverage: uint,
    registration-time: uint,
    status: (string-ascii 30)
  }
)

;; Data Maps - Preservation Procedures
(define-map preservation-procedures
  { procedure-id: uint }
  {
    client-id: uint,
    facility-id: uint,
    medical-team: (list 5 principal),
    perfusion-protocol: (string-ascii 100),
    cryoprotectant-type: (string-ascii 50),
    cooling-rate: uint,
    final-temperature: uint,
    procedure-duration: uint,
    cellular-viability: uint,
    ice-crystal-formation: uint,
    preservation-quality: uint,
    completion-time: uint,
    procedure-success: bool
  }
)

;; Data Maps - Storage Facilities
(define-map storage-facilities
  { facility-id: uint }
  {
    operator: principal,
    facility-name: (string-ascii 100),
    location: (string-ascii 100),
    storage-capacity: uint,
    current-occupancy: uint,
    temperature-stability: uint,
    backup-systems: uint,
    security-level: uint,
    certification-status: (string-ascii 30),
    operational-since: uint,
    facility-active: bool
  }
)

;; Data Maps - Storage Units
(define-map storage-units
  { unit-id: uint }
  {
    facility-id: uint,
    client-id: uint,
    unit-type: (string-ascii 50),
    current-temperature: uint,
    pressure-level: uint,
    monitoring-frequency: uint,
    last-maintenance: uint,
    emergency-contacts: (list 3 principal),
    insurance-policy: (string-ascii 100),
    storage-start-time: uint,
    unit-status: (string-ascii 20)
  }
)

;; Data Maps - Quality Monitoring
(define-map quality-metrics
  { metric-id: uint }
  {
    unit-id: uint,
    measurement-time: uint,
    temperature-reading: uint,
    pressure-reading: uint,
    vibration-level: uint,
    humidity-level: uint,
    power-status: bool,
    backup-status: bool,
    alert-level: uint,
    technician: principal
  }
)

;; Public Functions - Client Registration
(define-public (register-preservation-client 
  (full-name (string-ascii 100))
  (age uint)
  (medical-condition (string-ascii 200))
  (preservation-type (string-ascii 50))
  (family-contact principal)
)
  (let
    (
      (client-id (+ (var-get total-preservations) u1))
    )
    (asserts! (>= age u18) ERR_INVALID_CLIENT)
    (asserts! (< age u150) ERR_INVALID_CLIENT)
    
    (map-set preservation-clients
      { client-id: client-id }
      {
        client: tx-sender,
        full-name: full-name,
        age: age,
        medical-condition: medical-condition,
        preservation-type: preservation-type,
        consent-verified: false,
        family-contact: family-contact,
        preservation-cost: MIN_PRESERVATION_COST,
        insurance-coverage: u0,
        registration-time: stacks-block-height,
        status: "registered"
      }
    )
    
    (var-set total-preservations client-id)
    (ok client-id)
  )
)

(define-public (initiate-preservation-procedure
  (client-id uint)
  (facility-id uint)
  (medical-team (list 5 principal))
  (perfusion-protocol (string-ascii 100))
)
  (let
    (
      (procedure-id (+ client-id (* facility-id u1000)))
      (client-data (unwrap! (map-get? preservation-clients { client-id: client-id }) ERR_INVALID_CLIENT))
      (facility-data (unwrap! (map-get? storage-facilities { facility-id: facility-id }) ERR_FACILITY_UNAVAILABLE))
    )
    (asserts! (or (is-eq tx-sender (get client client-data))
                  (is-eq tx-sender (get family-contact client-data))) ERR_NOT_AUTHORIZED)
    (asserts! (get consent-verified client-data) ERR_NOT_AUTHORIZED)
    (asserts! (get facility-active facility-data) ERR_FACILITY_UNAVAILABLE)
    
    (let
      (
        (viability-score (calculate-preservation-viability client-id facility-id))
      )
      (asserts! (>= viability-score VIABILITY_THRESHOLD) ERR_PRESERVATION_FAILED)
      
      (map-set preservation-procedures
        { procedure-id: procedure-id }
        {
          client-id: client-id,
          facility-id: facility-id,
          medical-team: medical-team,
          perfusion-protocol: perfusion-protocol,
          cryoprotectant-type: "DMSO-glycerol",
          cooling-rate: u1, ;; 1 degree per minute
          final-temperature: CRYOGENIC_TEMPERATURE,
          procedure-duration: u480, ;; 8 hours
          cellular-viability: viability-score,
          ice-crystal-formation: u50, ;; 0.5%
          preservation-quality: u9600, ;; 96%
          completion-time: (+ stacks-block-height u480),
          procedure-success: true
        }
      )
      
      ;; Update client status
      (map-set preservation-clients
        { client-id: client-id }
        (merge client-data { status: "in-procedure" })
      )
      
      (ok procedure-id)
    )
  )
)

(define-public (setup-storage-unit
  (client-id uint)
  (facility-id uint)
  (unit-type (string-ascii 50))
  (emergency-contacts (list 3 principal))
)
  (let
    (
      (unit-id (+ client-id (* facility-id u10000)))
      (client-data (unwrap! (map-get? preservation-clients { client-id: client-id }) ERR_INVALID_CLIENT))
    )
    (asserts! (or (is-eq tx-sender (get client client-data))
                  (is-eq tx-sender (get family-contact client-data))) ERR_NOT_AUTHORIZED)
    
    (map-set storage-units
      { unit-id: unit-id }
      {
        facility-id: facility-id,
        client-id: client-id,
        unit-type: unit-type,
        current-temperature: CRYOGENIC_TEMPERATURE,
        pressure-level: u101325, ;; 1 atm
        monitoring-frequency: u1440, ;; Daily monitoring
        last-maintenance: stacks-block-height,
        emergency-contacts: emergency-contacts,
        insurance-policy: "comprehensive-coverage",
        storage-start-time: stacks-block-height,
        unit-status: "active"
      }
    )
    
    ;; Update facility occupancy
    (let
      (
        (facility-data (unwrap-panic (map-get? storage-facilities { facility-id: facility-id })))
      )
      (map-set storage-facilities
        { facility-id: facility-id }
        (merge facility-data {
          current-occupancy: (+ (get current-occupancy facility-data) u1)
        })
      )
    )
    
    (var-set active-storage-units (+ (var-get active-storage-units) u1))
    (ok unit-id)
  )
)

(define-public (monitor-preservation-quality
  (unit-id uint)
  (temperature-reading uint)
  (pressure-reading uint)
)
  (let
    (
      (metric-id (+ unit-id stacks-block-height))
      (unit-data (unwrap! (map-get? storage-units { unit-id: unit-id }) ERR_INVALID_CLIENT))
    )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER)
                  (is-some (index-of (get emergency-contacts unit-data) tx-sender))) ERR_NOT_AUTHORIZED)
    
    (let
      (
        (temp-deviation (if (> temperature-reading CRYOGENIC_TEMPERATURE)
                          (- temperature-reading CRYOGENIC_TEMPERATURE)
                          (- CRYOGENIC_TEMPERATURE temperature-reading)))
        (alert-level (if (> temp-deviation u5) u3 (if (> temp-deviation u2) u2 u1)))
      )
      
      (map-set quality-metrics
        { metric-id: metric-id }
        {
          unit-id: unit-id,
          measurement-time: stacks-block-height,
          temperature-reading: temperature-reading,
          pressure-reading: pressure-reading,
          vibration-level: u10, ;; Low vibration
          humidity-level: u5, ;; 5% humidity
          power-status: true,
          backup-status: true,
          alert-level: alert-level,
          technician: tx-sender
        }
      )
      
      (if (> alert-level u2)
        (begin
          (map-set storage-units
            { unit-id: unit-id }
            (merge unit-data { unit-status: "alert" })
          )
          (ok { alert: true, level: alert-level })
        )
        (ok { alert: false, level: alert-level })
      )
    )
  )
)

;; Read-Only Functions
(define-read-only (get-preservation-client (client-id uint))
  (map-get? preservation-clients { client-id: client-id })
)

(define-read-only (get-preservation-procedure (procedure-id uint))
  (map-get? preservation-procedures { procedure-id: procedure-id })
)

(define-read-only (get-storage-unit (unit-id uint))
  (map-get? storage-units { unit-id: unit-id })
)

(define-read-only (get-quality-metrics (metric-id uint))
  (map-get? quality-metrics { metric-id: metric-id })
)

(define-read-only (get-system-statistics)
  {
    total-preservations: (var-get total-preservations),
    total-facilities: (var-get total-facilities),
    active-storage-units: (var-get active-storage-units),
    system-temperature: (var-get system-temperature),
    preservation-active: (var-get preservation-active)
  }
)

;; Private Functions
(define-private (calculate-preservation-viability (client-id uint) (facility-id uint))
  (let
    (
      (client-data (unwrap-panic (map-get? preservation-clients { client-id: client-id })))
      (facility-data (unwrap-panic (map-get? storage-facilities { facility-id: facility-id })))
      (age-factor (if (< (get age client-data) u70) u9800 u9500))
      (facility-factor (get temperature-stability facility-data))
    )
    (/ (+ age-factor facility-factor) u2)
  )
)

