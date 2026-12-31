#!/usr/bin/env python3
"""Downloads the CC0 Poly Haven textures the building atlas is built from (diffuse + GL normal), 1k JPG,
resizes them to 512 px and stores them in tools/art_source/polyhaven/. Licence: CC0 (https://polyhaven.com/license).

    python3 tools/fetch_polyhaven.py
"""
import io, json, os, urllib.request
from PIL import Image

OUT = "tools/art_source/polyhaven"
# atlas surface -> Poly Haven asset id
ASSETS = {
    "planks": "weathered_planks", "timber": "dark_wood", "stone": "rustic_stone_wall", "cobble": "patterned_cobblestone",
    "plaster": "clay_plaster", "shingle": "roof_slates_02", "tile": "clay_roof_tiles_03", "thatch": "thatch_roof_angled",
    "soil": "dirt",
}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "aoh-asset-fetch"}), timeout=60) as r:
        return r.read()


def main():
    os.makedirs(OUT, exist_ok=True)
    licences = {}
    for surface, asset in ASSETS.items():
        files = json.loads(get("https://api.polyhaven.com/files/" + asset))
        info = json.loads(get("https://api.polyhaven.com/info/" + asset))
        licences[asset] = {"surface": surface, "authors": list(info.get("authors", {}).keys()), "licence": "CC0", "url": "https://polyhaven.com/a/" + asset}
        for kind, key in (("diff", "Diffuse"), ("nor", "nor_gl")):
            url = files[key]["1k"]["jpg"]["url"]
            Image.open(io.BytesIO(get(url))).convert("RGB").resize((512, 512), Image.LANCZOS).save("%s/%s_%s.png" % (OUT, surface, kind))
        print("fetched", surface, asset)
    json.dump(licences, open(OUT + "/SOURCES.json", "w"), indent=1)


if __name__ == "__main__":
    main()
