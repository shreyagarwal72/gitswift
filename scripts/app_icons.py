"""Launcher icon choices. One source for the in-app SVG previews and Android vectors."""
import os
import re

O, K, W = "#FF6B00", "#121212", "#FFFFFF"
HEAD = "M292 420C292 280 390 190 512 190S732 280 732 420C732 540 650 610 512 610S292 540 292 420Z"
BOLT = "M530 220H568L525 300H580L490 425L515 335H465Z"
ARMS = ["M380 560C360 700 300 750 230 720", "M512 580V790", "M644 560C664 700 724 750 794 720"]
SPLAT = ("M512 170C640 150 660 260 760 260S880 380 820 470S900 660 780 700S700 860 560 800"
         "S380 880 300 780S130 720 190 590S110 400 230 340S370 190 512 170Z")


def oval(x, y, rx, ry):
    return f"M{x - rx} {y}a{rx} {ry} 0 1 0 {2 * rx} 0a{rx} {ry} 0 1 0 {-2 * rx} 0Z"


# A shape is (path, fill, stroke, stroke width, even-odd).
def fill(d, c, evenodd=False):
    return (d, c, None, 0, evenodd)


def line(d, c, w=80):
    return (d, None, c, w, False)


def eyes(white=W, pupil=K):
    out = []
    for x, dx in ((420, 12), (604, -12)):
        out += [fill(oval(x, 460, 52, 60), white), fill(oval(x + dx, 470, 28, 28), pupil)]
    return out


def octo(body, bolt, white=W, pupil=K):
    return [line(a, body) for a in ARMS] + [fill(HEAD, body), fill(BOLT, bolt)] + eyes(white, pupil)


HEAD_ONLY = [fill(HEAD, O), fill(BOLT, W)] + eyes()
BRANCH = [line(d, O, 44) for d in (
    "M420 570C400 690 270 660 250 770", "M400 670C420 730 400 760 390 810", "M512 590V810",
    "M604 570C624 690 754 660 774 770", "M624 670C604 730 624 760 634 810")]
BRANCH += [fill(oval(x, y, 36, 36), O) for x, y in ((250, 770), (390, 810), (512, 810), (634, 810), (774, 770))]
SLEEP = ([line(a, O) for a in ARMS] + [fill(HEAD, O), fill(BOLT, "#9E3D00")]
         + [line(f"M{x - 45} 460Q{x} 505 {x + 45} 460", K, 24) for x in (420, 604)])
INK = "#D6E3FF"
MONO = ([line(a, INK) for a in ARMS]
        + [fill(HEAD + BOLT + oval(420, 460, 52, 60) + oval(604, 460, 52, 60), INK, True),
           fill(oval(432, 470, 28, 28), INK), fill(oval(592, 470, 28, 28), INK)])

# id: (background, shapes, scale, centre y of the art)
ICONS = {
    "refined": (K, octo(O, W), 0.82, 505),
    "bolt_head": (K, HEAD_ONLY, 1.15, 400),
    "inverted": (O, octo(K, O), 0.82, 505),
    "ink_drop": (K, [fill(SPLAT, O), fill(BOLT, W)] + eyes(), 0.78, 500),
    "branch_arms": (K, HEAD_ONLY + BRANCH, 0.82, 515),
    "sleepy": ("#000000", SLEEP, 0.82, 505),
    "mono": ("#2B3550", MONO, 0.82, 505),
}


def transform(scale, cy):
    return 512 - 512 * scale, 512 - cy * scale


def write_svgs(folder="assets/icons"):
    os.makedirs(folder, exist_ok=True)
    for name, (bg, shapes, scale, cy) in ICONS.items():
        tx, ty = transform(scale, cy)
        body = "".join(
            f'<path d="{d}" fill="{f or "none"}"'
            + (f' stroke="{s}" stroke-width="{w}" stroke-linecap="round"' if s else "")
            + (' fill-rule="evenodd"' if eo else "") + "/>"
            for d, f, s, w, eo in shapes)
        # Crop to what Android shows of an adaptive icon (the middle 72 of 108).
        with open(f"{folder}/{name}.svg", "w") as out:
            out.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="171 171 682 682">'
                      f'<path d="M0 0H1024V1024H0Z" fill="{bg}"/>'
                      f'<g transform="translate({tx:.1f} {ty:.1f}) scale({scale})">{body}</g></svg>')


