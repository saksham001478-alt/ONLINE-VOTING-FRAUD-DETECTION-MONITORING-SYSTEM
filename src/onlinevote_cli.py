"""
OnlineVote: Online Voting Fraud Detection and Monitoring System
Interactive Python CLI & Database Management Application (MySQL 8.0+)

Author: Saksham Baghla (Roll No. 2510993269)
Course: 24CSE0209 - Database Management System | Chitkara University
"""

import argparse
import getpass
import os
import sys
from pathlib import Path

try:
    import mysql.connector
    from mysql.connector import Error
except ImportError:
    mysql = None
    Error = Exception


PROJECT_ROOT = Path(__file__).resolve().parent.parent
SQL_DIR = PROJECT_ROOT / "sql"


def get_connection(host: str, port: int, user: str, password: str, database: str | None = "OnlineVote"):
    """Create and return a MySQL database connection."""
    if mysql is None:
        print(
            "[ERROR] mysql-connector-python is not installed.\n"
            "Install dependencies using: pip install -r requirements.txt"
        )
        sys.exit(1)

    kwargs = {
        "host": host,
        "port": port,
        "user": user,
        "password": password,
        "autocommit": False,
    }
    if database:
        kwargs["database"] = database
    return mysql.connector.connect(**kwargs)


def print_table(headers: list[str], rows: list[tuple]) -> None:
    """Render tabular query results neatly in the terminal."""
    if not rows:
        print("  (No records found)")
        return

    widths = [len(str(h)) for h in headers]
    for row in rows:
        for idx, val in enumerate(row):
            widths[idx] = max(widths[idx], len(str(val if val is not None else "NULL")))

    sep = "+-" + "-+-".join("-" * w for w in widths) + "-+"
    header_line = "| " + " | ".join(str(h).ljust(widths[i]) for i, h in enumerate(headers)) + " |"

    print(sep)
    print(header_line)
    print(sep)
    for row in rows:
        line = "| " + " | ".join(
            str(val if val is not None else "NULL").ljust(widths[i]) for i, val in enumerate(row)
        ) + " |"
        print(line)
    print(sep)


def show_election_tally(conn, election_id: int = 1) -> None:
    """Display candidate vote counts using Phase 4 Function fn_candidate_vote_count."""
    cursor = conn.cursor()
    cursor.execute(
        """
        SELECT
            C.Candidate_ID,
            C.Candidate_Name,
            C.Party,
            fn_candidate_vote_count(C.Candidate_ID, C.Election_ID) AS Total_Votes
        FROM Candidate AS C
        WHERE C.Election_ID = %s
        ORDER BY Total_Votes DESC, C.Candidate_ID ASC
        """,
        (election_id,),
    )
    rows = cursor.fetchall()
    print(f"\n=== Live Vote Tally (Election ID: {election_id}) ===")
    print_table(["Candidate_ID", "Candidate_Name", "Party", "Total_Votes"], rows)
    cursor.close()


def show_voter_eligibility(conn, election_id: int = 1) -> None:
    """Check eligibility across voters using Phase 4 Function fn_is_voter_eligible."""
    cursor = conn.cursor()
    cursor.execute(
        """
        SELECT
            Voter_ID,
            Voter_Name,
            Email,
            Voter_Status,
            IF(fn_is_voter_eligible(Voter_ID, %s) = 1, 'ELIGIBLE', 'NOT_ELIGIBLE') AS Election_Eligibility
        FROM Voter
        ORDER BY Voter_ID
        """,
        (election_id,),
    )
    rows = cursor.fetchall()
    print(f"\n=== Voter Eligibility Report (Election ID: {election_id}) ===")
    print_table(["Voter_ID", "Voter_Name", "Email", "Voter_Status", "Eligibility"], rows)
    cursor.close()


def cast_vote(
    conn,
    voter_id: int,
    election_id: int,
    candidate_id: int,
    session_id: int,
    verification_id: int,
) -> None:
    """
    Submit a vote record.
    Validated automatically by trg_before_vote_insert and audited by trg_after_vote_insert_audit.
    """
    cursor = conn.cursor()
    try:
        cursor.execute(
            """
            INSERT INTO Vote
                (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status)
            VALUES
                (%s, %s, %s, %s, %s, CURRENT_TIMESTAMP, 'CAST')
            """,
            (voter_id, election_id, candidate_id, session_id, verification_id),
        )
        conn.commit()
        print(f"\n[SUCCESS] Vote cast successfully! (Vote_ID = {cursor.lastrowid})")
        print("          Audit entry recorded automatically by trg_after_vote_insert_audit.")
    except Error as err:
        conn.rollback()
        print(f"\n[REJECTED] Vote validation failed: {err}")
    finally:
        cursor.close()


