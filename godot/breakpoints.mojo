"""What Gojo adds to its copy of the scripts while there are breakpoints."""
from std.ffi import external_call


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
    def stop(self, line: Int):
        """Called before each line."""
        if not __is_run_in_comptime_interpreter:
            self.here[].line = Int64(line)
            if (self.here[].ask + line)[] != 0:
                external_call["gojo_host_line", NoneType](self.here)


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
