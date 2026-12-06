#!/usr/bin/env python3
"""Build a runnable DMU Sim .pck by overlaying modified/added GDScript files onto dmu-sim.pck."""

import hashlib
import os
import shutil
import struct
import sys

REPO_ROOT = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.join(REPO_ROOT, "waju-sim")
BASE_PCK = os.path.join(REPO_ROOT, "build", "release", "dmu-sim.pck")
OUT_PCK = os.path.join(REPO_ROOT, "build", "dmu-sim-macros.pck")

MODIFIED_SCRIPTS = [
    "scenes/common/player_characters/player_movement_controller.gd",
    "scenes/common/sequence.gd",
    "scenes/menus/control_menu.gd",
    "scenes/menus/pause_menu.gd",
    "scenes/ui/action_bar.gd",
    "scenes/ui/auras/player_debuffs.gd",
    "scenes/ui/movable_canvas_layer.gd",
    "scenes/ui/move_ui_reset_button.gd",
    "scripts/autoload/global.gd",
    "scripts/autoload/saved_variables.gd",
]

ADDED_SCRIPTS = [
    "scenes/ui/macros/macro_output_box.gd",
    "scenes/ui/macros/macro_bar.gd",
    "scenes/ui/macros/macro_editor.gd",
    "scenes/ui/macros/macro_system.gd",
    "scenes/ui/macros/overhead_marker_manager.gd",
    "scenes/ui/screen_vignette.gd",
]

ADDED_ASSETS = [
    "scenes/ui/macros/markers/mark_link1.png",
    "scenes/ui/macros/markers/mark_link2.png",
    "scenes/ui/macros/markers/mark_stop1.png",
    "scenes/ui/macros/markers/mark_stop2.png",
    "scenes/ui/macros/markers/mark_tar1.png",
    "scenes/ui/macros/markers/mark_tar2.png",
    "scenes/ui/macros/markers/mark_tar3.png",
    "scenes/ui/macros/markers/mark_tar4.png",
    "scenes/ui/macros/markers/mark_shape1.png",
    "scenes/ui/macros/markers/mark_shape2.png",
    "scenes/ui/macros/markers/mark_shape3.png",
    "scenes/ui/macros/markers/mark_shape4.png",
]

ADDED_CLASSES = [
    {
        "base": "MovableCanvasLayer",
        "class": "MacroOutputBox",
        "path": "res://scenes/ui/macros/macro_output_box.gd",
    },
    {
        "base": "MovableCanvasLayer",
        "class": "MacroBar",
        "path": "res://scenes/ui/macros/macro_bar.gd",
    },
    {
        "base": "CanvasLayer",
        "class": "MacroEditor",
        "path": "res://scenes/ui/macros/macro_editor.gd",
    },
    {
        "base": "Node",
        "class": "MacroSystem",
        "path": "res://scenes/ui/macros/macro_system.gd",
    },
    {
        "base": "Node",
        "class": "OverheadMarkerManager",
        "path": "res://scenes/ui/macros/overhead_marker_manager.gd",
    },
    {
        "base": "CanvasLayer",
        "class": "ScreenVignette",
        "path": "res://scenes/ui/screen_vignette.gd",
    },
]


def align16(n: int) -> int:
    return (n + 15) & ~15


def pad_path(path: str) -> bytes:
    raw = path.encode("utf-8")
    pad = (4 - (len(raw) % 4)) % 4
    if pad == 0:
        pad = 4
    return raw + (b"\x00" * pad)


def update_class_cache(raw_cfg: bytes) -> bytes:
    text = raw_cfg.decode("utf-8")
    additions = []
    for cls in ADDED_CLASSES:
        if f'"class": &"{cls["class"]}"' in text:
            continue
        block = (
            '{\n'
            f'"base": &"{cls["base"]}",\n'
            f'"class": &"{cls["class"]}",\n'
            '"icon": "",\n'
            '"is_abstract": false,\n'
            '"is_tool": false,\n'
            '"language": &"GDScript",\n'
            f'"path": "{cls["path"]}"\n'
            '}'
        )
        additions.append(block)
    if not additions:
        return raw_cfg
    idx = text.rfind("]")
    if idx == -1:
        raise RuntimeError("Unexpected global_script_class_cache.cfg format")
    updated = text[:idx].rstrip() + ", " + ", ".join(additions) + "]\n"
    return updated.encode("utf-8")


