import copy
from pathlib import Path
import sys
from xml.etree import ElementTree as ET


source, output = map(Path, sys.argv[1:])
ET.register_namespace("", "http://www.w3.org/2000/svg")
glyphs = {item.attrib["id"]: item for item in ET.parse(source / "glyphs.svg").getroot()}
templates = {
    "apps": ET.parse(source / "medallion.svg").getroot(),
    "places": ET.parse(source / "folder.svg").getroot(),
}

for line in (source / "icons.list").read_text().splitlines():
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    if line.startswith("[") and line.endswith("]"):
        context = line[1:-1]
        directory = output / "scalable" / context
        directory.mkdir(parents=True, exist_ok=True)
        continue

    name, *aliases = line.split()
    icon = copy.deepcopy(templates[context])
    icon.append(glyphs.pop(name))
    filename = f"{name}.svg"
    with (directory / filename).open("x") as file:
        ET.ElementTree(icon).write(file, encoding="unicode")
        file.write("\n")
    for alias in aliases:
        (directory / f"{alias}.svg").symlink_to(filename)

if glyphs:
    raise ValueError(f"Missing icon entries for {', '.join(glyphs)}")
