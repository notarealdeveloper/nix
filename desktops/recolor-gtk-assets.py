from pathlib import Path
import sys

from PIL import Image, ImageColor


# Mint-Y uses #35a854 in raster controls. Retain their shading and alpha.
accent = ImageColor.getrgb(sys.argv[1])
for directory in map(Path, sys.argv[2:]):
    for path in directory.glob("*.png"):
        with Image.open(path) as original:
            image = original.convert("RGBA")

        pixels = image.load()
        changed = False
        for y in range(image.height):
            for x in range(image.width):
                r, g, b, a = pixels[x, y]
                if a and g - max(r, b) > 8:
                    shade = g / 168
                    pixels[x, y] = (*(min(255, round(c * shade)) for c in accent), a)
                    changed = True
        if changed:
            image.save(path)
