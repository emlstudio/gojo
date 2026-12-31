from std.ffi import external_call

from .generated.functions import GodotFunctions
from .host import Text, ptr


struct Godot(GodotFunctions):
    """Godot's own functions."""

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