def vector(shapes, scale, cy):
    tx, ty = transform(scale, cy)
    paths = ""
    for d, f, s, w, eo in shapes:
        attrs = f'android:pathData="{d}"'
        if f:
            attrs += f' android:fillColor="{f}"'
        if s:
            attrs += f' android:strokeColor="{s}" android:strokeWidth="{w}" android:strokeLineCap="round"'
        if eo:
            attrs += ' android:fillType="evenOdd"'
        paths += f"    <path {attrs}/>\n"
    return ('<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:width="108dp" android:height="108dp"\n'
            '    android:viewportWidth="1024" android:viewportHeight="1024">\n'
            f'  <group android:scaleX="{scale}" android:scaleY="{scale}" '
            f'android:translateX="{tx:.1f}" android:translateY="{ty:.1f}">\n{paths}  </group>\n</vector>\n')


def alias(name, icon, enabled):
    return (f'<activity-alias android:name=".{name}" android:targetActivity=".MainActivity" '
            f'android:enabled="{str(enabled).lower()}" android:exported="true" android:icon="{icon}" '
            f'android:roundIcon="{icon}">'
            '<intent-filter><action android:name="android.intent.action.MAIN"/>'
            '<category android:name="android.intent.category.LAUNCHER"/></intent-filter>'
            '</activity-alias>\n        ')


def class_name(key):
    return "Icon" + "".join(p.title() for p in key.split("_"))


def patch_android(res="android/app/src/main/res",
                  manifest="android/app/src/main/AndroidManifest.xml"):
    def put(path, text):
        path = os.path.join(res, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as out:
            out.write(text)

    ns = 'xmlns:android="http://schemas.android.com/apk/res/android"'
    for name, (bg, shapes, scale, cy) in ICONS.items():
        put(f"drawable/ic_{name}_fg.xml", vector(shapes, scale, cy))
        put(f"drawable/ic_{name}_mono.xml", vector(MONO, scale, 505))
        put(f"values/ic_{name}_bg.xml",
            f'<resources><color name="ic_{name}_bg">{bg}</color></resources>\n')
        put(f"mipmap-anydpi/ic_{name}.xml",
            f'<layer-list {ns}><item><shape><solid android:color="@color/ic_{name}_bg"/></shape></item>'
            f'<item android:drawable="@drawable/ic_{name}_fg"/></layer-list>\n')
        put(f"mipmap-anydpi-v26/ic_{name}.xml",
            f'<adaptive-icon {ns}><background android:drawable="@color/ic_{name}_bg"/>'
            f'<foreground android:drawable="@drawable/ic_{name}_fg"/>'
            f'<monochrome android:drawable="@drawable/ic_{name}_mono"/></adaptive-icon>\n')

    with open(manifest) as f:
        s = f.read()
    # Idempotent: drop every alias we own, then write the full current set, so
    # icons added later still reach a manifest that was patched before.
    s = re.sub(r"<activity-alias\b.*?</activity-alias>\s*", "", s, flags=re.S)
    # The aliases own the launcher entry, so MainActivity must give it up.
    launcher = "android.intent.category.LAUNCHER"
    if launcher in s:
        start = s.rfind("<intent-filter", 0, s.index(launcher))
        end = s.index("</intent-filter>", start) + len("</intent-filter>")
        s = s[:start] + s[end:]
    aliases = alias("IconDefault", "@mipmap/ic_launcher", True)
    aliases += "".join(alias(class_name(k), f"@mipmap/ic_{k}", False) for k in ICONS)
    s = s.replace("</application>", aliases + "</application>", 1)
    with open(manifest, "w") as f:
        f.write(s)

if __name__ == "__main__":
    write_svgs()
    if os.path.exists("android/app/src/main/AndroidManifest.xml"):
        patch_android()
