-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/phases/phase2_er_schema.sql
-- Description: Phase 2 ER-to-Relational Schema Conversion (MySQL 8.0+)
-- Author: Saksham Baghla (Roll No. 2510993269) | Course: 24CSE0209 (3rd Sem)
-- ============================================================================

DROP DATABASE IF EXISTS OnlineVote_Phase2;
CREATE DATABASE OnlineVote_Phase2;
USE OnlineVote_Phase2;

CREATE TABLE Voter (
    Voter_ID BIGINT PRIMARY KEY,
    F_Name VARCHAR(60) NOT NULL,
    L_Name VARCHAR(60) NOT NULL,
    Email VARCHAR(254) NOT NULL UNIQUE,
    Phone VARCHAR(20),
    Date_of_Birth DATE NOT NULL,
    Eligibility_Status ENUM('ELIGIBLE','INELIGIBLE','SUSPENDED') NOT NULL DEFAULT 'INELIGIBLE',
    Registration_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE Election (
    Election_ID BIGINT PRIMARY KEY,
    Election_Name VARCHAR(150) NOT NULL,
    Election_Type VARCHAR(60) NOT NULL,
    Start_Time DATETIME NOT NULL,
    End_Time DATETIME NOT NULL,
    Election_Status ENUM('UPCOMING','OPEN','CLOSED') NOT NULL DEFAULT 'UPCOMING',
    CONSTRAINT chk_election_window CHECK (End_Time > Start_Time)
);

CREATE TABLE Candidate (
    Candidate_ID BIGINT PRIMARY KEY,
    Candidate_Name VARCHAR(150) NOT NULL,
    Party_Name VARCHAR(120),
    Symbol VARCHAR(80),
    Profile_Summary TEXT
);

CREATE TABLE Participation (
    Participation_ID BIGINT PRIMARY KEY,
    Election_ID BIGINT NOT NULL,
    Candidate_ID BIGINT NOT NULL,
    Nomination_Date DATE NOT NULL,
    Candidate_Status ENUM('ACTIVE','WITHDRAWN','DISQUALIFIED') NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT uq_participation_pair UNIQUE (Election_ID, Candidate_ID),
    CONSTRAINT fk_part_election FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID),
    CONSTRAINT fk_part_candidate FOREIGN KEY (Candidate_ID) REFERENCES Candidate(Candidate_ID)
);

CREATE TABLE Verification_Event (
    Verification_ID BIGINT PRIMARY KEY,
    Voter_ID BIGINT NOT NULL,
    Verification_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Method VARCHAR(40) NOT NULL,
    Result ENUM('PASSED','FAILED','REVIEW') NOT NULL,
    Risk_Score DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    CONSTRAINT chk_verification_risk CHECK (Risk_Score BETWEEN 0 AND 100),
    CONSTRAINT uq_verification_voter UNIQUE (Verification_ID, Voter_ID),
    CONSTRAINT fk_verification_voter FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
);

CREATE TABLE Device_Session (
    Session_ID BIGINT PRIMARY KEY,
    Voter_ID BIGINT NOT NULL,
    Device_ID VARCHAR(128) NOT NULL,
    IP_Address VARCHAR(45),
    Login_Time DATETIME NOT NULL,
    Logout_Time DATETIME NULL,
    Browser_Info VARCHAR(255),
    Session_Status ENUM('ACTIVE','EXPIRED','LOGGED_OUT','BLOCKED') NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT chk_session_times CHECK (Logout_Time IS NULL OR Logout_Time >= Login_Time),
    CONSTRAINT uq_session_voter UNIQUE (Session_ID, Voter_ID),
    CONSTRAINT fk_session_voter FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
);

