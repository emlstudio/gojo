from godot import *
from game.nodes import BallNode


struct Paddle(Script):
    """Moves by keys, or after the ball if the computer plays it."""

    var node: Area2D
    var computer: Bool
    var speed: Float64
    var court: Vector2
    var _ball: BallNode

    def __init__(out self):
        self.node = Area2D()
        self.computer = False
        self.speed = 450
        self.court = Vector2(1152, 648)
        self._ball = BallNode()

    def follow(mut self, ball: BallNode):
        self._ball = ball

    def physics_process(mut self, delta: Float64):
        var place = self.node.get_position()
        var most = Float32(self.speed * delta)
        if self.computer:
            place.y += max(-most, min(most, self._ball.get_position().y - place.y))
        else:
            if Input.is_physical_key_pressed(Key.KEY_W) or Input.is_physical_key_pressed(Key.KEY_UP):
                place.y -= most
            if Input.is_physical_key_pressed(Key.KEY_S) or Input.is_physical_key_pressed(Key.KEY_DOWN):
                place.y += most
        place.y = max(min(place.y, self.court.y - 48), 48)
        self.node.set_position(place)
