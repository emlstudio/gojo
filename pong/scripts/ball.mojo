from std.math import cos, pi, sin

from godot import *


struct Ball(Script):
    """Moves and bounces, and says which side scored: 0 the left, 1 the right."""

    var node: Area2D
    var speed: Float64  # of a serve
    var top_speed: Float64
    var court: Vector2
    var scored: Signal[Int]
    var _pace: Float64
    var _velocity: Vector2

    def __init__(out self):
        self.node = Area2D()
        self.speed = 400
        self.top_speed = 900
        self.court = Vector2(1152, 648)
        self.scored = Signal[Int]()
        self._pace = 0
        self._velocity = Vector2()

    def ready(mut self):
        self.node.connect("area_entered", "on_area_entered")
        self.reset()

    def reset(mut self):
        self._velocity = Vector2()
        self.node.set_position(self.court * 0.5)

    def serve(mut self, side: Int):
        """Sends the ball towards a side."""
        self._pace = self.speed
        self._velocity = Vector2(self._pace if side == 1 else -self._pace, 0)

    def physics_process(mut self, delta: Float64):
        var place = self.node.get_position() + self._velocity * delta
        if place.y < 8:
            place.y = 8
            self._velocity.y = abs(self._velocity.y)
        elif place.y > self.court.y - 8:
            place.y = self.court.y - 8
            self._velocity.y = -abs(self._velocity.y)
        self.node.set_position(place)
        if place.x < 0:
            self.scored.emit(1)
        elif place.x > self.court.x:
            self.scored.emit(0)

    def on_area_entered(mut self, paddle: Area2D):
        """Turns round, at an angle that depends on where the ball hit the paddle."""
        var from_middle = (self.node.get_position().y - paddle.get_position().y) / 48
        var angle = Float64(max(min(from_middle, 1), -1)) * pi / 3
        var away = 1.0 if paddle.get_position().x < self.court.x / 2 else -1.0
        self._pace = min(self._pace * 1.05, self.top_speed)
        self._velocity = Vector2(away * self._pace * cos(angle), self._pace * sin(angle))
