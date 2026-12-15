"""Build the original modular board meshes with Blender 5.3 in background mode."""

import argparse
from pathlib import Path
import sys

import bmesh
import bpy


def material(name, hex_rgb, roughness, metallic=0.0):
    def linear(channel):
        value = channel / 255
        return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4

    color = tuple(linear(int(hex_rgb[i : i + 2], 16)) for i in (0, 2, 4)) + (1.0,)
    result = bpy.data.materials.new(name)
    result.diffuse_color = color
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return result


def clipped_square(half, cut):
    edge = half - cut
    return [(edge, half), (-edge, half), (-half, edge), (-half, -edge),
            (-edge, -half), (edge, -half), (half, -edge), (half, edge)]


def ring_mesh(name, rings, bands, materials):
    """Create a closed mesh with counterclockwise rings listed bottom to top."""
    sides = len(rings[0][0])
    vertices = [(x, y, z) for contour, z in rings for x, y in contour]
    faces = [tuple(reversed(range(sides)))]
    for lower in range(0, len(vertices) - sides, sides):
        upper = lower + sides
        for point in range(sides):
            following = (point + 1) % sides
            faces.append((lower + point, lower + following, upper + following, upper + point))
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    for board_material in materials:
        mesh.materials.append(board_material)
    sides_per_band = [slot for slot in bands[:-1] for _ in range(sides)]
    for polygon, slot in zip(mesh.polygons, [bands[0]] + sides_per_band + bands[-1:]):
        polygon.material_index = slot
    mesh.update()
    board_object = bpy.data.objects.new(name, mesh)
    return board_object


def tile(name, layers, bands, materials):
    rings = [(clipped_square(half, clip), height) for half, clip, height in layers]
    return ring_mesh(name, rings, bands, materials)


def rail_profile(z, outer, inner, tip_outer, tip_inner):
    # Mirrored mitres meet at the four table corners after 90° rotations.
    return ([(tip_inner, inner), (-tip_inner, inner), (-tip_outer, outer), (tip_outer, outer)], z)


def trap_marks(accent):
    marks = []
    contour = [(0.416, 0.416), (0.307, 0.419), (0.419, 0.307)]
    for quarter in range(4):
        marks.append(ring_mesh(f"TrapCorner{quarter + 1}", [(contour, 0.018), (contour, 0.029)],
                               [0, 0], [accent]))
        contour = [(-y, x) for x, y in contour]
    return marks


def walnut_uv(obj):
    uv = obj.data.uv_layers.new(name="WalnutUV")
    for loop in obj.data.loops:
        vertex = obj.data.vertices[loop.vertex_index].co
        uv.uv[loop.index].vector = (vertex.x / 5.2, (vertex.y + vertex.z) / 2.3)


def corner_hardware(brass, recess):
    plate = [(-0.47, 0.28), (0.25, 0.31), (0.31, 0.23),
             (0.28, -0.47), (0.12, -0.37), (0.11, -0.04), (-0.06, 0.12), (-0.36, 0.13)]
    plate.reverse()
    inset = [(x * 0.91, y * 0.91) for x, y in plate]
    bracket = ring_mesh("CornerBracket", [(plate, 0.135), (plate, 0.162), (inset, 0.185)],
                        [1, 0, 0], [brass, recess])
    rivet = ring_mesh("CornerRivet", [(clipped_square(0.075, 0.034), 0.185),
                                    (clipped_square(0.058, 0.025), 0.207)],
                     [1, 1], [brass, recess])
    return [bracket, rivet]


