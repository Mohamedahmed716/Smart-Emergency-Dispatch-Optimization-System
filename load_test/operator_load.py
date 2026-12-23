import asyncio
import json
from pathlib import Path
from stomp_client import StompClient
import aiohttp
import random
from road_network import RoadNetwork, RouteMovement
import time
import argparse
import logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s"
)

logger = logging.getLogger(__name__)
def load_config():
    path = Path(__file__).with_name("config.json")

    with path.open("r") as file:
        return json.load(file)
class Operator:

    def __init__(self, number, config, road_network): 
        self.stomp = None  #each operator will have StompClient which have its websocket connection it take jwt and ws_url
        self.number = number #number of use in simulation

        self.base_url = config["base_url"]  #http://localhost:8080/api from config
        self.ws_url = config["ws_url"]   #websocket 

        prefix = config["accounts"]["operator_prefix"]

        self.name = f"Load Operator {number}" #name 
        self.email = f"{prefix}{number}@loadtest.local" #email for operator
        self.password = config["accounts"]["default_password"] #password for operator 

        self.token = None #jwt token
        self.user_id = None #true id get after login or sighup 
        # self.city_area = config["city_area"]

        self.lat = None #current lat 
        self.lng = None #current lng
        self.road_network = road_network #this is object from road_network will used to get 

        self.simulation = config["simulation"]  #settings like speed rate to send locations time to solve

        self.speed = self.simulation["operator_speed_mps"]
        
        self.current_node = None
        
        self.movement = None
        
        self.current_assignment = None #if none mean available 
    async def authenticate(self, session): #this make authenticate register then login

        credentials = {
            "email": self.email,
            "password": self.password
        }

        register_body = {
            **credentials,
            "name": self.name,
            "role": "operator"
        }

        async with session.post(
            f"{self.base_url}/auth/register",
            json=register_body
        ) as response:

            if response.status not in (201, 409):
                raise RuntimeError(
                    f"Registration failed: {await response.text()}"
                )

        async with session.post(
            f"{self.base_url}/auth/login",
            json=credentials
        ) as response:

            response.raise_for_status()

            data = await response.json()

            self.token = data["token"]
            self.user_id = data["user"]["id"]

        print(
            f"Operator {self.number} authenticated. "
            f"User ID: {self.user_id}"
        )    

 #use stompClient class from stomp_client.py each one use it to make websocket connection by send ws_url and jwt token and ClientSession session to meke websocket connection 
    async def connect_websocket(self, session):

        self.stomp = StompClient(
            self.ws_url,
            self.token
        )

        await self.stomp.connect(session)

        print(
            f"Operator {self.number}: WebSocket connected"
        )

        destination = f"/topic/operator.{self.user_id}"

        await self.stomp.subscribe(destination) #each one subscribe on its topic to recieve from server on it 

        print(
            f"Operator {self.number}: SUBSCRIBE sent to {destination}"
        )    
        #to get jwt token in each request
    @property
    def headers(self):
        return {
            "Authorization": f"Bearer {self.token}"
        }
    async def run(self, session):

        await self.authenticate(session)

        try:

            await self.connect_websocket(session)

            await self.restore_state(session)

            async with asyncio.TaskGroup() as group:

                group.create_task(
                    self.movement_loop(session)
                )

                group.create_task(
                    self.listen_for_events()
                )

        finally:

            if self.stomp is not None:

                try:

                    await self.stomp.close()

                except Exception:

                    logger.warning(
                        "Operator %s: WebSocket cleanup failed",
                        self.number
                    )

                finally:

                    self.stomp = None
    
    async def safe_run(self, session):

        while True:

            try:

                await self.run(session)

                return

            except asyncio.CancelledError:

                raise

            except Exception:

                logger.exception(
                    "Operator %s failed. Reconnecting...",
                    self.number
                )

                delay = random.uniform(3, 8)

                logger.info(
                    "Operator %s retrying in %.2f seconds",
                    self.number,
                    delay
                )

                await asyncio.sleep(delay)
    async def set_initial_location(self, session): #get random intial position for every operator from graph

        self.current_node = self.road_network.random_node()#get random location from graph (road_network.py)

        self.lat, self.lng = self.road_network.coordinates(
            self.current_node
        )

        async with session.patch( #make request to server by the current position
            f"{self.base_url}/operators/me/location",
            headers=self.headers,
            json={
                "lat": self.lat,
                "lng": self.lng
            }
        ) as response:

            response.raise_for_status()

        print(
            f"Operator {self.number}: "
            f"Initial location ({self.lat:.6f}, {self.lng:.6f})"
        )
    async def go_on_duty(self, session): #change to avaliable status

        async with session.patch(
            f"{self.base_url}/operators/me/status",
            headers=self.headers,
            json={"status": "available"}
        ) as response:

            response.raise_for_status()

            data = await response.json()

        print(
            f"Operator {self.number}: "
            f"Status = {data['status']}"
        )   
    def create_patrol_route(self): #to create patrol to make availabe operators move always

        target = self.road_network.random_node()

        while target == self.current_node:

            target = self.road_network.random_node()

        route = self.road_network.shortest_path(
            self.current_node,
            target
        )#list of nodes to target 

        self.movement = RouteMovement(
            self.road_network,
            route
        )  #have current index and distance he make in this patrol

        print(
            f"Operator {self.number}: "
            f"New patrol route, "
            f"{self.road_network.route_distance(route):.2f} meters"
        )
    async def send_location(self): #using websocket to send location 

        await self.stomp.send(
            "/app/operator.location",
            {
                "lat": self.lat,
                "lng": self.lng
            }
        )
   
    async def movement_loop(self, session):

        if (
            self.current_assignment is not None
            and self.current_assignment["status"] == "arrived"
        ):
            await self.complete_assignment(session)

        if self.movement is None:
            self.create_patrol_route()

        previous_time = time.monotonic()

        while True:

            interval = random.uniform(
                self.simulation["location_update_interval_min_s"],
                self.simulation["location_update_interval_max_s"]
            )

            await asyncio.sleep(interval) #if we make move ment 

            now = time.monotonic()

            elapsed = now - previous_time

            previous_time = now

            distance = self.speed * elapsed

            self.lat, self.lng = self.movement.move(distance)

            await self.send_location()

            status = (
                "PATROLLING"
                if self.current_assignment is None
                else "ON_MISSION"
            )

            print(
                f"Operator {self.number}: "
                f"{status} | "
                f"({self.lat:.6f}, {self.lng:.6f})"
            )

            if self.movement.finished:

                self.current_node = self.movement.route[-1]

                if self.current_assignment is not None:

                    await self.complete_assignment(session)

                else:

                    self.create_patrol_route()

                previous_time = time.monotonic() # to get new time from solve of assigment
    async def listen_for_events(self):  #listen from backend for comming incident

        while True:

            event = await self.stomp.receive_event()

            if event["event"] == "assignment:created":

                assignment = event["data"]

                if (
                    self.current_assignment is not None
                    and self.current_assignment["id"] == assignment["id"]
                ):

                    continue

                self.current_assignment = assignment

                logger.info(
                    "Operator %s received assignment %s",
                    self.number,
                    assignment["id"]
                )

                self.create_assignment_route()
   
    def create_assignment_route(self): #make route from the current position of operator to target node
 #get the incident from assigment and then get its lat and lng 
        incident = self.current_assignment["incident"]

        target_node = self.road_network.nearest_node(
            incident["lat"],
            incident["lng"]
        )

        if self.movement is not None and not self.movement.finished:

            index = self.movement.current_index

            start = self.movement.route[index]
            next_node = self.movement.route[index + 1]

            distance_on_edge = self.movement.distance_on_edge

            route = [start] + self.road_network.shortest_path(
                next_node,
                target_node
            )

            self.movement = RouteMovement(
                self.road_network,
                route
            )

            self.movement.distance_on_edge = distance_on_edge

        else:

            route = self.road_network.shortest_path(
                self.current_node,
                target_node
            )

            self.movement = RouteMovement(
                self.road_network,
                route
            )

        print(
            f"Operator {self.number}: "
            f"Driving to incident {incident['id']}"
        )

    async def mark_arrived(self, session, assignment_id):

        async with session.patch(
            f"{self.base_url}/assignments/{assignment_id}/arrive",
            headers=self.headers
        ) as response:

            response.raise_for_status()

        print(
            f"Operator {self.number}: "
            f"Arrived at assignment {assignment_id}"
        )



    async def mark_resolved(self, session, assignment_id):

        async with session.patch(
            f"{self.base_url}/assignments/{assignment_id}/resolve",
            headers=self.headers
        ) as response:

            response.raise_for_status()

        print(
            f"Operator {self.number}: "
            f"Resolved assignment {assignment_id}"
        )


    async def complete_assignment(self, session): #this make the incident arrived then wait and make it resolved 

        assignment = self.current_assignment

        assignment_id = assignment["id"]

        if assignment["status"] == "assigned":

            await self.mark_arrived(
                session,
                assignment_id
            )

            assignment["status"] = "arrived"

        on_scene_time = random.uniform(
            self.simulation["on_scene_time_min_s"],
            self.simulation["on_scene_time_max_s"]
        )

        await asyncio.sleep(on_scene_time)

        await self.mark_resolved(
            session,
            assignment_id
        )

        if (
            self.current_assignment is not None
            and self.current_assignment["id"] == assignment_id
        ):########################################################################################################################################################

            self.current_assignment = None

            self.create_patrol_route()
    async def get_active_assignment(self, session): #return the current assigment from backend (if connection brack)

        async with session.get(
            f"{self.base_url}/assignments/active",
            headers=self.headers
        ) as response:

            if response.status == 204:
                return None

            response.raise_for_status()

            return await response.json()
    async def get_operator_state(self, session): #return the status and current position from backend 

        async with session.get(
            f"{self.base_url}/operators/me",
            headers=self.headers
        ) as response:

            response.raise_for_status()

            return await response.json()
    async def restore_state(self, session):

        state = await self.get_operator_state(session)

        if self.movement is None:

            if state["lat"] is None or state["lng"] is None:

                await self.set_initial_location(session)

            else:

                self.lat = float(state["lat"])
                self.lng = float(state["lng"])

                self.current_node = self.road_network.nearest_node(
                    self.lat,
                    self.lng
                )

                self.lat, self.lng = self.road_network.coordinates(
                    self.current_node
                )

        self.current_assignment = await self.get_active_assignment(
            session
        )

        if self.current_assignment is not None:

            logger.info(
                "Operator %s recovered assignment %s (%s)",
                self.number,
                self.current_assignment["id"],
                self.current_assignment["status"]
            )

            if self.current_assignment["status"] == "assigned":

                self.create_assignment_route()

            return

        if state["status"] == "off_duty":

            try:

                await self.go_on_duty(session)

            except aiohttp.ClientResponseError as error:

                if error.status != 409:
                    raise

        self.current_assignment = await self.get_active_assignment(
            session
        )

        if self.current_assignment is not None:

            if self.current_assignment["status"] == "assigned":

                self.create_assignment_route()

        elif self.movement is None or self.movement.finished:

            self.create_patrol_route()                


