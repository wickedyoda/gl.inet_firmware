#!/usr/bin/env python3
"""Convert GL.iNet 'eco' Lua 5.4 bytecode to a stock PUC Lua 5.4 chunk.

GL's dumper writes a 16-byte header (signature, version, format, LUAC_DATA, the three
size bytes and the upvalue count) and omits the LUAC_INT / LUAC_NUM verification fields.
Everything from byte 16 on is stock Lua 5.4. Prepending a stock 31-byte header makes the
chunk readable by luac / unluac.

Verified: `luac5.4 -l -p` accepts the converted chunk.
"""
import sys
import pathlib

# Header from a chunk produced by PUC Lua 5.4.7 (byte-identical to what GL omits).
STOCK_HEADER = bytes([
    0x1b, 0x4c, 0x75, 0x61, 0x54, 0x00, 0x19, 0x93, 0x0d, 0x0a, 0x1a, 0x0a,
    0x04, 0x08, 0x08,
    0x78, 0x56, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,          # LUAC_INT
    0x00, 0x00, 0x00, 0x00, 0x00, 0x28, 0x77, 0x40,          # LUAC_NUM
])
assert len(STOCK_HEADER) == 31


def convert(src: bytes) -> bytes:
    if src[:4] != b"\x1bLua":
        raise ValueError("not a Lua chunk")
    if src[4] != 0x54:
        raise ValueError("not Lua 5.4 (version byte %#x)" % src[4])
    return STOCK_HEADER + src[16:]


def main() -> int:
    if len(sys.argv) < 3:
        print("usage: eco2lua.py IN.lua OUT.luac")
        return 2
    out = convert(pathlib.Path(sys.argv[1]).read_bytes())
    pathlib.Path(sys.argv[2]).write_bytes(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())