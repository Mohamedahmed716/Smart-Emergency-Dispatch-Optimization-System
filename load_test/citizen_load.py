# citizen load test script - reads config.json, sends incidents across the time window,
# prints avg/p95 api latency, and waits until all incidents are resolved

from __future__ import annotations

import argparse
import json
import math
import random
import threading
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from pathlib import Path

import requests

DEFAULT_CONFIG_PATH = Path(__file__).with_name("config.json")

DESCRIPTIONS = [
    "Traffic collision at intersection",
    "Medical emergency reported by bystander",
    "Fire alarm triggered in residential building",
    "Power line down blocking street",
    "Suspicious activity near commercial area",
    "Flooding reported on main road",
]

_thread_local = threading.local()


# keep one requests session per thread so we reuse connections
def get_session() -> requests.Session:
    session = getattr(_thread_local, "session", None)
    if session is None:
        session = requests.Session()
        _thread_local.session = session
    return session


def load_config(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as f:
        return json.load(f)


# register (ignore if already exists) and log in to get jwt header
def auth_header(base_url: str, email: str, password: str, role: str | None = None, name: str | None = None) -> dict[str, str]:
    session = get_session()
    if role is not None:
        requests.post(
            f"{base_url}/auth/register",
            json={
                "name": name or email.split("@")[0],
                "email": email,
                "password": password,
                "role": role,
            },
            timeout=10,
        )

    resp = session.post(
        f"{base_url}/auth/login",
        json={"email": email, "password": password},
        timeout=10,
    )
    if resp.status_code != 200:
        raise RuntimeError(f"Login failed for {email} (HTTP {resp.status_code}): {resp.text}")
    token = resp.json().get("token")
    if not token:
        raise RuntimeError(f"Login response missing token for {email}: {resp.text}")
    return {"Authorization": f"Bearer {token}"}


# def reset_dispatch_state(base_url: str, admin_hdr: dict[str, str]) -> None:
#     resp = requests.post(f"{base_url}/dispatch/reset", headers=admin_hdr, timeout=20)
#     if resp.status_code != 204:
#         raise RuntimeError(f"Dispatch reset failed (HTTP {resp.status_code}): {resp.text}")


# pick a random point inside the 2x2 km alexandria box
def random_incident_payload(city_area: dict) -> dict:
    lat = random.uniform(city_area["lat_min"], city_area["lat_max"])
    lng = random.uniform(city_area["lng_min"], city_area["lng_max"])
    return {
        "lat": round(lat, 6),
        "lng": round(lng, 6),
        "severity": random.randint(1, 5),
        "description": random.choice(DESCRIPTIONS),
    }


# sleep until our scheduled timestamp then post one incident and measure latency
def send_one_incident(
    index: int,
    scheduled_time: float,
    base_url: str,
    citizen_headers: list[dict[str, str]],
    city_area: dict,
) -> tuple[int, float]:
    delay = scheduled_time - time.perf_counter()
    if delay > 0:
        time.sleep(delay)

    hdr = citizen_headers[index % len(citizen_headers)]
    payload = random_incident_payload(city_area)
    session = get_session()

    t0 = time.perf_counter()
    try:
        resp = session.post(f"{base_url}/incidents", json=payload, headers=hdr, timeout=15)
        latency_ms = (time.perf_counter() - t0) * 1000.0
        return resp.status_code, latency_ms
    except requests.RequestException:
        latency_ms = (time.perf_counter() - t0) * 1000.0
        return 0, latency_ms


def percentile(sorted_values: list[float], p: float) -> float:
    if not sorted_values:
        return 0.0
    idx = math.ceil((p / 100.0) * len(sorted_values)) - 1
    idx = max(0, min(idx, len(sorted_values) - 1))
    return sorted_values[idx]


# poll admin stats until nothing is pending, assigned, or arrived
def wait_for_all_resolved(
    base_url: str,
    admin_hdr: dict[str, str],
    test_start: float,
    poll_interval_s: float,
    max_wait_s: float,
) -> tuple[bool, float, dict | None]:
    last_stats = None
    while True:
        elapsed = time.perf_counter() - test_start
        try:
            resp = requests.get(f"{base_url}/stats?hours=24", headers=admin_hdr, timeout=10)
            if resp.status_code == 200:
                last_stats = resp.json()
                inc = last_stats["incidents"]
                active = inc["pending"] + inc["assigned"] + inc["arrived"]
                print(
                    f"[+{elapsed:6.1f}s] pending={inc['pending']} assigned={inc['assigned']} "
                    f"arrived={inc['arrived']} resolved={inc['resolved']}"
                )
                if active == 0 and inc["resolved"] > 0:
                    return True, elapsed, last_stats
        except requests.RequestException as exc:
            print(f"[+{elapsed:6.1f}s] stats poll error: {exc}")

        if elapsed >= max_wait_s:
            return False, elapsed, last_stats
        time.sleep(poll_interval_s)


def main() -> None:
    parser = argparse.ArgumentParser(description="Citizen load-test script")
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG_PATH, help="path to shared config.json")
    parser.add_argument("--tier", choices=["baseline", "stress", "spike"], default="baseline")
    parser.add_argument("--incidents", type=int, default=None, help="override number of incidents from config")
    parser.add_argument("--window", type=float, default=None, help="override time window in seconds from config")
    parser.add_argument("--base-url", type=str, default=None, help="override base_url (e.g. http://192.168.1.10:8080/api)")
    parser.add_argument("--citizens", type=int, default=20, help="number of citizen accounts to use")
    parser.add_argument("--workers", type=int, default=64, help="max worker threads")
    # parser.add_argument("--no-reset", action="store_true", help="skip POST /api/dispatch/reset before starting")
    parser.add_argument("--no-wait", action="store_true", help="don't wait for all incidents to resolve")
    parser.add_argument("--poll-interval", type=float, default=5.0, help="seconds between stats polls")
    parser.add_argument("--max-wait", type=float, default=900.0, help="max seconds to wait for resolution")
    parser.add_argument("--out", type=Path, default=None, help="optional output json file")
    args = parser.parse_args()

    cfg = load_config(args.config)
    base_url = (args.base_url or cfg["base_url"]).rstrip("/")
    city_area = cfg["city_area"]
    tier_cfg = cfg["tiers"][args.tier]
    total_incidents = args.incidents if args.incidents is not None else tier_cfg["incidents"]
    window_seconds = args.window if args.window is not None else tier_cfg["window_seconds"]

    admin_cfg = cfg["accounts"]["admin"]
    admin_hdr = auth_header(base_url, admin_cfg["email"], admin_cfg["password"])

    # if not args.no_reset:
    #     print("Resetting dispatch state via POST /api/dispatch/reset ...")
    #     # reset_dispatch_state(base_url, admin_hdr)

    prefix = cfg["accounts"]["citizen_prefix"]
    pw = cfg["accounts"]["default_password"]
    print(f"Preparing {args.citizens} citizen accounts...")
    citizen_headers = [
        auth_header(base_url, f"{prefix}{i}@loadtest.local", pw, role="citizen", name=f"Load Citizen {i}")
        for i in range(1, args.citizens + 1)
    ]

    print(
        f"Starting tier='{args.tier}': {total_incidents} incidents over {window_seconds}s "
        f"against {base_url}"
    )

    test_start = time.perf_counter()
    if args.tier == "spike":
        # send everything right away for spike
        schedule = [test_start for _ in range(total_incidents)]
    else:
        interval = window_seconds / max(1, total_incidents)
        schedule = [test_start + i * interval for i in range(total_incidents)]

    latencies_ms: list[float] = []
    status_counts: Counter[int] = Counter()

    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [
            pool.submit(send_one_incident, i, schedule[i], base_url, citizen_headers, city_area)
            for i in range(total_incidents)
        ]
        for fut in as_completed(futures):
            code, lat_ms = fut.result()
            status_counts[code] += 1
            latencies_ms.append(lat_ms)

    send_elapsed = time.perf_counter() - test_start
    latencies_ms.sort()
    avg_ms = sum(latencies_ms) / len(latencies_ms) if latencies_ms else 0.0
    p50_ms = percentile(latencies_ms, 50)
    p95_ms = percentile(latencies_ms, 95)
    max_ms = latencies_ms[-1] if latencies_ms else 0.0

    print("\n=== Citizen Load Test Summary ===")
    print(f"Tier:              {args.tier}")
    print(f"Incidents sent:    {total_incidents} in {send_elapsed:.2f}s ({total_incidents / max(send_elapsed, 0.001):.2f} req/s)")
    print(f"HTTP status codes: {dict(status_counts)}")
    print(f"API latency avg:   {avg_ms:.2f} ms")
    print(f"API latency p50:   {p50_ms:.2f} ms")
    print(f"API latency p95:   {p95_ms:.2f} ms")
    print(f"API latency max:   {max_ms:.2f} ms")

    resolved_all = None
    total_resolution_s = None
    final_stats = None
    if not args.no_wait:
        print("\nPolling /api/stats until all incidents are resolved...")
        resolved_all, total_resolution_s, final_stats = wait_for_all_resolved(
            base_url, admin_hdr, test_start, args.poll_interval, args.max_wait
        )
        status_label = "ALL RESOLVED" if resolved_all else "TIMED OUT"
        print(f"\nResolution status: {status_label} in {total_resolution_s:.2f}s")
        if final_stats:
            print(f"DB response time stats (s): {final_stats['responseTimeSeconds']}")

    summary = {
        "timestamp_utc": datetime.now(timezone.utc).isoformat(),
        "tier": args.tier,
        "base_url": base_url,
        "incidents_target": total_incidents,
        "window_seconds": window_seconds,
        "send_elapsed_seconds": round(send_elapsed, 2),
        "status_counts": {str(k): v for k, v in status_counts.items()},
        "api_latency_ms": {
            "avg": round(avg_ms, 2),
            "p50": round(p50_ms, 2),
            "p95": round(p95_ms, 2),
            "max": round(max_ms, 2),
        },
        "all_resolved": resolved_all,
        "total_resolution_seconds": round(total_resolution_s, 2) if total_resolution_s is not None else None,
        "final_stats": final_stats,
    }

    out_path = args.out or Path(__file__).with_name(
        f"results_{args.tier}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
    )
    with out_path.open("w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)
    print(f"Saved results to {out_path}")


if __name__ == "__main__":
    main()