def parse_args():

    parser = argparse.ArgumentParser(
        description="Emergency Dispatch Operator Load Simulator"
    )

    parser.add_argument(
        "--tier", #type of required test 
        choices=["baseline", "stress", "spike"],
        default="baseline"
    )

    parser.add_argument(
        "--start", #the number of first operator 
        type=int,
        default=1
    )

    parser.add_argument(
        "--end", #number of the last operator 
        type=int,
        default=None
    )

    parser.add_argument(
        "--base-url", #the base url of the backend 
        type=str,
        default=None
    )

    parser.add_argument(
        "--ws-url", #the rul of websocket 
        type=str,
        default=None
    )

    return parser.parse_args()




async def main():

    args = parse_args()

    config = load_config()

    if args.base_url is not None:
        config["base_url"] = args.base_url

    if args.ws_url is not None:
        config["ws_url"] = args.ws_url

    tier = config["tiers"][args.tier]

    start = args.start

    end = (
        args.end
        if args.end is not None
        else tier["operators"]
    )

    if start < 1 or end < start:
        raise ValueError("Invalid operator range")

    count = end - start + 1

    print("=" * 50)

    print(f"Tier: {args.tier}")
    print(f"Operator range: {start} - {end}")
    print(f"Total operators: {count}")
    print(f"REST API: {config['base_url']}")
    print(f"WebSocket: {config['ws_url']}")

    print("=" * 50)

    road_network = RoadNetwork(config)
#number of connection to backend 
    connector = aiohttp.TCPConnector(
        limit=0,
        limit_per_host=0
    )

    timeout = aiohttp.ClientTimeout(total=30)

    async with aiohttp.ClientSession(
        connector=connector,
        timeout=timeout
    ) as session:

        operators = [
            Operator(i, config, road_network)
            for i in range(start, end + 1)
        ]
        #this make all operatos work concurrantly
        results = await asyncio.gather(
            *(operator.safe_run(session) for operator in operators),
            return_exceptions=True
        )
        
        failed = sum(
            isinstance(result, BaseException)
            for result in results
        )
        
        print(f"Failed operators: {failed}/{len(operators)}")
        

if __name__ == "__main__":
    asyncio.run(main())