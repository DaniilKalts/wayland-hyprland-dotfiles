#!/usr/bin/env python3
import os
import sys
import tempfile
import zipfile

USAGE = "usage: libreoffice-settings.py [--check] PROFILE DRACULA_XCU"

FONT = "JetBrains Mono"

CALC_TEMPLATE = "template/default-spreadsheet.ots"

SETTINGS = [
    ("/org.openoffice.Office.Common/Misc", "SymbolStyle", "colibre_dark"),
    ("/org.openoffice.Office.Common/Appearance", "ApplicationAppearance", "2"),
    ("/org.openoffice.Office.Common/Save/Document", "WarnAlienFormat", "false"),
    ("/org.openoffice.Office.Common/Misc", "ShowTipOfTheDay", "false"),
    *[("/org.openoffice.Office.Writer/DefaultFont", name, FONT)
      for name in ("Standard", "Heading", "List", "Caption", "Index")],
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
    return 'ColorScheme/ColorSchemes"><node oor:name="Dracula"' in line or "ColorScheme['Dracula']" in line


def calc_template():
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
                info = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_STORED if name == "mimetype" else zipfile.ZIP_DEFLATED
                archive.writestr(info, data)
        buffer.seek(0)
        return buffer.read()


def write_file(path, data, mode):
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
        sys.exit(USAGE)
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
        mode = os.stat(xcu).st_mode & 0o777 if os.path.exists(xcu) else 0o600
        write_file(xcu, new.encode("utf-8"), mode)
    return 0


if __name__ == "__main__":
    sys.exit(main())
