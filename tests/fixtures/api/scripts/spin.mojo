from std.math import pi

from godot import *


struct Spin(Script):
    var node: Node3D
    var x_axis: Vector2  # its x and z
    var made_x: Vector2

    def __init__(out self):
        self.node = Node3D()
        self.x_axis = Vector2()
        self.made_x = Vector2()

    def ready(mut self):
        self.node.rotate_y(pi / 2)
        var x = self.node.get_transform().basis.x()
        self.x_axis = Vector2(x.x, x.z)
        # Built from the same axes, it has to be the same rotation.
        var b = self.node.get_transform().basis
        self.node.set_transform(Transform3D(Basis(b.x(), b.y(), b.z()), Vector3(1, 2, 3)))
        var still = Node3D.new()
        self.node.add_child(still)
        still.set_transform(Transform3D())
