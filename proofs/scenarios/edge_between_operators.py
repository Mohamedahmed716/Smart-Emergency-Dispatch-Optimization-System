#!/usr/bin/env python3
"""edge_between_operators.py - incident exactly between two operators.

Video edge case: two operators at the SAME latitude, symmetric
longitude offsets from the incident point, so their ST_Distance_Sphere
distance in sp_dispatch_next is identical. Records whichever operator wins.

Tie-break finding (backend-owned, printed verbatim in the output):
sp_dispatch_next orders available operators by distance only, with NO
secondary sort key, so the winner among equidistant operators is whatever
the scan returns - arbitrary, not a deterministic rule. This script reports
the finding; it does not invent or assert a tie-break rule. Exit is
non-zero on mechanical failure (no assignment created) or if verify.py's
invariant check fails.

Scenario-local accounts (register, 409 -> login); reruns reuse them.
Shared steps (config / auth / reset / placing operators / polling / verify)
live in _common.py.
"""

import argparse
import math
import sys
from pathlib import Path

import requests

from _common import (auth_header, load_config, place_operator, reset_dispatch,
                     run_verify, wait_for_assignment)

CENTER = {"lat": 31.209, "lng": 29.9105}
OFFSET = 0.005  # degrees lng east/west (~475 m at lat 31.209) - symmetric, so equidistant
WEST = {"lat": CENTER["lat"], "lng": CENTER["lng"] - OFFSET}
EAST = {"lat": CENTER["lat"], "lng": CENTER["lng"] + OFFSET}


def distance_m(point_a, point_b):
    """Straight-line distance in metres - proves the two placements are equal."""
    earth_radius_m = 6371000.0
    lat_a_rad = math.radians(point_a["lat"])
    lat_b_rad = math.radians(point_b["lat"])

    delta_latitude = math.radians(point_b["lat"] - point_a["lat"])
    delta_longitude = math.radians(point_b["lng"] - point_a["lng"])

    sine_term = (math.sin(delta_latitude / 2) ** 2
                 + math.cos(lat_a_rad) * math.cos(lat_b_rad)
                 * math.sin(delta_longitude / 2) ** 2)
    return 2 * earth_radius_m * math.asin(math.sqrt(sine_term))


def post_center_incident(base_url, citizen_headers):
    """Report one severity-3 incident at CENTER; return its id."""
    response = requests.post(f"{base_url}/incidents",
                             json={**CENTER, "severity": 3, "description": "edge-between-operators"},
                             headers=citizen_headers, timeout=10)
    if response.status_code != 201:
        raise RuntimeError(f"incident POST HTTP {response.status_code} {response.text[:200]}")
    return response.json()["id"]


def main():
    parser = argparse.ArgumentParser(description="Incident between two operators")
    parser.add_argument("--config", type=Path,
                        default=Path(__file__).resolve().parents[1] / "config.json")
    args = parser.parse_args()

    try:
        base_url, admin_config, default_password = load_config(args.config)
    except Exception as e:
        print(f"edge_between_operators.py: ERROR cannot read config {args.config}: {e}",
              file=sys.stderr)
        return 1

    try:
        # 1. clean slate
        reset_dispatch(base_url, admin_config)

        # 2. two operators (west/east placements) + one citizen
        placements = [
            ("edge_ops_west@loadtest.local", WEST),
            ("edge_ops_east@loadtest.local", EAST),
        ]
        operators = [(email, auth_header(base_url, email, default_password, "operator",
                                         f"EdgeOps {email.split('@')[0]}"))
                     for email, _placement in placements]
        citizen_headers = auth_header(base_url, "edge_ops_cit@loadtest.local", default_password,
                                      "citizen", "EdgeOps Citizen")

        # 3. place both operators equidistant from the center, on duty
        for (_email, headers), (_email2, placement) in zip(operators, placements):
            place_operator(base_url, headers, placement)

        # 4. one incident exactly at the midpoint, then see who wins it
        incident_id = post_center_incident(base_url, citizen_headers)
        winner, assignment = wait_for_assignment(base_url, operators, incident_id=incident_id)

        # 5. report: equal distances, observed winner, invariant, tie-break finding
        west_distance_m = distance_m(WEST, CENTER)
        east_distance_m = distance_m(EAST, CENTER)
        print(f"edge_between_operators.py: incident={incident_id} at {CENTER}")
        print(f"  west {placements[0][0]} {WEST} distance={west_distance_m:.3f} m")
        print(f"  east {placements[1][0]} {EAST} distance={east_distance_m:.3f} m")
        print(f"  equidistant: {abs(west_distance_m - east_distance_m) < 0.001}")
        invariant_ok, verify_lines = run_verify(args.config)
        for line in verify_lines:
            print(f"  verify: {line}")
        if winner is None:
            print("edge_between_operators.py: FAIL no assignment created")
            return 1
        print(f"  winner operator={winner} assignment={assignment.get('id')}")
        print("  TIE-BREAK FINDING: sp_dispatch_next orders operators by distance only, "
              "with no secondary sort key - an equidistant winner is arbitrary "
              "(scan order), NOT a deterministic rule. Reported to the backend "
              "owner; proofs scripts do not edit 04_procedures.sql.")
        if not invariant_ok:
            print("edge_between_operators.py: FAIL invariant violated (see verify output above)")
            return 1
        print("edge_between_operators.py: PASS assignment created; tie-break finding above")
        return 0
    except Exception as e:
        print(f"edge_between_operators.py: ERROR {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
