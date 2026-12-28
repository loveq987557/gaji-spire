#!/usr/bin/env python3
"""
Precision Sprite Slicer & Manifest Generator for 《茄芷袋尖塔》(Gaji Spire).
Slices all 39 hand-drawn watercolor assets from source_sheet.jpg into clean
transparent PNGs / scene backdrops, builds PWA icons, generates sprite_manifest.json,
and optionally renders a QA contact sheet.
"""

from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

PROJECT_ROOT = Path(r"c:\Users\Tingyuan\Desktop\解謎專案\gaji-spire")
SPRITES_DIR = PROJECT_ROOT / "assets" / "sprites"
SOURCE_SHEET = SPRITES_DIR / "source_sheet.jpg"

# Warm cream paper background sampled from source_sheet.jpg
CREAM_RGB = np.array([245.0, 237.0, 220.0], dtype=np.float32)

# ---------------------------------------------------------------------------
# Exact crop boxes (left, top, right, bottom) on the 2000x1500 source sheet.
# Every cutout box is positioned strictly inside its rounded frame and above
# the Chinese caption text underneath.
# ---------------------------------------------------------------------------
CUTOUT_BOXES: Dict[str, Tuple[int, int, int, int]] = {
    # Food (8)
    "rice_bowl": (100, 125, 316, 302),
    "scallion_pancake": (352, 128, 568, 300),
    "fried_chicken": (102, 390, 276, 594),
    "boba_tea": (334, 380, 468, 595),
    "stinky_tofu": (514, 446, 720, 594),
    "oyster_omelette": (754, 448, 964, 594),
    "beef_noodle": (98, 666, 322, 868),
    "mango_ice": (362, 676, 542, 845),
    # Items & Relics (12)
    "blue_white_slipper": (578, 686, 754, 840),
    "kuai_kuai": (798, 668, 956, 842),
    "rice_cooker": (102, 946, 284, 1098),
    "gaji_bag": (326, 922, 492, 1100),
    "red_stool": (542, 926, 702, 1098),
    "window_grille": (756, 926, 954, 1100),
    "fanny_pack": (654, 1178, 780, 1266),
    "amulet": (790, 1166, 906, 1266),
    "fortune_sticks": (914, 1166, 980, 1266),
    "tiger_tooth": (1004, 1166, 1086, 1266),
    "tudigong_staff": (1104, 1166, 1212, 1266),
    "mazu_pouch": (1234, 1166, 1340, 1266),
    # Animals (4)
    "black_cat": (1052, 472, 1196, 684),
    "black_bear": (1228, 440, 1426, 684),
    "swallowtail": (1462, 424, 1664, 592),
    "mikado_pheasant": (1702, 422, 1906, 592),
    # Characters / Enemies / NPCs / Boss (6)
    "paper_effigy": (1040, 760, 1330, 1102),
    "temple_parade": (1462, 654, 1692, 850),
    "glove_puppet": (1732, 652, 1892, 850),
    "karen_customer": (1372, 920, 1518, 1100),
    "drunkard": (1550, 920, 1680, 1098),
    "wanjie_boss": (1720, 912, 1906, 1100),
    # UI Chrome & Stat Icons (7)
    "ui_card_frame": (656, 1314, 832, 1414),
    "ui_tag_1": (840, 1314, 948, 1362),
    "ui_tag_2": (840, 1365, 948, 1414),
    "ui_heart": (966, 1322, 1058, 1410),
    "ui_shield": (1066, 1320, 1150, 1414),
    "ui_fragment": (1156, 1320, 1252, 1414),
    "ui_energy": (1260, 1322, 1334, 1414),
}

# Scene backdrops cropped strictly inside rounded brown box borders (zero corner frame pixels)
SCENE_BOXES: Dict[str, Tuple[int, int, int, int]] = {
    "bg_yushan_azalea": (1464, 108, 1898, 368),
    "bg_shop": (106, 1176, 340, 1398),
    "bg_kitchen": (386, 1176, 622, 1398),
    "bg_lantern_alley": (1376, 1176, 1614, 1398),
    "bg_old_street": (1660, 1176, 1898, 1398),
}

