import json
import aiohttp


class StompClient:

    def __init__(self, ws_url, token):

        self.ws_url = ws_url
        self.token = token
        self.ws = None
        self.buffer = ""

    async def connect(self, session):

        self.ws = await session.ws_connect(
            self.ws_url,
            protocols=["v12.stomp"]
        )

        await self.send_frame(
            "CONNECT",
            {
                "accept-version": "1.2",
                "host": "localhost",
                "Authorization": f"Bearer {self.token}",
                "heart-beat": "0,0"
            }
        )

        command, headers, body = await self.receive_frame()

        if command != "CONNECTED":
            raise RuntimeError(f"Connection failed: {body}")

    async def send_frame(self, command, headers=None, body=""):

        headers = headers or {}

        frame = command + "\n"

        for key, value in headers.items():
            frame += f"{key}:{value}\n"

        frame += "\n"
        frame += body
        frame += "\x00"

        await self.ws.send_str(frame)

    async def receive_frame(self):

        while "\x00" not in self.buffer:

            message = await self.ws.receive()

            if message.type != aiohttp.WSMsgType.TEXT:
                raise ConnectionError(
                    f"WebSocket closed or failed: {message.type}"
                )

            self.buffer += message.data

        frame, self.buffer = self.buffer.split("\x00", 1)

        frame = frame.lstrip("\r\n")

        header_section, _, body = frame.partition("\n\n")

        lines = header_section.splitlines()

        command = lines[0]

        headers = dict(
            line.split(":", 1)
            for line in lines[1:]
            if ":" in line
        )

        if command == "ERROR":
            raise RuntimeError(f"STOMP error: {headers} {body}")

        return command, headers, body

    async def subscribe(self, destination):

        await self.send_frame(
            "SUBSCRIBE",
            {
                "id": "operator-subscription",
                "destination": destination,
                "ack": "auto"
            }
        )

    async def send(self, destination, data):

        await self.send_frame(
            "SEND",
            {
                "destination": destination,
                "content-type": "application/json"
            },
            json.dumps(data)
        )

    async def receive_event(self):

        while True:

            command, headers, body = await self.receive_frame()

            if command == "MESSAGE":
                return json.loads(body)

    async def close(self):

        if self.ws is not None and not self.ws.closed:

            try:
                await self.send_frame("DISCONNECT")
            finally:
                await self.ws.close()