CREATE TABLE Vote (
    Vote_ID BIGINT PRIMARY KEY,
    Voter_ID BIGINT NOT NULL,
    Election_ID BIGINT NOT NULL,
    Candidate_ID BIGINT NOT NULL,
    Verification_ID BIGINT NOT NULL,
    Session_ID BIGINT NOT NULL,
    Vote_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_one_vote UNIQUE (Voter_ID, Election_ID),
    CONSTRAINT fk_vote_voter FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID),
    CONSTRAINT fk_vote_participation FOREIGN KEY (Election_ID, Candidate_ID)
        REFERENCES Participation(Election_ID, Candidate_ID),
    CONSTRAINT fk_vote_verification FOREIGN KEY (Verification_ID, Voter_ID)
        REFERENCES Verification_Event(Verification_ID, Voter_ID),
    CONSTRAINT fk_vote_session FOREIGN KEY (Session_ID, Voter_ID)
        REFERENCES Device_Session(Session_ID, Voter_ID),
    CONSTRAINT fk_vote_election FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID)
);

CREATE TABLE Fraud_Rule (
    Rule_ID BIGINT PRIMARY KEY,
    Rule_Name VARCHAR(120) NOT NULL UNIQUE,
    Rule_Description TEXT NOT NULL,
    Threshold_Value DECIMAL(10,2),
    Severity ENUM('LOW','MEDIUM','HIGH','CRITICAL') NOT NULL,
    Rule_Status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE'
);

CREATE TABLE Fraud_Alert (
    Alert_ID BIGINT PRIMARY KEY,
    Vote_ID BIGINT NULL,
    Session_ID BIGINT NULL,
    Rule_ID BIGINT NOT NULL,
    Alert_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Risk_Score DECIMAL(5,2) NOT NULL,
    Alert_Status ENUM('OPEN','REVIEWED','CONFIRMED','DISMISSED') NOT NULL DEFAULT 'OPEN',
    Description TEXT NOT NULL,
    CONSTRAINT chk_alert_risk CHECK (Risk_Score BETWEEN 0 AND 100),
    CONSTRAINT chk_alert_one_event CHECK (
        (Vote_ID IS NOT NULL AND Session_ID IS NULL) OR
        (Vote_ID IS NULL AND Session_ID IS NOT NULL)
    ),
    CONSTRAINT fk_alert_vote FOREIGN KEY (Vote_ID) REFERENCES Vote(Vote_ID),
    CONSTRAINT fk_alert_session FOREIGN KEY (Session_ID) REFERENCES Device_Session(Session_ID),
    CONSTRAINT fk_alert_rule FOREIGN KEY (Rule_ID) REFERENCES Fraud_Rule(Rule_ID)
);

CREATE TABLE System_Actor (
    Actor_ID BIGINT PRIMARY KEY,
    Actor_Name VARCHAR(120) NOT NULL,
    Role ENUM('VOTER','ELECTION_OFFICER','FRAUD_ANALYST','AUDITOR','ADMIN') NOT NULL,
    Email VARCHAR(254) UNIQUE,
    Actor_Status ENUM('ACTIVE','INACTIVE','SUSPENDED') NOT NULL DEFAULT 'ACTIVE'
);

CREATE TABLE Investigation (
    Investigation_ID BIGINT PRIMARY KEY,
    Alert_ID BIGINT NOT NULL UNIQUE,
    Analyst_ID BIGINT NOT NULL,
    Review_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Decision ENUM('CONFIRMED','DISMISSED','INCONCLUSIVE') NOT NULL,
    Remarks TEXT NOT NULL,
    CONSTRAINT fk_investigation_alert FOREIGN KEY (Alert_ID) REFERENCES Fraud_Alert(Alert_ID),
    CONSTRAINT fk_investigation_analyst FOREIGN KEY (Analyst_ID) REFERENCES System_Actor(Actor_ID)
);

CREATE TABLE Audit_Log (
    Audit_ID BIGINT PRIMARY KEY,
    Actor_ID BIGINT NOT NULL,
    Action_Type VARCHAR(80) NOT NULL,
    Entity_Name VARCHAR(80) NOT NULL,
    Record_ID VARCHAR(80) NOT NULL,
    Action_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Result ENUM('SUCCESS','FAILURE') NOT NULL,
    CONSTRAINT fk_audit_actor FOREIGN KEY (Actor_ID) REFERENCES System_Actor(Actor_ID)
);