# Sprites that have genuine enclosed see-through holes (handles, stool legs, strap loops, iron grille)
CLEAR_INTERIOR_CREAM: set[str] = {
    "gaji_bag",
    "red_stool",
    "fanny_pack",
    "amulet",
    "window_grille",
}

# Per-sprite flood-fill threshold overrides (default is 28.0)
BG_THRESHOLDS: Dict[str, float] = {
    "ui_card_frame": 20.0,
    "ui_tag_1": 20.0,
    "ui_tag_2": 20.0,
    "rice_bowl": 24.0,
    "scallion_pancake": 24.0,
    "stinky_tofu": 24.0,
    "mango_ice": 24.0,
    "fried_chicken": 24.0,
    "tiger_tooth": 22.0,
    "paper_effigy": 24.0,
    "karen_customer": 24.0,
    "drunkard": 24.0,
}


def estimate_border_bg(arr: np.ndarray) -> np.ndarray:
    """Estimate local cream background RGB from the outermost border pixels."""
    top = arr[0, :, :]
    bot = arr[-1, :, :]
    left = arr[:, 0, :]
    right = arr[:, -1, :]
    border = np.concatenate([top, bot, left, right], axis=0)
    # Filter to pixels reasonably close to cream so stray edge strokes don't skew median
    dist = np.linalg.norm(border - CREAM_RGB, axis=1)
    cream_like = border[dist < 40.0]
    if len(cream_like) >= 20:
        return np.median(cream_like, axis=0).astype(np.float32)
    return CREAM_RGB.copy()


def remove_cream_background(
    crop: Image.Image,
    threshold: float = 28.0,
    feather_band: float = 14.0,
    pad: int = 4,
    clear_interior_holes: bool = False,
    soft_rect_edges: bool = False,
) -> Image.Image:
    """
    Flood-fill remove uniform warm cream background starting from all outer edges,
    preserving interior cream/white areas (unless clear_interior_holes=True for
    genuine see-through loops/cutouts), with soft anti-aliased edge feathering.
    """
    rgb = np.array(crop.convert("RGB"), dtype=np.float32)
    h, w, _ = rgb.shape
    bg_rgb = estimate_border_bg(rgb)

    # Color distance to local cream background
    dist = np.linalg.norm(rgb - bg_rgb[None, None, :], axis=2)

    # Identify candidate background pixels
    is_bg_cand = dist < threshold

    # Flood-fill from all 4 borders (and a 1px virtual exterior)
    visited = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Optionally clear enclosed cream holes (e.g., handle loops, stool legs, window grille)
    if clear_interior_holes:
        interior_cream = (dist < (threshold * 0.92)) & (~visited)
        labeled_h, n_holes = ndimage.label(interior_cream)
        if n_holes > 0:
            hole_sizes = ndimage.sum(interior_cream, labeled_h, range(1, n_holes + 1))
            for idx, sz in enumerate(hole_sizes, start=1):
                if sz >= 16:
                    visited[labeled_h == idx] = True

    # Build soft alpha mask:
    # - Flood-filled bg pixels => alpha 0
    # - Foreground pixels immediately adjacent (within 2px) to bg with intermediate
    #   cream distance get smooth anti-aliased alpha ramp so there is no hard jagged halo
    alpha = np.where(visited, 0.0, 255.0).astype(np.float32)

    # Find 1-2px boundary ring inside foreground touching background
    dilated_bg_1 = ndimage.binary_dilation(visited, iterations=1)
    ring_1 = dilated_bg_1 & (~visited)
    dilated_bg_2 = ndimage.binary_dilation(visited, iterations=2)
    ring_2 = dilated_bg_2 & (~dilated_bg_1)

    # Soft feather on ring_1 based on color distance
    hi = threshold + feather_band
    ramp_1 = np.clip((dist - (threshold * 0.7)) / (hi - threshold * 0.7), 0.0, 1.0)
    alpha[ring_1] = np.minimum(alpha[ring_1], ramp_1[ring_1] * 255.0)

    # Gentle feather on ring_2 only if still very close to cream
    ramp_2 = np.clip((dist - (threshold * 0.85)) / (hi - threshold * 0.85), 0.0, 1.0)
    close_cream_2 = ring_2 & (dist < hi)
    alpha[close_cream_2] = np.minimum(alpha[close_cream_2], (0.35 + 0.65 * ramp_2[close_cream_2]) * 255.0)

    # Slight color decontamination on semi-transparent edge pixels to remove cream fringe
    semi = (alpha > 5.0) & (alpha < 250.0)
    out_rgb = rgb.copy()
    if np.any(semi):
        a = (alpha[semi] / 255.0)[:, None]
        # Blend out a fraction of bg_rgb contribution safely
        decont = (rgb[semi] - (1.0 - a) * bg_rgb[None, :] * 0.55) / np.maximum(a + (1.0 - a) * 0.45, 0.25)
        out_rgb[semi] = np.clip(decont, 0.0, 255.0)

    # Softly fade outer 8px on bottom/left/right for smoky aura sprites (e.g. wanjie_boss)
    if soft_rect_edges:
        fade = 10
        ys, xs = np.indices((h, w))
        edge_d = np.minimum(np.minimum(xs, w - 1 - xs), h - 1 - ys).astype(np.float32)
        edge_ramp = np.clip(edge_d / float(fade), 0.0, 1.0)
        alpha *= edge_ramp

    # Remove tiny isolated speckle noise (< 12px) disconnected from main foreground
    fg_mask = alpha > 24.0
    labeled, num_features = ndimage.label(fg_mask)
    if num_features > 1:
        sizes = ndimage.sum(fg_mask, labeled, range(1, num_features + 1))
        for idx, sz in enumerate(sizes, start=1):
            if sz < 12:
                alpha[labeled == idx] = 0.0

    rgba = np.dstack([out_rgb.astype(np.uint8), np.clip(alpha, 0, 255).astype(np.uint8)])
    img = Image.fromarray(rgba)

    # Tight auto-trim with small padding
    bbox = img.getbbox()
    if bbox:
        x0 = max(0, bbox[0] - pad)
        y0 = max(0, bbox[1] - pad)
        x1 = min(w, bbox[2] + pad)
        y1 = min(h, bbox[3] + pad)
        img = img.crop((x0, y0, x1, y1))

    return img


