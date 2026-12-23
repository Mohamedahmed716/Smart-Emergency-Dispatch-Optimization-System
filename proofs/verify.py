#!/usr/bin/env python3
"""verify.py - zero-double-assignment check (TO BUILD).

Contract:
  Exit 0  -> no operator and no incident has more than one ACTIVE assignment.
  Exit 1  -> violations found, OR any config/connection/query error (fail loud, never guess a pass).
  "Active" means assignments.resolved_at IS NULL.
  Cross-checks the v_double_assignment_check view counts, but the direct queries below decide the exit code.

DO NOT use a DB library: call the `mysql` CLI with subprocess (same tool reset_db.sh uses),
so this script needs nothing beyond the standard library.
"""

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path


def run_query(db, sql):
   """Run ONE SQL query through the mysql CLI:
   """
   cmd = ["mysql", "-h", str(db["host"]), "-P", str(db["port"]), "-u", str(db["user"]),
                     f"--database={db['name']}", "-N", "-e", sql]
   
   env = dict(os.environ, MYSQL_PWD=str(db["password"]))

   res = subprocess.run(cmd, capture_output=True, text=True, env=env, timeout=30)

   if res.returncode != 0: 
      return (None, (res.stderr.strip().splitlines() or ["mysql query failed"])[0])   # caller treats error as hard failure

   return ([line.split("\t") for line in res.stdout.splitlines() if line], None)


def main():
   parser = argparse.ArgumentParser(description="Zero-double-assignment check")
   parser.add_argument("--config", type=Path, default=Path(__file__).with_name("config.json"))
   args = parser.parse_args()

   try:
      with open(args.config) as f:
         db = json.load(f)["db"]
      {k: db[k] for k in ("host", "port", "name", "user", "password")}  # require all keys, values unused here
   except Exception as e:
      print(f"verify.py: ERROR cannot read db block from {args.config}: {e}", file=sys.stderr)
      return 1

   
   op_double_assignment = \
   "SELECT operator_id, COUNT(*) FROM assignments WHERE resolved_at IS NULL \
    GROUP BY operator_id HAVING COUNT(*) > 1 ORDER BY operator_id"

   incident_double_assignment = \
   "SELECT incident_id, COUNT(*) FROM assignments WHERE resolved_at IS NULL \
    GROUP BY incident_id HAVING COUNT(*) > 1 ORDER BY incident_id"

   cross_view = "SELECT double_assigned_operators, double_assigned_incidents FROM v_double_assignment_check"

   op_test = run_query(db, op_double_assignment)
   incident_test = run_query(db, incident_double_assignment)
   cross_view_test = run_query(db, cross_view)


   violations = 0
   for label, test in [("operators with >1 active assignment", op_test),
                     ("incidents with >1 active assignment", incident_test)]:
      rows, err = test                 # unpack your existing tuples
      if err:
         print(f"verify.py: ERROR {label}: {err}", file=sys.stderr)
         return 1
      
      print(f"{label}: {len(rows)}")
      for row in rows:                 # row = [id, count] for each offender
         print(f"  {row[0]}: {row[1]} active assignments")

      violations += len(rows)


   # Cross-check only (warning on failure); the direct queries above already decided violations.
   rows, err = cross_view_test
   if err:
      print(f"verify.py: WARNING could not read v_double_assignment_check: {err}")
   else:
      print(f"v_double_assignment_check: operators={rows[0][0]} incidents={rows[0][1]}")

   print("verify.py: " + ("PASS zero double assignments" if violations == 0 else f"FAIL {violations} double assignment(s)"))
   return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main())
