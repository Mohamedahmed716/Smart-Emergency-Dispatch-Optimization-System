DROP PROCEDURE IF EXISTS sp_assign_next
-- END_STATEMENT

DROP PROCEDURE IF EXISTS sp_dispatch_next
-- END_STATEMENT

CREATE PROCEDURE sp_dispatch_next(
    OUT p_assignment_id BIGINT,
    OUT p_incident_id BIGINT,
    OUT p_operator_id BIGINT
)
BEGIN
    DECLARE v_inc BIGINT DEFAULT NULL;
    DECLARE v_op BIGINT DEFAULT NULL;
    DECLARE v_lat DECIMAL(10, 7) DEFAULT NULL;
    DECLARE v_lng DECIMAL(10, 7) DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_assignment_id = NULL;
    SET p_incident_id = NULL;
    SET p_operator_id = NULL;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;

    BEGIN
        DECLARE v_cand_inc BIGINT DEFAULT NULL;
        DECLARE v_done_inc BOOLEAN DEFAULT FALSE;
        DECLARE cur_incidents CURSOR FOR
            SELECT i.id
            FROM incidents i
            WHERE i.status = 'pending'
            ORDER BY (i.severity * 10.0 + (TIMESTAMPDIFF(SECOND, i.created_at, NOW(3)) / 60.0) * 2.0) DESC,
                     i.created_at ASC,
                     i.id ASC;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done_inc = TRUE;

        OPEN cur_incidents;
        inc_loop: LOOP
            FETCH cur_incidents INTO v_cand_inc;
            IF v_done_inc THEN
                LEAVE inc_loop;
            END IF;

            BEGIN
                DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_inc = NULL;
                SELECT id, latitude, longitude
                  INTO v_inc, v_lat, v_lng
                FROM incidents
                WHERE id = v_cand_inc
                  AND status = 'pending'
                FOR UPDATE SKIP LOCKED;
            END;

            IF v_inc IS NOT NULL THEN
                LEAVE inc_loop;
            END IF;
        END LOOP inc_loop;
        CLOSE cur_incidents;
    END;

    IF v_inc IS NOT NULL THEN
        BEGIN
            DECLARE v_cand_op BIGINT DEFAULT NULL;
            DECLARE v_done_op BOOLEAN DEFAULT FALSE;
            DECLARE cur_operators CURSOR FOR
                SELECT o.user_id
                FROM operators o
                WHERE o.status = 'available'
                  AND o.latitude IS NOT NULL
                  AND o.longitude IS NOT NULL
                ORDER BY ST_Distance_Sphere(POINT(o.longitude, o.latitude), POINT(v_lng, v_lat)) ASC,
                         o.user_id ASC;
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done_op = TRUE;

            OPEN cur_operators;
            op_loop: LOOP
                FETCH cur_operators INTO v_cand_op;
                IF v_done_op THEN
                    LEAVE op_loop;
                END IF;

                BEGIN
                    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_op = NULL;
                    SELECT user_id
                      INTO v_op
                    FROM operators
                    WHERE user_id = v_cand_op
                      AND status = 'available'
                      AND latitude IS NOT NULL
                      AND longitude IS NOT NULL
                    FOR UPDATE SKIP LOCKED;
                END;

                IF v_op IS NOT NULL THEN
                    LEAVE op_loop;
                END IF;
            END LOOP op_loop;
            CLOSE cur_operators;
        END;

        IF v_op IS NOT NULL THEN
            INSERT INTO assignments (incident_id, operator_id, status, assigned_at)
            VALUES (v_inc, v_op, 'assigned', NOW(3));

            SET p_assignment_id = LAST_INSERT_ID();

            UPDATE incidents
            SET status = 'assigned',
                assigned_at = NOW(3)
            WHERE id = v_inc;

            UPDATE operators
            SET status = 'busy',
                updated_at = NOW(3)
            WHERE user_id = v_op;

            SET p_incident_id = v_inc;
            SET p_operator_id = v_op;

            COMMIT;
        ELSE
            ROLLBACK;
        END IF;
    ELSE
        COMMIT;
    END IF;
END
-- END_STATEMENT
