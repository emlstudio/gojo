from godot import *


struct Peer(Script):
    var node: Node
    var log: String

    def host(self, port: Int) -> Int:
        var peer = ENetMultiplayerPeer.new()
        peer.set_bind_ip("127.0.0.1")
        var error = peer.create_server(port)
        self.node.get_multiplayer().set_multiplayer_peer(peer)
        return error

    def join(self, port: Int) -> Int:
        var peer = ENetMultiplayerPeer.new()
        var error = peer.create_client("127.0.0.1", port)
        self.node.get_multiplayer().set_multiplayer_peer(peer)
        return error

    def shout(mut self):
        _ = self.node.rpc("hear", 7, "é", Vector2(1, 2))
        _ = self.node.rpc("whisper")
        self.log += "shouted "

    def sender(self) -> String:
        var multiplayer = self.node.get_multiplayer()
        var id = multiplayer.get_remote_sender_id()
        return "me" if id == multiplayer.get_unique_id() else "server" if id == 1 else String(id)

    # Anyone may say something, and hears it too.
    # @rpc("any_peer", "call_local")
    def hear(mut self, number: Int, text: String, where: Vector2):
        self.log += String("heard ", number, " ", text, " ", where.y, " from ", self.sender(), " ")
        if self.node.get_multiplayer().is_server():
            _ = self.node.rpc("order", [1, 2, 3])

    # @rpc("any_peer")
    def whisper(mut self):
        self.log += String("whisper from ", self.sender(), " ")

    # @rpc
    def order(mut self, numbers: List[Int]):
        self.log += String("ordered ", len(numbers), " by ", self.sender(), " ")

    def bye(mut self):  # @rpc("any_peer", "call_remote", "unreliable_ordered", 2)
        self.log += "bye "

    def secret(mut self):
        self.log += "secret "
