"""Convert little-endian bytes into one 32-bit word per readmemh line."""
from pathlib import Path


def convert(source: Path, destination: Path, words: int | None = None) -> int:
    data = source.read_bytes()
    if not data:
        raise ValueError("Empty memory image")
    count = (len(data) + 3) // 4
    if words is not None and (words < 1 or count > words):
        raise ValueError(f"Image needs {count} words; memory has {words}")
    data += b"\0" * (-len(data) % 4)
    lines = [f"{int.from_bytes(data[i:i+4], 'little'):08x}" for i in range(0, len(data), 4)]
    if words is not None:
        lines.extend(["00000013"] * (words - count))
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text("\n".join(lines) + "\n", encoding="ascii", newline="\n")
    return count
