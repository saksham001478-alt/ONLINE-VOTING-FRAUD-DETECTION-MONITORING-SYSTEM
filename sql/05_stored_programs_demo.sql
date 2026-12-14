-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/05_stored_programs_demo.sql
-- Description: Execution & Demonstration of Phase 4 Cursors, Procedures,
--              Functions, and Triggers
-- Author: Saksham Baghla (Roll No. 2510993269) | Chitkara University
-- ============================================================================

USE OnlineVote;

-- ============================================================================
-- DEMO 1: Cursor Program 1 - Queue all OPEN Fraud Alerts into Audit_Log
-- ============================================================================
CALL cur_process_open_alerts(@processed_alerts);
SELECT @processed_alerts AS alerts_processed;

SELECT Audit_Log_ID, Alert_ID, Event_Type, Event_Details, Event_Timestamp
FROM Audit_Log
WHERE Event_Type = 'ALERT_QUEUED'
ORDER BY Audit_Log_ID DESC;

-- ============================================================================
-- DEMO 2: Cursor Program 2 - Generate Active Fraud Rule Alert Summary
-- ============================================================================
CALL cur_active_rule_alert_summary(@rule_summary);
SELECT @rule_summary AS active_rule_alert_summary;

-- ============================================================================
-- DEMO 3: Stored Procedure 1 - Create Investigations for Unassigned Open Alerts
-- Assign unassigned OPEN alerts (6002, 6003, 6004) to Investigator 7002
-- ============================================================================
CALL sp_create_missing_investigations(7002, @created_count);
SELECT @created_count AS investigations_created;

SELECT Investigation_ID, Alert_ID, Admin_ID, Investigation_Status, Resolution, Opened_At
FROM Investigation
ORDER BY Investigation_ID;

-- ============================================================================
-- DEMO 4: Stored Procedure 2 - Resolve an Investigation
-- Resolve Investigation 8001 using Investigator 7002
-- ============================================================================
CALL sp_resolve_investigation(
    8001,
    7002,
    'Reviewed OTP failure logs; user later contacted helpdesk. No malicious activity confirmed.',
    @resolve_message
);
SELECT @resolve_message AS resolution_result;

SELECT Investigation_ID, Alert_ID, Investigation_Status, Resolution, Closed_At
FROM Investigation
WHERE Investigation_ID = 8001;

SELECT Alert_ID, Alert_Status
FROM Fraud_Alert
WHERE Alert_ID = 6001;

-- ============================================================================
-- DEMO 5: Function 1 - Count Votes Received by Candidates in Election 1
-- ============================================================================
SELECT fn_candidate_vote_count(101, 1) AS rohit_kumar_votes;

SELECT
    Candidate_ID,
    Candidate_Name,
    Party,
    fn_candidate_vote_count(Candidate_ID, Election_ID) AS Total_Votes
FROM Candidate
WHERE Election_ID = 1;

-- ============================================================================
-- DEMO 6: Function 2 - Check Voter Eligibility for Election 1
-- ============================================================================
SELECT
    Voter_ID,
    Voter_Name,
    Voter_Status,
    fn_is_voter_eligible(Voter_ID, 1) AS Is_Eligible_Election_1
FROM Voter;

-- ============================================================================
-- DEMO 7 & 8: Triggers 1 & 2 - Validate Vote Before Insert & Auto-Audit After Insert
-- Voter 4 (Priya Nair) is ACTIVE, ELIGIBLE in Election 1, has OPEN Session 1004,
-- and VERIFIED Verification_Event 2005, and has not voted yet.
-- ============================================================================
INSERT INTO Vote
    (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status)
VALUES
    (4, 1, 101, 1004, 2005, CURRENT_TIMESTAMP, 'CAST');

-- Verify updated vote count for Candidate 101 via Function 1
SELECT fn_candidate_vote_count(101, 1) AS updated_rohit_kumar_votes;

-- Verify Trigger 2 automatically inserted VOTE_RECORD_CREATED into Audit_Log
SELECT Audit_Log_ID, Vote_ID, Event_Type, Event_Details, Event_Timestamp
FROM Audit_Log
WHERE Event_Type = 'VOTE_RECORD_CREATED'
ORDER BY Audit_Log_ID DESC;

-- ============================================================================
-- NEGATIVE TRIGGER TESTS (Uncomment individually to observe SIGNAL SQLSTATE '45000')
-- ============================================================================

-- Invalid Case 1: Voting in a SCHEDULED (non-ACTIVE) election (Election 2)
-- INSERT INTO Vote (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status)
-- VALUES (1, 2, 201, 1001, 2001, CURRENT_TIMESTAMP, 'CAST');

-- Invalid Case 2: Voting with a FAILED verification event (Voter 2, Verification 2002)
-- INSERT INTO Vote (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status)
-- VALUES (2, 1, 101, 1002, 2002, CURRENT_TIMESTAMP, 'CAST');

-- Invalid Case 3: Suspended/Ineligible voter attempting to vote (Voter 5)
-- INSERT INTO Vote (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status)
-- VALUES (5, 1, 101, 1005, 2001, CURRENT_TIMESTAMP, 'CAST');
