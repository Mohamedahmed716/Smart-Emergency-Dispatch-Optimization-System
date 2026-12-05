DROP TRIGGER IF EXISTS trg_assignments_before_insert;
-- END_STATEMENT
CREATE TRIGGER trg_assignments_before_insert
BEFORE INSERT ON assignments
FOR EACH ROW
BEGIN
    DECLARE v_inc_status VARCHAR(20);
    DECLARE v_op_status VARCHAR(20);

    SELECT status INTO v_inc_status FROM incidents WHERE id = NEW.incident_id;
    IF v_inc_status IS NULL OR v_inc_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Incident must be pending before assignment';
    END IF;

    SELECT status INTO v_op_status FROM operators WHERE user_id = NEW.operator_id;
    IF v_op_status IS NULL OR v_op_status <> 'available' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Operator must be available before assignment';
    END IF;
END;
-- END_STATEMENT
DROP TRIGGER IF EXISTS trg_assignments_before_update;
-- END_STATEMENT
CREATE TRIGGER trg_assignments_before_update
BEFORE UPDATE ON assignments
FOR EACH ROW
BEGIN
    IF OLD.status = 'resolved' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Resolved assignments cannot be modified';
    END IF;

    IF OLD.status = 'assigned' AND NEW.status NOT IN ('assigned', 'arrived') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Assignment must be marked arrived before resolved';
    END IF;

    IF OLD.status = 'arrived' AND NEW.status NOT IN ('arrived', 'resolved') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid assignment status transition from arrived';
    END IF;
END;
-- END_STATEMENT
DROP TRIGGER IF EXISTS trg_operators_before_update;
-- END_STATEMENT
CREATE TRIGGER trg_operators_before_update
BEFORE UPDATE ON operators
FOR EACH ROW
BEGIN
    IF OLD.status = 'busy' AND NEW.status = 'off_duty' THEN
        IF EXISTS (
            SELECT 1 FROM assignments
            WHERE operator_id = NEW.user_id
              AND status IN ('assigned', 'arrived')
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot go off_duty while operator has an active assignment';
        END IF;
    END IF;
END;
-- END_STATEMENT
