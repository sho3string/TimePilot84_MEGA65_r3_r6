#!/usr/bin/env python3
"""
Time Pilot '84 for MEGA65 - ROM installer

Builds the single ROM file that the core loads from the SD card:

    arcade/tp84/tp84.rom      (99,584 bytes)

It contains the 17 ROMs of the MAME / MiSTer "tp84" set (Time Pilot '84, Set 1),
concatenated in exactly the order of the MiSTer MRA file. ROMs are found by their
CRC32, so the file names inside your zip (old "tp84_*.bin" names or current MAME
names) do not matter.

It also creates the empty settings file arcade/tp84/tp84cfg (if it does not exist
yet), so that the core can save your menu settings.

Usage:
    python3 tp84_rom_installer.py <tp84.zip or folder with the ROMs> <SD card root or output folder>

Example:
    python3 tp84_rom_installer.py ~/Downloads/tp84.zip /media/SDCARD
    python  tp84_rom_installer.py C:\\roms\\tp84.zip E:\\

No ROM data is included in this repository: you need your own copy.
"""

import os
import sys
import zipfile
import zlib

# (CRC32, MAME name, size) in MRA order
ROMS = [
    (0x605f61c7, "388_f04.7j",  0x2000),
    (0x4b4629a4, "388_05.8j",   0x2000),
    (0xdbd5333b, "388_f06.9j",  0x2000),
    (0xa45237c4, "388_07.10j",  0x2000),
    (0x36462ff1, "388_f08.10d", 0x2000),
    (0xc44414da, "388j13.6a",   0x2000),
    (0x05c7508f, "388_h02.2j",  0x2000),
    (0x498d90b7, "388_d01.1j",  0x2000),
    (0xcd682f30, "388_e09.12a", 0x2000),
    (0x888d4bd6, "388_e10.13a", 0x2000),
    (0x9a220b39, "388_e11.14a", 0x2000),
    (0xfac98397, "388_e12.15a", 0x2000),
    (0xd737eaba, "388d14.2c",   0x0100),
    (0x2f6a9a2a, "388d15.2d",   0x0100),
    (0x2e21329b, "388d16.1e",   0x0100),
    (0x61d2d398, "388d18.1f",   0x0100),
    (0x13c4e198, "388j17.16c",  0x0100),
]
TOTAL_SIZE = sum(r[2] for r in ROMS)   # 0x18500 = 99,584 bytes
OPTM_SIZE = 66                         # must match OPTM_SIZE in CORE/vhdl/config.vhd


def read_candidates(src):
    """Return {crc32: bytes} of every file in a zip or a folder."""
    found = {}
    if os.path.isdir(src):
        for name in os.listdir(src):
            path = os.path.join(src, name)
            if os.path.isfile(path) and os.path.getsize(path) <= 0x10000:
                with open(path, "rb") as f:
                    data = f.read()
                found[zlib.crc32(data) & 0xFFFFFFFF] = data
    else:
        with zipfile.ZipFile(src) as z:
            for info in z.infolist():
                if info.is_dir() or info.file_size > 0x10000:
                    continue
                data = z.read(info)
                found[zlib.crc32(data) & 0xFFFFFFFF] = data
    return found


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(1)
    src, dst_root = sys.argv[1], sys.argv[2]

    found = read_candidates(src)
    missing = [name for crc, name, _ in ROMS if crc not in found]
    if missing:
        print("ERROR: these ROMs of the tp84 (Set 1) set were not found (matched by CRC32):")
        for name in missing:
            print("   ", name)
        sys.exit(2)

    image = b"".join(found[crc] for crc, _, _ in ROMS)
    assert len(image) == TOTAL_SIZE

    out_dir = os.path.join(dst_root, "arcade", "tp84")
    os.makedirs(out_dir, exist_ok=True)
    rom_path = os.path.join(out_dir, "tp84.rom")
    with open(rom_path, "wb") as f:
        f.write(image)
    print("Wrote %s (%d bytes)" % (rom_path, len(image)))

    cfg_path = os.path.join(out_dir, "tp84cfg")
    if not os.path.exists(cfg_path):
        with open(cfg_path, "wb") as f:
            f.write(b"\xff" * OPTM_SIZE)
        print("Wrote %s (empty settings file, %d bytes)" % (cfg_path, OPTM_SIZE))
    else:
        print("Kept existing settings file %s" % cfg_path)


if __name__ == "__main__":
    main()
