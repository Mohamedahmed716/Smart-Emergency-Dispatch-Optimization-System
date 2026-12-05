import threading, requests, random
from collections import Counter

BASE_URL = "http://localhost:8080/api"
N = 50  # number of users per role, and the number of concurrent requests per spike

# Filled in __main__. Each entry is a header dict: {"Authorization": "Bearer <token>"}
citizens = []
operators = []


def reset_dispatch_state(admin_header):
    """Reset incidents and assignments through the admin API."""
    r = requests.post(f"{BASE_URL}/dispatch/reset", headers=admin_header, timeout=15)
    if r.status_code != 204:
        raise RuntimeError(f"Dispatch reset failed (HTTP {r.status_code}): {r.text}")


# ======================================================================
# SETUP HELPERS (run before any timed test, so they don't affect timing)
# ======================================================================

def setup_user(i, role):
    """Register a user, log in, and return the auth header for later requests.

    Tests: nothing. This is setup only. The register call is allowed to fail
    with "already exists" on reruns, because login works either way.
    """
    creds = {"name": f"{role.capitalize()} {i}",
             "email": f"{role}{i}@test.com",
             "password": "pass1234", "role": role}

    # Register the user
    requests.post(f"{BASE_URL}/auth/register", json=creds, timeout=10)

    r = requests.post(f"{BASE_URL}/auth/login",
                      json={"email": creds["email"], "password": creds["password"]},
                      timeout=10)

    if r.status_code != 200:
        raise RuntimeError(
            f"Login failed for {creds['email']} (HTTP {r.status_code}): {r.text}"
        )

    body = r.json()
    if "token" not in body:
        raise RuntimeError(f"Login response missing token for {creds['email']}: {body}")

    # Every later request attaches this header to prove who is calling
    return {"Authorization": f"Bearer {body['token']}"}


def random_point():
    """Return a random lat/lng inside the ~2 km x 2 km Alexandria test area.

    Tests: nothing. Random positions make "nearest operator" choices differ
    between runs, so the test doesn't depend on one lucky layout.
    """
    return {"lat": 31.20 + random.random() * 0.018,
            "lng": 29.90 + random.random() * 0.021}


# ======================================================================
# WORKER FUNCTIONS (one call = one request, run by one thread)
#
# BARRIER: a threading.Barrier(N) makes every thread block at
# barrier.wait() until all N threads have arrived. Then all N are released
# at the same instant. Without it, thread 1 could finish its whole request
# before thread 50 even starts, and the requests would run almost one
# after another, so no race condition could happen.
#
# Everything slow (creating the session, building the body) happens BEFORE
# barrier.wait(), so after the release the only work left is the request.
# ======================================================================

def operator_on_duty(header: dict, results: list, barrier: threading.Barrier):
    """Send one 'go on duty' request for one operator.

    Tests: PATCH /operators/me/status. Going on duty triggers an assignment
    attempt, so many of these at once make threads compete for the same
    pending incidents. This is the race where one INCIDENT could get two
    OPERATORS.

    barrier=None means "fire immediately", which is used for sequential setup.
    """
    s = requests.Session()  # own session = own connection, so requests really overlap
    try:
        if barrier:
            barrier.wait(timeout=15)  # wait for all threads; timeout raises instead of hanging forever

        r = s.patch(f"{BASE_URL}/operators/me/status",
                    json={"status": "ON_DUTY"}, headers=header, timeout=15)
        results.append(r.status_code)  # list.append is thread-safe

    except Exception as e:
        # A crash (connection reset, barrier timeout) is recorded, not lost,
        # so the counts still add up to N
        results.append(f"ERR:{type(e).__name__}")


def start_incident(header: dict, results: list, barrier: threading.Barrier):
    """Send one 'report incident' request for one citizen.

    Tests: POST /incidents. Creating an incident triggers an assignment
    attempt, so many of these at once make threads compete for the same free
    operators. This is the race where one OPERATOR could get two INCIDENTS.

    barrier=None means "fire immediately", which is used for sequential setup.
    """
    s = requests.Session()
    # Built before the barrier so it costs no time after the release
    body = {"description": "fire", "severity": random.randint(1, 5), **random_point()}
    try:
        if barrier:
            barrier.wait(timeout=15)  # all threads are released together here

        r = s.post(f"{BASE_URL}/incidents", json=body, headers=header, timeout=15)
        results.append(r.status_code)

    except Exception as e:
        results.append(f"ERR:{type(e).__name__}")


# ======================================================================
# SCENARIOS
# ======================================================================

def incident_spike(citizens, operators):
    """Scenario 1: surge of incidents, with fewer free operators than incidents.

    Setup: put N/2 operators on duty one by one (no barrier), so there are 25
           free operators.
    Spike: all N citizens report an incident at the same instant.
    Tests: the "one OPERATOR gets two INCIDENTS" race. Threads read the same
           free operator, and only locking or constraints stop a double booking.
    Expect: 25 assignments, 25 incidents left pending, and the SQL invariant
            queries returning zero rows. (The HTTP codes alone prove little:
            all 50 POSTs will likely return 201.)
    """
    barrier = threading.Barrier(len(citizens))  # releases when all citizen threads are ready
    results, setup = [], []  # setup results are kept separate so they don't pollute the spike counts

    for o in operators[:N // 2]:  # sequential, no barrier
        operator_on_duty(o, setup, None)

    threads = [threading.Thread(target=start_incident, args=(c, results, barrier))
               for c in citizens]
    for t in threads: t.start()  # start() makes real threads; they all park at barrier.wait()
    for t in threads: t.join()   # wait until every request has finished

    return Counter(results)  # e.g. Counter({201: 50}); any 500 or ERR is a red flag


def operators_on_duty_spike(citizens, operators):
    """Scenario 2: surge of operators going on duty, with fewer pending incidents.

    Setup: create N/2 incidents one by one (no barrier) while nobody is on
           duty, so 25 incidents sit pending.
    Spike: all N operators go on duty at the same instant.
    Tests: the "one INCIDENT gets two OPERATORS" race. Threads read the same
           pending incident and each assigns it to a different operator.
    Expect: 25 assignments, 25 operators left free.
    """
    barrier = threading.Barrier(len(operators))
    results, setup = [], []

    for c in citizens[:N // 2]:  # 25 pending incidents, nobody on duty
        start_incident(c, setup, None)

    threads = [threading.Thread(target=operator_on_duty, args=(o, results, barrier))
               for o in operators]
    for t in threads: t.start()
    for t in threads: t.join()

    return Counter(results)


if __name__ == "__main__":
    # Setup: register and log in everyone BEFORE the timed part
    citizens = [setup_user(i, "citizen") for i in range(N)]
    operators = [setup_user(i, "operator") for i in range(N)]

    admin_login = requests.post(
        f"{BASE_URL}/auth/login",
        json={"email": "admin@dispatch.local", "password": "Admin123!"},
        timeout=10,
    )
    admin_login.raise_for_status()
    admin_header = {"Authorization": f"Bearer {admin_login.json()['token']}"}

    # Assignment picks the nearest operator, so each one needs a location first
    for h in operators:
        requests.patch(
            f"{BASE_URL}/operators/me/location",
            json=random_point(),
            headers=h,
            timeout=10,
        )

    reset_dispatch_state(admin_header)
    print("incident spike:", incident_spike(citizens, operators))
    reset_dispatch_state(admin_header)
    print("on-duty spike: ", operators_on_duty_spike(citizens, operators))