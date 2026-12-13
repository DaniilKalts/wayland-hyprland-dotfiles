#!/usr/bin/env python3
"""Set this setup's LibreOffice options in a user profile.

Usage: libreoffice-settings.py [--check] PROFILE DRACULA_XCU

PROFILE is a LibreOffice user profile (~/.config/libreoffice/4/user).
LibreOffice keeps the options set in its Options dialog in
PROFILE/registrymodifications.xcu, one <item> per line. This replaces only the
items listed in SETTINGS, adds Dracula's application colors if they are
missing, and writes the default template for new spreadsheets; every other line
stays as it is. It writes nothing when all is in place. LibreOffice rewrites
the file when it quits, so run this while it is closed.

Exit status: 0 when the profile is as wanted (with --check: nothing to do),
1 with --check when it would change something.
"""
import os
import sys
import tempfile
import zipfile

FONT = "JetBrains Mono"

# New spreadsheets start from this template. Calc has no option for its default
# font: it comes from the template's Default cell style. LibreOffice adds its
# usual cell and page styles when it loads the template.
CALC_TEMPLATE = "template/default-spreadsheet.ots"

SETTINGS = [
    # Icons drawn for a dark UI: the default set's dark lines all but vanish
    # on Dracula's toolbars.
    ("/org.openoffice.Office.Common/Misc", "SymbolStyle", "colibre_dark"),
    # Menus, dialogs and the sidebar dark, whatever the desktop reports.
    # The page stays white: .docx and .xlsx files store black text and white
    # fills, which a dark page would make unreadable. Dracula's application
    # colors, which do darken the page, are one click away in Tools > Options >
    # LibreOffice > Application Colors.
    ("/org.openoffice.Office.Common/Appearance", "ApplicationAppearance", "2"),
    # Save a .docx or .xlsx in its own format, without asking every time.
    ("/org.openoffice.Office.Common/Save/Document", "WarnAlienFormat", "false"),
    # No tip dialog when it starts.
    ("/org.openoffice.Office.Common/Misc", "ShowTipOfTheDay", "false"),
    # The font of new documents. Opened files keep their own fonts.
    # Writer: Tools > Options > LibreOffice Writer > Basic Fonts.
    *[("/org.openoffice.Office.Writer/DefaultFont", name, FONT)
      for name in ("Standard", "Heading", "List", "Caption", "Index")],
    # Calc: File > Templates > Set as Default, pointing at CALC_TEMPLATE.
    ("/org.openoffice.Setup/Office/Factories/org.openoffice.Setup:Factory['com.sun.star.sheet.SpreadsheetDocument']",
     "ooSetupFactoryTemplateFile", "$(user)/" + CALC_TEMPLATE),
]

EMPTY = (
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<oor:items xmlns:oor="http://openoffice.org/2001/registry"'
    ' xmlns:xs="http://www.w3.org/2001/XMLSchema"'
    ' xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">\n'
    "</oor:items>\n"
)
END = "</oor:items>"


def item(path, name, value):
    return f'<item oor:path="{path}"><prop oor:name="{name}" oor:op="fuse"><value>{value}</value></prop></item>'


def is_dracula_scheme(line):
    # As dracula.xcu adds it, or split into one item per color once edited in LibreOffice.
    return 'ColorScheme/ColorSchemes"><node oor:name="Dracula"' in line or "ColorScheme['Dracula']" in line


