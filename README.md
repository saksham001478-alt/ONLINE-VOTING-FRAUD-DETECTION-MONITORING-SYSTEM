# OnlineVote — Online Voting Fraud Detection and Monitoring System

**OnlineVote** is a MySQL 8.0 Database Management System (DBMS) project covering **Phases 1 to 4**: domain case study and integrity specification, Entity-Relationship (ER) modelling, **1NF → 2NF → 3NF → BCNF** normalization across **12 relational tables**, and automated **stored programs** (cursors, stored procedures, user-defined functions, and triggers), paired with an interactive Python CLI console.

- **Author:** Saksham Baghla (`Roll No. 2510993269`)
- **Course:** `24CSE0209` — Database Management System (B.Tech CSE AI/ML, 3rd Semester, Batch G15)
- **University:** Chitkara University

---

## Architecture & ER Diagram

```mermaid
erDiagram
    VOTER ||--o{ PARTICIPATION : registers_in
    ELECTION ||--o{ PARTICIPATION : has_participants
    ELECTION ||--o{ CANDIDATE : contests_in
    VOTER ||--o{ DEVICE_SESSION : authenticates_via
    VOTER ||--o{ VERIFICATION_EVENT : performs
    DEVICE_SESSION ||--o{ VERIFICATION_EVENT : context_for
    VOTER ||--o{ VOTE : casts
    ELECTION ||--o{ VOTE : records
    CANDIDATE ||--o{ VOTE : receives
    DEVICE_SESSION ||--o{ VOTE : submits
    VERIFICATION_EVENT ||--o{ VOTE : validates
    FRAUD_RULE ||--o{ FRAUD_ALERT : triggers
    VERIFICATION_EVENT ||--o{ FRAUD_ALERT : flags
    DEVICE_SESSION ||--o{ FRAUD_ALERT : flags
    VOTE ||--o{ FRAUD_ALERT : flags
    FRAUD_ALERT ||--o| INVESTIGATION : reviewed_by
    ADMIN ||--o{ INVESTIGATION : conducts
    ADMIN ||--o{ AUDIT_LOG : actor_in
    VOTE ||--o{ AUDIT_LOG : audited_in
    FRAUD_ALERT ||--o{ AUDIT_LOG : audited_in
```

---

## Repository Structure

```text
ONLINE-VOTING-FRAUD-DETECTION-MONITORING-SYSTEM/
├── OnlineVote.exe                       # Standalone Windows Executable (zero extra dependencies)
├── run_onlinevote.bat                   # One-click Windows batch launcher
├── README.md
├── requirements.txt
├── docs/
│   └── PHASE_1_TO_4_ARCHITECTURE.md     # Complete Phase 1–4 design, FDs, BCNF & routine specs
├── sql/
│   ├── onlinevote_complete_setup.sql    # All-in-one setup (12 tables + sample data + 8 routines)
│   ├── 01_schema_tables.sql             # 12 normalized BCNF tables with PK, FK, UNIQUE & CHECK
│   ├── 02_sample_data.sql               # Realistic seed data for voters, elections, votes & alerts
│   ├── 03_queries_and_verification.sql  # Analytical JOIN queries & constraint violation tests
│   ├── 04_stored_programs.sql           # 2 Cursors, 2 Procedures, 2 Functions & 2 Triggers
│   ├── 05_stored_programs_demo.sql      # Live CALL / SELECT / Trigger test suite
│   └── phases/
│       ├── phase2_er_schema.sql         # Standalone Phase 2 ER relational DDL
│       └── phase3_bcnf_schema.sql       # Standalone Phase 3 BCNF DDL, inserts & queries
└── src/
    ├── OnlineVoteApp.cs                 # C# source for OnlineVote.exe
    └── onlinevote_cli.py                # Interactive Python MySQL CLI console
```

---

## Core Database Highlights

### 1. 12 Normalized BCNF Relations
1. **`Voter`** — Voter identity, hashed credentials, age check (`Age >= 18`), unique email, and account status.
2. **`Election`** — Election metadata, operational status (`SCHEDULED`, `ACTIVE`, `CLOSED`), and `Election_End > Election_Start` check.
3. **`Candidate`** — Contesting candidates linked to elections with composite `(Candidate_ID, Election_ID)` uniqueness.
4. **`Participation`** — Voter-election eligibility registry enforcing `UNIQUE (Voter_ID, Election_ID)`.
5. **`Device_Session`** — Device ID, IPv4/IPv6 address, browser metadata, login/logout timestamps, and session state.
6. **`Verification_Event`** — Timestamped OTP/Biometric checks with `VERIFIED` / `FAILED` / `REVIEW` status and risk score (`0–100`).
7. **`Vote`** — Core ballot record enforcing **one-person-one-vote** (`UNIQUE (Voter_ID, Election_ID)`) and composite foreign keys to candidate, session, and verification records.
8. **`Fraud_Rule`** — Data-driven detection rules with configurable thresholds, severity levels, and active toggle.
9. **`Fraud_Alert`** — Suspicious events linked to rules and monitored events (`Verification_ID`, `Session_ID`, or `Vote_ID`).
10. **`Admin`** — Role-based personnel (`SUPER_ADMIN`, `INVESTIGATOR`, `AUDITOR`, `ELECTION_OFFICER`).
11. **`Investigation`** — 1:1 formal analyst review (`UNIQUE (Alert_ID)`) tracking status, resolution remarks, and timestamps.
12. **`Audit_Log`** — Append-oriented accountability log preserving voter ballot privacy (never logs selected `Candidate_ID`).

