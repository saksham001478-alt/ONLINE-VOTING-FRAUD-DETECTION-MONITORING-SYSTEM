-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/04_stored_programs.sql
-- Description: Phase 4 Applied Stored Programs (2 Cursors, 2 Procedures,
--              2 Functions, 2 Triggers) for MySQL 8.0+
-- Author: Saksham Baghla (Roll No. 2510993269) | Chitkara University
-- ============================================================================

USE OnlineVote;

DELIMITER $$

-- ============================================================================
-- 1. CURSOR PROGRAM 1: Process Open Fraud Alerts
-- Loops through every OPEN fraud alert and creates an ALERT_QUEUED audit entry.
-- ============================================================================
DROP PROCEDURE IF EXISTS cur_process_open_alerts$$
CREATE PROCEDURE cur_process_open_alerts(OUT p_processed INT)
BEGIN
    DECLARE v_alert_id INT;
    DECLARE v_done BOOLEAN DEFAULT FALSE;

    DECLARE alert_cursor CURSOR FOR
        SELECT Alert_ID
        FROM Fraud_Alert
        WHERE Alert_Status = 'OPEN'
        ORDER BY Alert_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_done = TRUE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_processed = 0;
    START TRANSACTION;

    OPEN alert_cursor;

    alert_loop: LOOP
        FETCH alert_cursor INTO v_alert_id;
        IF v_done THEN
            LEAVE alert_loop;
        END IF;

        INSERT INTO Audit_Log
            (Admin_ID, Vote_ID, Alert_ID, Event_Type, Event_Details, Event_Timestamp)
        VALUES
            (NULL, NULL, v_alert_id, 'ALERT_QUEUED',
             CONCAT('Open alert ', v_alert_id, ' included in the review queue.'),
             CURRENT_TIMESTAMP);

        SET p_processed = p_processed + 1;
    END LOOP;

    CLOSE alert_cursor;
    COMMIT;
END$$

-- ============================================================================
-- 2. CURSOR PROGRAM 2: Generate Alert Counts for Active Fraud Rules
-- Iterates over all active Fraud_Rule records and builds a summary report.
-- ============================================================================
DROP PROCEDURE IF EXISTS cur_active_rule_alert_summary$$
CREATE PROCEDURE cur_active_rule_alert_summary(OUT p_summary LONGTEXT)
BEGIN
    DECLARE v_rule_id INT;
    DECLARE v_rule_name VARCHAR(100);
    DECLARE v_alert_count INT DEFAULT 0;
    DECLARE v_done BOOLEAN DEFAULT FALSE;

    DECLARE rule_cursor CURSOR FOR
        SELECT Rule_ID, Rule_Name
        FROM Fraud_Rule
        WHERE Is_Active = TRUE
        ORDER BY Rule_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_done = TRUE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        SET p_summary = 'Summary generation failed.';
        RESIGNAL;
    END;

    SET p_summary = '';

    OPEN rule_cursor;

    rule_loop: LOOP
        FETCH rule_cursor INTO v_rule_id, v_rule_name;
        IF v_done THEN
            LEAVE rule_loop;
        END IF;

        SELECT COUNT(*)
        INTO v_alert_count
        FROM Fraud_Alert
        WHERE Rule_ID = v_rule_id;

        SET p_summary = CONCAT(
            p_summary,
            IF(p_summary = '', '', CHAR(10)),
            'Rule ', v_rule_id, ' - ', v_rule_name,
            ': ', v_alert_count, ' alert(s)'
        );
    END LOOP;

    CLOSE rule_cursor;
END$$

