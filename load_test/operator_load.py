import asyncio
import json
from pathlib import Path

import aiohttp


def load_config():
    path = Path(__file__).with_name("config.json")

    with path.open("r") as file:
        return json.load(file)
class Operator:

    def __init__(self, number, config):

        self.number = number

        self.base_url = config["base_url"]
        self.ws_url = config["ws_url"]

        prefix = config["accounts"]["operator_prefix"]

        self.name = f"Load Operator {number}"
        self.email = f"{prefix}{number}@loadtest.local"
        self.password = config["accounts"]["default_password"]

        self.token = None
        self.user_id = None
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
    @property
    def headers(self):
        return {
            "Authorization": f"Bearer {self.token}"
        }
    async def run(self, session):

        await self.authenticate(session)        
async def main():

    config = load_config()

    async with aiohttp.ClientSession() as session:

        operators = [
            Operator(i, config)
            for i in range(1, 6)
        ]

        tasks = [
            operator.run(session)
            for operator in operators
        ]

        await asyncio.gather(*tasks)


if __name__ == "__main__":
    asyncio.run(main())
