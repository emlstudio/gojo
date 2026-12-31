import json
import os
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gen_api  # noqa: E402

SAMPLE = json.load(open(os.path.join(ROOT, "tests/tools/api_sample.json")))


class GenApi(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.out = gen_api.generate(SAMPLE)

    def test_method_with_a_plain_argument(self):
        self.assertIn('''
    def set_position(self, position: Vector2):
        var _a0 = position
        var _args: Array[Address, 1] = [_ptr(_a0)]
        _host_call({}, self.instance_id(), _ptr(_args), None)
'''.format(self.number("Node2D", "set_position")), self.out.mojo)

    def test_classes_inherit_through_traits(self):
        self.assertIn("trait Node2DMethods(NodeMethods):\n", self.out.mojo)
        self.assertIn("struct Node2D(Node2DMethods):\n", self.out.mojo)
        self.assertIn("trait ObjectMethods(Handle):\n", self.out.mojo)

    def test_singleton_methods_are_static_and_keep_simple_defaults(self):
        self.assertIn('''struct Input:
''', self.out.mojo)
        self.assertIn('''
    @staticmethod
    def is_action_pressed(action: String, exact_match: Bool = False) -> Bool:
        var _a0 = Text(action)
        var _a1 = UInt8(1) if exact_match else UInt8(0)
        var _ret = UInt8(0)
        var _args: Array[Address, 2] = [_ptr(_a0), _ptr(_a1)]
        _host_call({}, 0, _ptr(_args), _ptr(_ret))
        return _ret != 0
'''.format(self.number("Input", "is_action_pressed")), self.out.mojo)

    def test_object_arguments_accept_subclasses(self):
        self.assertIn("def add_child[T0: NodeMethods](self, node: T0, force_readable_name: Bool = False, internal: Int = 0):", self.out.mojo)

    def test_returned_objects(self):
        self.assertIn("return Node(borrowed=_ret)", self.out.mojo)  # Node.get_parent
        self.assertIn("return Resource(taken=_ret)", self.out.mojo)  # Resource.duplicate

    def test_only_reference_counted_handles_count(self):
        resource = self.out.mojo.split("struct Resource(")[1].split("\nstruct ")[0]
        node = self.out.mojo.split("struct Node(")[1].split("\nstruct ")[0]
        self.assertIn("_release(self.id)", resource)
        self.assertNotIn("_release", node)

    def test_names_that_are_mojo_keywords_get_an_underscore(self):
        self.assertEqual(gen_api.safe_name("from"), "from_")
        self.assertEqual(gen_api.safe_name("position"), "position")

    def test_methods_named_like_a_handle_method_get_an_underscore(self):
        self.assertEqual(gen_api.method_name("is_valid"), "is_valid_")  # Tween.is_valid
        self.assertEqual(gen_api.method_name("from"), "from_")
        self.assertEqual(gen_api.method_name("get_name"), "get_name")

    def test_class_named_like_a_gojo_name_is_renamed(self):
        self.assertEqual(gen_api.type_name("Script"), "GodotScript")

    def test_unsupported_methods_are_counted(self):
        # emit_signal, connect, set_script and get_connected_joypads
        self.assertEqual(self.out.skipped, 4)
        self.assertNotIn("emit_signal", self.out.mojo)

    def test_method_table(self):
        self.assertIn('{ "Node2D", "set_position", 743155724, "p", \'v\', 0 },', self.out.table)
        self.assertIn('"Input", "is_action_pressed", 1558498928, "np", \'p\', GOJO_SINGLETON }', self.out.table)
        self.assertIn('"Node", "add_child", 3863233950, "opp", \'v\', 0 }', self.out.table)

    def test_enums(self):
        self.assertIn("struct Side:\n    comptime SIDE_LEFT: Int = 0\n", self.out.mojo)
        self.assertNotIn("Variant.Type", self.out.mojo)

    def test_output_is_stable(self):
        again = gen_api.generate(SAMPLE)
        self.assertEqual((again.mojo, again.table, again.hash), (self.out.mojo, self.out.table, self.out.hash))

    def number(self, class_name, method):
        rows = [r for r in self.out.table.splitlines() if r.startswith("{ ")]
        return next(i for i, r in enumerate(rows) if '"{}", "{}"'.format(class_name, method) in r)


if __name__ == "__main__":
    unittest.main()
