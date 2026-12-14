-- ============================================================================
-- OnlineVote: Online Voting Fraud Detection and Monitoring System
-- File: sql/phases/phase3_bcnf_schema.sql
-- Description: Phase 3 BCNF Table Implementation, Sample Data & Verification
-- Author: Saksham Baghla (Roll No. 2510993269) | Batch: G15
-- ============================================================================

DROP DATABASE IF EXISTS OnlineVote_Phase3;
CREATE DATABASE OnlineVote_Phase3;
USE OnlineVote_Phase3;

CREATE TABLE Voter (
    Voter_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_Name VARCHAR(100) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    Phone VARCHAR(15),
    Age INT CHECK (Age >= 18)
);

CREATE TABLE Election (
    Election_ID INT PRIMARY KEY AUTO_INCREMENT,
    Election_Name VARCHAR(100) NOT NULL,
    Start_Date DATE NOT NULL,
    End_Date DATE NOT NULL,
    Status VARCHAR(20) DEFAULT 'Upcoming',
    CHECK (End_Date >= Start_Date)
);

CREATE TABLE Candidate (
    Candidate_ID INT PRIMARY KEY AUTO_INCREMENT,
    Candidate_Name VARCHAR(100) NOT NULL,
    Party VARCHAR(100),
    Election_ID INT NOT NULL,
    FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID)
);

CREATE TABLE Participation (
    Participation_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Election_ID INT NOT NULL,
    Participation_Status VARCHAR(30),
    UNIQUE (Voter_ID, Election_ID),
    FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID),
    FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID)
);

CREATE TABLE Device_Session (
    Session_ID INT PRIMARY KEY AUTO_INCREMENT,
    Device_ID VARCHAR(100) NOT NULL,
    IP_Address VARCHAR(45),
    Login_Time DATETIME DEFAULT CURRENT_TIMESTAMP,
    Voter_ID INT NOT NULL,
    FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID)
);

CREATE TABLE Verification_Event (
    Event_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Session_ID INT,
    Verification_Type VARCHAR(50),
    Verification_Status VARCHAR(30),
    FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID),
    FOREIGN KEY (Session_ID) REFERENCES Device_Session(Session_ID)
);

CREATE TABLE Vote (
    Vote_ID INT PRIMARY KEY AUTO_INCREMENT,
    Voter_ID INT NOT NULL,
    Election_ID INT NOT NULL,
    Candidate_ID INT NOT NULL,
    Vote_Time DATETIME DEFAULT CURRENT_TIMESTAMP,
    Vote_Status VARCHAR(20) DEFAULT 'Valid',
    UNIQUE (Voter_ID, Election_ID),
    FOREIGN KEY (Voter_ID) REFERENCES Voter(Voter_ID),
    FOREIGN KEY (Election_ID) REFERENCES Election(Election_ID),
    FOREIGN KEY (Candidate_ID) REFERENCES Candidate(Candidate_ID)
);

CREATE TABLE Fraud_Rule (
    Rule_ID INT PRIMARY KEY AUTO_INCREMENT,
    Rule_Name VARCHAR(100) NOT NULL,
    Rule_Description VARCHAR(255)
);

CREATE TABLE Fraud_Alert (
    Alert_ID INT PRIMARY KEY AUTO_INCREMENT,
    Event_ID INT NOT NULL,
    Rule_ID INT NOT NULL,
    Alert_Time DATETIME DEFAULT CURRENT_TIMESTAMP,
    Alert_Status VARCHAR(30) DEFAULT 'Pending',
    Severity VARCHAR(20),
    FOREIGN KEY (Event_ID) REFERENCES Verification_Event(Event_ID),
    FOREIGN KEY (Rule_ID) REFERENCES Fraud_Rule(Rule_ID)
);

CREATE TABLE Admin (
    Admin_ID INT PRIMARY KEY AUTO_INCREMENT,
    Admin_Name VARCHAR(100) NOT NULL,
    Admin_Email VARCHAR(100) UNIQUE NOT NULL
);

