"""Make compile-only device definitions for manifest devices that have no SDK Manager download.

usage: gen_devices.py <monkeybrains.jar> <manifest.xml> <ConnectIQ/Devices dir>      (run by setup.sh)

monkey.jungle names every device, so the compiler refuses to build anything unless all of them are
defined. The SDK jar carries Garmin's device table, which is enough to write the compiler.json for
each. These stand-ins are for building only: the simulator needs the real device folder.
Existing folders are left alone.
"""
import json
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

# compiler.json uses camelCase app type names
TYPES = {"audio-content-provider-app": "audioContentProvider", "watch-app": "watchApp",
         "watchface": "watchFace"}


def truthy(e):
    return e is not None and (e.text or "").strip().upper() == "TRUE"


def compiler_json(dev):
    parts = [{"connectIQVersion": pn.get("connectIQVersion"), "number": pn.get("number"),
              "firmwareVersion": int(pn.get("firmwareVersion") or 0),
              "languages": [{"code": e.text, "fontSet": e.get("font_set")}
                            for e in pn.find("languages").findall("language")]}
             for pn in dev.find("part_numbers").findall("part_number")]
    res, icon, bpp = dev.find("resolution"), dev.find("launcher_icon"), int(dev.findtext("bpp"))
    cfg = {
        "deviceId": dev.get("id"), "displayName": dev.get("name"), "deviceFamily": dev.get("family"),
        "worldWidePartNumber": dev.get("part_number"), "partNumbers": parts,
        "orientation": dev.findtext("orientation"), "bitsPerPixel": bpp,
        "resolution": {"width": int(res.get("width")), "height": int(res.get("height"))},
        "appTypes": [{"type": TYPES.get(a.get("id"), a.get("id")), "memoryLimit": int(a.get("memory_limit"))}
                     for a in dev.find("app_types").findall("app")],
        "launcherIcon": {"width": int(icon.get("width")), "height": int(icon.get("height"))},
        "alphaBlendingSupport": truthy(dev.find("alpha_blending_support")),
        "gpuSupport": truthy(dev.find("gpu_support")),
        "codePageSize": int(dev.findtext("code_page_size") or 4096),
    }
    if dev.findtext("pixel_format"):
        cfg["pixelFormat"] = dev.findtext("pixel_format")
    if dev.find("imageFormats") is not None:
        cfg["imageFormats"] = [f.get("name") for f in dev.find("imageFormats").findall("format")]
    if bpp == 8:
        levels = ["00", "55", "AA", "FF"]
        cfg["palette"] = {"colors": [r + g + b for r in levels for g in levels for b in levels],
                          "isResourcePalette": False}
    return cfg


def main():
    jar, manifest, out = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    wanted = {e.get("id") for e in ET.parse(manifest).getroot().iter()
              if e.tag.endswith("}product")}
    with zipfile.ZipFile(jar) as z:
        table = ET.fromstring(z.read("com/garmin/monkeybrains/devices/devices.xml"))
    written = 0
    for dev in table.iter("device"):
        folder = out / dev.get("id")
        if dev.get("id") not in wanted or (folder / "compiler.json").exists():
            continue
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "compiler.json").write_text(json.dumps(compiler_json(dev), indent=1))
        written += 1
    missing = sorted(d for d in wanted if not (out / d / "compiler.json").exists())
    print("compile-only definitions written: %d" % written)
    if missing:
        print("not in the SDK's device table:", ", ".join(missing))


if __name__ == "__main__":
    main()
