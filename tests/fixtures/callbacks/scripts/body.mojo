from godot import *


struct Body(Script):
    var node: RigidBody2D
    var steps: Int

    def integrate_forces(mut self, state: PhysicsDirectBodyState2D):
        self.steps += 1
        state.set_linear_velocity(Vector2(7, 0))
