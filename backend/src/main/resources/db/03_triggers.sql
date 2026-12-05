DROP TRIGGER IF EXISTS trg_assignments_bu_order
-- END_STATEMENT

DROP TRIGGER IF EXISTS trg_assignments_bi_validate
-- END_STATEMENT

DROP TRIGGER IF EXISTS trg_operators_bi_role
-- END_STATEMENT

DROP TRIGGER IF EXISTS trg_operators_bu_guard
-- END_STATEMENT

CREATE TRIGGER trg_assignments_bi_validate
BEFORE INSERT ON assignments
FOR EACH ROW
BEGIN
    DECLARE v_op_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_inc_status VARCHAR(20) DEFAULT NULL;

    SELECT status INTO v_op_status
    FROM operators
    WHERE user_id = NEW.operator_id;

    IF v_op_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operator does not exist';
    END IF;

    IF v_op_status <> 'available' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operator is not available';
    END IF;

    SELECT status INTO v_inc_status
    FROM incidents
    WHERE id = NEW.incident_id;

    IF v_inc_status IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Incident does not exist';
    END IF;

    IF v_inc_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Incident is not pending';
    END IF;
END
-- END_STATEMENT

CREATE TRIGGER trg_assignments_bu_order
BEFORE UPDATE ON assignments
FOR EACH ROW
BEGIN
    IF NEW.incident_id <> OLD.incident_id OR NEW.operator_id <> OLD.operator_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot reassign an existing assignment';
    END IF;

    IF OLD.status = 'resolved' AND NEW.status <> 'resolved' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot modify a resolved assignment';
    END IF;

    IF OLD.status = 'assigned' AND NEW.status = 'resolved' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Assignment must be marked arrived before resolving';
    END IF;

    IF OLD.status = 'arrived' AND NEW.status = 'assigned' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot revert arrived assignment to assigned';
    END IF;

    IF NEW.resolved_at IS NOT NULL AND NEW.arrived_at IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot resolve an assignment before arriving';
    END IF;

    IF NEW.arrived_at IS NOT NULL AND NEW.arrived_at < NEW.assigned_at THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'arrived_at cannot be earlier than assigned_at';
    END IF;

    IF NEW.resolved_at IS NOT NULL AND NEW.resolved_at < NEW.arrived_at THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'resolved_at cannot be earlier than arrived_at';
    END IF;
END
-- END_STATEMENT

CREATE TRIGGER trg_operators_bi_role
BEFORE INSERT ON operators
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20) DEFAULT NULL;

    SELECT role INTO v_role
    FROM users
    WHERE id = NEW.user_id;

    IF v_role IS NULL OR v_role <> 'operator' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'User must have role operator';
    END IF;
END
-- END_STATEMENT

CREATE TRIGGER trg_operators_bu_guard
BEFORE UPDATE ON operators
FOR EACH ROW
BEGIN
    DECLARE v_active_count INT DEFAULT 0;

    IF NEW.status <> OLD.status AND NEW.status IN ('off_duty', 'available') THEN
        SELECT COUNT(*) INTO v_active_count
        FROM assignments
        WHERE operator_id = NEW.user_id
          AND status IN ('assigned', 'arrived');

        IF v_active_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Cannot change status while operator has an active assignment';
        END IF;
    END IF;
END
-- END_STATEMENT
