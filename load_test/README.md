# Operator Load Simulator

## Overview

The Operator Load Simulator is a Python-based simulation tool developed for Phase 2 of the Smart Emergency Dispatch Optimization System.

It simulates multiple emergency response operators concurrently, reproducing the behavior of real operators interacting with the backend through REST APIs and WebSocket connections.

The simulator supports distributed execution across multiple machines and is designed to support the Baseline, Stress, and Spike load-testing scenarios.

## Features

- Automatic operator registration and authentication.
- Independent JWT tokens and WebSocket connections.
- Concurrent operator execution using Python asyncio.
- Real road network integration using OpenStreetMap and OSMnx.
- Shortest-path routing using Dijkstra's algorithm.
- Continuous operator movement along real streets.
- Location updates every 2–3 seconds through WebSocket.
- Operator movement at a simulated speed of 120 km/h.
- Real-time assignment reception using STOMP over WebSocket.
- Automatic routing to assigned incidents.
- Automatic arrival and incident resolution.
- Resuming patrol after completing an assignment.
- Independent operator error handling.
- Automatic WebSocket reconnection.
- Active assignment recovery after interruptions.
- Configurable operator counts and account ranges.
- Distributed simulation across multiple machines.

## Project Structure

```text
load_test/
├── operator_load.py
├── stomp_client.py
├── road_network.py
├── config.json
├── requirements.txt
├── alexandria_roads.graphml
└── README.md
```

| File | Description |
|---|---|
| operator_load.py | Main simulation program and operator lifecycle. |
| stomp_client.py | STOMP protocol implementation and WebSocket communication. |
| road_network.py | Road network loading, shortest-path routing, and movement simulation. |
| config.json | Shared simulation and load-testing configuration. |
| requirements.txt | Required Python dependencies. |
| alexandria_roads.graphml | Cached Alexandria road network. |
| README.md | Documentation and execution instructions. |

## Operator Lifecycle

Each simulated operator performs the following lifecycle:

```text
Register and Login
        |
        v
Establish WebSocket Connection
        |
        v
Subscribe to Assignment Events
        |
        v
Initialize or Recover Operator State
        |
        v
Go On Duty
        |
        v
Patrol Along Real Streets
        |
        v
Send Periodic Location Updates
        |
        v
Receive Assignment
        |
        v
Calculate Route to Incident
        |
        v
Drive to Incident
        |
        v
Mark Assignment as Arrived
        |
        v
Mark Assignment as Resolved
        |
        v
Resume Patrolling
```

Each operator runs independently as an asynchronous task.

## Technologies

- Python
- asyncio
- aiohttp
- STOMP over WebSocket
- OSMnx
- NetworkX
- scikit-learn
- OpenStreetMap

## Simulation Settings

All simulation settings are stored in the shared `config.json` file.

| Setting | Value |
|---|---|
| Simulation area | Approximately 2 km × 2 km in Alexandria |
| Operator speed | 120 km/h |
| Location update interval | 2–3 seconds |
| On-scene time | 0–2 seconds |
| Routing algorithm | Dijkstra's algorithm |

## Installation

Navigate to the load-testing directory:

```bash
cd load_test
```

Create a Python virtual environment:

```bash
python3 -m venv .venv
```

Activate the environment:

```bash
source .venv/bin/activate
```

Install the required dependencies:

```bash
pip install -r requirements.txt
```

Ensure that the backend server and MySQL database are running before starting the simulation.

## Running the Simulator

### Run a small development test

Start five operators:

```bash
python operator_load.py --start 1 --end 5
```

### Baseline Test

Start 100 operators:

```bash
python operator_load.py --tier baseline
```

### Stress Test

Start 500 operators:

```bash
python operator_load.py --tier stress
```

### Spike Test (Bonus)

Start 1000 operators:

```bash
python operator_load.py --tier spike
```

The simulator continues running until manually stopped. During formal load testing, operators should remain running until all reported incidents have been resolved.

## Command-Line Arguments

| Argument | Description |
|---|---|
| --tier | Select baseline, stress, or spike configuration. |
| --start | First operator account number. |
| --end | Last operator account number, inclusive. |
| --base-url | Override the backend REST API URL. |
| --ws-url | Override the WebSocket server URL. |

## Distributed Execution

The simulator supports distributing operators across multiple machines connected to the same local network.

Each machine must use a unique operator account range.

For example, to simulate 500 operators across two machines:

### Machine 1

```bash
python operator_load.py \
  --tier stress \
  --start 1 \
  --end 250 \
  --base-url http://192.168.1.10:8080/api \
  --ws-url ws://192.168.1.10:8080/ws
```

### Machine 2

```bash
python operator_load.py \
  --tier stress \
  --start 251 \
  --end 500 \
  --base-url http://192.168.1.10:8080/api \
  --ws-url ws://192.168.1.10:8080/ws
```

Replace the example IP address with the actual IP address of the backend server.

## Backend Communication

| Operation | Communication Method |
|---|---|
| Registration | REST API |
| Authentication | REST API |
| Operator state retrieval | REST API |
| Initial location update | REST API |
| Duty status update | REST API |
| Continuous location updates | WebSocket |
| Assignment reception | WebSocket |
| Active assignment recovery | REST API |
| Mark arrived | REST API |
| Mark resolved | REST API |

Operators subscribe to their individual assignment topics:

```text
/topic/operator.{operatorId}
```

Continuous location updates are sent to:

```text
/app/operator.location
```

## Road Network and Movement

The simulator uses real street data from OpenStreetMap.

The road network is represented as a directed graph, where nodes represent road points and edges represent road segments.

Dijkstra's algorithm calculates the shortest route based on road segment lengths. Operators move along these routes according to the configured speed and elapsed time.

Intermediate GPS coordinates are calculated using linear interpolation between consecutive road nodes.

Incident destinations are mapped to the nearest road node.

The road network is stored locally in `alexandria_roads.graphml` to ensure consistent simulation data across machines and avoid repeated downloads.

If the file is missing, the simulator attempts to download the road network again.

## Error Handling and Recovery

Each operator runs independently, preventing a single operator failure from terminating the entire simulation.

If a connection fails, the affected operator attempts to reconnect after a randomized delay.

After reconnection, the operator retrieves its current state and active assignment from the backend and attempts to resume its lifecycle.

## Integration with Citizen Load Testing

The operator simulator is intended to run alongside the citizen load-testing script.

The recommended execution order is:

1. Start the database and backend server.
2. Reset the dispatch state if a clean test environment is required.
3. Start the operator simulator.
4. Ensure that the required operators are connected and available.
5. Start the citizen load-testing script without resetting the dispatch state again.
6. Keep both components running as needed until all incidents are resolved.
7. Collect load-testing results and verify database assignment constraints.

## Data Attribution

Road network data is provided by OpenStreetMap contributors and is available under the Open Database License (ODbL).

https://www.openstreetmap.org/copyright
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

## Testing Status

The simulator has been developed and tested incrementally using small groups of operators.

Full Baseline and Stress testing, distributed execution validation, and performance measurements must be completed during integration testing.