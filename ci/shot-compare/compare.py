import html
import struct
import sys
import zlib
from pathlib import Path


def read(path):
    data = path.read_bytes()
    pos, idat = 8, b""
    while pos < len(data):
        size, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + size]
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            idat += body
        pos += 12 + size
    if depth not in (8, 16) or color not in (2, 6) or interlace:
        raise ValueError(f"{path}: depth {depth}, color {color}, interlace {interlace}")
    step = depth // 8
    bpp = (3 if color == 2 else 4) * step
    stride = width * bpp
    raw = zlib.decompress(idat)
    rows, previous = [], bytearray(stride)
    for y in range(height):
        start = y * (stride + 1)
        mode, row = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        for i in range(stride):
            left = row[i - bpp] if i >= bpp else 0
            up = previous[i]
            corner = previous[i - bpp] if i >= bpp else 0
            if mode == 1:
                add = left
            elif mode == 2:
                add = up
            elif mode == 3:
                add = (left + up) // 2
            elif mode == 4:
                p = left + up - corner
                a, b, c = abs(p - left), abs(p - up), abs(p - corner)
                add = left if a <= b and a <= c else up if b <= c else corner
            else:
                add = 0
            row[i] = (row[i] + add) & 255
        rows.append(row)
        previous = row
    pixels = []
    for row in rows:
        for x in range(width):
            values = row[x * bpp:(x + 1) * bpp:step]
            alpha = values[3] if color == 6 else 255
            pixels.append(tuple((v * alpha + 255 * (255 - alpha)) // 255 for v in values[:3]))
    return width, height, pixels


def difference(first, second):
    a, b = read(first), read(second)
    if a[:2] != b[:2]:
        return f"size {a[0]}x{a[1]} vs {b[0]}x{b[1]}", 101.0
    changed = sum(1 for p, q in zip(a[2], b[2]) if max(abs(p[0] - q[0]), abs(p[1] - q[1]), abs(p[2] - q[2])) > 16)
    share = 100 * changed / len(a[2])
    return f"{share:.2f}% of pixels differ", share


def main(out):
    out = Path(out)
    names = sorted({p.relative_to(out / side).as_posix() for side in ("swift", "rust") for p in (out / side).rglob("*.png")})
    results = []
    for name in names:
        swift, rust = out / "swift" / name, out / "rust" / name
        if not swift.exists() or not rust.exists():
            results.append((name, "only " + ("swift" if swift.exists() else "rust"), 102.0))
            continue
        try:
            results.append((name, *difference(swift, rust)))
        except ValueError as error:
            results.append((name, str(error), 103.0))
    results.sort(key=lambda r: -r[2])
    lines = [f"{name}\t{text}" for name, text, _ in results]
    (out / "diff.tsv").write_text("\n".join(lines) + "\n")
    cells = "".join(
        f"<h3>{html.escape(name)}: {html.escape(text)}</h3><img width=400 src='swift/{html.escape(name)}'> <img width=400 src='rust/{html.escape(name)}'>"
        for name, text, _ in results)
    (out / "index.html").write_text("<meta charset=utf-8><p>Left: Swift. Right: loom-tools.</p>" + cells)
    print("\n".join(lines))


if __name__ == "__main__":
    main(sys.argv[1])
