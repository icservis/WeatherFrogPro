"""An iPhone 18 Pro with a picture on its screen, rendered without a window and with a clear background.

    blender -b --factory-startup -P Tools/store/phone.py -- <screen.png> <out.png> --size 1320x2868
            [--turn 0,0,0] [--middle 0,0] [--height 0.8] [--lens 0] [--samples 64]

All measures are points of the screen (402 x 874), taken from the proportions of the simulator's own frame.
`--turn` are degrees about x, y and z. `--middle` is where the middle of the phone stands in the picture, from -0.5
to 0.5, and `--height` how much of the picture's height it takes. `--lens 0` looks at it without perspective.
"""
import argparse
import math
import sys

import bpy
from mathutils import Euler, Vector

SCREEN = (402, 874)
SCREEN_RADIUS = 62
RIM = 18
DEPTH = 53
ISLAND = (125, 37, 14)


def outline(width, height, radius, steps=14):
    """Apple's rounded corner, which begins before the circle does. Counterclockwise from the lower right."""
    r = radius
    pieces = [
        ((1.52866498, 0), (1.08849296, 0), (0.86840694, 0), (0.63149379, 0.07491139)),
        ((0.63149379, 0.07491139), (0.37282383, 0.16905956), (0.16905956, 0.37282383), (0.07491139, 0.63149379)),
        ((0.07491139, 0.63149379), (0, 0.86840694), (0, 1.08849296), (0, 1.52866498)),
    ]
    corner = []
    for a, b, c, d in pieces:
        for step in range(steps):
            t = step / steps
            corner.append(tuple(
                (1 - t) ** 3 * a[i] + 3 * (1 - t) ** 2 * t * b[i] + 3 * (1 - t) * t ** 2 * c[i] + t ** 3 * d[i]
                for i in (0, 1)))
    corner.append((0, 1.52866498))
    x, y = width / 2, height / 2
    right_up = [(x - u * r, y - v * r) for u, v in reversed(corner)]
    left_up = [(-x + u * r, y - v * r) for u, v in corner]
    left_down = [(-x + u * r, -y + v * r) for u, v in reversed(corner)]
    right_down = [(x - u * r, -y + v * r) for u, v in corner]
    return right_up + left_up + left_down + right_down


