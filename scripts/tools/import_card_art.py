"""Import supplied drawings in document order, keeping the original linework.

Usage: python3 scripts/tools/import_card_art.py --source-dir PATH --docx PATH
Originals and the Word file are archived locally in ignored docs/source/card_art/.
Only optimized PNGs and a source-hash manifest enter the game export.
"""

import argparse
import hashlib
import json
from pathlib import Path
import shutil

from PIL import Image, ImageChops, ImageOps


# Four Word entries have no supplied drawing. Explicit IDs prevent index drift.
DRAWINGS = [
    ("10381794031334", "slash_new"),
    ("10391794031335", "crossfire_new"),
    ("10401794031336", "tusk_new"),
    ("10411794031337", "heavenly_sense_new"),
    ("10421794031338", "iron_body_new"),
    ("10431794031339", "shrug_off_new"),
    ("10441794031340", "purify_new"),
    ("10451794031340", "rapid_healing_new"),
    ("10461794031341", "antidote_new"),
    ("10471794031342", "hearty_meal_new"),
    ("10481794031343", "calm_mind_new"),
    ("10491794031344", "soul_drain_new"),
    ("10501794031345", "barrier_break_new"),
    ("10511794031346", "armor_break_new"),
    ("10521794031347", "crowbar_new"),
    ("10531794031348", "cleaver_new"),
    ("10541794031349", "rapier_new"),
    ("10551794031349", "broad_axe_new"),
    ("10561794031350", "piercing_lance_new"),
    ("10571794031351", "thorn_armor_new"),
    ("10581794031352", "rhythm_armor_new"),
    ("10591794031353", "fear_shield_new"),
    ("10601794031354", "strong_shell_new"),
    ("10611794031355", "unyielding_heart_new"),
    ("10631794031356", "hermes_wings_new"),
    ("10641794031356", "ritual_dagger_new"),
    ("10651794031357", "zero_day_bomb_new"),
    ("10661794031358", "a_plus_new"),
    ("10671794031359", "sulfur_fire_new"),
    ("10681794031360", "rock_bottom_new"),
    ("10691794031360", "living_wood_new"),
    ("10701794031361", "lost_path_new"),
]


def optimize(source: Path, target: Path) -> None:
    image = ImageOps.exif_transpose(Image.open(source)).convert("RGB")
    # Chroma finds pale yellow strokes as well as dark ink, without JPEG halos.
    red, green, blue = image.split()
    darkest = ImageChops.darker(ImageChops.darker(red, green), blue)
    lightest = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    chroma = ImageChops.subtract(lightest, darkest)
    ink = ImageChops.lighter(ImageOps.invert(darkest), chroma)
    alpha = ink.point(lambda value: 0 if value < 28 else min(255, (value - 28) * 1.6))
    bounds = alpha.point(lambda value: 255 if value > 80 else 0).getbbox()
    if bounds is None:
        raise ValueError(f"Empty drawing: {source}")
    rgba = Image.new("RGBA", image.size)
    pixels = []
    for (r, g, b), opacity in zip(image.getdata(), alpha.getdata()):
        # Warm ivory for black ink; preserve hue families of colored originals.
        if max(r, g, b) - min(r, g, b) < 45:
            color = (234, 226, 207)
        elif r > g * 1.25 and r > b * 1.25:
            color = (235, 110, 109)
        elif r > 150 and g > 150 and b < 150:
            color = (241, 210, 108)
        elif g > r * 1.3 and b > r * 1.3:
            color = (113, 216, 215)
        elif b > r * 1.3:
            color = (146, 186, 242)
        else:
            color = (205, 153, 218)
        pixels.append((*color, opacity))
    rgba.putdata(pixels)
    crop = rgba.crop(bounds)
    crop.thumbnail((584, 424), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (640, 480))
    canvas.alpha_composite(crop, ((640 - crop.width) // 2, (480 - crop.height) // 2))
    canvas.save(target, optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-dir", required=True, type=Path)
    parser.add_argument("--docx", required=True, type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    output = root / "assets/card_art"
    archive = root / "docs/source/card_art/2026-11-07"
    output.mkdir(parents=True, exist_ok=True)
    archive.mkdir(parents=True, exist_ok=True)
    (root / "docs/source/.gdignore").touch()
    catalog = json.loads((root / "rules/cards_new.json").read_text())["cards"]
    definitions = {card["id"]: card for card in catalog}
    shutil.copy2(args.docx, archive / "GAME卡牌.docx")
    entries = []
    for index, (prefix, card_id) in enumerate(DRAWINGS, 1):
        source = args.source_dir / f"{prefix}_.pic.jpg"
        data = source.read_bytes()
        shutil.copy2(source, archive / source.name)
        target = output / f"{card_id}.png"
        optimize(source, target)
        entries.append({
            "order": index, "card_id": card_id, "name": definitions[card_id]["name"],
            "document_index": next(i + 1 for i, card in enumerate(catalog) if card["id"] == card_id),
            "source_file": source.name, "source_sha256": hashlib.sha256(data).hexdigest(),
            "texture": f"res://assets/card_art/{card_id}.png",
            "sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
        })
    manifest = {
        "version": 1, "author": "User-supplied artwork", "received": "2026-11-07",
        "source_document_sha256": hashlib.sha256(args.docx.read_bytes()).hexdigest(),
        "processing": "White removed; ink recolored for dark backgrounds; fitted without cropping strokes. No generated replacement art.",
        "unillustrated_neutral_ids": ["rally_new", "endgame_new", "planning_new", "velvet_ring_new"],
        "cards": entries,
    }
    (output / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    print(f"CARD_ART_IMPORT_OK: {len(entries)} drawings, originals archived in {archive}")


if __name__ == "__main__":
    main()