CREATE TABLE Investigation (
    Investigation_ID INT PRIMARY KEY AUTO_INCREMENT,
    Alert_ID INT NOT NULL,
    Investigator_Name VARCHAR(100),
    Investigation_Status VARCHAR(30) DEFAULT 'Open',
    FOREIGN KEY (Alert_ID) REFERENCES Fraud_Alert(Alert_ID)
);

CREATE TABLE Audit_Log (
    Log_ID INT PRIMARY KEY AUTO_INCREMENT,
    Admin_ID INT NOT NULL,
    Action VARCHAR(255) NOT NULL,
    Action_Time DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (Admin_ID) REFERENCES Admin(Admin_ID)
);

-- Sample Data Insertion
INSERT INTO Voter (Voter_Name, Email, Phone, Age) VALUES
('Rahul Sharma','rahul@gmail.com','9876543210',21),
('Aman Verma','aman@gmail.com','9876543211',22),
('Karan Singh','karan@gmail.com','9876543212',20);

INSERT INTO Election (Election_Name, Start_Date, End_Date, Status) VALUES
('College Election 2026','2026-11-20','2026-11-25','Upcoming');

INSERT INTO Candidate (Candidate_Name, Party, Election_ID) VALUES
('Rohit Kumar','Unity Party',1),
('Arjun Mehta','Progress Party',1);

INSERT INTO Participation (Voter_ID, Election_ID, Participation_Status) VALUES
(1,1,'Registered'),(2,1,'Registered'),(3,1,'Registered');

INSERT INTO Device_Session (Device_ID, IP_Address, Voter_ID) VALUES
('DEVICE101','192.168.1.10',1),
('DEVICE102','192.168.1.11',2),
('DEVICE103','192.168.1.12',3);

INSERT INTO Verification_Event (Voter_ID, Session_ID, Verification_Type, Verification_Status) VALUES
(1,1,'OTP','Successful'),
(2,2,'OTP','Failed'),
(3,3,'Biometric','Successful');

INSERT INTO Vote (Voter_ID, Election_ID, Candidate_ID, Vote_Status) VALUES
(1,1,1,'Valid'),(3,1,2,'Valid');

INSERT INTO Fraud_Rule (Rule_Name, Rule_Description) VALUES
('Failed OTP','Repeated failed OTP verification'),
('Multiple Devices','Suspicious device usage');

INSERT INTO Fraud_Alert (Event_ID, Rule_ID, Alert_Status, Severity) VALUES
(2,1,'Pending','High');

INSERT INTO Admin (Admin_Name, Admin_Email) VALUES
('Admin One','admin@gmail.com');

INSERT INTO Investigation (Alert_ID, Investigator_Name, Investigation_Status) VALUES
(1,'Admin One','Under Review');

INSERT INTO Audit_Log (Admin_ID, Action) VALUES
(1,'Reviewed suspicious voting activity');

-- Verification Queries
SELECT * FROM Voter;

SELECT V.Vote_ID, VT.Voter_Name, C.Candidate_Name, E.Election_Name, V.Vote_Status
FROM Vote V
JOIN Voter VT ON V.Voter_ID = VT.Voter_ID
JOIN Candidate C ON V.Candidate_ID = C.Candidate_ID
JOIN Election E ON V.Election_ID = E.Election_ID;

SELECT FA.Alert_ID, VT.Voter_Name, FR.Rule_Name, FA.Severity, FA.Alert_Status
FROM Fraud_Alert FA
JOIN Verification_Event VE ON FA.Event_ID = VE.Event_ID
JOIN Voter VT ON VE.Voter_ID = VT.Voter_ID
JOIN Fraud_Rule FR ON FA.Rule_ID = FR.Rule_ID;

SELECT I.Investigation_ID, FA.Alert_ID, I.Investigator_Name, I.Investigation_Status
FROM Investigation I
JOIN Fraud_Alert FA ON I.Alert_ID = FA.Alert_ID;

SELECT C.Candidate_Name, COUNT(V.Vote_ID) AS Total_Votes
FROM Candidate C
LEFT JOIN Vote V ON C.Candidate_ID = V.Candidate_ID
GROUP BY C.Candidate_ID, C.Candidate_Name;

SELECT A.Admin_Name, L.Action, L.Action_Time
FROM Audit_Log L
JOIN Admin A ON L.Admin_ID = A.Admin_ID;