def run_fraud_rule_summary(conn) -> None:
    """Invoke Phase 4 Cursor Program cur_active_rule_alert_summary."""
    cursor = conn.cursor()
    args = cursor.callproc("cur_active_rule_alert_summary", ("",))
    print("\n=== Active Fraud Rules Alert Summary ===")
    print(args[0] or "No active fraud rules found.")
    cursor.close()


def queue_open_alerts(conn) -> None:
    """Invoke Phase 4 Cursor Program cur_process_open_alerts."""
    cursor = conn.cursor()
    args = cursor.callproc("cur_process_open_alerts", (0,))
    conn.commit()
    print(f"\n[INFO] Processed and queued {args[0]} OPEN fraud alert(s) into Audit_Log.")
    cursor.close()


def assign_open_alerts(conn, admin_id: int) -> None:
    """Invoke Phase 4 Stored Procedure sp_create_missing_investigations."""
    cursor = conn.cursor()
    try:
        args = cursor.callproc("sp_create_missing_investigations", (admin_id, 0))
        conn.commit()
        print(f"\n[SUCCESS] Assigned {args[1]} unassigned OPEN alert(s) to Investigator {admin_id}.")
    except Error as err:
        conn.rollback()
        print(f"\n[ERROR] Could not create investigations: {err}")
    finally:
        cursor.close()


def resolve_investigation(conn, investigation_id: int, admin_id: int, resolution: str) -> None:
    """Invoke Phase 4 Stored Procedure sp_resolve_investigation."""
    cursor = conn.cursor()
    try:
        args = cursor.callproc(
            "sp_resolve_investigation",
            (investigation_id, admin_id, resolution, ""),
        )
        conn.commit()
        print(f"\n[SUCCESS] {args[3]}")
    except Error as err:
        conn.rollback()
        print(f"\n[ERROR] Could not resolve investigation: {err}")
    finally:
        cursor.close()


def show_alerts_and_investigations(conn) -> None:
    """Display fraud alerts alongside any linked investigations."""
    cursor = conn.cursor()
    cursor.execute(
        """
        SELECT
            FA.Alert_ID,
            FR.Rule_Name,
            FA.Severity,
            FA.Risk_Score,
            FA.Alert_Status,
            I.Investigation_ID,
            A.Admin_Name AS Investigator,
            I.Investigation_Status
        FROM Fraud_Alert AS FA
        INNER JOIN Fraud_Rule AS FR ON FA.Rule_ID = FR.Rule_ID
        LEFT JOIN Investigation AS I ON FA.Alert_ID = I.Alert_ID
        LEFT JOIN Admin AS A ON I.Admin_ID = A.Admin_ID
        ORDER BY FA.Alert_ID
        """
    )
    rows = cursor.fetchall()
    print("\n=== Fraud Alerts & Investigations ===")
    print_table(
        [
            "Alert_ID",
            "Rule_Name",
            "Severity",
            "Risk",
            "Alert_Status",
            "Inv_ID",
            "Investigator",
            "Inv_Status",
        ],
        rows,
    )
    cursor.close()


def show_recent_audit_logs(conn, limit: int = 10) -> None:
    """Display the latest entries in Audit_Log."""
    cursor = conn.cursor()
    cursor.execute(
        """
        SELECT
            L.Audit_Log_ID,
            COALESCE(A.Admin_Name, 'SYSTEM') AS Actor,
            L.Event_Type,
            L.Vote_ID,
            L.Alert_ID,
            L.Event_Details,
            L.Event_Timestamp
        FROM Audit_Log AS L
        LEFT JOIN Admin AS A ON L.Admin_ID = A.Admin_ID
        ORDER BY L.Audit_Log_ID DESC
        LIMIT %s
        """,
        (limit,),
    )
    rows = cursor.fetchall()
    print(f"\n=== Latest {limit} Audit Log Entries ===")
    print_table(
        ["Log_ID", "Actor", "Event_Type", "Vote_ID", "Alert_ID", "Details", "Timestamp"],
        rows,
    )
    cursor.close()


