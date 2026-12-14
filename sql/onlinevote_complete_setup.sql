-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/onlinevote_complete_setup.sql
-- Description: All-in-One Master Setup (12 BCNF Tables + Sample Data + 8 Stored Programs)
-- Author: Saksham Baghla (Roll No. 2510993269) | Chitkara University
-- ============================================================================

-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/01_schema_tables.sql
-- Description: Normalized (BCNF) 12-Table Relational Schema for MySQL 8.0+
-- Author: Saksham Baghla (Roll No. 2510993269) | Chitkara University
-- ============================================================================

DROP DATABASE IF EXISTS OnlineVote;
CREATE DATABASE OnlineVote
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE OnlineVote;

-- ============================================================================
-- 1. Voter
-- Stores registered voter profile, age constraint, and account status.
-- Candidate Keys: Voter_ID (PK), Email (UNIQUE)
-- ============================================================================
CREATE TABLE Voter (
    Voter_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_Name VARCHAR(100) NOT NULL,
    Email VARCHAR(100) NOT NULL UNIQUE,
    Phone VARCHAR(15),
    Age INT NOT NULL,
    Password_Hash VARCHAR(255) NOT NULL DEFAULT '$2b$12$placeholderHashedPasswordOnly',
    Voter_Status ENUM('ACTIVE', 'INACTIVE', 'SUSPENDED') NOT NULL DEFAULT 'ACTIVE',
    Registration_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_voter_age CHECK (Age >= 18)
);

-- ============================================================================
-- 2. Election
-- Defines each election, its configured voting window, and operational status.
-- Candidate Key: Election_ID (PK)
-- ============================================================================
CREATE TABLE Election (
    Election_ID INT PRIMARY KEY AUTO_INCREMENT,
    Election_Name VARCHAR(150) NOT NULL,
    Election_Type VARCHAR(60) NOT NULL DEFAULT 'General',
    Election_Start DATETIME NOT NULL,
    Election_End DATETIME NOT NULL,
    Election_Status ENUM('SCHEDULED', 'UPCOMING', 'ACTIVE', 'CLOSED') NOT NULL DEFAULT 'SCHEDULED',
    CONSTRAINT chk_election_window CHECK (Election_End > Election_Start)
);

