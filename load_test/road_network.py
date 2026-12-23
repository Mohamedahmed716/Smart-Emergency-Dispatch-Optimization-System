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
    def nearest_node(self, lat, lng):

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
    def route_distance(self, route):

        return nx.path_weight(
            self.graph,
            route,
            weight="length"
        )
if __name__ == "__main__":

    import json

    config_path = Path(__file__).with_name(
        "config.json"
    )

    with config_path.open("r") as file:
        config = json.load(file)

    roads = RoadNetwork(config)

    print("Nodes:", roads.graph.number_of_nodes())
    print("Edges:", roads.graph.number_of_edges())

    start = roads.random_node()
    target = roads.random_node()

    route = roads.shortest_path(start, target)

    distance = roads.route_distance(route)

    print("Start:", roads.coordinates(start))
    print("Target:", roads.coordinates(target))

    print("Route nodes:", len(route))
    print(f"Distance: {distance:.2f} meters")

    speed = config["simulation"]["operator_speed_mps"]

    print(f"Travel time: {distance / speed:.2f} seconds")    