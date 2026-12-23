#!/usr/bin/env python3
"""edge_between_incidents.py - one operator between two simultaneous incidents.

Video edge case: 1 available operator, 2 incidents fired at the
same instant through a threading.Barrier, EQUAL severity (otherwise
sp_dispatch_next's severity term, not the race, decides the outcome).

PASS iff: exactly 1 active assignment exists, the other incident is still
pending, and `proofs/verify.py` (run via _common.run_verify) exits 0. Prints
observed winner/loser IDs plus verify.py's own output.

Scenario-local accounts (register, 409 -> login) so reruns reuse them.
Shared steps (config / auth / reset / placing the operator / polling) live
in _common.py; this file keeps only what is specific to this case.
"""

import argparse
import sys
import threading
import time
from pathlib import Path

import requests

from _common import (active_assignment, auth_header, load_config, place_operator,
                     reset_dispatch, run_verify)

CENTER = {"lat": 31.209, "lng": 29.9105}


def fire_simultaneous(base_url, citizen_headers):
    """Fire one incident per citizen at the same instant; return incident ids.

    The barrier releases all threads together so the requests truly race;
    equal severity keeps the procedure's severity term out of the outcome.
    """
    barrier = threading.Barrier(len(citizen_headers))
    results = [None] * len(citizen_headers)

    def fire_one(citizen_index):
        body = {"lat": CENTER["lat"] + 0.001, "lng": CENTER["lng"],
                "severity": 3,  # equal for both: the race, not priority, picks the winner
                "description": f"edge-incidents-{citizen_index}"}
        try:
            barrier.wait(timeout=15)
            response = requests.post(f"{base_url}/incidents", json=body,
                                     headers=citizen_headers[citizen_index], timeout=15)
            results[citizen_index] = (response.status_code,
                                      response.json().get("id") if response.status_code == 201
                                      else response.text[:200])
        except Exception as e:  # barrier timeout / connection error recorded, not lost
            results[citizen_index] = (0, str(e))

    threads = [threading.Thread(target=fire_one, args=(index,))
               for index in range(len(citizen_headers))]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join(timeout=20)

    incident_ids = []
    for citizen_index, result in enumerate(results):
        if result is None or result[0] != 201:
            raise RuntimeError(f"incident {citizen_index} creation failed: {result}")
        incident_ids.append(result[1])
    return incident_ids


def incident_status(base_url, admin_headers, incident_id):
    """Derived status of one incident (pending/assigned/arrived/resolved).

    Read with the admin header because citizens may only read incidents
    they reported and operators only incidents assigned to them.
    """
    response = requests.get(f"{base_url}/incidents/{incident_id}", headers=admin_headers, timeout=10)
    return response.json().get("status") if response.status_code == 200 else f"HTTP {response.status_code}"


def observe_outcome(base_url, operator_headers, admin_headers, incident_ids, timeout_s=10):
    """Poll until the operator holds one incident and the other is pending.

    Returns (assignment, statuses) - statuses parallel to incident_ids.
    """
    deadline = time.time() + timeout_s
    assignment, statuses = None, []
    while time.time() < deadline:
        assignment = active_assignment(base_url, operator_headers) or assignment
        statuses = [incident_status(base_url, admin_headers, incident_id)
                    for incident_id in incident_ids]
        if assignment and statuses.count("pending") == 1:
            break
        time.sleep(0.5)
    return assignment, statuses


def main():
    parser = argparse.ArgumentParser(description="Operator between two incidents")
    parser.add_argument("--config", type=Path,
                        default=Path(__file__).resolve().parents[1] / "config.json")
    args = parser.parse_args()

    try:
        base_url, admin_config, default_password = load_config(args.config)
    except Exception as e:
        print(f"edge_between_incidents.py: ERROR cannot read config {args.config}: {e}",
              file=sys.stderr)
        return 1

    try:
        # 1. clean slate
        admin_headers = reset_dispatch(base_url, admin_config)

        # 2. one operator + two citizens (scenario-local accounts)
        operator_headers = auth_header(base_url, "edge_inc_op@loadtest.local", default_password,
                                       "operator", "EdgeIncidents Operator")
        citizen_headers = [
            auth_header(base_url, f"edge_inc_cit{number}@loadtest.local", default_password,
                        "citizen", f"Edge Citizen {number}")
            for number in (1, 2)
        ]

        # 3. the single operator at CENTER, on duty
        place_operator(base_url, operator_headers, CENTER)

        # 4. two equal-severity incidents fired simultaneously
        incident_ids = fire_simultaneous(base_url, citizen_headers)

        # 5. observe the outcome and check the invariant with verify.py itself
        assignment, statuses = observe_outcome(base_url, operator_headers, admin_headers, incident_ids)
        invariant_ok, verify_lines = run_verify(args.config)
        winner_incident_id = assignment["incidentId"] if assignment else None
        pending_incident_ids = [incident_id for incident_id, status in zip(incident_ids, statuses)
                                if status == "pending"]
        passed = (assignment is not None and len(pending_incident_ids) == 1
                  and winner_incident_id in incident_ids and invariant_ok)

        print(f"edge_between_incidents.py: incidents={incident_ids} statuses={statuses}")
        print(f"  winner incident={winner_incident_id} assignment={assignment and assignment.get('id')}")
        print(f"  pending incident={pending_incident_ids[0] if pending_incident_ids else None}")
        for line in verify_lines:
            print(f"  verify: {line}")
        print("edge_between_incidents.py: " + ("PASS exactly one assignment, other pending, "
                                              "invariant clean" if passed else "FAIL"))
        return 0 if passed else 1
    except Exception as e:
        print(f"edge_between_incidents.py: ERROR {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