def main() -> None:
    if not os.path.isfile(BASE_PCK):
        sys.exit(f"Base PCK not found: {BASE_PCK}")

    # Read header and directory from base PCK
    with open(BASE_PCK, "rb") as f:
        magic = f.read(4)
        if magic != b"GDPC":
            sys.exit(f"Invalid PCK magic: {magic!r}")
        ver, major, minor, patch, flags = struct.unpack("<IIIII", f.read(20))
        if ver < 3:
            sys.exit(f"Unsupported PCK version: {ver}")
        file_base, dir_base = struct.unpack("<QQ", f.read(16))

        f.seek(dir_base)
        count = struct.unpack("<I", f.read(4))[0]
        entries = []
        class_cache_entry = None
        for _ in range(count):
            plen = struct.unpack("<I", f.read(4))[0]
            path = f.read(plen).rstrip(b"\x00").decode("utf-8")
            offset, size = struct.unpack("<QQ", f.read(16))
            md5 = f.read(16)
            eflags = struct.unpack("<I", f.read(4))[0]
            entries.append((path, offset, size, md5, eflags))
            if path == ".godot/global_script_class_cache.cfg":
                class_cache_entry = (offset, size)

        if class_cache_entry is None:
            sys.exit("global_script_class_cache.cfg not found in base PCK")
        f.seek(file_base + class_cache_entry[0])
        old_class_cache = f.read(class_cache_entry[1])

    new_class_cache = update_class_cache(old_class_cache)

    # Paths to drop from the directory (replaced by our plain .gd scripts + updated class cache)
    drop_paths = {".godot/global_script_class_cache.cfg"}
    for rel in MODIFIED_SCRIPTS:
        base = rel[:-3]
        drop_paths.add(rel)
        drop_paths.add(base + ".gd.remap")
        drop_paths.add(base + ".gdc")
    for rel in ADDED_SCRIPTS + ADDED_ASSETS:
        drop_paths.add(rel)

    kept_entries = [e for e in entries if e[0] not in drop_paths]

    # Collect payloads to append
    append_files = [(".godot/global_script_class_cache.cfg", new_class_cache)]
    for rel in MODIFIED_SCRIPTS + ADDED_SCRIPTS + ADDED_ASSETS:
        disk_path = os.path.join(PROJECT_DIR, rel)
        with open(disk_path, "rb") as sf:
            append_files.append((rel, sf.read()))

    # Copy base PCK up to dir_base, then append new payloads and new directory
    os.makedirs(os.path.dirname(OUT_PCK), exist_ok=True)
    with open(BASE_PCK, "rb") as src, open(OUT_PCK, "wb") as dst:
        remaining = dir_base
        buf_size = 4 * 1024 * 1024
        while remaining > 0:
            chunk = src.read(min(buf_size, remaining))
            if not chunk:
                break
            dst.write(chunk)
            remaining -= len(chunk)

        cur_pos = align16(dst.tell())
        if cur_pos > dst.tell():
            dst.write(b"\x00" * (cur_pos - dst.tell()))

        new_entries = list(kept_entries)
        for rel_path, data in append_files:
            rel_offset = cur_pos - file_base
            dst.write(data)
            md5 = hashlib.md5(data).digest()
            new_entries.append((rel_path, rel_offset, len(data), md5, 0))
            next_pos = align16(dst.tell())
            if next_pos > dst.tell():
                dst.write(b"\x00" * (next_pos - dst.tell()))
            cur_pos = next_pos

        new_dir_base = dst.tell()
        dst.write(struct.pack("<I", len(new_entries)))
        for path, offset, size, md5, eflags in new_entries:
            pbytes = pad_path(path)
            dst.write(struct.pack("<I", len(pbytes)))
            dst.write(pbytes)
            dst.write(struct.pack("<QQ", offset, size))
            dst.write(md5)
            dst.write(struct.pack("<I", eflags))

        # Patch dir_base in header (offset 32)
        dst.seek(32)
        dst.write(struct.pack("<Q", new_dir_base))

    print(
        f"Built {OUT_PCK} ({os.path.getsize(OUT_PCK) / (1024 * 1024):.1f} MiB, "
        f"{len(new_entries)} files, {len(MODIFIED_SCRIPTS)} modified + {len(ADDED_SCRIPTS)} added scripts)"
    )


if __name__ == "__main__":
    main()
