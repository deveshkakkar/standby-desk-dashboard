#!/usr/bin/env python3
"""Select named xcresulttool attachments and validate native screenshot dimensions."""
import json
import shutil
import struct
import sys
from pathlib import Path

SCREENSHOTS = (
    "AppStore-00-Desk-Clock",
    "AppStore-01-Widgets",
    "AppStore-02-Desk-Screens",
    "AppStore-03-Minimal-Clock",
)


def export(source: Path, destination: Path, size: str, width: int, height: int) -> int:
    manifest = json.loads((source / "manifest.json").read_text())
    screenshots = {}
    for test in manifest:
        for attachment in test.get("attachments", []):
            name = attachment.get("suggestedHumanReadableName", "")
            # Xcode may append a timestamp/UUID and file extension to our name.
            match = next((item for item in SCREENSHOTS if name.startswith(item)), None)
            if match is None:
                continue
            if match in screenshots:
                raise ValueError(f"Duplicate screenshot attachment: {match}")
            screenshots[match] = source / attachment["exportedFileName"]
    if set(screenshots) != set(SCREENSHOTS):
        raise ValueError(f"Missing screenshot attachments: {set(SCREENSHOTS) - set(screenshots)}")
    # Validate everything before copying: a wrong simulator must fail the job.
    for screenshot in screenshots.values():
        with screenshot.open("rb") as image:
            header = image.read(24)
        if (len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n"
                or header[12:16] != b"IHDR"):
            raise ValueError(f"Invalid PNG: {screenshot}")
        actual = struct.unpack(">II", header[16:24])
        if actual != (width, height):
            raise ValueError(f"{screenshot}: expected {width}x{height}, got {actual}")
    destination.mkdir(parents=True, exist_ok=True)
    for name in SCREENSHOTS:
        shutil.copyfile(screenshots[name], destination / f"{size}-inch-{name}.png")
    return len(screenshots)


if __name__ == "__main__":
    source, destination, size, width, height = sys.argv[1:]
    count = export(Path(source), Path(destination), size, int(width), int(height))
    print(f"Exported {count} PNGs at {width}x{height} to {destination}")
