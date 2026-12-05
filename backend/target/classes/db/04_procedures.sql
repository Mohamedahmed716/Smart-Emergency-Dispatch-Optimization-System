DROP PROCEDURE IF EXISTS sp_dispatch_next;
-- END_STATEMENT
CREATE PROCEDURE sp_dispatch_next(
    OUT p_assignment_id BIGINT,
    OUT p_incident_id BIGINT,
    OUT p_operator_id BIGINT
)
BEGIN
    DECLARE v_cand_inc_id BIGINT DEFAULT NULL;
    DECLARE v_inc_id BIGINT DEFAULT NULL;
    DECLARE v_inc_lat DECIMAL(10, 7);
    DECLARE v_inc_lng DECIMAL(10, 7);
    DECLARE v_cand_op_id BIGINT DEFAULT NULL;
    DECLARE v_op_id BIGINT DEFAULT NULL;
    DECLARE v_inc_offset INT DEFAULT 0;
    DECLARE v_op_offset INT DEFAULT 0;
    DECLARE v_done_inc BOOLEAN DEFAULT FALSE;
    DECLARE v_done_op BOOLEAN DEFAULT FALSE;

    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_assignment_id = NULL;
        SET p_incident_id = NULL;
        SET p_operator_id = NULL;
    END;

    SET p_assignment_id = NULL;
    SET p_incident_id = NULL;
    SET p_operator_id = NULL;

    START TRANSACTION;

    inc_loop: WHILE NOT v_done_inc AND v_inc_offset < 500 DO
        SET v_cand_inc_id = NULL;
        SELECT id
          INTO v_cand_inc_id
          FROM incidents
         WHERE status = 'pending'
         ORDER BY (severity * 10.0 + (TIMESTAMPDIFF(SECOND, created_at, NOW(3)) / 60.0) * 2.0) DESC,
                  created_at ASC,
                  id ASC
         LIMIT 1 OFFSET v_inc_offset;

        IF v_cand_inc_id IS NULL THEN
            SET v_done_inc = TRUE;
        ELSE
            SET v_inc_id = NULL;
            SELECT id, latitude, longitude
              INTO v_inc_id, v_inc_lat, v_inc_lng
              FROM incidents
             WHERE id = v_cand_inc_id
               AND status = 'pending'
             FOR UPDATE SKIP LOCKED;

            IF v_inc_id IS NOT NULL THEN
                SET v_done_inc = TRUE;
            ELSE
                SET v_inc_offset = v_inc_offset + 1;
            END IF;
        END IF;
    END WHILE inc_loop;

    IF v_inc_id IS NULL THEN
        COMMIT;
    ELSE
        op_loop: WHILE NOT v_done_op AND v_op_offset < 500 DO
            SET v_cand_op_id = NULL;
            SELECT user_id
              INTO v_cand_op_id
              FROM operators
             WHERE status = 'available'
               AND latitude IS NOT NULL
               AND longitude IS NOT NULL
             ORDER BY ST_Distance_Sphere(POINT(longitude, latitude), POINT(v_inc_lng, v_inc_lat)) ASC,
                      user_id ASC
             LIMIT 1 OFFSET v_op_offset;

            IF v_cand_op_id IS NULL THEN
                SET v_done_op = TRUE;
            ELSE
                SET v_op_id = NULL;
                SELECT user_id
                  INTO v_op_id
                  FROM operators
                 WHERE user_id = v_cand_op_id
                   AND status = 'available'
                 FOR UPDATE SKIP LOCKED;

                IF v_op_id IS NOT NULL THEN
                    SET v_done_op = TRUE;
                ELSE
                    SET v_op_offset = v_op_offset + 1;
                END IF;
            END IF;
        END WHILE op_loop;

        IF v_op_id IS NULL THEN
            ROLLBACK;
        ELSE
            INSERT INTO assignments (incident_id, operator_id, status, assigned_at)
            VALUES (v_inc_id, v_op_id, 'assigned', NOW(3));

            SET p_assignment_id = LAST_INSERT_ID();
            SET p_incident_id = v_inc_id;
            SET p_operator_id = v_op_id;

            UPDATE incidents
               SET status = 'assigned',
                   assigned_at = NOW(3)
             WHERE id = v_inc_id;

            UPDATE operators
               SET status = 'busy',
                   updated_at = NOW(3)
             WHERE user_id = v_op_id;

            COMMIT;
        END IF;
    END IF;
END;
-- END_STATEMENT
