struct Vector2(Defaultable, ImplicitlyCopyable, Movable):
    var x: Float32
    var y: Float32

    def __init__(out self):
        self.x = 0
        self.y = 0

    def __init__(out self, x: Float32, y: Float32):
        self.x = x
        self.y = y

    def __init__(out self, x: Float64, y: Float64):
        self.x = Float32(x)
        self.y = Float32(y)
