# OnlineVote — Phase 1 to Phase 4 Complete DBMS Documentation

**Student Name:** Saksham Baghla  
**Roll / Registration No.:** 2510993269  
**Programme:** B.Tech CSE (AI/ML) — 3rd Semester | Batch G15  
**Course:** 24CSE0209 — Database Management System  
**Institution:** Chitkara University  

---

## Phase 1: Case Study, System Scope & Business Rules

### System Purpose
**OnlineVote** is a relational DBMS platform built to manage the complete lifecycle of an online election while providing structured traceability for fraud detection, alert review, and administrative auditing. Instead of treating voting actions as isolated rows, OnlineVote links voter identity, election windows, authentication sessions, identity verification events, cast votes, configurable fraud rules, alerts, human investigations, and immutable audit trails.

### Core Business Rules
1. **Unique Identity & Eligibility:** Every voter has a unique `Voter_ID` and `Email`, must be at least 18 years old (`Age >= 18`), must hold an `ACTIVE` account, and must have an `ELIGIBLE` participation record for the target election.
2. **One-Person-One-Vote:** A voter may cast at most one valid vote per election, enforced at the schema level via `UNIQUE (Voter_ID, Election_ID)`.
3. **Election Window Enforcement:** Votes are accepted only when `Election_Status = 'ACTIVE'` and `Vote_Timestamp` lies between `Election_Start` and `Election_End`.
4. **Same-Election Candidate Integrity:** Selected candidates must belong to the same election as the vote (`FOREIGN KEY (Candidate_ID, Election_ID)` + `BEFORE INSERT` trigger).
5. **Verified Session Context:** Every vote requires a `VERIFIED` identity check (`Verification_Event`) and an `OPEN` authenticated session (`Device_Session`) belonging to that exact voter.
6. **Suspicion vs. Confirmed Fraud:** Triggered `Fraud_Alert` records represent suspicious indicators, not automatic proof of fraud. Authorized investigators review alerts via `Investigation` before resolving them.
7. **Privacy-Preserving Auditability:** Important actions and inserted votes are recorded in `Audit_Log` without exposing the voter's candidate ballot choice.

---

## Phase 2: Entity-Relationship (ER) Modelling & Relational Mapping

### Entity & Relationship Summary

| Relationship | Cardinality | Implementation |
| :--- | :--- | :--- |
| `Voter` — `Participation` — `Election` | M : N | Associative table `Participation` with `UNIQUE (Voter_ID, Election_ID)` |
| `Election` — `Candidate` | 1 : N | `Candidate.Election_ID` references `Election(Election_ID)` |
| `Voter` — `Device_Session` | 1 : N | `Device_Session.Voter_ID` references `Voter(Voter_ID)` |
| `Voter` — `Verification_Event` | 1 : N | `Verification_Event.Voter_ID` references `Voter(Voter_ID)` |
| `Voter` / `Election` / `Candidate` — `Vote` | 1 : N (constrained) | `Vote` enforces `UNIQUE (Voter_ID, Election_ID)` and composite FKs |
| `Fraud_Rule` — `Fraud_Alert` | 1 : N | `Fraud_Alert.Rule_ID` references `Fraud_Rule(Rule_ID)` |
| `Fraud_Alert` — `Investigation` | 1 : 0..1 | `Investigation.Alert_ID` is `NOT NULL UNIQUE` |
| `Admin` — `Investigation` / `Audit_Log` | 1 : N | `Admin_ID` foreign keys track investigator and administrative actions |

---

## Phase 3: Functional Dependencies & Normalization (1NF to BCNF)

