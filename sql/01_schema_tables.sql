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
