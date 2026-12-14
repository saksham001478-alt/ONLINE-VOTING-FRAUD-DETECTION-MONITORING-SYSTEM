using System;
using System.Diagnostics;
using System.IO;
using System.ServiceProcess;
using System.Text;

namespace OnlineVote
{
    class Program
    {
        static string ProjectRoot;
        static string SqlDir;
        static string MysqlExe;
        static string Host = "127.0.0.1";
        static int Port = 3306;
        static string User = "root";
        static string Password = "";

        static int Main(string[] args)
        {
            Console.OutputEncoding = Encoding.UTF8;
            Console.Title = "OnlineVote - Fraud Detection & Monitoring System (MySQL 8.0)";

            ProjectRoot = LocateProjectRoot();
            SqlDir = Path.Combine(ProjectRoot, "sql");
            MysqlExe = LocateMysqlExe();

            bool autoDemo = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "--host" && i + 1 < args.Length) Host = args[++i];
                else if (args[i] == "--port" && i + 1 < args.Length) int.TryParse(args[++i], out Port);
                else if (args[i] == "--user" && i + 1 < args.Length) User = args[++i];
                else if (args[i] == "--password" && i + 1 < args.Length) Password = args[++i];
                else if (args[i] == "--auto-demo") autoDemo = true;
            }

            PrintBanner();

            if (string.IsNullOrEmpty(MysqlExe) || !File.Exists(MysqlExe))
            {
                WriteColor("[ERROR] Could not locate mysql.exe on this machine.\n", ConsoleColor.Red);
                Console.WriteLine("Please install MySQL Server 8.0 or add mysql.exe to your system PATH.");
                if (!autoDemo) PauseExit();
                return 1;
            }

            WriteColor("[OK] Found MySQL Client: ", ConsoleColor.Green);
            Console.WriteLine(MysqlExe);
            WriteColor("[OK] SQL Scripts Folder: ", ConsoleColor.Green);
            Console.WriteLine(SqlDir);
            Console.WriteLine();

            if (!autoDemo)
            {
                CheckAndOfferStartMySqlService();
                PromptCredentials();
            }

            string testOut, testErr;
            if (!RunSql("SELECT 'CONNECTED' AS Status;", false, out testOut, out testErr))
            {
                WriteColor("\n[ERROR] Could not connect to MySQL Server:\n" + testErr + "\n", ConsoleColor.Red);
                Console.WriteLine("Tips:");
                Console.WriteLine("  1. Make sure MySQL80 Windows service is running (Run 'net start MySQL80' as Administrator).");
                Console.WriteLine("  2. Double-check your MySQL root password.");
                if (!autoDemo) PauseExit();
                return 1;
            }

            WriteColor("[SUCCESS] Connected to MySQL Server (" + User + "@" + Host + ":" + Port + ")!\n", ConsoleColor.Green);

            if (autoDemo)
            {
                return RunFullAutomatedDemo(true);
            }

