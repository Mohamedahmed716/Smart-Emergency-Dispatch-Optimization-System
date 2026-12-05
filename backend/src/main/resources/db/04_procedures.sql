DROP PROCEDURE IF EXISTS sp_dispatch_next
-- END_STATEMENT

CREATE PROCEDURE sp_dispatch_next(
  OUT p_assignment_id BIGINT,
  OUT p_incident_id BIGINT,
  OUT p_operator_id BIGINT
)
BEGIN
  DECLARE v_inc BIGINT DEFAULT NULL;
  DECLARE v_op  BIGINT DEFAULT NULL;
  DECLARE v_assignment BIGINT DEFAULT NULL;
  DECLARE v_lat DECIMAL(9,6);
  DECLARE v_lng DECIMAL(9,6);

  -- tuning constants (justify these in the design notes)
  DECLARE c_severity_weight INT DEFAULT 10;   -- points per severity level
  DECLARE c_aging_rate      INT DEFAULT 10;   -- points per minute waiting

  DECLARE EXIT HANDLER FOR SQLEXCEPTION -- if any error happend rollback and send the error
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  SET p_assignment_id = NULL;
  SET p_incident_id = NULL;
  SET p_operator_id = NULL;

  SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
  START TRANSACTION;

  -- 1) highest effective priority among unassigned incidents, skipping rows other workers hold
  SELECT i.incident_id, i.lat, i.lng
    INTO v_inc, v_lat, v_lng
  FROM incidents i
  WHERE NOT EXISTS (SELECT 1 FROM assignments a WHERE a.incident_id = i.incident_id) -- if it not assighned yet
  ORDER BY (i.severity * c_severity_weight
            + TIMESTAMPDIFF(SECOND, i.reported_at, NOW()) / 60 * c_aging_rate) DESC, -- getdiffreance between time in second
           i.incident_id
  LIMIT 1
  FOR UPDATE SKIP LOCKED;  -- lock the choosed incident and if other one need this highest priority not give to him and make him to skip to the next one

  IF v_inc IS NOT NULL THEN
    SELECT operator_id INTO v_op
    FROM operators
    WHERE duty_status = 'available'
      AND current_lat IS NOT NULL
      AND current_lng IS NOT NULL
    ORDER BY ST_Distance_Sphere(POINT(current_lng, current_lat), POINT(v_lng, v_lat))
    LIMIT 1
    FOR UPDATE SKIP LOCKED;

    IF v_op IS NOT NULL THEN
      -- 2) nearest available operator, skipping operators another worker already locked
      INSERT INTO assignments (incident_id, operator_id, assigned_at)
      VALUES (v_inc, v_op, NOW());

      SET v_assignment = LAST_INSERT_ID();
      UPDATE operators SET duty_status = 'on_mission' WHERE operator_id = v_op;

      SET p_assignment_id = v_assignment;
      SET p_incident_id = v_inc;
      SET p_operator_id = v_op;
    END IF;
  END IF;

  COMMIT;
END
-- END_STATEMENT