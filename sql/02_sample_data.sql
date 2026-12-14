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