def slice_title_hero(sheet: Image.Image) -> Image.Image:
    """
    Slice top-center hero banner (茄芷袋高塔 + 左右古廟 + 紅燈籠).
    Cleans out the horizontal outer sheet frame bar (y=44..66) on the left/right
    of the spire handle so the hero blends seamlessly onto #F4EBDC paper.
    """
    # Crop from x=586..1434, y=42..410
    x0, y0, x1, y1 = 586, 42, 1434, 410
    crop = sheet.crop((x0, y0, x1, y1)).convert("RGB")
    arr = np.array(crop, dtype=np.float32)

    # Local cream color inside the banner (e.g., around y=30..45 in crop, x=20..80)
    cream = np.median(arr[30:45, 20:80, :], axis=(0, 1))

    # In the original sheet, the outer top frame bar sits at y=44..66 (crop y=2..24).
    # The tower handle sits near x=965..1035 in sheet => crop x=379..449.
    # Clean the horizontal frame strip cleanly on left (x < 368) and right (x > 460) for y < 26.
    arr[:26, :368, :] = cream
    arr[:26, 460:, :] = cream

    # Also clean the tiny 2px strip of outer gaji border above y=4 (y=0..3) outside handle
    # Handle top starts around y=42..44 (crop y=0..2), so leave x=368..460 untouched.
    return Image.fromarray(arr.astype(np.uint8))


def slice_border_gaji_strip(sheet: Image.Image) -> Image.Image:
    """
    Extract a 100% seamlessly tileable horizontal strip of the top red-green-blue
    woven Gaji border (1 full R-G-B repeat cycle, 197x40 px).
    """
    # Measured exact repeat period = 197 px, starting at white divider x=112..309, y=3..43
    strip = sheet.crop((112, 3, 309, 43)).convert("RGB")
    return strip


