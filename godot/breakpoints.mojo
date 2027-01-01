"""What Gojo adds to its copy of the scripts while there are breakpoints."""
from std.ffi import external_call

from .convert import field_type, store_field
from .host import Text


struct Here(ImplicitlyCopyable, Movable):
    """GojoHere in gojo_abi.h: where a method is."""

    var ask: Pointer[UInt8, MutUntrackedOrigin]
    var line: Int64


struct Place(ImplicitlyCopyable, Movable):
    var here: Pointer[Here, MutUntrackedOrigin]

    @always_inline
    def __init__(out self, here: Pointer[Here, MutUntrackedOrigin]):
        self.here = here

    @always_inline
    def stop[names: StaticString = "", *Ts: AnyType](self, line: Int, *values: *Ts):
        """Called before each line, with the variables that have a value there. Nothing looks at them until
        the game stops, so that they can stay in registers."""
        if not __is_run_in_comptime_interpreter:
            self.here[].line = Int64(line)
            if self.here[].ask.unsafe_offset(line)[] != 0:
                if external_call["gojo_host_line", UInt8](self.here) != 0:
                    comptime for i in range(Ts.length):
                        show(names, i, values[i])
                    external_call["gojo_host_stop", NoneType](self.here)


@always_inline
def show[T: AnyType](names: StaticString, i: Int, value: T):
    """Tells the debugger what a variable is, if it is something for Godot or can be written as text."""
    comptime if field_type[T]() != 0:
        tell(names, i, store_field(value))
    elif conforms_to(T, Writable):
        var text = String(value)
        tell(names, i, Text(text))
        _ = text^


@no_inline
def tell(names: StaticString, i: Int, value: Text):
    external_call["gojo_host_local", NoneType](Int(names.unsafe_ptr()), Int64(names.byte_length()), Int64(i), Pointer(to=value))


struct running:
    """Which method runs, for as long as its `with` lasts."""

    var place: Place

    @always_inline
    def __init__(out self, path: StaticString, name: StaticString, script: Int = 0):
        if __is_run_in_comptime_interpreter:
            self.place = Place(Pointer[Here, MutUntrackedOrigin](unsafe_from_address=8))
        else:
            self.place = Place(external_call["gojo_host_enter", Pointer[Here, MutUntrackedOrigin]](Int(path.unsafe_ptr()), Int64(path.byte_length()), Int(name.unsafe_ptr()), Int64(name.byte_length()), script))

    @always_inline
    def __init__[T: AnyType](out self, path: StaticString, name: StaticString, ref script: T):
        self = Self(path, name, Int(Pointer(to=script)))

    @always_inline
    def __enter__(self) -> Place:
        return self.place

    @always_inline
    def __exit__(self):
        if not __is_run_in_comptime_interpreter:
            external_call["gojo_host_leave", NoneType](self.place.here)
