#!/usr/bin/env python3
"""Create load-test accounts via /auth/register and save them to accounts.json.

Each record is {"email", "password", "role", "userId", "token"} with a probe-verified
token (live JWTs: never commit the file). Idempotent reruns reuse accounts. Exit 1 on
config error or any failed account. Duty status/location are the operator
load script's step, not done here. Account names/passwords come from the
config accounts block.
"""

import argparse
import json
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

import requests


def one_account(base_url, email, password, role, name):
    """Register one account (login if it already exists) and probe its token.

    Returns (record, "created"/"reused") on success, (None, error) on any failure.
    Adapted from concurrency_test.py's setup_user; module-level requests calls
    (no shared Session) keep it safe to run in a thread pool.
    """
    try:
        r = requests.post(f"{base_url}/auth/register",
                          json={"name": name, "email": email, "password": password, "role": role},
                          timeout=10)
        if r.status_code in (200, 201):  # register answers 201 Created (AuthController), not 200
            body, how = r.json(), "created"

        elif r.status_code == 409:  # already exists: login instead (setup_user's fallback, made explicit)
            r = requests.post(f"{base_url}/auth/login",
                              json={"email": email, "password": password}, timeout=10)
            
            if r.status_code != 200:
                return None, f"login HTTP {r.status_code} for {email}"
            body, how = r.json(), "reused"

        else:
            return None, f"register HTTP {r.status_code} for {email}"

        token = body.get("token")
        user_id = (body.get("user") or {}).get("id")
        if not token or user_id is None:
            return None, f"missing token/user id in response for {email}"

        probe_url = f"{base_url}/operators/me" if role == "operator" else f"{base_url}/incidents/mine"

        p = requests.get(probe_url, headers={"Authorization": f"Bearer {token}"}, timeout=10)
        if p.status_code != 200:
            return None, f"token probe HTTP {p.status_code} for {email}"

        return {"email": email, "password": password, "role": role,
                "userId": user_id, "token": token}, how
    except Exception as e:  # requests errors and non-JSON error bodies both fail just this account
        return None, str(e)


def main():
    """Build the named jobs from config and run them in a thread pool, saving successes.

    Unset options fall back to config (--operators: spike tier count, --out: files.accounts_file).
    Returns 1 on config error or any failed account, else 0.
    """
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", type=Path, default=Path(__file__).resolve().parents[1] / "config.json")
    parser.add_argument("--operators", type=int, default=None)
    parser.add_argument("--citizens", type=int, default=20)
    parser.add_argument("--operator-start", type=int, default=1)
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--workers", type=int, default=32)
    args = parser.parse_args()

    # Extract every value the jobs below need from config; anything missing is a hard error.
    try:
        with open(args.config) as f:
            config = json.load(f)

        base_url = config["base_url"].rstrip("/")
        password = config["accounts"]["default_password"]
        citizen_prefix = config["accounts"]["citizen_prefix"]
        operator_format = config["accounts"]["operator_email_format"]
        domain = operator_format.split("@", 1)[1]  # citizen emails reuse the operator domain

        if args.operators is None:
            args.operators = config["tiers"]["spike"]["operators"]

        if args.out is None:  # config file paths are repo-root relative; config sits in proofs/
            args.out = args.config.resolve().parent.parent / config["files"]["accounts_file"]

    except Exception as e:
        print(f"bulk_accounts.py: ERROR cannot read config {args.config}: {e}", file=sys.stderr)
        return 1

    # Job list: (email, password, role, display name) per account, naming from the config values above.
    jobs = [(operator_format % i, password, "operator", f"Load Operator {i}")
            for i in range(args.operator_start, args.operator_start + args.operators)]
    
    jobs += [(f"{citizen_prefix}{i}@{domain}", password, "citizen", f"Load Citizen {i}")
             for i in range(1, args.citizens + 1)]

    # Run all jobs in the thread pool; count created/reused/failed, keep only successful records.
    records, created, reused, failed = [], 0, 0, 0
    with ThreadPoolExecutor(max_workers=args.workers) as ex:
        futures = {ex.submit(one_account, base_url, email, pw, role, name): email
                   for email, pw, role, name in jobs}
        
        for fut in as_completed(futures):
            record, how = fut.result()
            if record is None:
                failed += 1
                print(f"FAILED {futures[fut]}: {how}")
            else:
                records.append(record)
                created += how == "created"
                reused += how == "reused"

    # Save successes sorted by email (zero-padded operator names sort in numeric order).
    records.sort(key=lambda r: r["email"])
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(records, indent=2))
    print(f"bulk_accounts.py: created={created} reused={reused} failed={failed} saved={args.out}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
