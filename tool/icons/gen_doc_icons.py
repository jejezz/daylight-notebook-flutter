"""Generate the document icons (one per associated extension) and the association entries for Windows and macOS.

    python tool/icons/gen_doc_icons.py [--preview preview.png]

Writes:
  installer/windows/doc_icons/<ext>.ico   white page + coloured band with the extension (like daylight-pdf's "PDF"
                                          band, conventions/icons.md). Drawn here, not from Icons8.
  installer/windows/associations.iss      [Registry] lines included by app.iss: one ProgID per extension
                                          (DaylightNotebook.<ext>) so Explorer can show that extension's icon.
  macos/Runner/DocumentIcons/<ext>.icns   the same icons; the "Copy document icons" build phase
                                          (Runner.xcodeproj) copies them into Contents/Resources.
  macos/Runner/Info.plist                 CFBundleDocumentTypes (one per extension, with its icon) and
                                          UTImportedTypeDeclarations; the rest of the file is kept.

TYPES below is the list of associated extensions (FEATURES.md O-02); add one here and run again, never edit the
generated files. The label font is Cascadia Mono Bold (SIL OFL 1.1, shipped with Windows 11); only rendered pixels
end up in the icons. Needs Pillow.
"""
import io
import plistlib
import struct
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ICON_DIR = ROOT / "installer/windows/doc_icons"
ISS = ROOT / "installer/windows/associations.iss"
FONT = r"C:\Windows\Fonts\CascadiaMono.ttf"

# Never list .bat, .cmd or .js: they have a system default that runs them (batfile, cmdfile, JSFile). An
# OpenWithProgids entry makes Explorer lose that default, so a double click opens the "Choose an app" dialog
# and the icon turns blank. They are still openable through the Applications key (app.iss).
TEXT, LOG, MD = (96, 110, 130), (120, 113, 108), (37, 99, 235)
DATA, CONF, TABLE, SHELL = (217, 119, 6), (71, 85, 105), (22, 163, 74), (30, 41, 59)
# (extension, type name, band colour, label when not the extension itself)
TYPES = [
    ("txt", "Text", TEXT, None),
    ("text", "Text", TEXT, None),
    ("log", "Log", LOG, None),
    ("md", "Markdown", MD, None),
    ("markdown", "Markdown", MD, "MD"),
    ("json", "JSON", DATA, None),
    ("jsonc", "JSON", DATA, None),
    ("xml", "XML", (161, 98, 7), None),
    ("yaml", "YAML", (190, 70, 70), None),
    ("yml", "YAML", (190, 70, 70), None),
    ("toml", "TOML", (156, 66, 33), None),
    ("ini", "Configuration", CONF, None),
    ("cfg", "Configuration", CONF, None),
    ("conf", "Configuration", CONF, None),
    ("properties", "Properties", CONF, "PROP"),
    ("env", "Environment", CONF, None),
    ("csv", "CSV", TABLE, None),
    ("tsv", "TSV", TABLE, None),
    ("dart", "Dart", (2, 132, 199), None),
    ("py", "Python", (53, 114, 165), None),
    ("mjs", "JavaScript", (180, 130, 0), None),
    ("ts", "TypeScript", (49, 120, 198), None),
    ("jsx", "JavaScript", (180, 130, 0), None),
    ("tsx", "TypeScript", (49, 120, 198), None),
    ("java", "Java", (176, 114, 25), None),
    ("kt", "Kotlin", (127, 82, 255), None),
    ("kts", "Kotlin", (127, 82, 255), None),
    ("c", "C", (85, 85, 170), None),
    ("h", "C/C++ Header", (85, 85, 170), None),
    ("cc", "C++", (0, 89, 156), None),
    ("cpp", "C++", (0, 89, 156), None),
    ("hpp", "C++ Header", (0, 89, 156), None),
    ("cs", "C#", (104, 33, 122), None),
    ("go", "Go", (0, 128, 168), None),
    ("rs", "Rust", (183, 65, 14), None),
    ("rb", "Ruby", (204, 52, 45), None),
    ("php", "PHP", (79, 93, 149), None),
    ("swift", "Swift", (222, 64, 40), None),
    ("sh", "Shell Script", SHELL, None),
    ("bash", "Shell Script", SHELL, None),
    ("zsh", "Shell Script", SHELL, None),
    ("ps1", "PowerShell", (1, 36, 86), None),
    ("sql", "SQL", (124, 58, 237), None),
    ("html", "HTML", (234, 88, 12), None),
    ("htm", "HTML", (234, 88, 12), None),
    ("css", "CSS", (21, 114, 182), None),
    ("scss", "SCSS", (198, 83, 140), None),
    ("less", "Less", (29, 54, 93), None),
    ("vue", "Vue", (34, 139, 94), None),
    ("gradle", "Gradle", (2, 48, 58), None),
    ("cmake", "CMake", (6, 74, 140), None),
    ("diff", "Diff", (77, 124, 15), None),
    ("patch", "Patch", (77, 124, 15), None),
]