def create_pwa_icons(gaji_bag: Image.Image, border_strip: Image.Image) -> None:
    """
    Generate crisp PWA app icons (180, 192, 512) using the sliced gaji_bag.png
    centered on a warm cream rounded square framed by the woven Gaji border.
    """
    base_size = 512
    canvas = Image.new("RGBA", (base_size, base_size), (0, 0, 0, 0))

    # Build tiled Gaji border background for the outer frame
    tile_w, tile_h = border_strip.size
    frame_img = Image.new("RGBA", (base_size, base_size), (244, 235, 220, 255))
    # Tile border strip along top, bottom, left, right
    border_thick = 34
    scaled_strip = border_strip.resize((int(tile_w * border_thick / tile_h), border_thick), Image.Resampling.LANCZOS)
    sw, sh = scaled_strip.size
    for x in range(0, base_size + sw, sw):
        frame_img.paste(scaled_strip, (x, 0))
        frame_img.paste(scaled_strip, (x, base_size - sh))
    rot_strip = scaled_strip.rotate(90, expand=True)
    rw, rh = rot_strip.size
    for y in range(0, base_size + rh, rh):
        frame_img.paste(rot_strip, (0, y))
        frame_img.paste(rot_strip, (base_size - rw, y))

    # Inner warm cream card with thin vintage brown border
    draw = ImageDraw.Draw(frame_img)
    pad = border_thick
    draw.rounded_rectangle(
        [pad, pad, base_size - pad, base_size - pad],
        radius=36,
        fill=(244, 235, 220, 255),
        outline=(118, 86, 58, 255),
        width=6,
    )

    # Paste centered gaji_bag with generous padding
    max_bag = int(base_size * 0.66)
    bw, bh = gaji_bag.size
    scale = min(max_bag / bw, max_bag / bh)
    bag_resized = gaji_bag.resize((int(bw * scale), int(bh * scale)), Image.Resampling.LANCZOS)
    bx = (base_size - bag_resized.width) // 2
    by = (base_size - bag_resized.height) // 2
    frame_img.alpha_composite(bag_resized, (bx, by))

    # Mask to rounded square for crisp app icon silhouette
    mask = Image.new("L", (base_size, base_size), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle([0, 0, base_size - 1, base_size - 1], radius=96, fill=255)
    canvas.paste(frame_img, (0, 0), mask)

    for sz in (180, 192, 512):
        out = canvas if sz == base_size else canvas.resize((sz, sz), Image.Resampling.LANCZOS)
        out.save(SPRITES_DIR / f"pwa_icon_{sz}.png", optimize=True)


def build_sprite_manifest() -> Dict:
    """
    Build sprite_manifest.json mapping 100% of icon strings across all data/*.json,
    Godot IconRenderer aliases, and mobile-web icons to the 39 sliced PNGs.
    """
    icons: Dict[str, str] = {
        # ===== Food Cards (15) & aliases =====
        "rice_bowl": "rice_bowl.png",
        "scallion_pancake": "scallion_pancake.png",
        "fried_chicken": "fried_chicken.png",
        "boba_tea": "boba_tea.png",
        "bubble_tea": "boba_tea.png",
        "milk_tea": "boba_tea.png",
        "stinky_tofu": "stinky_tofu.png",
        "oyster_omelette": "oyster_omelette.png",
        "beef_noodle": "beef_noodle.png",
        "mango_ice": "mango_ice.png",
        "shaved_ice": "mango_ice.png",
        "salty_chicken": "fried_chicken.png",
        "pig_blood_cake": "stinky_tofu.png",
        "meatball": "oyster_omelette.png",
        "xiaolongbao": "rice_bowl.png",
        "ginger_duck": "beef_noodle.png",
        "buddha_jumps_wall": "rice_cooker.png",
        "banquet_feast": "rice_bowl.png",
        # ===== Item Cards (15) & Relics (14) =====
        "blue_white_slipper": "blue_white_slipper.png",
        "slipper": "blue_white_slipper.png",
        "kuai_kuai": "kuai_kuai.png",
        "rice_cooker": "rice_cooker.png",
        "gaji_bag": "gaji_bag.png",
        "bag": "gaji_bag.png",
        "red_stool": "red_stool.png",
        "window_grille": "window_grille.png",
        "fanny_pack": "fanny_pack.png",
        "amulet": "amulet.png",
        "talisman": "amulet.png",
        "fortune_sticks": "fortune_sticks.png",
        "tiger_tooth": "tiger_tooth.png",
        "tudigong_staff": "tudigong_staff.png",
        "mazu_pouch": "mazu_pouch.png",
        "abacus": "window_grille.png",
        "beer_glass": "boba_tea.png",
        "easycard": "ui_tag_1.png",
        "electric_fan": "window_grille.png",
        "florida_water": "mazu_pouch.png",
        "green_oil": "kuai_kuai.png",
        "mosquito_coil": "fortune_sticks.png",
        "plastic_bag": "gaji_bag.png",
        "tiffin_box": "rice_cooker.png",
        "almanac": "ui_card_frame.png",
        "candy_jar": "mazu_pouch.png",
        "hairpin": "tudigong_staff.png",
        "old_photo": "bg_old_street.png",
        "piggy_bank": "fanny_pack.png",
        "sewing_tin": "rice_cooker.png",
        "soup_bowl": "rice_bowl.png",
        "straw_hat": "tudigong_staff.png",
        "tea_kettle": "rice_cooker.png",
        # ===== Animal Cards (15) & aliases =====
        "black_cat": "black_cat.png",
        "orange_cat": "black_cat.png",
        "leopard_cat": "black_cat.png",
        "cat": "black_cat.png",
        "black_bear": "black_bear.png",
        "bear": "black_bear.png",
        "swallowtail": "swallowtail.png",
        "butterfly": "swallowtail.png",
        "mikado_pheasant": "mikado_pheasant.png",
        "blue_magpie": "mikado_pheasant.png",
        "magpie": "mikado_pheasant.png",
        "formosan_dog": "black_bear.png",
        "dog": "black_bear.png",
        "masked_civet": "black_cat.png",
        "macaque": "black_bear.png",
        "monkey": "black_bear.png",
        "pangolin": "tiger_tooth.png",
        "sika_deer": "black_bear.png",
        "deer": "black_bear.png",
        "fiddler_crab": "tiger_tooth.png",
        "crab": "tiger_tooth.png",
        "salmon": "swallowtail.png",
        "fish": "swallowtail.png",
        "sea_turtle": "mikado_pheasant.png",
        "turtle": "mikado_pheasant.png",
        "tree_frog": "swallowtail.png",
        "frog": "swallowtail.png",
        # ===== Plant Cards (15) & aliases =====
        "azalea": "bg_yushan_azalea.png",
        "taiwan_lily": "bg_yushan_azalea.png",
        "orchid": "bg_yushan_azalea.png",
        "banyan_tree": "tudigong_staff.png",
        "cypress_tree": "tudigong_staff.png",
        "acacia_tree": "tudigong_staff.png",
        "incense_cedar": "fortune_sticks.png",
        "bamboo": "fortune_sticks.png",
        "tree": "tudigong_staff.png",
        "basil": "kuai_kuai.png",
        "betel_nut": "kuai_kuai.png",
        "aiyu_jelly": "mango_ice.png",
        "giant_taro": "window_grille.png",
        "prickly_ash": "mazu_pouch.png",
        "shell_ginger": "mazu_pouch.png",
        "stinging_nettle": "window_grille.png",
        # ===== Enemies (14) & Characters =====
        "wanjie_boss": "wanjie_boss.png",
        "wanjie_demon_lord": "wanjie_boss.png",
        "lion_dance": "temple_parade.png",
        "temple_parade": "temple_parade.png",
        "paper_effigy": "paper_effigy.png",
        "glove_puppet": "glove_puppet.png",
        "karen_customer": "karen_customer.png",
        "drunkard": "drunkard.png",
        "phone_ghost": "paper_effigy.png",
        "fog_clock": "paper_effigy.png",
        "old_tv": "karen_customer.png",
        "modem": "karen_customer.png",
        "microphone": "drunkard.png",
        "bicycle": "drunkard.png",
        "umbrella": "glove_puppet.png",
        "cockroach": "blue_white_slipper.png",
        "mosquito": "swallowtail.png",
        "moth": "swallowtail.png",
        # ===== Events (10) =====
        "craft": "glove_puppet.png",
        "feather": "mikado_pheasant.png",
        "ferry": "bg_old_street.png",
        "fishing": "bg_yushan_azalea.png",
        "lantern": "bg_lantern_alley.png",
        "shell": "mazu_pouch.png",
        "ship": "bg_old_street.png",
        "boat": "bg_old_street.png",
        "spirit_lantern": "paper_effigy.png",
        "tea_cup": "bg_kitchen.png",
        # ===== Map / UI / Status Icons =====
        "heart": "ui_heart.png",
        "hp": "ui_heart.png",
        "shield": "ui_shield.png",
        "block": "ui_shield.png",
        "fragment": "ui_fragment.png",
        "crystal": "ui_fragment.png",
        "energy": "ui_energy.png",
        "lightning": "ui_energy.png",
        "battle": "temple_parade.png",
        "sword": "tudigong_staff.png",
        "elite": "wanjie_boss.png",
        "boss": "wanjie_boss.png",
        "skull": "wanjie_boss.png",
        "shop": "bg_shop.png",
        "store": "bg_shop.png",
        "rest": "bg_kitchen.png",
        "campfire": "bg_kitchen.png",
        "stove": "bg_kitchen.png",
        "event": "bg_lantern_alley.png",
        "question": "fortune_sticks.png",
        "relic": "mazu_pouch.png",
        "chest": "fanny_pack.png",
        "coin": "fanny_pack.png",
        "gold": "fanny_pack.png",
        "cards": "ui_card_frame.png",
        "deck": "ui_card_frame.png",
        "poison": "stinky_tofu.png",
    }

    manifest = {
        "icons": icons,
        "scenes": {
            "title": "title_spire_temple.png",
            "yushan": "bg_yushan_azalea.png",
            "shop": "bg_shop.png",
            "kitchen": "bg_kitchen.png",
            "lantern_alley": "bg_lantern_alley.png",
            "old_street": "bg_old_street.png",
            "border_strip": "border_gaji_strip.png",
        },
        "ui": {
            "heart": "ui_heart.png",
            "shield": "ui_shield.png",
            "fragment": "ui_fragment.png",
            "energy": "ui_energy.png",
            "card_frame": "ui_card_frame.png",
            "tag_1": "ui_tag_1.png",
            "tag_2": "ui_tag_2.png",
        },
        "pwa_icons": {
            "180": "pwa_icon_180.png",
            "192": "pwa_icon_192.png",
            "512": "pwa_icon_512.png",
        },
    }
    return manifest


def verify_manifest_coverage(manifest: Dict) -> List[str]:
    """Verify 100% of icon strings in data/*.json exist in manifest['icons'] and on disk."""
    missing: List[str] = []
    data_dir = PROJECT_ROOT / "data"

    def walk(obj, fname: str) -> None:
        if isinstance(obj, dict):
            for k, v in obj.items():
                if "icon" in k.lower() and isinstance(v, str):
                    if v not in manifest["icons"]:
                        missing.append(f"{fname}:{v}")
                walk(v, fname)
        elif isinstance(obj, list):
            for item in obj:
                walk(item, fname)

    for jf in sorted(data_dir.glob("*.json")):
        walk(json.loads(jf.read_text(encoding="utf-8")), jf.name)

    for section in ("icons", "scenes", "ui", "pwa_icons"):
        for k, png in manifest[section].items():
            if not (SPRITES_DIR / png).exists():
                missing.append(f"MISSING_FILE:{section}.{k}->{png}")

    return missing


def make_checkerboard(w: int, h: int, cell: int = 12) -> Image.Image:
    ys, xs = np.indices((h, w))
    chk = ((xs // cell) + (ys // cell)) % 2
    arr = np.where(chk[:, :, None] == 0, 215, 175).astype(np.uint8)
    rgb = np.repeat(arr, 3, axis=2)
    return Image.fromarray(rgb)


def generate_qa_contact_sheet(filenames: List[str], out_path: Path) -> None:
    """Render all sliced PNGs onto a checkerboard contact sheet with labels."""
    cols = 6
    cell_w, cell_h = 260, 230
    label_h = 28
    rows = (len(filenames) + cols - 1) // cols

    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (40, 40, 44))
    draw = ImageDraw.Draw(sheet)

    for idx, fname in enumerate(filenames):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell_w, r * cell_h

        # Checkerboard box
        pad = 6
        box_w = cell_w - pad * 2
        box_h = cell_h - label_h - pad * 2
        chk = make_checkerboard(box_w, box_h)
        sheet.paste(chk, (x0 + pad, y0 + pad))

        im = Image.open(SPRITES_DIR / fname).convert("RGBA")
        iw, ih = im.size
        scale = min((box_w - 8) / iw, (box_h - 8) / ih, 1.0)
        nw, nh = max(1, int(iw * scale)), max(1, int(ih * scale))
        im_r = im.resize((nw, nh), Image.Resampling.LANCZOS)

        px = x0 + pad + (box_w - nw) // 2
        py = y0 + pad + (box_h - nh) // 2
        sheet.paste(im_r, (px, py), im_r)

        draw.rectangle([x0 + pad, y0 + pad, x0 + pad + box_w - 1, y0 + pad + box_h - 1], outline=(90, 90, 100))
        draw.text((x0 + 8, y0 + cell_h - label_h + 4), f"{fname} ({iw}x{ih})", fill=(245, 240, 225))

    sheet.save(out_path, optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="Slice Gaji Spire watercolor sprite sheet.")
    parser.add_argument("--qa", action="store_true", help="Also generate _qa_contact_sheet.png")
    args = parser.parse_args()

    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(SOURCE_SHEET).convert("RGB")
    generated: List[str] = []

    # 1. Hero & Scene Backdrops (7)
    title_img = slice_title_hero(sheet)
    title_img.save(SPRITES_DIR / "title_spire_temple.png", optimize=True)
    generated.append("title_spire_temple.png")

    for name, box in SCENE_BOXES.items():
        sc = sheet.crop(box)
        sc.save(SPRITES_DIR / f"{name}.png", optimize=True)
        generated.append(f"{name}.png")

    border_strip = slice_border_gaji_strip(sheet)
    border_strip.save(SPRITES_DIR / "border_gaji_strip.png", optimize=True)
    generated.append("border_gaji_strip.png")

    # 2. Cutout Sprites (37)
    gaji_bag_img = None
    for name, box in CUTOUT_BOXES.items():
        crop = sheet.crop(box)
        thr = BG_THRESHOLDS.get(name, 28.0)
        cutout = remove_cream_background(
            crop,
            threshold=thr,
            clear_interior_holes=(name in CLEAR_INTERIOR_CREAM),
            soft_rect_edges=(name == "wanjie_boss"),
        )
        cutout.save(SPRITES_DIR / f"{name}.png", optimize=True)
        generated.append(f"{name}.png")
        if name == "gaji_bag":
            gaji_bag_img = cutout

    # 3. PWA App Icons (3)
    assert gaji_bag_img is not None
    create_pwa_icons(gaji_bag_img, border_strip)
    generated.extend(["pwa_icon_180.png", "pwa_icon_192.png", "pwa_icon_512.png"])

    # 4. Sprite Manifest
    manifest = build_sprite_manifest()
    manifest_path = SPRITES_DIR / "sprite_manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    missing = verify_manifest_coverage(manifest)
    if missing:
        raise RuntimeError(f"Manifest verification failed! Missing: {missing}")

    print(
        f"OK: sliced {len(generated)} PNGs "
        f"(7 scenes/border + {len(CUTOUT_BOXES)} cutouts + 3 PWA icons), "
        f"manifest maps {len(manifest['icons'])} icons, 0 missing."
    )

    if args.qa:
        qa_path = SPRITES_DIR / "_qa_contact_sheet.png"
        generate_qa_contact_sheet(generated, qa_path)
        print(f"QA contact sheet written: {qa_path}")


if __name__ == "__main__":
    main()
