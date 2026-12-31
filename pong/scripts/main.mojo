from godot import *
from game.nodes import BallNode, PaddleNode

comptime POINTS_TO_WIN = 11
comptime RECORD = "user://pong.json"  # wins and losses


struct Main(Script):
    """Keeps the score and the record, serves and pauses."""

    var node: Node2D
    var ball_scene: PackedScene
    var left: PaddleNode
    var right: PaddleNode
    var left_score: Label
    var right_score: Label
    var message: Label
    var record: Label
    var _ball: BallNode
    var _left: Int
    var _right: Int
    var _to_serve: Int  # the side the next ball goes to
    var _playing: Bool
    var _wins: Int
    var _losses: Int

    def __init__(out self):
        self.node = Node2D()
        self.ball_scene = PackedScene()
        self.left = PaddleNode()
        self.right = PaddleNode()
        self.left_score = Label()
        self.right_score = Label()
        self.message = Label()
        self.record = Label()
        self._ball = BallNode()
        self._left = 0
        self._right = 0
        self._to_serve = 1
        self._playing = False
        self._wins = 0
        self._losses = 0

    def ready(mut self):
        var ball = self.ball_scene.instantiate()
        self.node.add_child(ball)
        self._ball = ball.cast[BallNode]().value()
        self._ball.connect("scored", "on_scored")
        self.right.follow(self._ball)
        self.show_score()
        self.load_record()
        self.show_record()
        self.message.set_text("Space to serve, W and S to move, Esc to pause")

    def unhandled_input(mut self, event: InputEvent):
        var typed = event.cast[InputEventKey]()
        if not typed or not event.is_pressed() or event.is_echo():
            return
        var key = typed.value().get_physical_keycode()
        if key == Key.KEY_ESCAPE and self._playing:
            var tree = self.node.get_tree()
            tree.set_pause(not tree.is_paused())
            self.message.set_text("Paused" if tree.is_paused() else "")
        elif key == Key.KEY_SPACE and not self._playing:
            self.start()

    def start(mut self):
        if max(self._left, self._right) == POINTS_TO_WIN:
            self._left = 0
            self._right = 0
            self.show_score()
            self.message.set_text("Space to serve")
            return
        self._playing = True
        self.message.set_text("")
        self.record.set_text("")
        self._ball.serve(self._to_serve)

    def on_scored(mut self, side: Int):
        if side == 0:
            self._left += 1
            self.pop(self.left_score)
        else:
            self._right += 1
            self.pop(self.right_score)
        self._to_serve = 1 - side
        self._playing = False
        self._ball.reset()
        self.show_score()
        if self._left == POINTS_TO_WIN:
            self._wins += 1
            self.save_record()
            self.message.set_text("You win! Space to play again")
        elif self._right == POINTS_TO_WIN:
            self._losses += 1
            self.save_record()
            self.message.set_text("The computer wins. Space to play again")
        else:
            self.message.set_text("Space to serve")
        self.show_record()

    def pop(self, score: Label):
        """Makes a score jump out and settle back."""
        score.set_scale(Vector2(1.5, 1.5))
        _ = score.create_tween().tween_property(score, "scale", Vector2(1, 1), 0.25)

    def load_record(mut self):
        """A file that is missing or damaged counts as no games."""
        var json = JSON.new()
        if not FileAccess.file_exists(RECORD) or json.parse(FileAccess.get_file_as_string(RECORD)) != Error.OK:
            return
        var saved = json.get_data().get[Dictionary]()
        if saved:
            self._wins = saved.value().get[Int]("wins").or_else(0)
            self._losses = saved.value().get[Int]("losses").or_else(0)

    def save_record(self):
        var record = Dictionary()
        record["wins"] = self._wins
        record["losses"] = self._losses
        var file = FileAccess.open(RECORD, FileAccess.WRITE)
        if file.is_valid():
            _ = file.store_string(JSON.stringify(record))

    def show_record(self):
        self.record.set_text(String("Wins ", self._wins, ", losses ", self._losses))

    def show_score(self):
        self.left_score.set_text(String(self._left))
        self.right_score.set_text(String(self._right))

    def draw(mut self):
        """The line down the middle."""
        self.node.draw_dashed_line(Vector2(576, 0), Vector2(576, 648), Color(1, 1, 1, 0.25), 4, 16)