def interactive_menu(conn) -> None:
    """Run interactive terminal menu for OnlineVote."""
    menu = """
============================================================
  OnlineVote - Fraud Detection & Monitoring Console (MySQL)
============================================================
  1. View Live Election Vote Tally (fn_candidate_vote_count)
  2. Check Voter Eligibility Report (fn_is_voter_eligible)
  3. Cast a Vote (trg_before_vote_insert + auto-audit)
  4. View Fraud Alerts & Investigations
  5. Active Fraud Rule Summary (cur_active_rule_alert_summary)
  6. Queue Open Alerts to Audit Log (cur_process_open_alerts)
  7. Assign Unassigned Open Alerts (sp_create_missing_investigations)
  8. Resolve an Investigation (sp_resolve_investigation)
  9. View Recent Audit Logs
  0. Exit
============================================================"""

    while True:
        print(menu)
        choice = input("Select an option (0-9): ").strip()
        if choice == "1":
            eid = int(input("Enter Election_ID [default 1]: ").strip() or "1")
            show_election_tally(conn, eid)
        elif choice == "2":
            eid = int(input("Enter Election_ID [default 1]: ").strip() or "1")
            show_voter_eligibility(conn, eid)
        elif choice == "3":
            voter_id = int(input("Voter_ID: ").strip())
            election_id = int(input("Election_ID: ").strip())
            candidate_id = int(input("Candidate_ID: ").strip())
            session_id = int(input("Session_ID: ").strip())
            verification_id = int(input("Verification_ID: ").strip())
            cast_vote(conn, voter_id, election_id, candidate_id, session_id, verification_id)
        elif choice == "4":
            show_alerts_and_investigations(conn)
        elif choice == "5":
            run_fraud_rule_summary(conn)
        elif choice == "6":
            queue_open_alerts(conn)
        elif choice == "7":
            admin_id = int(input("Investigator Admin_ID [default 7002]: ").strip() or "7002")
            assign_open_alerts(conn, admin_id)
        elif choice == "8":
            inv_id = int(input("Investigation_ID: ").strip())
            admin_id = int(input("Investigator Admin_ID [default 7002]: ").strip() or "7002")
            resolution = input("Resolution remarks: ").strip()
            resolve_investigation(conn, inv_id, admin_id, resolution)
        elif choice == "9":
            show_recent_audit_logs(conn)
        elif choice == "0":
            print("Exiting OnlineVote Console.")
            break
        else:
            print("[WARN] Invalid choice. Please enter 0-9.")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="OnlineVote MySQL Fraud Detection & Monitoring CLI"
    )
    parser.add_argument("--host", default=os.getenv("MYSQL_HOST", "127.0.0.1"))
    parser.add_argument("--port", type=int, default=int(os.getenv("MYSQL_PORT", "3306")))
    parser.add_argument("--user", default=os.getenv("MYSQL_USER", "root"))
    parser.add_argument("--password", default=os.getenv("MYSQL_PASSWORD"))
    parser.add_argument("--database", default=os.getenv("MYSQL_DATABASE", "OnlineVote"))
    parser.add_argument(
        "--summary",
        action="store_true",
        help="Run a non-interactive status report and exit",
    )
    args = parser.parse_args()

    password = args.password
    if password is None:
        password = getpass.getpass(f"MySQL password for {args.user}@{args.host}: ")

    try:
        conn = get_connection(args.host, args.port, args.user, password, args.database)
    except Error as err:
        print(f"[ERROR] Failed to connect to MySQL: {err}")
        print("Ensure MySQL Server 8.0+ is running and sql/onlinevote_complete_setup.sql has been executed.")
        sys.exit(1)

    try:
        if args.summary:
            show_election_tally(conn, 1)
            show_voter_eligibility(conn, 1)
            run_fraud_rule_summary(conn)
            show_alerts_and_investigations(conn)
            show_recent_audit_logs(conn, 10)
        else:
            interactive_menu(conn)
    finally:
        conn.close()


if __name__ == "__main__":
    main()
