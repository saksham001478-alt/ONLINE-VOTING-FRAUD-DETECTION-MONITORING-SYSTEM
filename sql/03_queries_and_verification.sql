-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/03_queries_and_verification.sql
-- Description: Phase 3 Verification Queries, Analytical Joins & Constraint Tests
-- Author: Saksham Baghla (Roll No. 2510993269) | Chitkara University
-- ============================================================================

USE OnlineVote;

-- 1. Display all 12 tables in OnlineVote
SHOW TABLES;

-- 2. Inspect core table structures
DESC Voter;
DESC Vote;
DESC Fraud_Alert;
DESC Investigation;

-- 3. Display all registered voters
SELECT Voter_ID, Voter_Name, Email, Phone, Age, Voter_Status, Registration_Date
FROM Voter;

-- 4. Votes with voter, candidate, party, and election names
-- (Note: For administrative verification in academic demo; production ballot views anonymize Voter_Name)
SELECT
    V.Vote_ID,
    VT.Voter_Name,
    C.Candidate_Name,
    C.Party,
    E.Election_Name,
    V.Vote_Status,
    V.Vote_Timestamp
FROM Vote AS V
INNER JOIN Voter AS VT ON V.Voter_ID = VT.Voter_ID
INNER JOIN Candidate AS C ON V.Candidate_ID = C.Candidate_ID
INNER JOIN Election AS E ON V.Election_ID = E.Election_ID
ORDER BY V.Vote_ID;

-- 5. Fraud alerts with associated voter, session/verification context, and rule details
SELECT
    FA.Alert_ID,
    COALESCE(VT_VE.Voter_Name, VT_DS.Voter_Name, VT_VO.Voter_Name) AS Voter_Name,
    FR.Rule_Name,
    FA.Severity,
    FA.Risk_Score,
    FA.Alert_Status,
    FA.Description,
    FA.Alert_Time
FROM Fraud_Alert AS FA
INNER JOIN Fraud_Rule AS FR ON FA.Rule_ID = FR.Rule_ID
LEFT JOIN Verification_Event AS VE ON FA.Verification_ID = VE.Verification_ID
LEFT JOIN Voter AS VT_VE ON VE.Voter_ID = VT_VE.Voter_ID
LEFT JOIN Device_Session AS DS ON FA.Session_ID = DS.Session_ID
LEFT JOIN Voter AS VT_DS ON DS.Voter_ID = VT_DS.Voter_ID
LEFT JOIN Vote AS VO ON FA.Vote_ID = VO.Vote_ID
LEFT JOIN Voter AS VT_VO ON VO.Voter_ID = VT_VO.Voter_ID
ORDER BY FA.Alert_ID;

-- 6. Investigation details with assigned investigator and alert severity
SELECT
    I.Investigation_ID,
    FA.Alert_ID,
    FA.Severity,
    FA.Alert_Status,
    A.Admin_Name AS Investigator_Name,
    A.Admin_Role,
    I.Investigation_Status,
    I.Resolution,
    I.Opened_At,
    I.Closed_At
FROM Investigation AS I
INNER JOIN Fraud_Alert AS FA ON I.Alert_ID = FA.Alert_ID
INNER JOIN Admin AS A ON I.Admin_ID = A.Admin_ID
ORDER BY I.Investigation_ID;

-- 7. Device sessions with voter details and shared-device monitoring
SELECT
    V.Voter_Name,
    D.Session_ID,
    D.Device_ID,
    D.IP_Address,
    D.Session_Status,
    D.Login_Time
FROM Device_Session AS D
INNER JOIN Voter AS V ON D.Voter_ID = V.Voter_ID
ORDER BY D.Login_Time DESC;

-- 8. Detect shared devices used by more than one distinct voter account
SELECT
    D.Device_ID,
    COUNT(DISTINCT D.Voter_ID) AS Distinct_Voters,
    GROUP_CONCAT(DISTINCT V.Voter_Name ORDER BY V.Voter_Name SEPARATOR ', ') AS Voters_On_Device
FROM Device_Session AS D
INNER JOIN Voter AS V ON D.Voter_ID = V.Voter_ID
GROUP BY D.Device_ID
HAVING COUNT(DISTINCT D.Voter_ID) > 1;

-- 9. Vote count per candidate per election
SELECT
    E.Election_Name,
    C.Candidate_ID,
    C.Candidate_Name,
    C.Party,
    COUNT(V.Vote_ID) AS Total_Votes
FROM Candidate AS C
INNER JOIN Election AS E ON C.Election_ID = E.Election_ID
LEFT JOIN Vote AS V
    ON C.Candidate_ID = V.Candidate_ID
    AND V.Vote_Status = 'CAST'
GROUP BY E.Election_Name, C.Candidate_ID, C.Candidate_Name, C.Party
ORDER BY E.Election_Name, Total_Votes DESC;

-- 10. Audit log trail with administrator names (system triggers have Admin_ID = NULL)
SELECT
    L.Audit_Log_ID,
    COALESCE(A.Admin_Name, 'SYSTEM_TRIGGER') AS Actor,
    L.Event_Type,
    L.Vote_ID,
    L.Alert_ID,
    L.Event_Details,
    L.Event_Timestamp
FROM Audit_Log AS L
LEFT JOIN Admin AS A ON L.Admin_ID = A.Admin_ID
ORDER BY L.Audit_Log_ID;

-- ============================================================================
-- CONSTRAINT TESTING (Expected Failures - Uncomment one at a time to test)
-- ============================================================================

-- Test A: Duplicate voter email (Expected: Duplicate entry error on Email UNIQUE)
-- INSERT INTO Voter (Voter_Name, Email, Age) VALUES ('Test User', 'rahul@gmail.com', 20);

-- Test B: Underage voter (Expected: Check constraint 'chk_voter_age' is violated)
-- INSERT INTO Voter (Voter_Name, Email, Age) VALUES ('Minor User', 'minor@gmail.com', 16);

-- Test C: Duplicate vote by same voter in same election (Expected: Duplicate entry on uq_one_vote_per_election)
-- INSERT INTO Vote (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID)
-- VALUES (1, 1, 102, 1001, 2001);

-- Test D: Invalid foreign key reference (Expected: Foreign key constraint fails for Voter_ID 999)
-- INSERT INTO Participation (Voter_ID, Election_ID, Eligibility_Status)
-- VALUES (999, 1, 'ELIGIBLE');