### Functional Dependencies (FDs)
- **Voter:** `Voter_ID -> Voter_Name, Email, Phone, Age, Password_Hash, Voter_Status, Registration_Date` and `Email -> Voter_ID`
- **Election:** `Election_ID -> Election_Name, Election_Type, Election_Start, Election_End, Election_Status`
- **Candidate:** `Candidate_ID -> Candidate_Name, Party, Symbol, Election_ID`
- **Participation:** `Participation_ID -> Voter_ID, Election_ID, Eligibility_Status, Registered_At` and `(Voter_ID, Election_ID) -> Participation_ID, Eligibility_Status, Registered_At`
- **Device_Session:** `Session_ID -> Voter_ID, Device_ID, IP_Address, Browser_Info, Login_Time, Logout_Time, Session_Status`
- **Verification_Event:** `Verification_ID -> Voter_ID, Session_ID, Verification_Type, Verification_Status, Risk_Score, Verification_Time`
- **Vote:** `Vote_ID -> Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status` and `(Voter_ID, Election_ID) -> Vote_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status`
- **Fraud_Rule:** `Rule_ID -> Rule_Name, Rule_Description, Threshold_Value, Severity, Is_Active` and `Rule_Name -> Rule_ID`
- **Fraud_Alert:** `Alert_ID -> Verification_ID, Vote_ID, Session_ID, Rule_ID, Alert_Time, Risk_Score, Severity, Alert_Status, Description`
- **Admin:** `Admin_ID -> Admin_Name, Admin_Email, Admin_Role, Created_At` and `Admin_Email -> Admin_ID`
- **Investigation:** `Investigation_ID -> Alert_ID, Admin_ID, Investigation_Status, Resolution, Opened_At, Closed_At` and `Alert_ID -> Investigation_ID`
- **Audit_Log:** `Audit_Log_ID -> Admin_ID, Vote_ID, Alert_ID, Event_Type, Event_Details, Event_Timestamp`

### Normal Form Verification
- **1NF:** All columns store atomic scalar attributes; repeating groups (multiple sessions, verification attempts, alerts, and audit logs) are separated into distinct rows across child tables.
- **2NF:** Single-column primary keys have no partial dependencies; in tables with composite candidate keys (`Participation` and `Vote` on `(Voter_ID, Election_ID)`), every non-prime attribute depends on the full pair.
- **3NF:** Transitive dependencies present in a universal join (such as `Verification_ID -> Voter_ID -> Voter_Name, Email`) are eliminated by decomposing entities into 12 separate relations connected via foreign keys.
- **BCNF:** In every one of the 12 relations, every non-trivial determinant (`Voter_ID`, `Email`, `Election_ID`, `Candidate_ID`, `Participation_ID`, `(Voter_ID, Election_ID)`, `Session_ID`, `Verification_ID`, `Vote_ID`, `Rule_ID`, `Rule_Name`, `Alert_ID`, `Admin_ID`, `Admin_Email`, `Investigation_ID`, `Audit_Log_ID`) is a candidate key / superkey of its relation.

---

## Phase 4: Applied Stored Programs in MySQL 8.0

| Category | Program Name | Purpose & Key Mechanisms |
| :--- | :--- | :--- |
| **Cursor 1** | `cur_process_open_alerts(OUT p_processed)` | Iterates over `OPEN` alerts using a cursor, inserts `ALERT_QUEUED` entries into `Audit_Log` inside a transaction, and counts processed rows. |
| **Cursor 2** | `cur_active_rule_alert_summary(OUT p_summary)` | Iterates through active `Fraud_Rule` definitions and builds a formatted multi-line alert summary per rule. |
| **Procedure 1** | `sp_create_missing_investigations(IN p_admin_id, OUT p_created)` | Verifies `SUPER_ADMIN` / `INVESTIGATOR` role via `SIGNAL SQLSTATE '45000'`, creates `Investigation` rows for unassigned `OPEN` alerts, and transitions alerts to `UNDER_REVIEW`. |
| **Procedure 2** | `sp_resolve_investigation(IN p_investigation_id, IN p_admin_id, IN p_resolution, OUT p_message)` | Locks the target investigation (`FOR UPDATE`), validates investigator permissions and non-empty resolution remarks, marks investigation `CLOSED`, marks alert `RESOLVED`, and writes an `Audit_Log` entry atomically. |
| **Function 1** | `fn_candidate_vote_count(p_candidate_id, p_election_id)` | Deterministic SQL-reading scalar function returning total `CAST` votes for a candidate in an election. |
| **Function 2** | `fn_is_voter_eligible(p_voter_id, p_election_id)` | Returns `1` if the voter is `ACTIVE` and holds an `ELIGIBLE` `Participation` record for the election, else `0`. |
| **Trigger 1** | `trg_before_vote_insert` (`BEFORE INSERT ON Vote`) | Validates active election status & time window, candidate-election membership, active voter status, eligible participation, `VERIFIED` verification ownership, and `OPEN` device session ownership. |
| **Trigger 2** | `trg_after_vote_insert_audit` (`AFTER INSERT ON Vote`) | Automatically appends a privacy-safe `VOTE_RECORD_CREATED` entry to `Audit_Log` upon every accepted vote. |
