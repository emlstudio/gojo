from std.ffi import external_call

from .generated.functions import GodotFunctions
from .host import Handle, Text, ptr


struct Godot(GodotFunctions):
    """Godot's own functions."""

    @staticmethod
    def after[T: Handle](seconds: Float64, object: T, method: String):
        """Calls a method of an object later, by its name, if the object is still there then. The method can't
        take arguments. The time doesn't pass while the game is paused, unless the node runs then too."""
        var name = Text(method)
        external_call["gojo_host_after", NoneType](seconds, object.instance_id(), ptr(name))
        _ = method.byte_length()  # keeps the name alive until here

    @staticmethod
    def print[*Ts: Writable](*values: *Ts, sep: String = " "):
        """Prints to Godot's Output panel. Mojo's own print only reaches the terminal."""
        var line = String()
        comptime for i in range(values.__len__()):
            comptime if i > 0:
                line += sep
            line += String(values[i])
        var text = Text(line)
        external_call["gojo_host_print", NoneType](ptr(text))
        _ = line.byte_length()  # keeps the line alive until here