-- ============================================================================
-- 3. Candidate
-- Stores candidates contesting in an election.
-- Candidate Key: Candidate_ID (PK)
-- UNIQUE(Candidate_ID, Election_ID) supports composite FK from Vote.
-- ============================================================================
CREATE TABLE Candidate (
    Candidate_ID INT PRIMARY KEY AUTO_INCREMENT,
    Candidate_Name VARCHAR(100) NOT NULL,
    Party VARCHAR(100),
    Symbol VARCHAR(80),
    Election_ID INT NOT NULL,
    CONSTRAINT uq_candidate_election UNIQUE (Candidate_ID, Election_ID),
    CONSTRAINT fk_candidate_election
        FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ============================================================================
-- 4. Participation
-- Tracks voter registration and eligibility status for each election.
-- Candidate Keys: Participation_ID (PK), (Voter_ID, Election_ID) (UNIQUE)
-- ============================================================================
CREATE TABLE Participation (
    Participation_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Election_ID INT NOT NULL,
    Eligibility_Status ENUM('ELIGIBLE', 'INELIGIBLE', 'PENDING', 'SUSPENDED') NOT NULL DEFAULT 'ELIGIBLE',
    Registered_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_voter_election_participation UNIQUE (Voter_ID, Election_ID),
    CONSTRAINT fk_participation_voter
        FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_participation_election
        FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ============================================================================
-- 5. Device_Session
-- Captures authenticated voter login sessions and device/network metadata.
-- Candidate Key: Session_ID (PK)
-- ============================================================================
CREATE TABLE Device_Session (
    Session_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Device_ID VARCHAR(100) NOT NULL,
    IP_Address VARCHAR(45) NOT NULL,
    Browser_Info VARCHAR(255),
    Login_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Logout_Time DATETIME NULL,
    Session_Status ENUM('OPEN', 'CLOSED', 'EXPIRED', 'BLOCKED') NOT NULL DEFAULT 'OPEN',
    CONSTRAINT chk_session_times CHECK (Logout_Time IS NULL OR Logout_Time >= Login_Time),
    CONSTRAINT uq_session_voter UNIQUE (Session_ID, Voter_ID),
    CONSTRAINT fk_session_voter
        FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ============================================================================
-- 6. Verification_Event
-- Records identity/authentication verification checks (OTP, Biometric, etc.).
-- Candidate Key: Verification_ID (PK)
-- ============================================================================
CREATE TABLE Verification_Event (
    Verification_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Session_ID INT NULL,
    Verification_Type VARCHAR(50) NOT NULL,
    Verification_Status ENUM('VERIFIED', 'FAILED', 'REVIEW') NOT NULL,
    Risk_Score DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    Verification_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_verification_risk CHECK (Risk_Score BETWEEN 0 AND 100),
    CONSTRAINT uq_verification_voter UNIQUE (Verification_ID, Voter_ID),
    CONSTRAINT fk_verification_voter
        FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_verification_session
        FOREIGN KEY (Session_ID) REFERENCES Device_Session(Session_ID)
        ON UPDATE CASCADE ON DELETE SET NULL
);

-- ============================================================================
-- 7. Vote
-- Core voting transaction table.
-- Enforces one-person-one-vote via UNIQUE(Voter_ID, Election_ID) and
-- cross-entity consistency via composite foreign keys + triggers.
-- Candidate Keys: Vote_ID (PK), (Voter_ID, Election_ID) (UNIQUE)
-- ============================================================================
CREATE TABLE Vote (
    Vote_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Election_ID INT NOT NULL,
    Candidate_ID INT NOT NULL,
    Session_ID INT NOT NULL,
    Verification_ID INT NOT NULL,
    Vote_Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Vote_Status ENUM('CAST', 'FLAGGED', 'INVALIDATED') NOT NULL DEFAULT 'CAST',
    CONSTRAINT uq_one_vote_per_election UNIQUE (Voter_ID, Election_ID),
    CONSTRAINT fk_vote_voter
        FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_vote_election
        FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_vote_candidate_election
        FOREIGN KEY (Candidate_ID, Election_ID) REFERENCES Candidate(Candidate_ID, Election_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_vote_session_voter
        FOREIGN KEY (Session_ID, Voter_ID) REFERENCES Device_Session(Session_ID, Voter_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_vote_verification_voter
        FOREIGN KEY (Verification_ID, Voter_ID) REFERENCES Verification_Event(Verification_ID, Voter_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ============================================================================
-- 8. Fraud_Rule
-- Configurable fraud detection rules and thresholds.
-- Candidate Keys: Rule_ID (PK), Rule_Name (UNIQUE)
-- ============================================================================
CREATE TABLE Fraud_Rule (
    Rule_ID INT PRIMARY KEY AUTO_INCREMENT,
    Rule_Name VARCHAR(100) NOT NULL UNIQUE,
    Rule_Description VARCHAR(255) NOT NULL,
    Threshold_Value DECIMAL(10,2) DEFAULT 1.00,
    Severity ENUM('LOW', 'MEDIUM', 'HIGH', 'CRITICAL') NOT NULL DEFAULT 'MEDIUM',
    Is_Active BOOLEAN NOT NULL DEFAULT TRUE
);

-- ============================================================================
-- 9. Fraud_Alert
-- Records suspicious events flagged by fraud rules for human review.
-- References the triggering rule and monitored verification/vote/session context.
-- Candidate Key: Alert_ID (PK)
-- ============================================================================
CREATE TABLE Fraud_Alert (
    Alert_ID INT PRIMARY KEY AUTO_INCREMENT,
    Verification_ID INT NULL,
    Vote_ID INT NULL,
    Session_ID INT NULL,
    Rule_ID INT NOT NULL,
    Alert_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Risk_Score DECIMAL(5,2) NOT NULL DEFAULT 50.00,
    Severity ENUM('LOW', 'MEDIUM', 'HIGH', 'CRITICAL') NOT NULL DEFAULT 'MEDIUM',
    Alert_Status ENUM('OPEN', 'UNDER_REVIEW', 'RESOLVED', 'CONFIRMED', 'DISMISSED') NOT NULL DEFAULT 'OPEN',
    Description VARCHAR(255),
    CONSTRAINT chk_alert_risk CHECK (Risk_Score BETWEEN 0 AND 100),
    CONSTRAINT chk_alert_target CHECK (
        Verification_ID IS NOT NULL OR Vote_ID IS NOT NULL OR Session_ID IS NOT NULL
    ),
    CONSTRAINT fk_alert_verification
        FOREIGN KEY (Verification_ID) REFERENCES Verification_Event(Verification_ID),
    CONSTRAINT fk_alert_vote
        FOREIGN KEY (Vote_ID) REFERENCES Vote(Vote_ID),
    CONSTRAINT fk_alert_session
        FOREIGN KEY (Session_ID) REFERENCES Device_Session(Session_ID),
    CONSTRAINT fk_alert_rule
        FOREIGN KEY (Rule_ID) REFERENCES Fraud_Rule(Rule_ID)
);

-- ============================================================================
-- 10. Admin
-- Authorized election administrators, fraud investigators, and auditors.
-- Candidate Keys: Admin_ID (PK), Admin_Email (UNIQUE)
-- ============================================================================
CREATE TABLE Admin (
    Admin_ID INT PRIMARY KEY AUTO_INCREMENT,
    Admin_Name VARCHAR(100) NOT NULL,
    Admin_Email VARCHAR(100) NOT NULL UNIQUE,
    Admin_Role ENUM('SUPER_ADMIN', 'INVESTIGATOR', 'AUDITOR', 'ELECTION_OFFICER') NOT NULL DEFAULT 'INVESTIGATOR',
    Created_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- 11. Investigation
-- Tracks human review and final decision on a Fraud_Alert (1:0..1 with Alert).
-- Candidate Keys: Investigation_ID (PK), Alert_ID (UNIQUE)
-- ============================================================================
CREATE TABLE Investigation (
    Investigation_ID INT PRIMARY KEY AUTO_INCREMENT,
    Alert_ID INT NOT NULL UNIQUE,
    Admin_ID INT NOT NULL,
    Investigation_Status ENUM('OPEN', 'UNDER_REVIEW', 'CLOSED') NOT NULL DEFAULT 'OPEN',
    Resolution TEXT,
    Opened_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Closed_At DATETIME NULL,
    CONSTRAINT chk_investigation_closed_time CHECK (Closed_At IS NULL OR Closed_At >= Opened_At),
    CONSTRAINT fk_investigation_alert
        FOREIGN KEY (Alert_ID) REFERENCES Fraud_Alert(Alert_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_investigation_admin
        FOREIGN KEY (Admin_ID) REFERENCES Admin(Admin_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ============================================================================
-- 12. Audit_Log
-- Append-oriented accountability trail for administrative and system events.
-- Note: Ballot choices (Candidate_ID) are intentionally omitted for voter privacy.
-- Candidate Key: Audit_Log_ID (PK)
-- ============================================================================
CREATE TABLE Audit_Log (
    Audit_Log_ID INT PRIMARY KEY AUTO_INCREMENT,
    Admin_ID INT NULL,
    Vote_ID INT NULL,
    Alert_ID INT NULL,
    Event_Type VARCHAR(80) NOT NULL,
    Event_Details TEXT NOT NULL,
    Event_Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_audit_admin
        FOREIGN KEY (Admin_ID) REFERENCES Admin(Admin_ID)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_audit_vote
        FOREIGN KEY (Vote_ID) REFERENCES Vote(Vote_ID)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_audit_alert
        FOREIGN KEY (Alert_ID) REFERENCES Fraud_Alert(Alert_ID)
        ON UPDATE CASCADE ON DELETE SET NULL
);

-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/02_sample_data.sql
-- Description: Sample Data Population for All 12 Normalized Tables
-- Author: Saksham Baghla (Roll No. 2510993269) | Chitkara University
-- ============================================================================

USE OnlineVote;

-- 1. Voters
INSERT INTO Voter (Voter_ID, Voter_Name, Email, Phone, Age, Password_Hash, Voter_Status) VALUES
(1, 'Rahul Sharma', 'rahul@gmail.com', '9876543210', 21, '$2b$12$eImiTXuWVxfM37uY4JANjQ.hash1', 'ACTIVE'),
(2, 'Aman Verma', 'aman@gmail.com', '9876543211', 22, '$2b$12$eImiTXuWVxfM37uY4JANjQ.hash2', 'ACTIVE'),
(3, 'Karan Singh', 'karan@gmail.com', '9876543212', 20, '$2b$12$eImiTXuWVxfM37uY4JANjQ.hash3', 'ACTIVE'),
(4, 'Priya Nair', 'priya.nair@gmail.com', '9876543213', 23, '$2b$12$eImiTXuWVxfM37uY4JANjQ.hash4', 'ACTIVE'),
(5, 'Neha Gupta', 'neha.gupta@gmail.com', '9876543214', 19, '$2b$12$eImiTXuWVxfM37uY4JANjQ.hash5', 'SUSPENDED');

-- 2. Elections
-- Election 1 is ACTIVE with an open window so live vote trigger demos always succeed.
-- Election 2 is SCHEDULED for upcoming election testing.
INSERT INTO Election (Election_ID, Election_Name, Election_Type, Election_Start, Election_End, Election_Status) VALUES
(1, 'College Student Council Election 2026', 'Student Council', DATE_SUB(NOW(), INTERVAL 2 DAY), DATE_ADD(NOW(), INTERVAL 5 DAY), 'ACTIVE'),
(2, 'Annual Department Representative Poll 2027', 'Department Poll', DATE_ADD(NOW(), INTERVAL 15 DAY), DATE_ADD(NOW(), INTERVAL 20 DAY), 'SCHEDULED');

-- 3. Candidates
INSERT INTO Candidate (Candidate_ID, Candidate_Name, Party, Symbol, Election_ID) VALUES
(101, 'Rohit Kumar', 'Unity Party', 'Torch', 1),
(102, 'Arjun Mehta', 'Progress Party', 'Book', 1),
(103, 'Sneha Kapoor', 'Student Voice Front', 'Star', 1),
(201, 'Vikram Joshi', 'Tech Alliance', 'Gear', 2);

-- 4. Participation
INSERT INTO Participation (Participation_ID, Voter_ID, Election_ID, Eligibility_Status) VALUES
(1, 1, 1, 'ELIGIBLE'),
(2, 2, 1, 'ELIGIBLE'),
(3, 3, 1, 'ELIGIBLE'),
(4, 4, 1, 'ELIGIBLE'),
(5, 5, 1, 'INELIGIBLE'),
(6, 1, 2, 'ELIGIBLE');

-- 5. Device Sessions
INSERT INTO Device_Session (Session_ID, Voter_ID, Device_ID, IP_Address, Browser_Info, Login_Time, Logout_Time, Session_Status) VALUES
(1001, 1, 'DEVICE-101', '192.168.1.10', 'Chrome 130 / Windows 11', DATE_SUB(NOW(), INTERVAL 3 HOUR), NULL, 'OPEN'),
(1002, 2, 'DEVICE-102', '192.168.1.11', 'Firefox 132 / Ubuntu', DATE_SUB(NOW(), INTERVAL 2 HOUR), NULL, 'OPEN'),
(1003, 3, 'DEVICE-103', '192.168.1.12', 'Edge 130 / Windows 11', DATE_SUB(NOW(), INTERVAL 2 HOUR), NULL, 'OPEN'),
(1004, 4, 'DEVICE-101', '192.168.1.10', 'Chrome 130 / Windows 11', DATE_SUB(NOW(), INTERVAL 1 HOUR), NULL, 'OPEN'),
(1005, 5, 'DEVICE-999', '10.0.0.99', 'Unknown Bot Client', DATE_SUB(NOW(), INTERVAL 1 HOUR), DATE_SUB(NOW(), INTERVAL 30 MINUTE), 'BLOCKED');

-- 6. Verification Events
INSERT INTO Verification_Event (Verification_ID, Voter_ID, Session_ID, Verification_Type, Verification_Status, Risk_Score, Verification_Time) VALUES
(2001, 1, 1001, 'OTP', 'VERIFIED', 5.00, DATE_SUB(NOW(), INTERVAL 170 MINUTE)),
(2002, 2, 1002, 'OTP', 'FAILED', 72.50, DATE_SUB(NOW(), INTERVAL 115 MINUTE)),
(2003, 2, 1002, 'OTP', 'FAILED', 85.00, DATE_SUB(NOW(), INTERVAL 110 MINUTE)),
(2004, 3, 1003, 'Biometric', 'VERIFIED', 8.00, DATE_SUB(NOW(), INTERVAL 100 MINUTE)),
(2005, 4, 1004, 'OTP', 'VERIFIED', 35.00, DATE_SUB(NOW(), INTERVAL 50 MINUTE));

-- 7. Votes
-- Voters 1 and 3 have already cast valid votes in Election 1.
-- Voter 4 is verified with an open session and ready for Phase 4 trigger demo!
INSERT INTO Vote (Vote_ID, Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status) VALUES
(3001, 1, 1, 101, 1001, 2001, DATE_SUB(NOW(), INTERVAL 165 MINUTE), 'CAST'),
(3002, 3, 1, 102, 1003, 2004, DATE_SUB(NOW(), INTERVAL 95 MINUTE), 'CAST');

-- 8. Fraud Rules
INSERT INTO Fraud_Rule (Rule_ID, Rule_Name, Rule_Description, Threshold_Value, Severity, Is_Active) VALUES
(5001, 'Repeated Failed OTP', 'Flags accounts with consecutive failed OTP verification attempts', 2.00, 'HIGH', TRUE),
(5002, 'Shared Device Reuse', 'Flags multiple voter accounts authenticating from the same Device_ID', 2.00, 'MEDIUM', TRUE),
(5003, 'Blocked Bot Session', 'Flags sessions matching automated or blocked user agents', 1.00, 'CRITICAL', TRUE),
(5004, 'Legacy Geo-IP Mismatch', 'Deprecated regional IP heuristic rule', 1.00, 'LOW', FALSE);

-- 9. Fraud Alerts
-- Alert 6001: Assigned to an existing investigation (UNDER_REVIEW)
-- Alerts 6002 & 6003: Unassigned OPEN alerts ready for Phase 4 cursor & procedure demos
INSERT INTO Fraud_Alert (Alert_ID, Verification_ID, Vote_ID, Session_ID, Rule_ID, Alert_Time, Risk_Score, Severity, Alert_Status, Description) VALUES
(6001, 2002, NULL, 1002, 5001, DATE_SUB(NOW(), INTERVAL 114 MINUTE), 78.00, 'HIGH', 'UNDER_REVIEW', 'Initial failed OTP attempt on Session 1002'),
(6002, 2003, NULL, 1002, 5001, DATE_SUB(NOW(), INTERVAL 109 MINUTE), 88.50, 'HIGH', 'OPEN', 'Repeated failed OTP threshold exceeded by Voter 2'),
(6003, NULL, NULL, 1004, 5002, DATE_SUB(NOW(), INTERVAL 45 MINUTE), 55.00, 'MEDIUM', 'OPEN', 'DEVICE-101 reused across Voter 1 and Voter 4'),
(6004, NULL, NULL, 1005, 5003, DATE_SUB(NOW(), INTERVAL 40 MINUTE), 96.00, 'CRITICAL', 'OPEN', 'Suspicious bot client blocked on Session 1005');

-- 10. Admins
INSERT INTO Admin (Admin_ID, Admin_Name, Admin_Email, Admin_Role) VALUES
(7001, 'Admin One', 'admin.one@onlinevote.edu.in', 'SUPER_ADMIN'),
(7002, 'Ananya Rao', 'ananya.investigator@onlinevote.edu.in', 'INVESTIGATOR'),
(7003, 'Rajesh Menon', 'rajesh.auditor@onlinevote.edu.in', 'AUDITOR');

-- 11. Investigations
INSERT INTO Investigation (Investigation_ID, Alert_ID, Admin_ID, Investigation_Status, Resolution, Opened_At, Closed_At) VALUES
(8001, 6001, 7002, 'OPEN', 'Reviewing OTP failure logs for Voter 2.', DATE_SUB(NOW(), INTERVAL 90 MINUTE), NULL);

-- 12. Audit Logs
INSERT INTO Audit_Log (Audit_Log_ID, Admin_ID, Vote_ID, Alert_ID, Event_Type, Event_Details) VALUES
(9001, 7001, NULL, NULL, 'ELECTION_ACTIVATED', 'Election 1 (College Student Council Election 2026) marked ACTIVE.'),
(9002, NULL, 3001, NULL, 'VOTE_RECORD_CREATED', 'Vote record 3001 was inserted for election 1. Voter ID: 1.'),
(9003, NULL, 3002, NULL, 'VOTE_RECORD_CREATED', 'Vote record 3002 was inserted for election 1. Voter ID: 3.'),
(9004, 7002, NULL, 6001, 'INVESTIGATION_OPENED', 'Investigator 7002 opened review for Fraud Alert 6001.');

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
