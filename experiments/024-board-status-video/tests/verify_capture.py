"""Decode the actual captured character cells; no image library is required."""
from pathlib import Path
import sys

FONT = {
    "0": "01110 10001 10011 10101 11001 10001 01110",
    "1": "00100 01100 00100 00100 00100 00100 01110",
    "2": "01110 10001 00001 00010 00100 01000 11111",
    "3": "11110 00001 00001 01110 00001 00001 11110",
    "4": "00010 00110 01010 10010 11111 00010 00010",
    "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "00110 01000 10000 11110 10001 10001 01110",
    "7": "11111 00001 00010 00100 01000 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110",
    "9": "01110 10001 10001 01111 00001 00010 01100",
    "A": "01110 10001 10001 11111 10001 10001 10001",
    "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111",
    "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111",
    "F": "11111 10000 10000 11110 10000 10000 10000",
    "I": "01110 00100 00100 00100 00100 00100 01110",
    "L": "10000 10000 10000 10000 10000 10000 11111",
    "P": "11110 10001 10001 11110 10000 10000 10000",
    "S": "01111 10000 10000 01110 00001 00001 11110",
}
COLORS = {"cyan": bytes.fromhex("75e4ed"), "green": bytes.fromhex("39d98a"),
          "red": bytes.fromhex("ff6b76"), "white": bytes.fromhex("e7f2f8")}


def load(path):
    magic, dims, maxval, data = Path(path).read_bytes().split(b"\n", 3)
    assert (magic, dims, maxval) == (b"P6", b"640 480", b"255")
    assert len(data) == 640 * 480 * 3
    return data


def check(data, label, text, x0, y0, scale, color):
    count = 0
    for i, ch in enumerate(text):
        for row, mask in enumerate(FONT[ch].split()):
            for col, bit in enumerate(mask):
                for dy in range(scale):
                    for dx in range(scale):
                        x = x0 + (i * 6 + col) * scale + dx
                        y = y0 + row * scale + dy
                        p = (y * 640 + x) * 3
                        assert (data[p:p + 3] == COLORS[color]) == (bit == "1"), (label, ch, i, row, col, x, y)
                        count += 1
    return count


def main():
    good, bad = map(load, sys.argv[1:3])
    vectors = Path("vectors.mem").read_text().splitlines()
    final = vectors[196][-32:].upper()
    actual_bad = vectors[7][-32:].upper()
    expected_bad = f"{int(actual_bad,16)^1:032X}"
    n = 0
    for name, data, values, verdict, expected, observed, color in [
        ("pass", good, ("196", "024", "012"), "PASS", final, final, "green"),
        ("fail", bad, ("007", "000", "001"), "FAIL", expected_bad, actual_bad, "red"),
    ]:
        n += check(data, name, verdict, 465, 44, 4, color)
        for value, x in zip(values, (38, 240, 442)):
            n += check(data, name, value, x, 150, 4, "cyan")
        n += check(data, name, expected, 38, 264, 2, "white")
        n += check(data, name, observed, 38, 319, 2, color)
    print(f"PASS: {n} exact character pixels for both verdicts, counters and all checkpoint hex digits")


if __name__ == "__main__":
    main()
