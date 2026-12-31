from godot import *


struct Boxes(Script):
    var node: Node2D
    var log: String

    def note(mut self, what: String):
        self.log += what + "\n"

    def look(mut self):
        var names = String()
        for kid in self.node.get_children():
            names += kid.get_name() + " "
        self.note(names)
        self.note(String(len(self.node.get_tree().get_nodes_in_group("things"))))
        self.note(String(len(Input.get_connected_joypads())))

    def draw_shape(mut self, shape: Polygon2D):
        shape.set_polygon([Vector2(0, 0), Vector2(5, 0), Vector2(0, 5)])
        var corners = shape.get_polygon()
        self.note(String(len(corners), " ", corners[1].x))

    def shade(self, material: ShaderMaterial):
        material.set_shader_parameter("tint", Color(1, 0, 0, 1))
        material.set_shader_parameter("amount", 0.5)

    def animate(self):
        var tween = self.node.create_tween()
        _ = tween.tween_property(self.node, "position", Vector2(10, 20), 0.05)
        _ = tween.tween_callback(Callable("on_done"))

    def on_done(mut self):
        self.note("tween done")

    def calls(mut self):
        _ = self.node.call("set_name", "Renamed")
        self.note(self.node.get_name())
        _ = self.node.call_deferred("note", "deferred")
        self.note(String(self.node.call("get_index").get[Int]().value()))
        _ = self.node.call("no_such_method")

    def json(mut self):
        var parsed = JSON.parse_string('{"wins": 3, "names": ["a", "b"]}').get[Dictionary]().value()
        self.note(String(parsed.get[Int]("wins").value(), " ", len(parsed.get[List[String]]("names").value())))
        self.note(JSON.stringify(parsed))

    def find(mut self):
        var regex = RegEx.create_from_string("b(.)")
        var found = regex.search("abcd")
        self.note(found.get_string() + " " + found.get_string(1))

    def mesh(mut self):
        var arrays = List[Variant](length=Mesh.ARRAY_MAX, fill=Variant())
        var corners: List[Vector3] = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)]
        arrays[Mesh.ARRAY_VERTEX] = Godot.type_convert(corners, 36)
        var mesh = ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        self.note(String(mesh.get_surface_count(), " ", len(mesh.surface_get_arrays(0))))

    def paths(mut self, label: Label):
        var given: List[String] = ["../a", "../b"]
        label.set_accessibility_controls_nodes(given)
        self.note(String(len(label.get_accessibility_controls_nodes()), " ", label.get_accessibility_controls_nodes()[1]))

    def functions(mut self):
        var r = Godot.randf_range(1, 2)
        self.note(String(r >= 1 and r <= 2))
        self.note(Godot.str("a", 1, Vector2(1, 2)))
        self.note(String(Godot.lerp(Vector2(0, 0), Vector2(2, 4), 0.5).get[Vector2]().value().y))
        self.note(String(Godot.bytes_to_var(Godot.var_to_bytes("round")).get[String]().value()))
        self.note(String(Godot.is_instance_valid(self.node), " ", Godot.wrapi(7, 0, 5)))
        Godot.push_error("from a script")

    def connect_to(self, other: Node2D):
        _ = other.connect("visibility_changed", Callable("on_done"))

    def churn(self):
        for _ in range(10000):
            _ = self.node.get_children()
            _ = Godot.str("a", self.node)