# macOS: the system type an extension's document type claims. Finder shows a document type's icon only when
# this app is the file's default app. Extensions sharing a system type (txt and text, md and markdown, ...) show
# the icon of the one listed here. Every extension also gets an imported type (UTImportedTypeDeclarations) so
# ones the system does not know get our icon too; an imported type gives way to any other declaration of the
# same extension (.ts stays an MPEG-2 video on macOS).
MAC_UTI = {
    "txt": "public.plain-text", "log": "public.log", "md": "net.daringfireball.markdown",
    "json": "public.json", "xml": "public.xml", "yaml": "public.yaml",
    "csv": "public.comma-separated-values-text", "tsv": "public.tab-separated-values-text",
    "py": "public.python-script", "mjs": "com.netscape.javascript-source",
    "c": "public.c-source", "h": "public.c-header", "cpp": "public.c-plus-plus-source",
    "hpp": "public.c-plus-plus-header", "java": "com.sun.java-source",
    "sh": "public.shell-script", "bash": "public.bash-script", "zsh": "public.zsh-script",
    "php": "public.php-script", "rb": "public.ruby-script", "swift": "public.swift-source",
    "html": "public.html", "css": "public.css", "patch": "public.patch-file",
}
CODE = {"dart", "mjs", "ts", "jsx", "tsx", "java", "kt", "kts", "c", "h", "cc", "cpp", "hpp", "cs", "go", "rs", "rb",
        "php", "swift", "sh", "bash", "zsh", "ps1", "sql", "scss", "less", "vue", "gradle", "cmake", "py"}
MAC_DIR = ROOT / "macos/Runner/DocumentIcons"
PLIST = ROOT / "macos/Runner/Info.plist"
BUNDLE_ID = "art.zoomon.daylightnotebook"

SIZES = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
MAC_SIZES = [16, 32, 64, 128, 256, 512, 1024]
PAPER, EDGE, LINES = (255, 255, 255), (150, 160, 175), (205, 212, 222)


def _font(size):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_name("Bold")
    return f


