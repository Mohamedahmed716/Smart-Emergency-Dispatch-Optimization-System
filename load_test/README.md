# Load Testing

## Shared Config (`config.json`)
All load-test scripts read `load_test/config.json` so the city bounding box, speed, update intervals, and tier targets stay the same across machines:
- **City area:** Alexandria ~2 km x 2 km (`lat`: `31.20`–`31.218`, `lng`: `29.90`–`29.921`)
- **Tiers:**
  - `baseline`: 100 operators, 1,000 incidents, 300 s (5 min)
  - `stress`: 500 operators, 5,000 incidents, 300 s (5 min)
  - `spike`: 1,000 operators, 1,000 incidents, 30 s (bonus)

## Citizen Script (`citizen_load.py`)
1. Make sure `requests` is installed (`pip install requests`).
2. Run Baseline or Stress locally or across LAN (with the operator script running):
   ```bash
   python3 citizen_load.py --tier baseline --base-url http://<SERVER_IP>:8080/api
   ```
   - Add `--no-wait` if testing the citizen script standalone without operators.
   - Add `--no-reset` if another script already called `/api/dispatch/reset`.
   - Saves avg, p50, p95, max API latency and total resolution time to `results_<tier>_<timestamp>.json`.
