"""Shared building blocks for the edge-case scenarios - one job per function.

load_config             read proofs/config.json -> (base_url, admin_config, default_password)
auth_header             register-or-login, return the Authorization header
reset_dispatch          admin login + POST /dispatch/reset, return admin header
place_operator          put one operator at a location and on duty (used for every
                        operator in every scenario)
active_assignment / wait_for_assignment   poll GET /assignments/active
run_verify              run proofs/verify.py as a subprocess (the one invariant
                        implementation - scenarios never copy its SQL)
"""

import json
import subprocess
import sys
import time
from pathlib import Path

import requests


def load_config(path):
    """Read proofs/config.json -> (base_url, admin_config, default_password)."""
    config = json.loads(path.read_text())
    return (config["base_url"].rstrip("/"), config["accounts"]["admin"],
            config["accounts"]["default_password"])


def auth_header(base_url, email, password, role, name):
    """Register (409 -> login on rerun) and return the auth header."""
    response = requests.post(f"{base_url}/auth/register",
                             json={"name": name, "email": email, "password": password, "role": role},
                             timeout=10)
    if response.status_code == 409:
        response = requests.post(f"{base_url}/auth/login",
                                 json={"email": email, "password": password}, timeout=10)
    if response.status_code not in (200, 201):
        raise RuntimeError(f"auth failed for {email}: HTTP {response.status_code} {response.text[:200]}")
    return {"Authorization": f"Bearer {response.json()['token']}"}


def reset_dispatch(base_url, admin_config):
    """Log in as admin, reset dispatch state, return the admin header."""
    response = requests.post(f"{base_url}/auth/login",
                             json={"email": admin_config["email"], "password": admin_config["password"]},
                             timeout=10)
    if response.status_code != 200:
        raise RuntimeError(f"admin login HTTP {response.status_code}")
    admin_header = {"Authorization": f"Bearer {response.json()['token']}"}
    requests.post(f"{base_url}/dispatch/reset", headers=admin_header, timeout=10)
    return admin_header


def place_operator(base_url, headers, location):
    """Set one operator's location, then go on duty (`available`).

    The location PATCH is buffered ~500 ms before dispatch can read it from
    the DB, so wait before going available or dispatch may miss this operator.
    """
    response = requests.patch(f"{base_url}/operators/me/location", json=location,
                              headers=headers, timeout=10)
    if response.status_code != 204:
        raise RuntimeError(f"location PATCH HTTP {response.status_code}")
    time.sleep(0.7)  # let the buffered location reach the DB dispatch reads
    response = requests.patch(f"{base_url}/operators/me/status", json={"status": "available"},
                              headers=headers, timeout=10)
    if response.status_code != 200:
        raise RuntimeError(f"status PATCH HTTP {response.status_code} {response.text[:200]}")


def active_assignment(base_url, headers):
    """The operator's active assignment dict, or None when idle (HTTP 204)."""
    response = requests.get(f"{base_url}/assignments/active", headers=headers, timeout=10)
    return response.json() if response.status_code == 200 else None


def wait_for_assignment(base_url, labeled_operators, incident_id=None, timeout_s=10):
    """Poll until one of the operators holds an assignment.

    labeled_operators: [(label, headers), ...]. If incident_id is given, only
    an assignment for that incident counts. Returns (label, assignment), or
    (None, None) on timeout.
    """
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        for label, headers in labeled_operators:
            assignment = active_assignment(base_url, headers)
            if assignment and (incident_id is None or assignment.get("incidentId") == incident_id):
                return label, assignment
        time.sleep(0.5)
    return None, None


def run_verify(config_path):
    """Run the real proofs/verify.py; return (ok, its stdout lines)."""
    verify_script = Path(__file__).resolve().parent.parent / "verify.py"
    result = subprocess.run([sys.executable, str(verify_script), "--config", str(config_path)],
                            capture_output=True, text=True, timeout=60)
    return result.returncode == 0, (result.stdout + result.stderr).strip().splitlines()
