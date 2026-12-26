"""Pedras de granito arredondado (matacão). Uso: blender -b -P ferramentas/gerar_pedras.py"""
import math
from pathlib import Path

import bpy
from mathutils import Vector, noise

SAIDA = str(Path(__file__).resolve().parent.parent / "assets/modelos/pedras.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)

for k in range(4):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1.0)
    ob = bpy.context.object
    ob.name = f"Pedra{k}"
    semente = Vector((k * 13.7, k * 5.1, k * 9.3))
    esc = Vector(((1.0, 0.82, 0.72), (1.1, 0.95, 0.6), (0.85, 1.05, 0.85), (1.15, 0.75, 0.66))[k])
    # Planos de fratura: cortam a esfera e dão a silhueta de pedra, não de batata.
    planos = []
    for j in range(9):
        d = noise.random_unit_vector() if j else Vector((0, 0, 1))
        planos.append((d, 0.68 + 0.25 * noise.random()))
    for v in ob.data.vertices:
        d = v.co.normalized()
        r = 1.0 + 0.22 * noise.fractal(d * 1.3 + semente, 0.9, 2.0, 3)
        for n, dist in planos:
            c = d.dot(n)
            if c > 0.05:
                lim = dist / c
                if lim < r:
                    r = lim + (r - lim) * 0.12
        r += 0.035 * noise.fractal(d * 5 + semente, 0.8, 2.1, 4)
        r -= 0.03 * max(0, noise.noise(d * 9 + semente)) ** 2
        v.co = Vector((d.x * r * esc.x, d.y * r * esc.y, d.z * r * esc.z))
    for p in ob.data.polygons:
        p.use_smooth = True
    m = ob.modifiers.new("dec", "DECIMATE")
    m.ratio = 0.25
bpy.ops.export_scene.gltf(filepath=SAIDA, export_apply=True, export_materials="NONE", export_yup=True)
