import asyncio
import json
from pathlib import Path
from stomp_client import StompClient
import aiohttp
import random


def load_config():
    path = Path(__file__).with_name("config.json")

    with path.open("r") as file:
        return json.load(file)
class Operator:

    def __init__(self, number, config):
        self.stomp = None
        self.number = number

        self.base_url = config["base_url"]
        self.ws_url = config["ws_url"]

        prefix = config["accounts"]["operator_prefix"]

        self.name = f"Load Operator {number}"
        self.email = f"{prefix}{number}@loadtest.local"
        self.password = config["accounts"]["default_password"]

        self.token = None
        self.user_id = None
        self.city_area = config["city_area"]

        self.lat = None
        self.lng = None
    async def authenticate(self, session):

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

        await self.stomp.subscribe(destination)

        print(
            f"Operator {self.number}: SUBSCRIBE sent to {destination}"
        )    
    @property
    def headers(self):
        return {
            "Authorization": f"Bearer {self.token}"
        }
    async def run(self, session):

        await self.authenticate(session)

        try:

            await self.connect_websocket(session)

            await self.set_initial_location(session)

            await self.go_on_duty(session)

            while True:

                event = await self.stomp.receive_event()

                print(
                    f"Operator {self.number} received:",
                    event
                )

        finally:

            if self.stomp is not None:
                await self.stomp.close()
    async def set_initial_location(self, session):

        self.lat = random.uniform(
            self.city_area["lat_min"],
            self.city_area["lat_max"]
        )

        self.lng = random.uniform(
            self.city_area["lng_min"],
            self.city_area["lng_max"]
        )

        async with session.patch(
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
            f"Location ({self.lat:.6f}, {self.lng:.6f})"
        ) 
    async def go_on_duty(self, session):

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
async def main():

    config = load_config()

    async with aiohttp.ClientSession() as session:

        operators = [
            Operator(i, config)
            for i in range(1, 6)
        ]

        await asyncio.gather(
            *(operator.run(session) for operator in operators)
        )




if __name__ == "__main__":
    asyncio.run(main())
