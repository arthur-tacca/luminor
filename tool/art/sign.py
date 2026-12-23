"""The name of the game as a sign: letters with a lit face, and the bulb for
the dot of the "i"."""
import math
import os
import bpy
from kit import *

FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'looks', 'starlight', 'exo2-extrabold.ttf')


def _word(text, font, size, depth, bevel, offset, mat, at):
    curve = bpy.data.curves.new('word', 'FONT')
    curve.body, curve.font, curve.size = text, font, size
    curve.extrude, curve.bevel_depth, curve.bevel_resolution = depth, bevel, 4
    curve.offset = offset
    curve.space_character = 1.03
    o = bpy.data.objects.new('word', curve)
    bpy.context.collection.objects.link(o)
    o.location = at
    curve.materials.append(mat)
    return o


def _across(colours, power, wide):
    """Lit in one colour at the left and another at the right."""
    m = bpy.data.materials.new('across')
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (0, 0, 0, 1)
    b.inputs['Roughness'].default_value = 0.15
    b.inputs['Coat Weight'].default_value = 0.6
    tex = n.new('ShaderNodeTexCoord')
    sep = n.new('ShaderNodeSeparateXYZ')
    span = n.new('ShaderNodeMapRange')
    span.inputs['From Max'].default_value = wide
    ramp = n.new('ShaderNodeValToRGB')
    el = ramp.color_ramp.elements
    el[0].color, el[1].color = rgb(colours[0]), rgb(colours[-1])
    for i, c in enumerate(colours[1:-1]):
        el.new((i + 1) / (len(colours) - 1)).color = rgb(c)
    l.new(tex.outputs['Object'], sep.inputs[0])
    l.new(sep.outputs['X'], span.inputs['Value'])
    l.new(span.outputs[0], ramp.inputs[0])
    l.new(ramp.outputs[0], b.inputs['Emission Color'])
    b.inputs['Emission Strength'].default_value = power
    return m


def sign():
    """Lies in the plane, its left end at 0. Gives how wide it is."""
    font = bpy.data.fonts.load(FONT)
    # Without the dot, which is the bulb.
    text = 'Lum\u0131nor'
    metalled = paint('#5b3fae', rough=0.25, metal=0.65, coat=0.6)
    body = _word(text, font, 1.0, 0.09, 0.022, 0.0, metalled, (0, 0, 0))
    bpy.context.view_layer.update()
    wide = body.dimensions.x
    face = _across(['#a98dff', '#d8b8ff', '#ffa2ec', '#ff86c4'], 1.0, wide)
    _word(text, font, 1.0, 0.012, 0.006, -0.026, face, (0, 0, 0.112))
    # The "i" ends where the word does when it is the last of it.
    upto = _word('Lum\u0131', font, 1.0, 0, 0, 0, metalled, (0, 0, -5))
    bpy.context.view_layer.update()
    right = upto.bound_box[0][0] + upto.dimensions.x
    bpy.data.objects.remove(upto)
    x = right - 0.095
    ball(0.115, at=(x, 0.688, 0.06), mat=paint('#ffc628', rough=0.08, coat=1, glow='#ffcb3a', power=0.95), scale=(1, 1.06, 1))
    ball(0.05, at=(x - 0.012, 0.7, 0.175), mat=glow('#fffbe0', 1.2), scale=(1, 1, 0.3))
    rod(0.06, 0.05, at=(x, 0.578, 0.06), mat=metal('#c79a4a', 0.25), turn=(90, 0, 0), round=0.008)
    return wide


def stage(wide):
    world('#7f8cc0', '#1a1e30', 0.5)
    area((wide / 2 - 3, 3.0, 4.5), (wide / 2, 0.3, 0), 2.4, 260, '#fff6ec')
    area((wide / 2 + 3, -3.0, 2.0), (wide / 2, 0.3, 0), 2.4, 60, '#ff9ae0')
    # From a little below, for the letters to be seen to stand out.
    middle = (wide / 2, 0.36, 0)
    camera((wide / 2, 0.36 - 1.7, 9), middle, ortho=wide + 0.5)
