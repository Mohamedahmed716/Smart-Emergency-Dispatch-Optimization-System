CREATE TABLE IF NOT EXISTS users (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    email VARCHAR(190) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role ENUM('citizen', 'operator', 'admin') NOT NULL,
    created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS operators (
    user_id BIGINT PRIMARY KEY,
    status ENUM('off_duty', 'available', 'busy') NOT NULL DEFAULT 'off_duty',
    latitude DECIMAL(10, 7) NULL,
    longitude DECIMAL(10, 7) NULL,
    updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
    CONSTRAINT fk_operators_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT chk_operators_lat CHECK (latitude IS NULL OR (latitude >= -90 AND latitude <= 90)),
    CONSTRAINT chk_operators_lng CHECK (longitude IS NULL OR (longitude >= -180 AND longitude <= 180)),
    INDEX idx_operators_status (status, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS incidents (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    citizen_id BIGINT NOT NULL,
    latitude DECIMAL(10, 7) NOT NULL,
    longitude DECIMAL(10, 7) NOT NULL,
    severity TINYINT NOT NULL,
    description VARCHAR(500) NOT NULL,
    status ENUM('pending', 'assigned', 'arrived', 'resolved') NOT NULL DEFAULT 'pending',
    created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    assigned_at DATETIME(3) NULL,
    arrived_at DATETIME(3) NULL,
    resolved_at DATETIME(3) NULL,
    CONSTRAINT fk_incidents_citizen FOREIGN KEY (citizen_id) REFERENCES users(id),
    CONSTRAINT chk_incidents_severity CHECK (severity BETWEEN 1 AND 5),
    CONSTRAINT chk_incidents_lat CHECK (latitude >= -90 AND latitude <= 90),
    CONSTRAINT chk_incidents_lng CHECK (longitude >= -180 AND longitude <= 180),
    INDEX idx_incidents_status_created (status, created_at, id),
    INDEX idx_incidents_citizen (citizen_id, created_at DESC),
    INDEX idx_incidents_severity_status (severity, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS assignments (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    incident_id BIGINT NOT NULL,
    operator_id BIGINT NOT NULL,
    status ENUM('assigned', 'arrived', 'resolved') NOT NULL DEFAULT 'assigned',
    assigned_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    arrived_at DATETIME(3) NULL,
    resolved_at DATETIME(3) NULL,
    active_operator_id BIGINT GENERATED ALWAYS AS (IF(status IN ('assigned', 'arrived'), operator_id, NULL)) STORED,
    active_incident_id BIGINT GENERATED ALWAYS AS (IF(status IN ('assigned', 'arrived'), incident_id, NULL)) STORED,
    CONSTRAINT fk_assignments_incident FOREIGN KEY (incident_id) REFERENCES incidents(id),
    CONSTRAINT fk_assignments_operator FOREIGN KEY (operator_id) REFERENCES operators(user_id),
    UNIQUE KEY uq_active_operator (active_operator_id),
    UNIQUE KEY uq_active_incident (active_incident_id),
    INDEX idx_assignments_operator_status (operator_id, status, assigned_at DESC),
    INDEX idx_assignments_incident (incident_id, status),
    INDEX idx_assignments_status (status, assigned_at DESC)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
