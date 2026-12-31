from godot import *


struct Clicker(Script):
    """Methods that Godot calls on only some kinds of node."""

    var node: Button
    var presses: Int
    var on: Bool
    var keys: String
    var told: Int

    def pressed(mut self):
        self.presses += 1

    def toggled(mut self, toggled_on: Bool):
        self.on = toggled_on

    def get_tooltip(self, at_position: Vector2) -> String:
        return "at " + String(at_position.x)

    def can_drop_data(self, at_position: Vector2, data: Variant) -> Bool:
        return data.type_name() == "String"

    def shortcut_input(mut self, event: InputEvent):
        self.keys += "shortcut "

    def unhandled_key_input(mut self, event: InputEvent):
        self.keys += "key "

    def notification(mut self, what: Int):
        if what == Node.NOTIFICATION_WM_CLOSE_REQUEST:
            self.told += 1
