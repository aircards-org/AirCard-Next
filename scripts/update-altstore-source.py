#!/usr/bin/env python3
"""Update apps.json (AltStore/SideStore source) for a new release.

Usage: update-altstore-source.py <version> <build> <ipa-path> <download-url> [date-iso8601]

Prepends the new version entry (replacing any existing entry for the same
version) and keeps at most the 10 most recent versions. Run by the Release
workflow after the GitHub Release is published; the workflow then commits
apps.json back to main. Pushing to main does not trigger the tag-only
Release workflow, so this cannot recurse.
"""
import datetime
import json
import os
import pathlib
import sys

MAX_VERSIONS = 10


def main() -> int:
    if len(sys.argv) < 5:
        print(__doc__, file=sys.stderr)
        return 2
    version, build, ipa_path, download_url = sys.argv[1:5]
    date = sys.argv[5] if len(sys.argv) > 5 else datetime.datetime.now(
        datetime.timezone.utc
    ).strftime("%Y-%m-%dT%H:%M:%SZ")

    root = pathlib.Path(__file__).resolve().parent.parent
    path = root / "apps.json"
    source = json.loads(path.read_text(encoding="utf-8"))
    app = source["apps"][0]

    entry = {
        "version": version,
        "buildVersion": build,
        "date": date,
        "localizedDescription": f"AirCard Next {version}. See the GitHub Release notes for details.",
        "downloadURL": download_url,
        "size": os.path.getsize(ipa_path),
        "minOSVersion": "16.0",
    }
    versions = [v for v in app.get("versions", []) if v.get("version") != version]
    app["versions"] = [entry, *versions][:MAX_VERSIONS]

    path.write_text(
        json.dumps(source, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(f"apps.json updated to {version} (build {build}, {entry['size']} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