-- ============================================================================
-- 3. STORED PROCEDURE 1: Create Investigations for Unassigned Open Alerts
-- Assigns all unassigned OPEN alerts to an authorized investigator/super_admin.
-- ============================================================================
DROP PROCEDURE IF EXISTS sp_create_missing_investigations$$
CREATE PROCEDURE sp_create_missing_investigations(
    IN p_admin_id INT,
    OUT p_created INT
)
BEGIN
    DECLARE v_alert_id INT;
    DECLARE v_done BOOLEAN DEFAULT FALSE;

    DECLARE pending_cursor CURSOR FOR
        SELECT fa.Alert_ID
        FROM Fraud_Alert AS fa
        LEFT JOIN Investigation AS i
            ON i.Alert_ID = fa.Alert_ID
        WHERE fa.Alert_Status = 'OPEN'
          AND i.Investigation_ID IS NULL
        ORDER BY fa.Alert_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_done = TRUE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF NOT EXISTS (
        SELECT 1
        FROM Admin
        WHERE Admin_ID = p_admin_id
          AND Admin_Role IN ('SUPER_ADMIN', 'INVESTIGATOR')
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Admin ID is invalid or lacks investigator permission.';
    END IF;

    SET p_created = 0;
    START TRANSACTION;

    OPEN pending_cursor;

    pending_loop: LOOP
        FETCH pending_cursor INTO v_alert_id;
        IF v_done THEN
            LEAVE pending_loop;
        END IF;

        INSERT INTO Investigation
            (Alert_ID, Admin_ID, Investigation_Status, Resolution, Opened_At)
        VALUES
            (v_alert_id, p_admin_id, 'OPEN',
             'Investigation created automatically for an open alert.',
             CURRENT_TIMESTAMP);

        UPDATE Fraud_Alert
        SET Alert_Status = 'UNDER_REVIEW'
        WHERE Alert_ID = v_alert_id;

        SET p_created = p_created + 1;
    END LOOP;

    CLOSE pending_cursor;
    COMMIT;
END$$

-- ============================================================================
-- 4. STORED PROCEDURE 2: Resolve an Investigation
-- Closes an investigation, updates the linked alert to RESOLVED, and logs audit.
-- ============================================================================
DROP PROCEDURE IF EXISTS sp_resolve_investigation$$
CREATE PROCEDURE sp_resolve_investigation(
    IN p_investigation_id INT,
    IN p_admin_id INT,
    IN p_resolution TEXT,
    OUT p_message VARCHAR(150)
)
BEGIN
    DECLARE v_alert_id INT DEFAULT NULL;
    DECLARE v_status VARCHAR(20) DEFAULT NULL;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_alert_id = NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_resolution IS NULL OR CHAR_LENGTH(TRIM(p_resolution)) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Resolution details cannot be empty.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM Admin
        WHERE Admin_ID = p_admin_id
          AND Admin_Role IN ('SUPER_ADMIN', 'INVESTIGATOR')
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Admin ID is invalid or lacks investigator permission.';
    END IF;

    START TRANSACTION;

    SELECT Alert_ID, Investigation_Status
    INTO v_alert_id, v_status
    FROM Investigation
    WHERE Investigation_ID = p_investigation_id
    FOR UPDATE;

    IF v_alert_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Investigation ID does not exist.';
    END IF;

    IF v_status = 'CLOSED' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'This investigation is already closed.';
    END IF;

    UPDATE Investigation
    SET Investigation_Status = 'CLOSED',
        Resolution = p_resolution,
        Closed_At = CURRENT_TIMESTAMP
    WHERE Investigation_ID = p_investigation_id;

    UPDATE Fraud_Alert
    SET Alert_Status = 'RESOLVED'
    WHERE Alert_ID = v_alert_id;

    INSERT INTO Audit_Log
        (Admin_ID, Vote_ID, Alert_ID, Event_Type, Event_Details, Event_Timestamp)
    SELECT
        p_admin_id,
        fa.Vote_ID,
        v_alert_id,
        'INVESTIGATION_RESOLVED',
        CONCAT('Investigation ', p_investigation_id, ' resolved: ', p_resolution),
        CURRENT_TIMESTAMP
    FROM Fraud_Alert AS fa
    WHERE fa.Alert_ID = v_alert_id;

    COMMIT;
    SET p_message = 'Investigation and alert successfully resolved.';
END$$

-- ============================================================================
-- 5. FUNCTION 1: Count Votes Received by a Candidate
-- Returns total CAST votes for a given candidate in a specified election.
-- ============================================================================
DROP FUNCTION IF EXISTS fn_candidate_vote_count$$
CREATE FUNCTION fn_candidate_vote_count(
    p_candidate_id INT,
    p_election_id INT
)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_total INT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_total = 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        RETURN 0;

    SELECT COUNT(*)
    INTO v_total
    FROM Vote
    WHERE Candidate_ID = p_candidate_id
      AND Election_ID = p_election_id
      AND Vote_Status = 'CAST';

    RETURN v_total;
END$$

-- ============================================================================
-- 6. FUNCTION 2: Check Voter Eligibility for an Election
-- Returns 1 if voter is ACTIVE and has ELIGIBLE participation in the election.
-- ============================================================================
DROP FUNCTION IF EXISTS fn_is_voter_eligible$$
CREATE FUNCTION fn_is_voter_eligible(
    p_voter_id INT,
    p_election_id INT
)
RETURNS TINYINT
READS SQL DATA
BEGIN
    DECLARE v_eligible TINYINT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_eligible = 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        RETURN 0;

    SELECT EXISTS (
        SELECT 1
        FROM Voter AS v
        INNER JOIN Participation AS p
            ON p.Voter_ID = v.Voter_ID
        WHERE v.Voter_ID = p_voter_id
          AND p.Election_ID = p_election_id
          AND v.Voter_Status = 'ACTIVE'
          AND p.Eligibility_Status = 'ELIGIBLE'
    )
    INTO v_eligible;

    RETURN v_eligible;
END$$

-- ============================================================================
-- 7. TRIGGER 1: Validate a Vote Before Insertion
-- Enforces cross-table integrity rules before accepting a vote row:
--   a) Election exists, is ACTIVE, and Vote_Timestamp is within voting window
--   b) Candidate belongs to the same election
--   c) Voter account is ACTIVE
--   d) Voter has an ELIGIBLE participation record for that election
--   e) Verification_Event is VERIFIED and belongs to the same voter
--   f) Device_Session is OPEN and belongs to the same voter
-- ============================================================================
DROP TRIGGER IF EXISTS trg_before_vote_insert$$
CREATE TRIGGER trg_before_vote_insert
BEFORE INSERT ON Vote
FOR EACH ROW
BEGIN
    DECLARE v_election_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_start DATETIME DEFAULT NULL;
    DECLARE v_end DATETIME DEFAULT NULL;
    DECLARE v_candidate_election INT DEFAULT NULL;
    DECLARE v_voter_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_eligibility VARCHAR(20) DEFAULT NULL;
    DECLARE v_verification_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_verification_voter INT DEFAULT NULL;
    DECLARE v_session_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_session_voter INT DEFAULT NULL;

    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

    -- 1. Check Election status and window
    SELECT Election_Status, Election_Start, Election_End
    INTO v_election_status, v_start, v_end
    FROM Election
    WHERE Election_ID = NEW.Election_ID;

    IF v_election_status IS NULL
       OR v_election_status <> 'ACTIVE'
       OR NEW.Vote_Timestamp < v_start
       OR NEW.Vote_Timestamp > v_end THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Voting is not open for this election.';
    END IF;

    -- 2. Check Candidate belongs to this Election
    SELECT Election_ID
    INTO v_candidate_election
    FROM Candidate
    WHERE Candidate_ID = NEW.Candidate_ID;

    IF v_candidate_election IS NULL OR v_candidate_election <> NEW.Election_ID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Selected candidate does not belong to this election.';
    END IF;

    -- 3. Check Voter account status
    SELECT Voter_Status
    INTO v_voter_status
    FROM Voter
    WHERE Voter_ID = NEW.Voter_ID;

    IF v_voter_status IS NULL OR v_voter_status <> 'ACTIVE' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Voter account is not active.';
    END IF;

    -- 4. Check Participation eligibility
    SELECT Eligibility_Status
    INTO v_eligibility
    FROM Participation
    WHERE Voter_ID = NEW.Voter_ID
      AND Election_ID = NEW.Election_ID;

    IF v_eligibility IS NULL OR v_eligibility <> 'ELIGIBLE' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Voter is not eligible for this election.';
    END IF;

    -- 5. Check Identity Verification status & ownership
    SELECT Verification_Status, Voter_ID
    INTO v_verification_status, v_verification_voter
    FROM Verification_Event
    WHERE Verification_ID = NEW.Verification_ID;

    IF v_verification_status IS NULL
       OR v_verification_status <> 'VERIFIED'
       OR v_verification_voter <> NEW.Voter_ID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A successful verification for this voter is required.';
    END IF;

    -- 6. Check Device Session status & ownership
    SELECT Session_Status, Voter_ID
    INTO v_session_status, v_session_voter
    FROM Device_Session
    WHERE Session_ID = NEW.Session_ID;

    IF v_session_status IS NULL
       OR v_session_status <> 'OPEN'
       OR v_session_voter <> NEW.Voter_ID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'An open device session belonging to this voter is required.';
    END IF;
END$$

-- ============================================================================
-- 8. TRIGGER 2: Audit Every New Vote Automatically
-- Inserts an Audit_Log entry whenever a vote is recorded (without ballot choice).
-- ============================================================================
DROP TRIGGER IF EXISTS trg_after_vote_insert_audit$$
CREATE TRIGGER trg_after_vote_insert_audit
AFTER INSERT ON Vote
FOR EACH ROW
BEGIN
    INSERT INTO Audit_Log
        (Admin_ID, Vote_ID, Alert_ID, Event_Type, Event_Details, Event_Timestamp)
    VALUES
        (NULL, NEW.Vote_ID, NULL, 'VOTE_RECORD_CREATED',
         CONCAT('Vote record ', NEW.Vote_ID,
                ' was inserted for election ', NEW.Election_ID,
                '. Voter ID: ', NEW.Voter_ID, '.'),
         CURRENT_TIMESTAMP);
END$$

DELIMITER ;