def draw(label, color, size):
    """One icon image. Drawn larger and scaled down; small sizes drop the text lines and get a taller band."""
    s = size * max(2, min(8, 4096 // size))
    small = size <= 24
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    l, r = round(s * 0.15), round(s * 0.85)
    t, b = round(s * 0.05), round(s * 0.95)
    fold = round(s * 0.22)
    stroke = max(8, round(s * (0.05 if small else 0.028)))
    outline = [(l, t), (r - fold, t), (r, t + fold), (r, b), (l, b)]
    d.polygon(outline, fill=PAPER)
    d.line(outline + [outline[0]], fill=EDGE, width=stroke, joint="curve")
    corner = [(r - fold, t), (r - fold, t + fold), (r, t + fold)]
    d.polygon(corner, fill=(230, 233, 238))
    d.line(corner, fill=EDGE, width=stroke, joint="curve")
    if not small:
        for i in range(3):
            y = t + fold + round(s * 0.05) + i * round(s * 0.075)
            right = r - s * (0.09 + (0.10 if i == 2 else 0))
            d.rounded_rectangle((l + s * 0.09, y, right, y + s * 0.03), s * 0.015, fill=LINES)
    band = (0, round(s * (0.50 if small else 0.55)), round(s * 0.97), round(s * (0.86 if small else 0.80)))
    d.rounded_rectangle(band, round(s * 0.06), fill=color)
    # Largest label that fits the band.
    text_size = round((band[3] - band[1]) * 0.78)
    while True:
        fnt = _font(text_size)
        x0, y0, x1, y1 = d.textbbox((0, 0), label, font=fnt)
        if x1 - x0 <= (band[2] - band[0]) * 0.86 or text_size < 8:
            break
        text_size -= 4
    cx, cy = (band[0] + band[2]) / 2, (band[1] + band[3]) / 2
    d.text((cx - (x0 + x1) / 2, cy - (y0 + y1) / 2), label, font=fnt, fill=(255, 255, 255))
    return im.resize((size, size), Image.LANCZOS)


def compact(im):
    """A 256-colour palette for the large sizes: looks the same and makes the files a third as big. macOS only:
    Windows reads icon PNGs as 32-bit RGBA and draws palette ones wrong."""
    return im.quantize(256, method=Image.Quantize.FASTOCTREE) if im.size[0] >= 64 else im


def ico(images):
    """An .ico with a PNG entry per size (Windows Vista and later)."""
    pngs = []
    for im in images:
        buf = io.BytesIO()
        im.save(buf, "PNG", optimize=True)
        pngs.append((im.size[0], buf.getvalue()))
    out = struct.pack("<HHH", 0, 1, len(pngs))
    offset = 6 + 16 * len(pngs)
    for size, data in pngs:
        dim = 0 if size >= 256 else size
        out += struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(data), offset)
        offset += len(data)
    return out + b"".join(data for _, data in pngs)


def iss_lines():
    head = [
        "; Generated by tool/icons/gen_doc_icons.py. Do not edit: change TYPES there and run it again.",
        "; One ProgID per extension so Explorer shows that extension's icon (installer/windows/doc_icons) when",
        "; the user picks this app as the default. Like macOS's LSHandlerRank=Alternate, the app is only offered in",
        "; \"Open with\"; it never takes over a default app. {#MyFileName}.Document, the single ProgID of 0.1.x, stays",
        "; in app.iss for users who chose it as their default; its OpenWithProgids entries are removed so \"Open with\"",
        "; does not list the app twice.",
    ]
    lines = []
    for ext, name, _, _ in TYPES:
        prog = "{#MyFileName}." + ext
        cls = "Software\\Classes\\"
        lines += [
            f'Root: HKA; Subkey: "{cls}{prog}"; ValueType: string; ValueName: ""; ValueData: "{{cm:DocumentType,{name}}}"; Flags: uninsdeletekey',
            f'Root: HKA; Subkey: "{cls}{prog}\\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{{app}}\\doc_icons\\{ext}.ico"',
            f'Root: HKA; Subkey: "{cls}{prog}\\shell\\open\\command"; ValueType: string; ValueName: ""; ValueData: """{{app}}\\{{#MyAppExeName}}"" ""%1"""',
            f'Root: HKA; Subkey: "{cls}.{ext}\\OpenWithProgids"; ValueType: string; ValueName: "{prog}"; ValueData: ""; Flags: uninsdeletevalue',
            f'Root: HKA; Subkey: "{cls}.{ext}\\OpenWithProgids"; ValueType: none; ValueName: "{{#MyFileName}}.Document"; Flags: deletevalue',
            f'Root: HKA; Subkey: "{cls}Applications\\{{#MyAppExeName}}\\SupportedTypes"; ValueType: string; ValueName: ".{ext}"; ValueData: ""',
        ]
    return "\r\n".join(head + lines) + "\r\n"


def icns(ext, label, color):
    images = [compact(draw(label, color, s)) for s in MAC_SIZES]
    buf = io.BytesIO()
    images[-1].save(buf, "ICNS", append_images=images[:-1])
    return buf.getvalue()


def mac_types():
    """(CFBundleDocumentTypes, UTImportedTypeDeclarations) for TYPES."""
    docs, imports = [], []
    for ext, name, _, _ in TYPES:
        own = f"{BUNDLE_ID}.{ext}"
        imports.append({
            "UTTypeIdentifier": own,
            "UTTypeDescription": f"{name} ({ext})",
            "UTTypeConformsTo": ["public.source-code" if ext in CODE else "public.plain-text"],
            "UTTypeTagSpecification": {"public.filename-extension": [ext]},
        })
        docs.append({
            "CFBundleTypeName": f"{name} (.{ext})",
            "CFBundleTypeIconFile": f"{ext}.icns",
            "CFBundleTypeRole": "Editor",
            "LSHandlerRank": "Alternate",
            "LSItemContentTypes": ([MAC_UTI[ext]] if ext in MAC_UTI else []) + [own],
        })
    # Any other text, then any file at all: offered in "Open With", with the system's icon.
    for name, types in (("Text", ["public.text", "public.source-code", "public.script"]), ("Any file", ["public.data"])):
        docs.append({"CFBundleTypeName": name, "CFBundleTypeRole": "Editor", "LSHandlerRank": "Alternate",
                     "LSItemContentTypes": types})
    return docs, imports


def update_plist():
    raw = PLIST.read_bytes()
    crlf = b"\r\n" in raw
    plist = plistlib.loads(raw)
    docs, imports = mac_types()
    assert "CFBundleDocumentTypes" in plist
    out = {}
    for key, value in plist.items():  # keep the order; replace only our two keys
        if key == "UTImportedTypeDeclarations":
            continue
        out[key] = docs if key == "CFBundleDocumentTypes" else value
        if key == "CFBundleDocumentTypes":
            out["UTImportedTypeDeclarations"] = imports
    data = plistlib.dumps(out, sort_keys=False)
    if crlf:
        data = data.replace(b"\n", b"\r\n")
    PLIST.write_bytes(data)


def main():
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    wanted = set()
    for ext, _, color, label in TYPES:
        name = f"{ext}.ico"
        wanted.add(name)
        (ICON_DIR / name).write_bytes(ico([draw((label or ext).upper(), color, s) for s in SIZES]))
    for stale in ICON_DIR.glob("*.ico"):
        if stale.name not in wanted:
            stale.unlink()
    ISS.write_bytes(("\ufeff" + iss_lines()).encode("utf-8"))
    MAC_DIR.mkdir(parents=True, exist_ok=True)
    wanted = set()
    for ext, _, color, label in TYPES:
        wanted.add(f"{ext}.icns")
        (MAC_DIR / f"{ext}.icns").write_bytes(icns(ext, (label or ext).upper(), color))
    for stale in MAC_DIR.glob("*.icns"):
        if stale.name not in wanted:
            stale.unlink()
    update_plist()
    if "--preview" in sys.argv:
        preview(Path(sys.argv[sys.argv.index("--preview") + 1]))
    print(f"{len(TYPES)} icons")


def preview(path):
    """Every icon at 96, 48, 32, 24 and 16 px on light and dark backgrounds."""
    cols, cell = 9, 110
    rows = -(-len(TYPES) // cols)
    sheet = Image.new("RGB", (cols * cell * 2, rows * cell), (246, 247, 249))
    sheet.paste((32, 32, 32), (cols * cell, 0, cols * cell * 2, rows * cell))
    for i, (ext, _, color, label) in enumerate(TYPES):
        for side in (0, 1):
            x = side * cols * cell + (i % cols) * cell + 6
            y = (i // cols) * cell + 4
            big = draw((label or ext).upper(), color, 64)
            sheet.paste(big, (x, y), big)
            sx = x
            for s in (32, 24, 16):
                im = draw((label or ext).upper(), color, s)
                sheet.paste(im, (sx, y + 70 + 32 - s), im)
                sx += s + 4
    sheet.save(path)


if __name__ == "__main__":
    main()
