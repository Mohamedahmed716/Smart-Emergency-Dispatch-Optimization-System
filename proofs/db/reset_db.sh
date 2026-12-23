#!/usr/bin/env bash
# Reset data only (D2-D): locked deletes, admins kept, schema untouched. Usage: reset_db.sh [--config PATH]
# Stop on any error, unset variable, or failed command in a pipeline.
set -euo pipefail
# Default config is proofs/config.json (one level up from this script's folder).
CONFIG="$(dirname "$0")/../config.json"
# Optional override: --config PATH reads that file instead (used for testing).
[ "${1:-}" = "--config" ] && CONFIG="$2"
# Fail early with a clear message if the mysql client is not installed.
command -v mysql >/dev/null || { echo "reset_db.sh: mysql client not found" >&2; exit 1; }

# Read the five db settings (host, port, name, user, password) out of config.json with python3.
# shortcut: whitespace-split fields, fine unless the password contains spaces/tabs.
read -r DB_HOST DB_PORT DB_NAME DB_USER DB_PASS < <(python3 -c \
  'import json,sys; d=json.load(open(sys.argv[1]))["db"]; print(d["host"],d["port"],d["name"],d["user"],d["password"])' "$CONFIG") \
  || { echo "reset_db.sh: cannot read db block from $CONFIG (need host, port, name, user, password)" >&2; exit 1; }
# Pass the password via MYSQL_PWD so it never appears in the process list.
export MYSQL_PWD="$DB_PASS"
# Short alias for every mysql call below: batch mode (-N: no headers/borders), fixed connection target.
my() { mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" --database="$DB_NAME" -N "$@"; }

# Precondition: all four tables must already exist (schema is created by booting the app, not here).
# If any is missing, print the remedy and exit before deleting anything.
[ "$(my -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE()
  AND table_name IN ('users','incidents','operators','assignments')" 2>/dev/null)" = 4 ] \
  || { echo "reset_db.sh: tables missing in '$DB_NAME' - boot the app once to apply the schema, then rerun" >&2; exit 1; }

# counts(): print assignments, incidents, operators, and non-admin users as four tab-separated numbers.
# Non-admin users are counted (not total users) because admins are intentionally preserved.
counts() { my -e "SELECT (SELECT COUNT(*) FROM assignments),(SELECT COUNT(*) FROM incidents),
  (SELECT COUNT(*) FROM operators),(SELECT COUNT(*) FROM users WHERE role<>'admin')"; }
# Snapshot the before-counts into A, I, O, U for the final summary line.
read -r A I O U <<<"$(counts)"

# The reset itself, in ONE mysql session so the table locks cover all four deletes:
# LOCK TABLES WRITE blocks app writes (scheduler, arrive/resolve) until UNLOCK TABLES.
# Delete order follows the foreign keys: assignments first (references incidents/operators),
# then incidents, then operators, then users - keeping every role='admin' row.
my <<'SQL'
LOCK TABLES assignments WRITE, incidents WRITE, operators WRITE, users WRITE;
DELETE FROM assignments;
DELETE FROM incidents;
DELETE FROM operators;
DELETE FROM users WHERE role <> 'admin';
UNLOCK TABLES;
SQL

# Re-count with the same counts() query and store the after-values in A2, I2, O2, U2.
read -r A2 I2 O2 U2 <<<"$(counts)"
# Assert the reset worked: all four after-counts must be exactly "0000", else exit 1.
[ "$A2$I2$O2$U2" = "0000" ] || { echo "reset_db.sh: FAILED, rows remain: $A2/$I2/$O2/$U2" >&2; exit 1; }
# Success summary: what was deleted, plus the two known unaffected things (counters, old tokens).
echo "reset_db.sh: OK '$DB_NAME' deleted assignments=$A incidents=$I operators=$O users=$U (admins kept; counters/tokens unaffected)"
