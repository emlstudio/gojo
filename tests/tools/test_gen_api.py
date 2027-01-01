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
        self.assertIn("def _unowned(id: UInt64) -> Self:", resource)
        self.assertNotIn("_unowned", node)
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
        self.assertEqual(self.out.skipped, 1)
        self.assertNotIn("tween_await", self.out.mojo)  # takes a Signal

    def test_arrays_are_lists(self):
        self.assertIn('''
    def get_children(self, include_internal: Bool = False) -> List[Node]:
        return _call_boxed[List[Node]]({}, self.instance_id(), [include_internal._store()])
'''.format(self.number("Node", "get_children")), self.out.mojo)
        self.assertIn("def set_polygon(self, polygon: List[Vector2]):", self.out.mojo)
        self.assertIn("def get_connected_joypads() -> List[Int]:", self.out.mojo)

    def test_packed_arrays_go_in_one_piece(self):
        self.assertIn("_call_boxed[Variant]({}, self.instance_id(), [_packed(polygon, 35)])".format(self.number("Polygon2D", "set_polygon")), self.out.mojo)

    def test_types_of_arrays(self):
        types = {"Array": "List[Variant]", "typedarray::StringName": "List[String]", "typedarray::PackedVector2Array": "List[List[Vector2]]",
                 "typedarray::Array": "List[List[Variant]]", "PackedByteArray": "List[UInt8]", "PackedInt32Array": "List[Int]", "PackedFloat32Array": "List[Float64]"}
        generator = gen_api.Generator(SAMPLE)
        for godot, mojo in types.items():
            self.assertEqual((generator.kind(godot), generator.mojo_type(godot)), ("b", mojo))
        self.assertIsNone(generator.kind("typedarray::Nothing"))

    def test_variants(self):
        self.assertIn("def set_shader_parameter(self, param: String, value: Variant):", self.out.mojo)

    def test_any_number_of_arguments(self):
        self.assertIn('''
    def call(self, method: String, *args: Variant) -> Variant:
        var _args: List[Text] = [method._store()]
        for _i in range(len(args)):
            _args.append(args[_i]._store())
        return _call_boxed[Variant]({}, self.instance_id(), _args^)
'''.format(self.number("Object", "call")), self.out.mojo)

    def test_boxed_defaults(self):
        self.assertIn("blend_shapes: List[List[Variant]] = List[List[Variant]](), lods: Dictionary = Dictionary(box=0), flags: Int = 0)", self.out.mojo)
        self.assertIn("def get_string(self, name: Variant = Variant()) -> String:", self.out.mojo)  # 0, which Mojo can't make a Variant of at compile time
        self.assertIn("(Variant(0) if name.is_null() else name)._store()", self.out.mojo)

    def test_functions(self):
        self.assertIn('''
    @staticmethod
    def randf_range(from_: Float64, to: Float64) -> Float64:
        return _call_function[Float64]({}, [from_._store(), to._store()])
'''.format(self.function("randf_range")), self.out.functions)
        self.assertIn("def push_error(*args: Variant):", self.out.functions)
        self.assertIn("def lerp(from_: Variant, to: Variant, weight: Variant) -> Variant:", self.out.functions)
        self.assertIn("def var_to_bytes(variable: Variant) -> List[UInt8]:", self.out.functions)
        self.assertIn('{ "randf_range", 92296394, { 3, 3 }, 3, false },', self.out.function_table)
        self.assertIn('{ "push_error", 2648703342, {}, 0, true },', self.out.function_table)
        for name in ["sin", "max", "instance_from_id"]:  # Mojo has the first two, and handles have from_id
            self.assertNotIn("def {}(".format(name), self.out.functions)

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

    def function(self, name):
        rows = [r for r in self.out.function_table.splitlines() if r.startswith("{ ")]
        return next(i for i, r in enumerate(rows) if '"{}"'.format(name) in r)

    def number(self, class_name, method):
        rows = [r for r in self.out.table.splitlines() if r.startswith("{ ")]
        return next(i for i, r in enumerate(rows) if '"{}", "{}"'.format(class_name, method) in r)


if __name__ == "__main__":
    unittest.main()