def check_asset(asset_name, objects):
    triangles = 0
    for obj in objects:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        try:
            if not all(e.is_manifold and e.is_contiguous for e in bm.edges):
                raise ValueError(f"{obj.name} has open or inconsistent edges")
            if bm.calc_volume(signed=True) <= 0 or any(f.calc_area() <= 0.000001 for f in bm.faces):
                raise ValueError(f"{obj.name} has inverted normals or degenerate faces")
        finally:
            bm.free()
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)
    print(f"BOARD_ASSET_OK {asset_name} meshes={len(objects)} triangles={triangles}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--blend", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1 :])
    args.output.mkdir(parents=True, exist_ok=True)
    args.blend.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    slate_edge = material("Slate | bevel", "263d39", 0.87)
    slate_face = material("Slate | top", "182c29", 0.91)
    danger_edge = material("Ochre | trap rim", "86523c", 0.78, 0.08)
    danger_face = material("Clay | trap bed", "583931", 0.91)
    danger_accent = material("Ochre | trap corners", "bd9263", 0.74)
    event_edge = material("Verdigris | octagonal rim", "638e88", 0.78, 0.12)
    event_face = material("Jade | event bed", "335b58", 0.82)
    wood_dark = material("Walnut | recessed edge", "33251d", 0.77)
    wood = material("Walnut | rail", "483125", 0.73)
    brass = material("Brass | inlay", "aa8250", 0.54, 0.34)
    aged_brass = material("Brass | patina", "56432c", 0.68, 0.28)

    ordinary = tile("SlateTile",
                    [(0.493, 0.025, -0.153), (0.493, 0.025, -0.014),
                     (0.474, 0.034, 0.016)], [0, 0, 1], [slate_edge, slate_face])
    trap = tile("TrapTile",
                [(0.481, 0.048, -0.153), (0.481, 0.048, -0.029),
                 (0.451, 0.064, 0.020), (0.407, 0.079, 0.019),
                 (0.371, 0.094, -0.025)], [0, 1, 1, 2, 3],
                [slate_edge, danger_edge, danger_edge, danger_face])
    event = tile("EventTile",
                 [(0.481, 0.048, -0.153), (0.481, 0.048, -0.037),
                  (0.457, 0.065, 0.013), (0.449, 0.180, 0.014),
                  (0.418, 0.167, 0.033), (0.362, 0.143, 0.027)],
                 [0, 0, 1, 2, 2, 3], [slate_edge, slate_face, event_edge, event_face])
    rail = ring_mesh("WalnutRail",
                     [rail_profile(-0.49, -0.33, 0.28, 8.10, 7.52),
                      rail_profile(-0.35, -0.37, 0.28, 8.14, 7.52),
                      rail_profile(-0.18, -0.37, 0.28, 8.14, 7.52),
                      rail_profile(-0.13, -0.36, 0.28, 8.13, 7.52),
                      rail_profile(0.075, -0.36, 0.28, 8.13, 7.52),
                      rail_profile(0.138, -0.28, 0.20, 8.05, 7.60)],
                     [0, 1, 2, 1, 1, 1], [wood_dark, wood, brass])
    rail_trim = ring_mesh("RailInlay",
                         [rail_profile(0.137, -0.10, -0.046, 7.70, 7.70),
                          rail_profile(0.142, -0.10, -0.046, 7.70, 7.70)],
                         [0, 0], [brass])
    walnut_uv(rail)
    walnut_uv(rail_trim)
    corners = corner_hardware(brass, aged_brass)
    assets = {"tile_normal": [ordinary], "tile_trap": [trap, *trap_marks(danger_accent)],
              "tile_event": [event], "table_rail": [rail, rail_trim], "table_corner": corners}
    for name, objects in assets.items():
        collection = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(collection)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            collection.objects.link(obj)
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects) > 1:
            bpy.ops.object.join()
            objects = [bpy.context.view_layer.objects.active]
        check_asset(name, objects)
        result = bpy.ops.export_scene.gltf(filepath=str(args.output / f"{name}.glb"),
                                           export_format="GLB", use_selection=True)
        if "FINISHED" not in result:
            raise RuntimeError(f"glTF export failed for {name}")
    ordinary.location.x = -1.18
    event.location.x = 1.18
    rail.location.y = -1.45
    corners[0].location = (2.28, 0, 0)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(args.blend))


if __name__ == "__main__":
    main()