def calc_template():
    """The template's bytes: a single empty sheet whose Default cell style uses FONT."""
    ns = (
        'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"'
        ' xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"'
        ' xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0"'
        ' xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"'
        ' xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" office:version="1.3"'
    )
    faces = (
        f'<office:font-face-decls><style:font-face style:name="{FONT}" svg:font-family="&apos;{FONT}&apos;"'
        ' style:font-family-generic="modern" style:font-pitch="fixed"/></office:font-face-decls>'
    )
    files = {
        "mimetype": "application/vnd.oasis.opendocument.spreadsheet-template",
        "content.xml": (
            f'<?xml version="1.0" encoding="UTF-8"?><office:document-content {ns}>{faces}<office:body>'
            '<office:spreadsheet><table:table table:name="Sheet1"><table:table-column/>'
            "<table:table-row><table:table-cell/></table:table-row></table:table></office:spreadsheet>"
            "</office:body></office:document-content>"
        ),
        "styles.xml": (
            f'<?xml version="1.0" encoding="UTF-8"?><office:document-styles {ns}>{faces}<office:styles>'
            '<style:default-style style:family="table-cell">'
            f'<style:text-properties style:font-name="{FONT}" fo:font-size="10pt"/></style:default-style>'
            '<style:style style:name="Default" style:family="table-cell">'
            f'<style:text-properties style:font-name="{FONT}"/></style:style>'
            "</office:styles></office:document-styles>"
        ),
        "META-INF/manifest.xml": (
            '<?xml version="1.0" encoding="UTF-8"?><manifest:manifest'
            ' xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">'
            '<manifest:file-entry manifest:full-path="/"'
            ' manifest:media-type="application/vnd.oasis.opendocument.spreadsheet-template"/>'
            '<manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>'
            '<manifest:file-entry manifest:full-path="styles.xml" manifest:media-type="text/xml"/>'
            "</manifest:manifest>"
        ),
    }
    with tempfile.SpooledTemporaryFile() as buffer:
        with zipfile.ZipFile(buffer, "w") as archive:
            for name, data in files.items():
                # A fixed date, so the bytes, and the check against them, never change.
                info = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
                # ODF: mimetype first and stored, the rest compressed.
                info.compress_type = zipfile.ZIP_STORED if name == "mimetype" else zipfile.ZIP_DEFLATED
                archive.writestr(info, data)
        buffer.seek(0)
        return buffer.read()


def write_file(path, data, mode):
    """Replace PATH in one step, so LibreOffice never reads half a file."""
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix="." + os.path.basename(path) + ".")
    with os.fdopen(fd, "wb") as out:
        out.write(data)
    os.chmod(tmp, mode)
    os.replace(tmp, path)


def main():
    args = sys.argv[1:]
    check = args[:1] == ["--check"]
    if check:
        args = args[1:]
    if len(args) != 2:
        sys.exit(__doc__)
    profile, scheme_file = args
    xcu = os.path.join(profile, "registrymodifications.xcu")
    template = os.path.join(profile, CALC_TEMPLATE)

    text = open(xcu, encoding="utf-8").read() if os.path.exists(xcu) else EMPTY
    lines = text.splitlines()
    if END not in lines:
        sys.exit(f"{xcu}: no {END} line, so not a file LibreOffice wrote; left alone")

    wanted = [item(*setting) for setting in SETTINGS]
    prefixes = tuple(f'<item oor:path="{path}"><prop oor:name="{name}"' for path, name, _ in SETTINGS)
    ours = [line for line in lines if line.startswith(prefixes)]
    has_scheme = any(is_dracula_scheme(line) for line in lines)
    settings_ok = sorted(ours) == sorted(wanted) and has_scheme

    template_data = calc_template()
    template_ok = os.path.exists(template) and open(template, "rb").read() == template_data

    if settings_ok and template_ok:
        return 0
    if check:
        return 1

    if not template_ok:
        os.makedirs(os.path.dirname(template), exist_ok=True)
        write_file(template, template_data, 0o644)
    if not settings_ok:
        kept = [line for line in lines if not line.startswith(prefixes)]
        end = kept.index(END)
        added = wanted if has_scheme else [open(scheme_file, encoding="utf-8").read().strip()] + wanted
        new = "\n".join(kept[:end] + added + kept[end:]) + "\n"
        # LibreOffice makes this file private; keep it that way.
        mode = os.stat(xcu).st_mode & 0o777 if os.path.exists(xcu) else 0o600
        write_file(xcu, new.encode("utf-8"), mode)
    return 0


if __name__ == "__main__":
    sys.exit(main())
