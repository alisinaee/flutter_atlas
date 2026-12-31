"""Renders agent_answer.html to doc/assets/agent-answer.gif and demo/preview.png.

Needs Google Chrome and Pillow. Run from the repository root.
Set CHROME to the browser's path when it is not in the default macOS place.
"""

import os
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

CHROME = os.environ.get(
    "CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
)
PAGE = Path(__file__).with_name("agent_answer.html").resolve().as_uri()
QUESTION_LENGTH = 48

# (address, milliseconds on screen)
FRAMES = [
    *[(f"?mode=answer&step=0&typed={n}", 140) for n in range(0, QUESTION_LENGTH, 8)],
    (f"?mode=answer&step=0&typed={QUESTION_LENGTH}", 700),
    ("?mode=answer&step=1", 1100),
    ("?mode=answer&step=2", 1500),
    ("?mode=answer&step=3", 5000),
]


def capture(folder: Path, name: str, query: str, size: tuple[int, int], scale: int):
    """Takes one screenshot in a browser profile of its own."""
    target = folder / f"{name}.png"
    subprocess.run(
        [
            CHROME,
            "--headless=new",
            "--hide-scrollbars",
            "--disable-gpu",
            f"--user-data-dir={folder / name}",
            f"--force-device-scale-factor={scale}",
            f"--window-size={size[0]},{size[1]}",
            f"--screenshot={target}",
            PAGE + query,
        ],
        check=True,
        capture_output=True,
        timeout=40,
    )
    # Headless windows can be taller than asked for, so cut to the exact size.
    box = (0, 0, size[0] * scale, size[1] * scale)
    return Image.open(target).convert("RGB").crop(box)


def main() -> None:
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as temporary:
        folder = Path(temporary)
        with ThreadPoolExecutor(4) as pool:
            card = pool.submit(capture, folder, "card", "?mode=card", (1200, 630), 1)
            jobs = [
                pool.submit(capture, folder, f"f{i}", query, (760, 430), 2)
                for i, (query, _) in enumerate(FRAMES)
            ]
            images = [job.result() for job in jobs]
            card.result().save("demo/preview.png", optimize=True)
    palette = images[-1].quantize(128)
    frames = [image.quantize(palette=palette, dither=0) for image in images]
    frames[0].save(
        "doc/assets/agent-answer.gif",
        save_all=True,
        append_images=frames[1:],
        duration=[milliseconds for _, milliseconds in FRAMES],
        loop=0,
        optimize=True,
    )


if __name__ == "__main__":
    main()
