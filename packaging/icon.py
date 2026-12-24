"""Makes Leech.ico, the icon of the Windows program, from linux/leech.svg. Needs rsvg-convert."""
import struct, subprocess
from pathlib import Path

here = Path(__file__).parent
sizes = (16, 20, 24, 32, 40, 48, 64, 256)
images = [subprocess.run(["rsvg-convert", "-w", str(n), "-h", str(n), here.parent / "linux/leech.svg"], stdout=subprocess.PIPE, check=True).stdout for n in sizes]
at = 6 + 16 * len(sizes)
head = struct.pack("<3H", 0, 1, len(sizes))
for n, png in zip(sizes, images):
    head += struct.pack("<4B2H2I", n % 256, n % 256, 0, 0, 1, 32, len(png), at)
    at += len(png)
(here / "Leech.ico").write_bytes(head + b"".join(images))
