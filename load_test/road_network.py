import random
from pathlib import Path

import osmnx as ox
import networkx as nx


class RoadNetwork:

    def __init__(self, config):

        area = config["city_area"]

        self.bbox = (
            area["lng_min"],
            area["lat_min"],
            area["lng_max"],
            area["lat_max"]
        )

        self.graph_path = Path(__file__).with_name(
            "alexandria_roads.graphml"
        )

        self.graph = self.load_graph()

        self.nodes = list(self.graph.nodes)
    def load_graph(self):

        if self.graph_path.exists():

            print("Loading cached road network...")

            return ox.load_graphml(
                filepath=self.graph_path
            )

        print("Downloading Alexandria road network...")

        graph = ox.graph_from_bbox(
            bbox=self.bbox,
            network_type="drive",
            simplify=False
        )

        graph = ox.truncate.largest_component(
            graph,
            strongly=True
        )

        ox.save_graphml(
            graph,
            filepath=self.graph_path
        )

        return graph
    def random_node(self):

        return random.choice(self.nodes)

    def coordinates(self, node):

        data = self.graph.nodes[node]

        return data["y"], data["x"]

    def random_position(self):

        node = self.random_node()

        return self.coordinates(node)
    def nearest_node(self, lat, lng): #get nernest node from certian position 

        return ox.distance.nearest_nodes(
            self.graph,
            X=lng,
            Y=lat
        )
    def shortest_path(self, start_node, target_node):

        return nx.shortest_path(
            self.graph,
            source=start_node,
            target=target_node,
            weight="length",
            method="dijkstra"
        )
    def route_distance(self, route): #return the sum of distances of edges in the route

        return nx.path_weight(
            self.graph,
            route,
            weight="length"
        )
class RouteMovement:

    def __init__(self, road_network, route):

        self.road_network = road_network #road_network class which he take from operator
        self.route = route

        self.current_index = 0
        self.distance_on_edge = 0.0 #the distance of operator in certian edge he make till now

        self.finished = len(route) <= 1
    def current_edge_length(self): #return the current lenth of edge (min as osmnx can have multie edges between two nodes)

        start = self.route[self.current_index]
        end = self.route[self.current_index + 1]

        edges = self.road_network.graph.get_edge_data(
            start,
            end
        )

        return min(
            edge["length"]
            for edge in edges.values()
        )
  
    def move(self, distance): #move in current edge if distance > current edge go to new edge 

        while distance > 0 and not self.finished:

            edge_length = self.current_edge_length()

            remaining = edge_length - self.distance_on_edge

            if distance < remaining:

                self.distance_on_edge += distance

                distance = 0

            else:

                distance -= remaining

                self.current_index += 1

                self.distance_on_edge = 0.0

                if self.current_index >= len(self.route) - 1:

                    self.finished = True

        return self.position() 

    def position(self): #to get lat lang

        if self.finished:

            return self.road_network.coordinates(
                self.route[-1]
            )

        start_node = self.route[self.current_index]
        end_node = self.route[self.current_index + 1]

        start_lat, start_lng = (
            self.road_network.coordinates(start_node)
        )

        end_lat, end_lng = (
            self.road_network.coordinates(end_node)
        )

        edge_length = self.current_edge_length()

        ratio = self.distance_on_edge / edge_length
#interpolation
        lat = start_lat + ratio * (end_lat - start_lat)

        lng = start_lng + ratio * (end_lng - start_lng)

        return lat, lng









if __name__ == "__main__":

    import json
    import time

    config_path = Path(__file__).with_name("config.json")

    with config_path.open("r") as file:
        config = json.load(file)

    roads = RoadNetwork(config)

    start = roads.random_node()

    target = roads.random_node()

    while target == start:
        target = roads.random_node()

    route = roads.shortest_path(start, target)

    distance = roads.route_distance(route)

    speed = config["simulation"]["operator_speed_mps"]

    movement = RouteMovement(roads, route)

    print("Start:", roads.coordinates(start))
    print("Target:", roads.coordinates(target))
    print(f"Distance: {distance:.2f} meters")
    print(f"Expected time: {distance / speed:.2f} seconds")

    print("\nMovement started...\n")

    started_at = time.monotonic()
    previous_time = started_at

    while not movement.finished:

        interval = random.uniform(
            config["simulation"]["location_update_interval_min_s"],
            config["simulation"]["location_update_interval_max_s"]
        )

        remaining_distance = (
            distance - (previous_time - started_at) * speed
        )

        time.sleep(min(interval, max(0, remaining_distance / speed)))

        now = time.monotonic()

        elapsed = now - previous_time

        travel_distance = speed * elapsed

        lat, lng = movement.move(travel_distance)

        print(
            f"Moved: {travel_distance:.2f} m | "
            f"Location: ({lat:.6f}, {lng:.6f})"
        )

        previous_time = now

    print("\nDestination reached!")
    print("Final location:", movement.position())
    print(f"Actual time: {time.monotonic() - started_at:.2f} seconds")