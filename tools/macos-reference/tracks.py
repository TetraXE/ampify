# tracks.py OUT: an album of five short tones for Music's library ("Reference" by "Golden Gate"), tagged and with a
# cover, so the album, song and playing views have something to show. Needs mutagen and macOS's afconvert.
import math
import struct
import subprocess
import sys
import wave
import zlib
from pathlib import Path

from mutagen.mp4 import MP4, MP4Cover

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)


def png(width, height, pixel):
    rows = b"".join(b"\x00" + b"".join(bytes(pixel(x, y)) for x in range(width)) for y in range(height))
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b"")


# A deep blue cover with a pale disc: the page tint, where Music draws one, has a clear colour to take.
def cover(x, y):
    dx, dy = x - 380, y - 220
    if dx * dx + dy * dy < 110 * 110:
        return (236, 226, 200)
    t = y / 600
    return (int(14 + 20 * t), int(28 + 30 * t), int(70 + 60 * t))


art = png(600, 600, cover)
(out / "cover.png").write_bytes(art)
titles = ["Fog Over the Bay", "Crissy Field", "Fort Point", "Lands End", "Marin Headlands"]
for number, title in enumerate(titles, 1):
    wav = out / f"{number}.wav"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(44100)
        frames = bytearray()
        for i in range(44100 * 30):
            frames += struct.pack("<h", int(1500 * math.sin(2 * math.pi * (220 + 55 * number) * i / 44100)))
        w.writeframes(bytes(frames))
    m4a = out / f"{number:02d} {title}.m4a"
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", str(wav), str(m4a)], check=True)
    wav.unlink()
    tags = MP4(str(m4a))
    tags["\xa9nam"] = title
    tags["\xa9ART"] = "Golden Gate"
    tags["aART"] = "Golden Gate"
    tags["\xa9alb"] = "Reference"
    tags["\xa9day"] = "2026"
    tags["\xa9gen"] = "Ambient"
    tags["trkn"] = [(number, len(titles))]
    tags["covr"] = [MP4Cover(art, imageformat=MP4Cover.FORMAT_PNG)]
    tags.save()
    print("track", m4a.name)