### 2. Phase 4 Stored Programs (`sql/04_stored_programs.sql`)
- **Cursors:**
  - `cur_process_open_alerts(OUT p_processed)` — Batch-queues `OPEN` fraud alerts into `Audit_Log`.
  - `cur_active_rule_alert_summary(OUT p_summary)` — Builds a per-rule alert summary across active fraud rules.
- **Stored Procedures:**
  - `sp_create_missing_investigations(IN p_admin_id, OUT p_created)` — Validates investigator permissions, creates missing investigations, and moves alerts to `UNDER_REVIEW`.
  - `sp_resolve_investigation(IN p_investigation_id, IN p_admin_id, IN p_resolution, OUT p_message)` — Atomically closes investigations, marks alerts `RESOLVED`, and writes audit entries.
- **User-Defined Functions:**
  - `fn_candidate_vote_count(p_candidate_id, p_election_id)` — Returns total `CAST` votes for a candidate.
  - `fn_is_voter_eligible(p_voter_id, p_election_id)` — Checks active voter status and eligible election participation.
- **Triggers:**
  - `trg_before_vote_insert` — Rejects votes outside active election windows, with mismatched candidates, inactive/ineligible voters, unverified identities, or closed/foreign sessions via `SIGNAL SQLSTATE '45000'`.
  - `trg_after_vote_insert_audit` — Automatically logs `VOTE_RECORD_CREATED` into `Audit_Log`.

---

## Quick Start

### Option A: One-Click Windows Executable (`OnlineVote.exe`)
Simply double-click **`OnlineVote.exe`** (or **`run_onlinevote.bat`**), or run from PowerShell/CMD:

```powershell
.\OnlineVote.exe
```

What `OnlineVote.exe` does automatically:
1. Detects your local `mysql.exe` (MySQL Server 8.0 / XAMPP / WAMP) and checks if the `MySQL80` Windows service is running (offering a 1-click UAC start prompt if stopped).
2. Prompts for your MySQL credentials (`root` + password).
3. Offers **1-click database initialization** (`sql/onlinevote_complete_setup.sql`) if `OnlineVote` is not created yet.
4. Opens an **Interactive 12-Option Execution Console** to view tables, check live candidate tallies (`fn_candidate_vote_count`), check voter eligibility (`fn_is_voter_eligible`), cast trigger-validated votes (`trg_before_vote_insert` + `trg_after_vote_insert_audit`), run cursor summaries (`cur_active_rule_alert_summary`, `cur_process_open_alerts`), assign/resolve fraud investigations (`sp_create_missing_investigations`, `sp_resolve_investigation`), or run the **Full Automated Phase 3 & 4 Demo Suite** (`Option 12` or `.\OnlineVote.exe --user root --password YOUR_PASS --auto-demo`).

*(To recompile `OnlineVote.exe` from source on any Windows machine without installing extra tools:)*
```powershell
C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /optimize+ /r:System.ServiceProcess.dll /out:OnlineVote.exe src\OnlineVoteApp.cs
```

### Option B: MySQL Workbench / MySQL CLI
Run the master setup script, followed by the verification queries and Phase 4 demonstrations:

```bash
mysql -u root -p < sql/onlinevote_complete_setup.sql
mysql -u root -p < sql/03_queries_and_verification.sql
mysql -u root -p < sql/05_stored_programs_demo.sql
```

Or execute the modular scripts in order inside **MySQL Workbench**:
1. `sql/01_schema_tables.sql`
2. `sql/02_sample_data.sql`
3. `sql/03_queries_and_verification.sql`
4. `sql/04_stored_programs.sql`
5. `sql/05_stored_programs_demo.sql`

### Option C: Interactive Python Console
1. Install the MySQL connector dependency:
   ```bash
   pip install -r requirements.txt
   ```
2. Print a live summary report or launch the interactive console:
   ```bash
   python src/onlinevote_cli.py --user root --summary
   python src/onlinevote_cli.py --user root
   ```
