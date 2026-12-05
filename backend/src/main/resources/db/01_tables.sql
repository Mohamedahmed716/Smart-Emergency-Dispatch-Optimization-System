CREATE TABLE  IF NOT EXISTS users (
    user_id       BIGINT PRIMARY KEY AUTO_INCREMENT,
    full_name     VARCHAR(150) NOT NULL,
    email         VARCHAR(255) UNIQUE,
    phone         VARCHAR(30) UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role          ENUM('citizen', 'operator', 'admin') NOT NULL,
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE   IF NOT EXISTS incidents  (
    incident_id BIGINT NOT NULL AUTO_INCREMENT,
    citizen_id  BIGINT NOT NULL,
    description TEXT NOT NULL,
    severity    TINYINT UNSIGNED NOT NULL,
    lat         DECIMAL(9,6) NOT NULL,
    lng         DECIMAL(9,6) NOT NULL,
    reported_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (incident_id),
    CONSTRAINT fk_incidents_citizen
        FOREIGN KEY (citizen_id) REFERENCES users (user_id),
    CONSTRAINT chk_incidents_severity CHECK (severity BETWEEN 1 AND 5),
    CONSTRAINT chk_incidents_lat CHECK (lat >= -90 AND lat <= 90),
    CONSTRAINT chk_incidents_lng CHECK (lng >= -180 AND lng <= 180),
    INDEX idx_incidents_citizen (citizen_id, reported_at DESC),
    INDEX idx_incidents_severity (severity, reported_at)
);

CREATE TABLE  IF NOT EXISTS operators (
    operator_id BIGINT PRIMARY KEY,
    badge_code  VARCHAR(50) NOT NULL,
    duty_status ENUM('off_duty', 'available', 'on_mission') NOT NULL DEFAULT 'off_duty',
    current_lat DECIMAL(9,6) NULL,
    current_lng DECIMAL(9,6) NULL,
    CONSTRAINT fk_operators_user
        FOREIGN KEY (operator_id) REFERENCES users (user_id) ON DELETE CASCADE,
    CONSTRAINT chk_operators_lat CHECK (current_lat IS NULL OR (current_lat >= -90 AND current_lat <= 90)),
    CONSTRAINT chk_operators_lng CHECK (current_lng IS NULL OR (current_lng >= -180 AND current_lng <= 180)),
    INDEX idx_operators_duty_status (duty_status, operator_id)
);

CREATE TABLE  IF NOT EXISTS assignments (
    assignment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    incident_id   BIGINT NOT NULL,
    operator_id   BIGINT NOT NULL,
    assigned_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    arrived_at    TIMESTAMP NULL,
    resolved_at   TIMESTAMP NULL,
    status ENUM('assigned', 'arrived', 'resolved') GENERATED ALWAYS AS (
        CASE
            WHEN resolved_at IS NOT NULL THEN 'resolved'
            WHEN arrived_at  IS NOT NULL THEN 'arrived'
            ELSE 'assigned'
        END
    ) STORED,
    CONSTRAINT fk_assignments_operator
        FOREIGN KEY (operator_id) REFERENCES operators (operator_id),
    CONSTRAINT fk_assignments_incident
        FOREIGN KEY (incident_id) REFERENCES incidents (incident_id),
    CONSTRAINT chk_assignments_times CHECK (
        (arrived_at IS NULL OR arrived_at >= assigned_at)
        AND (resolved_at IS NULL OR arrived_at IS NOT NULL)
        AND (resolved_at IS NULL OR resolved_at >= arrived_at)
    ),
    UNIQUE INDEX uq_one_active_per_operator (
        (IF(resolved_at IS NULL, operator_id, NULL))
    ),
    UNIQUE INDEX uq_one_active_per_incident (
        (IF(resolved_at IS NULL, incident_id, NULL))
    ),
    INDEX idx_assignments_operator_status (operator_id, status, assigned_at DESC),
    INDEX idx_assignments_incident (incident_id, status)
);