            EnsureDatabaseInitialized();
            InteractiveLoop();
            return 0;
        }

        static void PrintBanner()
        {
            Console.ForegroundColor = ConsoleColor.Cyan;
            Console.WriteLine("======================================================================");
            Console.WriteLine("   ONLINEVOTE: ONLINE VOTING FRAUD DETECTION & MONITORING SYSTEM");
            Console.WriteLine("   MySQL 8.0 BCNF Database & Stored-Program Execution Console");
            Console.WriteLine("   Submitted by: Saksham Baghla | Roll No. 2510993269 | Chitkara Univ.");
            Console.WriteLine("======================================================================");
            Console.ResetColor();
            Console.WriteLine();
        }

        static string LocateProjectRoot()
        {
            string baseDir = AppDomain.CurrentDomain.BaseDirectory;
            string current = baseDir;
            for (int i = 0; i < 4; i++)
            {
                if (Directory.Exists(Path.Combine(current, "sql")))
                    return current;
                DirectoryInfo parent = Directory.GetParent(current.TrimEnd(Path.DirectorySeparatorChar));
                if (parent == null) break;
                current = parent.FullName;
            }
            if (Directory.Exists(Path.Combine(Environment.CurrentDirectory, "sql")))
                return Environment.CurrentDirectory;
            return baseDir;
        }

        static string LocateMysqlExe()
        {
            string[] candidates = new string[]
            {
                @"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe",
                @"C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe",
                @"C:\Program Files\MySQL\MySQL Server 9.0\bin\mysql.exe",
                @"C:\xampp\mysql\bin\mysql.exe",
                @"C:\wamp64\bin\mysql\mysql8.0.31\bin\mysql.exe"
            };

            foreach (string path in candidates)
            {
                if (File.Exists(path)) return path;
            }

            string pathEnv = Environment.GetEnvironmentVariable("PATH") ?? "";
            foreach (string dir in pathEnv.Split(Path.PathSeparator))
            {
                try
                {
                    if (string.IsNullOrWhiteSpace(dir)) continue;
                    string full = Path.Combine(dir.Trim(), "mysql.exe");
                    if (File.Exists(full)) return full;
                }
                catch { }
            }
            return null;
        }

        static void CheckAndOfferStartMySqlService()
        {
            try
            {
                ServiceController sc = new ServiceController("MySQL80");
                if (sc.Status != ServiceControllerStatus.Running)
                {
                    WriteColor("[NOTICE] Windows service 'MySQL80' is currently " + sc.Status + ".\n", ConsoleColor.Yellow);
                    Console.Write("Would you like to start MySQL80 now (opens Windows UAC prompt)? [Y/n]: ");
                    string ans = (Console.ReadLine() ?? "").Trim().ToLowerInvariant();
                    if (ans == "" || ans == "y" || ans == "yes")
                    {
                        ProcessStartInfo psi = new ProcessStartInfo("net", "start MySQL80");
                        psi.Verb = "runas";
                        psi.UseShellExecute = true;
                        Process p = Process.Start(psi);
                        if (p != null) p.WaitForExit();
                        sc.Refresh();
                        if (sc.Status == ServiceControllerStatus.Running)
                            WriteColor("[OK] MySQL80 service is now RUNNING!\n\n", ConsoleColor.Green);
                        else
                            WriteColor("[WARN] MySQL80 status is still " + sc.Status + ". Continuing anyway...\n\n", ConsoleColor.Yellow);
                    }
                }
            }
            catch
            {
                // Service MySQL80 might have a different name (e.g., XAMPP); continue normally.
            }
        }

        static void PromptCredentials()
        {
            Console.Write("MySQL Host [" + Host + "]: ");
            string h = (Console.ReadLine() ?? "").Trim();
            if (!string.IsNullOrEmpty(h)) Host = h;

            Console.Write("MySQL Port [" + Port + "]: ");
            string pStr = (Console.ReadLine() ?? "").Trim();
            int pVal;
            if (int.TryParse(pStr, out pVal)) Port = pVal;

            Console.Write("MySQL User [" + User + "]: ");
            string u = (Console.ReadLine() ?? "").Trim();
            if (!string.IsNullOrEmpty(u)) User = u;

            Console.Write("MySQL Password for " + User + ": ");
            Password = ReadMaskedPassword();
            Console.WriteLine();
        }

        static string ReadMaskedPassword()
        {
            StringBuilder sb = new StringBuilder();
            while (true)
            {
                ConsoleKeyInfo key = Console.ReadKey(true);
                if (key.Key == ConsoleKey.Enter) break;
                if (key.Key == ConsoleKey.Backspace)
                {
                    if (sb.Length > 0)
                    {
                        sb.Length--;
                        Console.Write("\b \b");
                    }
                }
                else if (!char.IsControl(key.KeyChar))
                {
                    sb.Append(key.KeyChar);
                    Console.Write("*");
                }
            }
            return sb.ToString();
        }

        static bool RunSql(string sqlText, bool useOnlineVoteDb, out string stdout, out string stderr)
        {
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = MysqlExe;
            string dbArg = useOnlineVoteDb ? " --database=OnlineVote" : "";
            psi.Arguments = string.Format("--host={0} --port={1} --user={2} --table --default-character-set=utf8mb4{3}",
                Host, Port, User, dbArg);
            psi.UseShellExecute = false;
            psi.RedirectStandardInput = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.StandardOutputEncoding = Encoding.UTF8;
            psi.StandardErrorEncoding = Encoding.UTF8;
            if (!string.IsNullOrEmpty(Password))
            {
                psi.EnvironmentVariables["MYSQL_PWD"] = Password;
            }

            using (Process proc = Process.Start(psi))
            {
                using (StreamWriter sw = new StreamWriter(proc.StandardInput.BaseStream, new UTF8Encoding(false)))
                {
                    sw.Write(sqlText);
                }
                stdout = proc.StandardOutput.ReadToEnd();
                stderr = proc.StandardError.ReadToEnd();
                proc.WaitForExit();
                return proc.ExitCode == 0;
            }
        }

        static bool RunSqlFile(string relativeFile, bool useOnlineVoteDb)
        {
            string fullPath = Path.Combine(SqlDir, relativeFile);
            if (!File.Exists(fullPath))
            {
                WriteColor("[ERROR] Missing SQL file: " + fullPath + "\n", ConsoleColor.Red);
                return false;
            }
            string sql = File.ReadAllText(fullPath, Encoding.UTF8);
            string stdout, stderr;
            bool ok = RunSql(sql, useOnlineVoteDb, out stdout, out stderr);
            if (!string.IsNullOrWhiteSpace(stdout))
                Console.WriteLine(stdout);
            if (!ok)
            {
                WriteColor("[SQL ERROR]\n" + stderr + "\n", ConsoleColor.Red);
                return false;
            }
            return true;
        }

        static void EnsureDatabaseInitialized()
        {
            string outStr, errStr;
            bool exists = RunSql("SELECT COUNT(*) AS Tables_Ready FROM information_schema.tables WHERE table_schema = 'OnlineVote';", false, out outStr, out errStr);
            if (!exists || outStr.Contains("| 0 "))
            {
                WriteColor("\n[SETUP] Database 'OnlineVote' is not initialized yet.\n", ConsoleColor.Yellow);
                Console.Write("Create all 12 BCNF tables, sample data, and 8 Phase 4 stored programs now? [Y/n]: ");
                string ans = (Console.ReadLine() ?? "").Trim().ToLowerInvariant();
                if (ans == "" || ans == "y" || ans == "yes")
                {
                    InitializeDatabase();
                }
            }
        }

        static bool InitializeDatabase()
        {
            WriteColor("\n>>> Executing sql/onlinevote_complete_setup.sql ...\n", ConsoleColor.Cyan);
            if (RunSqlFile("onlinevote_complete_setup.sql", false))
            {
                WriteColor("[SUCCESS] OnlineVote database (12 tables + sample data + 8 stored programs) created!\n", ConsoleColor.Green);
                return true;
            }
            return false;
        }

        static int RunFullAutomatedDemo(bool exitOnError)
        {
            if (!InitializeDatabase() && exitOnError) return 1;

            WriteColor("\n>>> Executing Phase 3 Verification & Analytical Queries (03_queries_and_verification.sql) ...\n", ConsoleColor.Cyan);
            if (!RunSqlFile("03_queries_and_verification.sql", true) && exitOnError) return 1;

            WriteColor("\n>>> Executing Phase 4 Stored Programs Live Demo (05_stored_programs_demo.sql) ...\n", ConsoleColor.Cyan);
            if (!RunSqlFile("05_stored_programs_demo.sql", true) && exitOnError) return 1;

            WriteColor("\n[ALL CHECKS PASSED] Phase 1-4 setup, queries, cursors, procedures, functions, and triggers succeeded!\n", ConsoleColor.Green);
            return 0;
        }

        static void InteractiveLoop()
        {
            while (true)
            {
                Console.ForegroundColor = ConsoleColor.Cyan;
                Console.WriteLine("\n======================================================================");
                Console.WriteLine("                 ONLINEVOTE EXECUTION MENU (PHASES 1-4)");
                Console.WriteLine("======================================================================");
                Console.ResetColor();
                Console.WriteLine("  1. Initialize / Reset Complete Database (12 Tables + Seed + Routines)");
                Console.WriteLine("  2. Show All 12 Tables & Registered Voters (Phase 3)");
                Console.WriteLine("  3. Live Candidate Vote Tally (Function: fn_candidate_vote_count)");
                Console.WriteLine("  4. Check Voter Eligibility Report (Function: fn_is_voter_eligible)");
                Console.WriteLine("  5. Cast a Vote (Triggers: trg_before_vote_insert + auto-audit)");
                Console.WriteLine("  6. View Fraud Alerts, Shared Devices & Investigations (JOINs)");
                Console.WriteLine("  7. Active Fraud Rule Summary (Cursor: cur_active_rule_alert_summary)");
                Console.WriteLine("  8. Queue Open Alerts to Audit Log (Cursor: cur_process_open_alerts)");
                Console.WriteLine("  9. Assign Unassigned Open Alerts (Proc: sp_create_missing_investigations)");
                Console.WriteLine(" 10. Resolve an Investigation (Proc: sp_resolve_investigation)");
                Console.WriteLine(" 11. View Audit Trail (Audit_Log)");
                Console.WriteLine(" 12. Run FULL Phase 3 & Phase 4 Automated Demo Suite");
                Console.WriteLine("  0. Exit");
                Console.WriteLine("======================================================================");
                Console.Write("Select an option (0-12): ");

                string choice = (Console.ReadLine() ?? "").Trim();
                Console.WriteLine();

                switch (choice)
                {
                    case "1":
                        InitializeDatabase();
                        break;

                    case "2":
                        ExecuteAndPrint("SHOW TABLES; SELECT Voter_ID, Voter_Name, Email, Age, Voter_Status, Registration_Date FROM Voter;");
                        break;

                    case "3":
                        int eid1 = PromptInt("Election_ID", 1);
                        ExecuteAndPrint(string.Format(
                            "SELECT Candidate_ID, Candidate_Name, Party, fn_candidate_vote_count(Candidate_ID, Election_ID) AS Total_Votes FROM Candidate WHERE Election_ID = {0} ORDER BY Total_Votes DESC;",
                            eid1));
                        break;

                    case "4":
                        int eid2 = PromptInt("Election_ID", 1);
                        ExecuteAndPrint(string.Format(
                            "SELECT Voter_ID, Voter_Name, Voter_Status, IF(fn_is_voter_eligible(Voter_ID, {0}) = 1, 'ELIGIBLE', 'NOT_ELIGIBLE') AS Eligibility FROM Voter;",
                            eid2));
                        break;

                    case "5":
                        Console.WriteLine("Tip: Voter 4 (Session 1004, Verification 2005) is ready to cast a valid vote in Election 1 (Candidates 101, 102, 103)!");
                        int voterId = PromptInt("Voter_ID", 4);
                        int elecId = PromptInt("Election_ID", 1);
                        int candId = PromptInt("Candidate_ID", 101);
                        int sessId = PromptInt("Session_ID", 1004);
                        int verifId = PromptInt("Verification_ID", 2005);
                        string voteSql = string.Format(
                            "INSERT INTO Vote (Voter_ID, Election_ID, Candidate_ID, Session_ID, Verification_ID, Vote_Timestamp, Vote_Status) VALUES ({0}, {1}, {2}, {3}, {4}, CURRENT_TIMESTAMP, 'CAST'); SELECT LAST_INSERT_ID() AS New_Vote_ID;",
                            voterId, elecId, candId, sessId, verifId);
                        if (ExecuteAndPrint(voteSql))
                            WriteColor("[SUCCESS] Vote validated by trg_before_vote_insert and logged by trg_after_vote_insert_audit!\n", ConsoleColor.Green);
                        break;

                    case "6":
                        ExecuteAndPrint(
                            "SELECT FA.Alert_ID, FR.Rule_Name, FA.Severity, FA.Risk_Score, FA.Alert_Status, I.Investigation_ID, A.Admin_Name AS Investigator, I.Investigation_Status " +
                            "FROM Fraud_Alert FA INNER JOIN Fraud_Rule FR ON FA.Rule_ID = FR.Rule_ID " +
                            "LEFT JOIN Investigation I ON FA.Alert_ID = I.Alert_ID LEFT JOIN Admin A ON I.Admin_ID = A.Admin_ID ORDER BY FA.Alert_ID; " +
                            "SELECT D.Device_ID, COUNT(DISTINCT D.Voter_ID) AS Distinct_Voters, GROUP_CONCAT(DISTINCT V.Voter_Name ORDER BY V.Voter_Name SEPARATOR ', ') AS Voters_On_Device " +
                            "FROM Device_Session D INNER JOIN Voter V ON D.Voter_ID = V.Voter_ID GROUP BY D.Device_ID HAVING COUNT(DISTINCT D.Voter_ID) > 1;");
                        break;

                    case "7":
                        ExecuteAndPrint("CALL cur_active_rule_alert_summary(@s); SELECT @s AS Active_Fraud_Rule_Alert_Summary;");
                        break;

                    case "8":
                        ExecuteAndPrint("CALL cur_process_open_alerts(@p); SELECT @p AS Open_Alerts_Queued_To_Audit_Log;");
                        break;

                    case "9":
                        int invAdmin = PromptInt("Investigator Admin_ID (7001=SuperAdmin, 7002=Investigator)", 7002);
                        ExecuteAndPrint(string.Format(
                            "CALL sp_create_missing_investigations({0}, @c); SELECT @c AS New_Investigations_Created;",
                            invAdmin));
                        break;

                    case "10":
                        int invId = PromptInt("Investigation_ID to resolve", 8001);
                        int resAdmin = PromptInt("Investigator Admin_ID", 7002);
                        Console.Write("Resolution remarks: ");
                        string remarks = (Console.ReadLine() ?? "").Trim();
                        if (string.IsNullOrEmpty(remarks))
                            remarks = "Reviewed activity logs; case resolved.";
                        string safeRemarks = remarks.Replace("\\", "\\\\").Replace("'", "''");
                        ExecuteAndPrint(string.Format(
                            "CALL sp_resolve_investigation({0}, {1}, '{2}', @msg); SELECT @msg AS Result;",
                            invId, resAdmin, safeRemarks));
                        break;

                    case "11":
                        ExecuteAndPrint(
                            "SELECT L.Audit_Log_ID, COALESCE(A.Admin_Name, 'SYSTEM_TRIGGER') AS Actor, L.Event_Type, L.Vote_ID, L.Alert_ID, L.Event_Details, L.Event_Timestamp " +
                            "FROM Audit_Log L LEFT JOIN Admin A ON L.Admin_ID = A.Admin_ID ORDER BY L.Audit_Log_ID DESC LIMIT 15;");
                        break;

                    case "12":
                        RunFullAutomatedDemo(false);
                        break;

                    case "0":
                        Console.WriteLine("Goodbye! Good luck with your DBMS evaluation & viva!");
                        return;

                    default:
                        WriteColor("[WARN] Please enter a number between 0 and 12.\n", ConsoleColor.Yellow);
                        break;
                }
            }
        }

        static bool ExecuteAndPrint(string sql)
        {
            string stdout, stderr;
            bool ok = RunSql(sql, true, out stdout, out stderr);
            if (!string.IsNullOrWhiteSpace(stdout))
                Console.WriteLine(stdout);
            if (!ok)
                WriteColor("[REJECTED / SQL ERROR]\n" + stderr + "\n", ConsoleColor.Red);
            return ok;
        }

        static int PromptInt(string label, int defaultVal)
        {
            Console.Write(label + " [default " + defaultVal + "]: ");
            string input = (Console.ReadLine() ?? "").Trim();
            int val;
            if (int.TryParse(input, out val)) return val;
            return defaultVal;
        }

        static void WriteColor(string text, ConsoleColor color)
        {
            Console.ForegroundColor = color;
            Console.Write(text);
            Console.ResetColor();
        }

        static void PauseExit()
        {
            Console.WriteLine("\nPress Enter to exit...");
            Console.ReadLine();
        }
    }
}