def lofted(name, rings, material, closed=(True, True)):
    """A body through outlines of the same number of points: [(points, z), ...] from back to front."""
    count = len(rings[0][0])
    points = [(x, y, z) for ring, z in rings for x, y in ring]
    faces = [
        (r * count + i, r * count + (i + 1) % count, (r + 1) * count + (i + 1) % count, (r + 1) * count + i)
        for r in range(len(rings) - 1) for i in range(count)]
    if closed[0]:
        faces.append(tuple(reversed(range(count))))
    if closed[1]:
        faces.append(tuple(range((len(rings) - 1) * count, len(rings) * count)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    for face in mesh.polygons:
        face.use_smooth = len(face.vertices) == 4
    mesh.materials.append(material)
    body = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(body)
    return body


def rounded(width, height, radius, depth, edge, middle=0.0):
    """Rings of a slab whose long edges are rounded by `edge`."""
    rings = []
    for front in (False, True):
        for step in range(9):
            turn = math.pi / 2 * step / 8
            inset = edge * (1 - (math.cos(turn) if front else math.sin(turn)))
            z = depth / 2 - edge + edge * (math.sin(turn) if front else math.cos(turn))
            rings.append((outline(width - 2 * inset, height - 2 * inset, radius - inset), middle + (z if front else -z)))
    return rings


def metal(name, color, roughness, bands=()):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Metallic"].default_value = 1
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Base Color"].default_value = (*color, 1)
    if bands:
        # The thin strips of the antennas, by place along the edge.
        place = nodes.new("ShaderNodeNewGeometry")
        parts = nodes.new("ShaderNodeSeparateXYZ")
        links.new(nodes.new("ShaderNodeTexCoord").outputs["Object"], parts.inputs[0])
        nodes.remove(place)
        total = None
        for axis, at in bands:
            near = nodes.new("ShaderNodeMath")
            near.operation = "COMPARE"
            links.new(parts.outputs[axis], near.inputs[0])
            near.inputs[1].default_value, near.inputs[2].default_value = at, 1.7
            if total is None:
                total = near
            else:
                both = nodes.new("ShaderNodeMath")
                both.operation = "MAXIMUM"
                links.new(total.outputs[0], both.inputs[0])
                links.new(near.outputs[0], both.inputs[1])
                total = both
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        links.new(total.outputs[0], mix.inputs["Factor"])
        mix.inputs["A"].default_value = (*color, 1)
        mix.inputs["B"].default_value = (*(value * 0.45 for value in color), 1)
        links.new(mix.outputs["Result"], shader.inputs["Base Color"])
    return material


def glass(name, color=(0.002, 0.002, 0.003), roughness=0.06):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Specular IOR Level"].default_value = 0.35
    return material


def shining(name, picture=None, color=(0, 0, 0)):
    """Shows its colours as they are, whatever the light."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    light, end = nodes.new("ShaderNodeEmission"), nodes.new("ShaderNodeOutputMaterial")
    light.inputs["Color"].default_value = (*color, 1)
    if picture:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(picture)
        texture.interpolation, texture.extension = "Cubic", "EXTEND"
        links.new(texture.outputs["Color"], light.inputs["Color"])
    links.new(light.outputs[0], end.inputs["Surface"])
    return material


def flat(name, points, z, material, frame=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, y, z) for x, y in points], [], [tuple(range(len(points)))])
    mesh.materials.append(material)
    if frame:
        layer = mesh.uv_layers.new()
        for loop in mesh.loops:
            x, y, _ = mesh.vertices[loop.vertex_index].co
            layer.data[loop.index].uv = (x / frame[0] + 0.5, y / frame[1] + 0.5)
    body = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(body)
    return body


def phone(picture):
    width, height = SCREEN[0] + 2 * RIM, SCREEN[1] + 2 * RIM
    radius, front = SCREEN_RADIUS + RIM, DEPTH / 2
    silver = (0.62, 0.64, 0.67)
    bands = [(1, height / 2 - 92), (1, -height / 2 + 92), (0, width / 2 - 92), (0, -width / 2 + 92)]
    parts = [lofted("Body", rounded(width, height, radius, DEPTH, 8), metal("Metal", silver, 0.26, bands))]
    # The cover glass stands a hair proud of the metal.
    inset = 5.2
    parts.append(lofted("Cover", [
        (outline(width - 2 * inset, height - 2 * inset, radius - inset), front - 1),
        (outline(width - 2 * inset, height - 2 * inset, radius - inset), front + 0.5),
        (outline(width - 2 * inset - 1, height - 2 * inset - 1, radius - inset - 0.5), front + 0.9),
    ], glass("Black glass")))
    parts.append(flat("Screen", outline(*SCREEN, SCREEN_RADIUS), front + 1.0, shining("Picture", picture), SCREEN))
    wide, high, top = ISLAND
    island = flat("Island", outline(wide, high, high / 2 / 1.0 * 0.66), front + 1.1, shining("Island black"))
    # A capsule, for which the corners above are too long.
    bpy.data.objects.remove(island)
    r = high / 2
    turns = [math.pi * step / 40 for step in range(41)]
    capsule = [(wide / 2 - r + r * math.sin(t), r * math.cos(t)) for t in turns]
    capsule += [(-wide / 2 + r - r * math.sin(t), -r * math.cos(t)) for t in turns]
    middle = SCREEN[1] / 2 - top - r
    parts.append(flat("Island", [(x, y + middle) for x, y in reversed(capsule)], front + 1.1, shining("Island black")))
    lens = [(wide / 2 - r + 6.2 * math.cos(t * 2), middle + 6.2 * math.sin(t * 2)) for t in turns[:-1]]
    parts.append(flat("Lens", lens, front + 1.2, shining("Lens", color=(0.0035, 0.004, 0.009))))
    # Buttons: side, place from the top, length.
    key = metal("Keys", tuple(value * 0.96 for value in silver), 0.22)
    for side, start, length in [(-1, 160, 33), (-1, 221, 63), (-1, 300, 63), (1, 262, 102), (1, 560, 66)]:
        proud = 0.4 if start == 560 else 3.2
        # Lies on its side: its length along y, its depth along x.
        body = lofted("Key", rounded(17, length, 8, 8, 1.6), key)
        body.rotation_euler = (0, side * math.pi / 2, 0)
        body.location = (side * (width / 2 - 4 + proud), height / 2 - start - length / 2, 0)
        parts.append(body)
    whole = bpy.data.objects.new("Phone", None)
    bpy.context.collection.objects.link(whole)
    for part in parts:
        part.parent = whole
    return whole, height


def lamp(name, place, size, power, color=(1, 1, 1)):
    light = bpy.data.lights.new(name, "AREA")
    light.shape, light.size, light.size_y = "RECTANGLE", *size
    light.energy, light.color = power, color
    body = bpy.data.objects.new(name, light)
    body.location = place
    body.rotation_euler = (-Vector(place)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(body)


def studio():
    world = bpy.data.worlds.new("Studio")
    bpy.context.scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    # Light above, dark towards the ground, so that round edges show their shape.
    ramp, parts = nodes.new("ShaderNodeValToRGB"), nodes.new("ShaderNodeSeparateXYZ")
    links.new(nodes.new("ShaderNodeTexCoord").outputs["Generated"], parts.inputs[0])
    links.new(parts.outputs["Y"], ramp.inputs[0])
    ramp.color_ramp.elements[0].color = (0.10, 0.11, 0.13, 1)
    ramp.color_ramp.elements[1].color = (0.85, 0.90, 1.0, 1)
    links.new(ramp.outputs[0], nodes["Background"].inputs[0])
    nodes["Background"].inputs[1].default_value = 0.75


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("screen")
    parser.add_argument("out")
    parser.add_argument("--size", default="1320x2868")
    parser.add_argument("--turn", default="0,0,0")
    parser.add_argument("--middle", default="0,0")
    parser.add_argument("--height", type=float, default=0.8)
    parser.add_argument("--lens", type=float, default=0)
    parser.add_argument("--samples", type=int, default=64)
    asked = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    for old in list(bpy.data.objects):
        bpy.data.objects.remove(old)
    scene = bpy.context.scene
    whole, height = phone(asked.screen)
    whole.rotation_euler = Euler([math.radians(float(v)) for v in asked.turn.split(",")], "XYZ")
    studio()
    wide, high = (int(v) for v in asked.size.split("x"))
    camera = bpy.data.cameras.new("Camera")
    eye = bpy.data.objects.new("Camera", camera)
    bpy.context.collection.objects.link(eye)
    scene.camera = eye
    seen = height / asked.height
    right, up = (float(v) for v in asked.middle.split(","))
    camera.sensor_fit = "VERTICAL"
    camera.clip_end = 100_000
    if asked.lens:
        camera.sensor_height, camera.lens = 24, asked.lens
        distance = seen * asked.lens / 24
    else:
        camera.type, camera.ortho_scale, distance = "ORTHO", seen, 5_000
    eye.location = (0, 0, distance)
    # Moves the picture and not the eye, so that the phone keeps its shape.
    scale = max(wide, high)
    camera.shift_x, camera.shift_y = -right * wide / high, -up
    if scale == wide:
        camera.sensor_fit = "HORIZONTAL"
    render = scene.render
    render.engine, render.film_transparent = "CYCLES", True
    render.resolution_x, render.resolution_y, render.resolution_percentage = wide, high, 100
    render.image_settings.file_format, render.image_settings.color_mode = "PNG", "RGBA"
    render.filepath = asked.out
    scene.view_settings.view_transform = "Standard"
    scene.cycles.samples, scene.cycles.use_denoising = asked.samples, False
    scene.cycles.filter_width = 1.1
    scene.cycles.max_bounces = 4
    graphics = bpy.context.preferences.addons["cycles"].preferences
    graphics.compute_device_type = "METAL"
    graphics.get_devices()
    for device in graphics.devices:
        device.use = True
    scene.cycles.device = "GPU"
    # Long lamps beside the phone draw the bright lines along its edges.
    lamp("Left", (-900, 300, 700), (250, 1600), 9e6)
    lamp("Right", (1000, -100, 500), (200, 1500), 6e6, (0.95, 0.97, 1))
    lamp("Top", (0, 1300, 500), (900, 250), 7e6)
    bpy.ops.render.render(write_still=True)


main()
