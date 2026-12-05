-- ---------------------------------------------------------------------
-- 1) assignments BEFORE UPDATE
--    Rule: time order
--    
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_assignments_bu_order
-- END_STATEMENT

CREATE TRIGGER trg_assignments_bu_order
BEFORE UPDATE ON assignments
FOR EACH ROW
BEGIN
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

  IF NEW.incident_id <> OLD.incident_id OR NEW.operator_id <> OLD.operator_id THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Cannot reassign an existing assignment';
  END IF;
END
-- END_STATEMENT

-- ---------------------------------------------------------------------
-- 2) assignments BEFORE INSERT
--    Rule: only an 'available' operator can receive an assignment, and
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_assignments_bi_validate
-- END_STATEMENT

CREATE TRIGGER trg_assignments_bi_validate
BEFORE INSERT ON assignments
FOR EACH ROW
BEGIN
  DECLARE v_status VARCHAR(20) DEFAULT NULL;
  DECLARE v_taken  INT DEFAULT 0;

  SELECT duty_status INTO v_status
    FROM operators
   WHERE operator_id = NEW.operator_id;

  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Operator does not exist';
  END IF;

  IF v_status <> 'available' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Operator is not available';
  END IF;


END
-- END_STATEMENT

-- ---------------------------------------------------------------------
-- 3) operators BEFORE INSERT
--    Rule: only users with role = 'operator' can have an operators row.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_operators_bi_role
-- END_STATEMENT

CREATE TRIGGER trg_operators_bi_role
BEFORE INSERT ON operators
FOR EACH ROW
BEGIN
  DECLARE v_role VARCHAR(20) DEFAULT NULL;

  SELECT role INTO v_role
    FROM users
   WHERE user_id = NEW.operator_id;

  IF v_role IS NULL OR v_role <> 'operator' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'User must have role operator';
  END IF;
END
-- END_STATEMENT