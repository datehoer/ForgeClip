"""Provide relocatable resource accessors to swiftc when building the macOS app."""
import json
from pathlib import Path
import sys

binary_dir = Path(sys.argv[1])
overlay = Path(sys.argv[2])
roots = []
for package, module in (("KeyboardShortcuts", "KeyboardShortcuts"), ("GRDB", "GRDB"), ("ForgeClip", "ForgeClipApp")):
    source = binary_dir / (module + ".build") / "DerivedSources" / "resource_bundle_accessor.swift"
    mapped = overlay.with_suffix("." + module + ".swift")
    bundle = package + "_" + module + ".bundle"
    content = f'''import Foundation
extension Foundation.Bundle {{
    static let module: Bundle = {{
        let base = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        guard let result = Bundle(url: base.appendingPathComponent("{bundle}")) else {{
            fatalError("Missing bundled resource: {bundle}")
        }}
        return result
    }}()
}}
'''
    if not mapped.exists() or mapped.read_text() != content:
        mapped.write_text(content)
    roots.append({"type": "file", "name": str(source), "external-contents": str(mapped)})
data = json.dumps({"version": 0, "use-external-names": False, "roots": roots})
if not overlay.exists() or overlay.read_text() != data:
    overlay.write_text(data)
