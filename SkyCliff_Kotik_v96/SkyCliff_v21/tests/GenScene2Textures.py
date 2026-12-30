#!/usr/bin/env python3
"""Перегенерация процедурных текстур mountain_forest_scene_2 (textures.ts)
в assets/forest/*.webp. Чужой код не запускается: формулы, цвета, сиды и
параметры (размер, normal strength, repeat) перенесены из textures.ts
построчно в numpy. Запуск: python3 tests/GenScene2Textures.py
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "forest")


# ---------- terrainMath: mulberry32 / hash / noise / fbm ----------
def mulberry32(seed):
    a = seed & 0xFFFFFFFF

    def rnd():
        nonlocal a
        a = (a + 0x6D2B79F5) & 0xFFFFFFFF
        t = ((a ^ (a >> 15)) * (1 | a)) & 0xFFFFFFFF
        t = ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xFFFFFFFF)) & 0xFFFFFFFF) ^ t
        return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

    return rnd


def hash2(ix, iz):
    n = np.sin(ix * 127.1 + iz * 311.7) * 43758.5453123
    return n - np.floor(n)


def noise2d(x, z):
    ix, iz = np.floor(x), np.floor(z)
    fx, fz = x - ix, z - iz
    ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a, b = hash2(ix, iz), hash2(ix + 1, iz)
    c, d = hash2(ix, iz + 1), hash2(ix + 1, iz + 1)
    return a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz


def fbm(x, z, octaves=5):
    value = np.zeros_like(np.asarray(x, dtype=float))
    amp, freq, norm = 0.5, 1.0, 0.0
    for _ in range(octaves):
        value = value + amp * noise2d(x * freq, z * freq)
        norm += amp
        freq *= 2.03
        amp *= 0.5
    return value / norm


def periodic_fbm(u, v, scale_x, scale_y, ox, oy, octaves=4):
    ax, ay = u * math.pi * 2, v * math.pi * 2
    n1 = fbm(np.cos(ax) * scale_x + ox,
             np.sin(ax) * scale_x + np.cos(ay) * scale_y + oy, octaves)
    n2 = fbm(np.sin(ay) * scale_y + ox + 11.7,
             np.cos(ax) * scale_x - np.sin(ax) * scale_x * 0.5 + oy - 6.3, octaves)
    return (n1 + n2) * 0.5


def uv_grid(size):
    yy, xx = np.mgrid[0:size, 0:size].astype(float)
    return xx / size, yy / size


# ---------- textures.ts helpers ----------
def build_voronoi(gx, gy, seed):
    rng = mulberry32(seed)
    px = np.array([0.14 + rng() * 0.72 for _ in range(gx * gy)])
    py = np.array([0.14 + rng() * 0.72 for _ in range(gx * gy)])
    return px, py


def sample_voronoi(u, v, gx, gy, pts):
    px, py = pts
    x, y = u * gx, v * gy
    ix, iy = np.floor(x), np.floor(y)
    f1 = np.full_like(x, 99.0)
    f2 = np.full_like(x, 99.0)
    cid = np.zeros(x.shape, dtype=int)
    for oy in (-1, 0, 1):
        cy = ((iy + oy) % gy).astype(int)
        for ox in (-1, 0, 1):
            cx = ((ix + ox) % gx).astype(int)
            idx = cy * gx + cx
            dx = ix + ox + px[idx] - x
            dy = iy + oy + py[idx] - y
            d = np.hypot(dx, dy)
            closer = d < f1
            f2 = np.where(closer, f1, np.minimum(f2, d))
            cid = np.where(closer, idx, cid)
            f1 = np.minimum(f1, d)
    return np.minimum(1, (f2 - f1) * 1.45), f1, cid


def height_to_normal(heights, strength):
    h = heights
    tl, tc, tr = np.roll(np.roll(h, 1, 0), 1, 1), np.roll(h, 1, 0), np.roll(np.roll(h, 1, 0), -1, 1)
    ml, mr = np.roll(h, 1, 1), np.roll(h, -1, 1)
    bl, bc, br = np.roll(np.roll(h, -1, 0), 1, 1), np.roll(h, -1, 0), np.roll(np.roll(h, -1, 0), -1, 1)
    dx = (tr + 2 * mr + br - (tl + 2 * ml + bl)) * strength
    dy = (bl + 2 * bc + br - (tl + 2 * tc + tr)) * strength
    inv = 1 / np.sqrt(dx * dx + dy * dy + 1.0)
    out = np.empty(h.shape + (3,))
    out[..., 0] = (-dx * inv * 0.5 + 0.5) * 255
    out[..., 1] = (-dy * inv * 0.5 + 0.5) * 255
    out[..., 2] = (inv * 0.5 + 0.5) * 255
    return np.round(out).clip(0, 255).astype(np.uint8)


def save_set(name, albedo, heights, rough, normal_strength):
    os.makedirs(OUT, exist_ok=True)
    alb = np.round(np.stack(albedo, -1)).clip(0, 255).astype(np.uint8)
    Image.fromarray(alb).save(os.path.join(OUT, name + ".webp"), quality=90)
    Image.fromarray(height_to_normal(heights, normal_strength)).save(
        os.path.join(OUT, name + "_normal.webp"), quality=95)
    rgh = np.round(rough).clip(0, 255).astype(np.uint8)
    Image.fromarray(np.stack([rgh] * 3, -1)).save(
        os.path.join(OUT, name + "_roughness.webp"), quality=90)
    print(name, "mean", alb.reshape(-1, 3).mean(0).round(1))


def js_hash_frac(expr):
    return expr - np.floor(expr) if isinstance(expr, np.ndarray) else expr % 1


# ---------- buildTerrainTextures: 512, normal 3.6, repeat 28 в террейне ----------
def terrain():
    size = 512
    u, v = uv_grid(size)
    pebbles = build_voronoi(20, 20, 5021)
    rng = mulberry32(4127)
    macro = periodic_fbm(u, v, 1.8, 1.8, 3.1, 7.4, 4)
    fine = periodic_fbm(u, v, 5.2, 5.2, 9.2, -4.1, 3)
    edge, _, _ = sample_voronoi(u, v, 20, 20, pebbles)
    clod = np.power(np.maximum(0, edge), 0.55) * 0.42
    grit = (np.array([rng() for _ in range(size * size)]).reshape(size, size) - 0.5) * 0.08
    h = np.clip(macro * 0.44 + fine * 0.34 + clod * 0.32 + grit, 0, 1)
    val = np.round(148 + h * 92 - (1 - edge) * 32)
    save_set("terrain", (val + 6, val + 2, val - 10), h, 212 + (1 - h) * 38, 3.6)


# ---------- buildBrickTextures: 512, 8 рядов, normal 7.6 ----------
def brick():
    size = 512
    u, v = uv_grid(size)
    rows = 8
    row_cols = [4, 5, 4, 5, 4, 5, 4, 5]
    row_shifts = [0.12, 0.58, 0.37, 0.08, 0.64, 0.29, 0.81, 0.45]
    warp_u = (periodic_fbm(u, v, 3.0, 3.0, 4.7, -2.1, 3) - 0.5) * 0.022
    warp_v = (periodic_fbm(u, v, 3.0, 3.0, -5.3, 3.8, 3) - 0.5) * 0.024
    wu = (u + warp_u + 1) % 1
    wv = (v + warp_v + 1) % 1
    ry = wv * rows
    row_idx = np.floor(ry).astype(int) % rows
    rv = ry - np.floor(ry)
    cols = np.array(row_cols)[row_idx].astype(float)
    shifts = np.array(row_shifts)[row_idx]
    cx = (wu * cols + shifts * cols) % cols
    col_idx = np.floor(cx) % cols
    cu = cx - np.floor(cx)

    def shash(a, b, c, d, mul):
        x = np.sin(a * b + c * d) * mul
        return x - np.floor(x)  # JS: %1 с поправкой на отрицательные

    s_var = shash(col_idx + 1, 127.1, row_idx + 1, 311.7, 43758.5453)
    s_var2 = shash(col_idx + 19, 43.3, row_idx + 5, 197.9, 24634.6345)
    s_var3 = shash(col_idx + 7, 91.7, row_idx + 13, 151.3, 19283.4123)
    fine = periodic_fbm(u, v, 8.5, 8.5, 2.3, -4.1, 3)
    grain = periodic_fbm(u, v, 16.0, 16.0, -3.7, 8.2, 2)
    wear = periodic_fbm(u, v, 2.5, 2.5, 9.1, 5.7, 4)
    aspect = rows / cols
    sx = (cu - 0.5) * 2.0 * aspect
    sy = (rv - 0.5) * 2.0
    edge_rough = (fine - 0.5) * 0.14
    bx = aspect - (0.14 + s_var2 * 0.05) + edge_rough * 0.45
    by = 1.0 - (0.15 + s_var3 * 0.05) + edge_rough * 0.45
    cr = np.minimum(bx, by) * (0.58 + s_var * 0.24)
    qx = np.abs(sx) - (bx - cr)
    qy = np.abs(sy) - (by - cr)
    dist = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - cr

    inset = -dist
    dome = np.power(np.clip(inset / 0.48, 0, 1), 0.52)
    edge_fade = np.minimum(1, inset / 0.07)
    h_stone = 0.16 + dome * 0.68 + (fine - 0.5) * 0.12 + (grain - 0.5) * 0.05
    soot = np.where(s_var2 > 0.8, 0.68, np.where(s_var2 < 0.15, 0.82, 1.0))
    warm_shift = (s_var3 - 0.45) * 14
    cool_shift = (0.5 - s_var) * 12
    base_luma = (74 + s_var * 44 + (wear - 0.5) * 20) * soot
    micro = 0.84 + fine * 0.26 + (grain - 0.5) * 0.1
    fade = 0.86 + edge_fade * 0.14
    r = (base_luma + warm_shift * 0.6 - cool_shift * 0.35) * micro * fade
    g = (base_luma + 2 + warm_shift * 0.25) * micro * fade
    b = (base_luma + 3 - warm_shift * 0.55 + cool_shift * 0.5) * micro * fade
    lichen = np.maximum(0, (periodic_fbm(u, v, 4.4, 4.4, -7.8, 11.3, 4) - 0.64) * 3.0)
    lm = np.minimum(0.42, lichen * dome)
    r, g, b = r * (1 - lm) + 124 * lm, g * (1 - lm) + 132 * lm, b * (1 - lm) + 114 * lm
    rough_stone = 198 + (1 - fine) * 36 + (1 - dome) * 16

    stone = dist < 0
    mt = 44 + fine * 28
    r = np.where(stone, r, mt)
    g = np.where(stone, g, mt + 2)
    b = np.where(stone, b, mt - 1)
    h = np.where(stone, h_stone, 0.04 + fine * 0.1)
    rough = np.where(stone, rough_stone, 244)

    moss_patch = np.maximum(0, (periodic_fbm(u, v, 2.2, 2.2, 14.5, -7.2, 4) - 0.48) * 2.4)
    moss_crevice = np.where(dist >= -0.09, 0.92, np.where(dist >= -0.22, 0.45, 0.12))
    m = np.minimum(0.82, moss_patch * moss_crevice)
    r, g, b = r * (1 - m) + 40 * m, g * (1 - m) + 60 * m, b * (1 - m) + 30 * m
    save_set("brick", (r, g, b), np.clip(h, 0, 1), rough, 7.6)


# ---------- buildSlateTextures: 512, 10x8, normal 5.5, repeat 2 ----------
def slate():
    size = 512
    u, v = uv_grid(size)
    rows, cols = 10, 8
    ry = v * rows
    row_idx = np.floor(ry)
    rv = ry - row_idx
    stagger = np.where(row_idx % 2 == 1, 0.5, 0.0)
    cx = (u * cols + stagger) % cols
    col_idx = np.floor(cx)
    cu = cx - col_idx
    x = np.sin((col_idx + 3) * 91.7 + (row_idx + 5) * 213.3) * 43758.5453
    tile_var = x - np.floor(x)
    fine = periodic_fbm(u, v, 7.0, 4.0, -3.2, 6.8, 3)
    seam = np.where((cu < 0.04) | (cu > 0.96), 0.3, 1.0)
    lip = np.where(rv < 0.14, rv / 0.14, 1.0)
    h = np.clip((0.18 + rv * 0.65 + (fine - 0.5) * 0.08) * seam, 0, 1)
    ao = (0.45 + 0.55 * lip) * (0.55 + 0.45 * seam)
    r = (44 + tile_var * 26 + fine * 16) * ao
    g = (52 + tile_var * 26 + fine * 18) * ao
    b = (60 + tile_var * 24 + fine * 20) * ao
    moss_patch = np.maximum(0, (periodic_fbm(u, v, 2.2, 2.2, 5.5, 11.2, 4) - 0.56) * 2.8)
    m = np.minimum(0.68, moss_patch * np.where(rv < 0.32, 0.95, 0.35))
    r, g, b = r * (1 - m) + 52 * m, g * (1 - m) + 74 * m, b * (1 - m) + 42 * m
    save_set("slate", (r, g, b), h, 148 + (1 - fine) * 48 + m * 55, 5.5)


# ---------- buildHeadstoneTextures: 512, normal 2.4 ----------
def headstone():
    size = 512
    u, v = uv_grid(size)
    rng = mulberry32(8423)
    grain = periodic_fbm(u, v, 8.5, 8.5, 3.7, -5.2, 4)
    streaks = periodic_fbm(u, v, 4.2, 1.3, 1.8, 9.4, 4)
    pit = (np.array([rng() for _ in range(size * size)]).reshape(size, size) - 0.5) * 0.09
    h = np.clip(grain * 0.55 + streaks * 0.35 + pit + 0.05, 0, 1)
    stain = 0.72 + streaks * 0.32
    r = (128 + (grain - 0.5) * 38) * stain
    g = (132 + (grain - 0.5) * 36) * stain
    b = (124 + (grain - 0.5) * 34) * stain
    lichen = np.maximum(0, (periodic_fbm(u, v, 3.6, 3.6, -7.2, 12.1, 4) - 0.64) * 3.2)
    lm = np.minimum(0.45, lichen)
    r, g, b = r * (1 - lm) + 122 * lm, g * (1 - lm) + 138 * lm, b * (1 - lm) + 104 * lm
    save_set("headstone", (r, g, b), h, 198 + (1 - h) * 42, 2.4)


# ---------- buildGraveSoilTextures: 256, normal 3.8, repeat 2 ----------
def grave_soil():
    size = 256
    u, v = uv_grid(size)
    clods = build_voronoi(16, 16, 7319)
    rng = mulberry32(5501)
    n = periodic_fbm(u, v, 3.2, 3.2, 5.1, -2.4, 4)
    edge, _, _ = sample_voronoi(u, v, 16, 16, clods)
    grit = (np.array([rng() for _ in range(size * size)]).reshape(size, size) - 0.5) * 0.1
    h = np.clip(n * 0.55 + np.power(edge, 0.6) * 0.35 + grit, 0, 1)
    r, g, b = 44 + h * 36, 36 + h * 30, 26 + h * 20
    moss = np.maximum(0, (periodic_fbm(u, v, 2.0, 2.0, -8.3, 4.9, 3) - 0.56) * 2.4)
    m = np.minimum(0.62, moss)
    r, g, b = r * (1 - m) + 40 * m, g * (1 - m) + 58 * m, b * (1 - m) + 26 * m
    save_set("grave_soil", (r, g, b), h, 220 + (1 - h) * 32, 3.8)


# ---------- buildCobbleTextures: 512, voronoi 8x8, normal 4.8 ----------
def cobble():
    size = 512
    u, v = uv_grid(size)
    slabs = build_voronoi(8, 8, 9137)
    wx = (periodic_fbm(u, v, 2.0, 2.0, 3.2, -1.7, 3) - 0.5) * 0.03
    wy = (periodic_fbm(u, v, 2.0, 2.0, -4.1, 6.2, 3) - 0.5) * 0.03
    edge, _, cid = sample_voronoi((u + wx + 1) % 1, (v + wy + 1) % 1, 8, 8, slabs)
    fine = periodic_fbm(u, v, 7.2, 7.2, 2.1, 4.9, 3)
    x = np.sin(cid * 78.233) * 43758.5453
    cell_hash = x - np.floor(x)
    stone_mask = np.clip((edge - 0.09) / 0.14, 0, 1)
    h = stone_mask * (0.58 + fine * 0.25) + (1 - stone_mask) * (0.1 + fine * 0.12)
    sr = 88 + cell_hash * 36 + (fine - 0.5) * 20
    sg = 90 + cell_hash * 34 + (fine - 0.5) * 18
    sb = 84 + cell_hash * 30 + (fine - 0.5) * 18
    mr, mg, mb = 38 + fine * 18, 54 + fine * 22, 28 + fine * 12
    r = mr * (1 - stone_mask) + sr * stone_mask
    g = mg * (1 - stone_mask) + sg * stone_mask
    b = mb * (1 - stone_mask) + sb * stone_mask
    rough = np.clip(stone_mask * 195 + (1 - stone_mask) * 244 + (0.5 - fine) * 26, 120, 255)
    save_set("cobble", (r, g, b), h, rough, 4.8)


# ---------- buildPlankTextures: 256, 5 досок, normal 3.6 ----------
def plank():
    size = 256
    u, v = uv_grid(size)
    planks = 5
    pv = v * planks
    p_idx = np.floor(pv)
    local_v = pv - p_idx
    x = np.sin((p_idx + 2) * 53.7) * 43758.5453
    p_var = x - np.floor(x)
    grain = periodic_fbm(u, v, 1.8, 12.0, 2.5 + p_idx * 1.9, 1.4, 4)
    fiber = np.sin((local_v * 24 + grain * 5.0) * math.pi) * 0.5 + 0.5
    seam = np.where((local_v < 0.045) | (local_v > 0.955), 0.25, 1.0)
    h = np.clip((0.35 + grain * 0.35 + fiber * 0.2) * seam, 0, 1)
    ao = 0.45 + 0.55 * seam
    r = (74 + p_var * 28 + grain * 30 + fiber * 12) * ao
    g = (52 + p_var * 20 + grain * 22 + fiber * 8) * ao
    b = (34 + p_var * 12 + grain * 14 + fiber * 6) * ao
    save_set("plank", (r, g, b), h, 205 + (1 - fiber) * 35, 3.6)


# ---------- buildPineBarkTextures: 512, voronoi 22x14, normal 2.5 ----------
def pine_bark():
    size = 512
    u, v = uv_grid(size)
    plates = build_voronoi(22, 14, 6193)
    edge, _, cid = sample_voronoi(u, v, 22, 14, plates)
    streak = periodic_fbm(u, v, 18.0, 4.5, 2.7, -3.1, 3)
    fine = periodic_fbm(u, v, 26.0, 12.0, -5.2, 8.4, 2)
    plate_mask = np.clip((edge - 0.05) / 0.2, 0, 1)
    x = np.sin(cid * 57.3) * 43758.5453
    p_hash = x - np.floor(x)
    h = np.clip(0.28 + plate_mask * (0.34 + streak * 0.24) + (fine - 0.5) * 0.08, 0, 1)
    r = (44 + streak * 16) * (1 - plate_mask) + (74 + p_hash * 22 + (streak - 0.5) * 14 + (fine - 0.5) * 8) * plate_mask
    g = (35 + streak * 12) * (1 - plate_mask) + (56 + p_hash * 16 + (streak - 0.5) * 11 + (fine - 0.5) * 7) * plate_mask
    b = (28 + streak * 10) * (1 - plate_mask) + (44 + p_hash * 12 + (streak - 0.5) * 9 + (fine - 0.5) * 6) * plate_mask
    moss = np.maximum(0, (periodic_fbm(u, v, 3.0, 3.0, 6.4, -7.2, 3) - 0.58) * 2.2)
    m = np.minimum(0.45, moss * (0.45 + (1 - plate_mask) * 0.55))
    r, g, b = r * (1 - m) + 52 * m, g * (1 - m) + 74 * m, b * (1 - m) + 42 * m
    save_set("pine_bark", (r, g, b), h, 218 + (1 - plate_mask) * 26, 2.5)


# ---------- buildRiverStoneTextures: 256, voronoi 6x6, normal 4.2 ----------
def river_stone():
    size = 256
    u, v = uv_grid(size)
    facets = build_voronoi(6, 6, 3923)
    edge, _, _ = sample_voronoi(u, v, 6, 6, facets)
    grain = periodic_fbm(u, v, 6.0, 6.0, -4.4, 2.7, 4)
    vein = np.power(1 - np.abs(periodic_fbm(u, v, 3.2, 3.2, 7.1, -6.3, 3) - 0.5) * 2, 10)
    h = np.clip(grain * 0.58 + edge * 0.36 + vein * 0.08, 0, 1)
    r, g, b = 68 + h * 44 + vein * 28, 78 + h * 44 + vein * 28, 82 + h * 42 + vein * 26
    moss_patch = np.maximum(0, (periodic_fbm(u, v, 2.4, 2.4, -2.5, 9.4, 3) - 0.52) * 2.5)
    m = np.minimum(0.68, moss_patch * (0.4 + (1 - edge) * 0.8))
    r, g, b = r * (1 - m) + 48 * m, g * (1 - m) + 84 * m, b * (1 - m) + 42 * m
    save_set("river_stone", (r, g, b), h, np.minimum(255, 176 + (1 - h) * 46 + m * 22), 4.2)


# ---------- buildPineNeedleCluster: 512, 12 веток, mulberry32(4177) ----------
def pine_cluster():
    size = 512
    rng = mulberry32(4177)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ctx = ImageDraw.Draw(img)
    cx = cy = size * 0.5

    def draw_sprig(sx, sy, base_a, length, needle_scale):
        ex, ey = sx + math.cos(base_a) * length, sy + math.sin(base_a) * length
        ctx.line([sx, sy, ex, ey], fill=(54, 44, 32, 255), width=max(1, round(2.6 * needle_scale)))
        needles = max(24, round(length * 0.34))
        for n in range(needles):
            t = n / (needles - 1)
            bx, by = sx + (ex - sx) * t, sy + (ey - sy) * t
            spread = (1 - t * 0.42) * (18 + rng() * 14) * needle_scale
            for side in (-1, 1):
                na = base_a + side * (0.62 + (rng() - 0.5) * 0.34)
                lum = 0.68 + t * 0.42 + rng() * 0.22
                col = tuple(min(255, round(c * lum)) for c in (62, 98, 58)) + (255,)
                ctx.line([bx, by, bx + math.cos(na) * spread, by + math.sin(na) * spread],
                         fill=col, width=max(1, round((1.5 + rng() * 0.9) * needle_scale)))

    for s in range(12):
        base_a = (s / 12) * math.pi * 2 + (rng() - 0.5) * 0.24
        length = size * (0.31 + rng() * 0.11)
        sx, sy = cx + math.cos(base_a) * 16, cy + math.sin(base_a) * 16
        draw_sprig(sx, sy, base_a, length, 1.0)
        for side in (-1, 1):
            branch_t = 0.35 + rng() * 0.28
            bsx = sx + math.cos(base_a) * length * branch_t
            bsy = sy + math.sin(base_a) * length * branch_t
            draw_sprig(bsx, bsy, base_a + side * (0.58 + rng() * 0.22),
                       length * (0.36 + rng() * 0.12), 0.78)
    img.save(os.path.join(OUT, "pine_cluster.webp"), quality=90)
    print("pine_cluster done")


def log_end():
    # getLogEndTex из forestBuilders: годичные кольца на торце бревна
    size = 256
    img = Image.new("RGB", (size, size))
    px = img.load()
    stops = [(0.0, (156, 120, 80)), (0.28, (200, 166, 118)), (0.75, (217, 190, 144)),
             (0.9, (169, 133, 90)), (1.0, (88, 65, 43))]
    for y in range(size):
        for x in range(size):
            d = min(1.0, math.hypot(x - 128, y - 128) / 126)
            for i in range(len(stops) - 1):
                if stops[i][0] <= d <= stops[i + 1][0]:
                    t = (d - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
                    px[x, y] = tuple(round(stops[i][1][c] + (stops[i + 1][1][c] - stops[i][1][c]) * t)
                                     for c in range(3))
                    break
    ctx = ImageDraw.Draw(img, "RGBA")
    r = 10
    while r < 118:
        pts = []
        a = 0.0
        while a <= math.pi * 2 + 0.1:
            wob = math.sin(a * 3 + r * 0.2) * 2.2 + math.cos(a * 5 - r * 0.1) * 1.4
            pts.append((128 + math.cos(a) * (r + wob), 128 + math.sin(a) * (r + wob)))
            a += 0.2
        ctx.line(pts, fill=(92, 62, 34, round(255 * (0.28 + (r % 3) * 0.08))), width=2)
        r += 6 + (r % 5)
    for ang in (0.4, 2.55, 4.7):
        ctx.line([128 + math.cos(ang) * 4, 128 + math.sin(ang) * 4,
                  128 + math.cos(ang) * 92, 128 + math.sin(ang) * 92],
                 fill=(66, 42, 22, 140), width=2)
    img.save(os.path.join(OUT, "log_end.webp"), quality=90)
    print("log_end done")


def rune_emblem():
    # getRuneEmblemTex: золотое гало + ромб-спираль
    size = 128
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - 64, y - 64)
            if d < 54:
                t = d / 54
                if t < 0.5:
                    a = 0.88 + (0.35 - 0.88) * (t / 0.5)
                    col = (255, 224 - round(48 * t / 0.5), 138 - round(72 * t / 0.5))
                else:
                    a = 0.35 * (1 - (t - 0.5) / 0.5)
                    col = (255, 176 - round(36 * (t - 0.5) / 0.5), 66 - round(26 * (t - 0.5) / 0.5))
                px[x, y] = col + (round(255 * a),)
    ctx = ImageDraw.Draw(img)
    ctx.line([(64, 22), (94, 54), (64, 102), (36, 56), (64, 34), (80, 56), (64, 78), (52, 58)],
             fill=(255, 240, 184, 255), width=8, joint="curve")
    img.save(os.path.join(OUT, "rune_emblem.webp"), quality=90)
    print("rune_emblem done")


def bell_glow():
    # getBellGlowTex
    size = 128
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    stops = [(0.0, (210, 246, 255, 0.92)), (0.28, (98, 208, 255, 0.56)),
             (0.62, (48, 158, 255, 0.18)), (1.0, (30, 120, 255, 0.0))]
    for y in range(size):
        for x in range(size):
            d = min(1.0, math.hypot(x - 64, y - 64) / 60)
            for i in range(3):
                if stops[i][0] <= d <= stops[i + 1][0]:
                    t = (d - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
                    px[x, y] = tuple(round(stops[i][1][c] + (stops[i + 1][1][c] - stops[i][1][c]) * t)
                                     if c < 3 else round(255 * (stops[i][1][3] + (stops[i + 1][1][3] - stops[i][1][3]) * t))
                                     for c in range(4))
                    break
    img.save(os.path.join(OUT, "bell_glow.webp"), quality=90)
    print("bell_glow done")


def bell_leaf():
    # getBellLeafTex: градиент + жилки
    img = Image.new("RGB", (128, 256))
    px = img.load()
    for y in range(256):
        t = 1 - y / 255
        if t < 0.55:
            col = tuple(round(a + (b - a) * t / 0.55) for a, b in zip((39, 79, 48), (70, 130, 75)))
        else:
            col = tuple(round(a + (b - a) * (t - 0.55) / 0.45) for a, b in zip((70, 130, 75), (121, 186, 109)))
        for x in range(128):
            px[x, y] = col
    ctx = ImageDraw.Draw(img, "RGBA")
    ctx.line([64, 256, 64, 8], fill=(182, 232, 162, 122), width=3)
    for i in range(1, 8):
        y = 240 - i * 30
        for side in (-1, 1):
            pts = []
            for k in range(21):
                t = k / 20
                qx = (1 - t) ** 2 * 64 + 2 * (1 - t) * t * (64 + side * 26) + t * t * (64 + side * 52)
                qy = (1 - t) ** 2 * y + 2 * (1 - t) * t * (y - 8) + t * t * (y - 28)
                pts.append((qx, qy))
            ctx.line(pts, fill=(168, 224, 150, 87), width=2)
    img.save(os.path.join(OUT, "bell_leaf.webp"), quality=90)
    print("bell_leaf done")


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1:
        globals()[sys.argv[1]]()
        raise SystemExit
    terrain()
    brick()
    slate()
    headstone()
    grave_soil()
    cobble()
    plank()
    pine_bark()
    river_stone()
    pine_cluster()
    log_end()
    rune_emblem()
    bell_glow()
    bell_leaf()
