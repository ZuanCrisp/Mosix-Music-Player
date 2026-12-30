#!/usr/bin/env python3
"""Build reproducible source-backed extensions and refresh registry digests.

The extensions listed as "original" in scripts/upstream/upstream.json are not
built here. Their server only accepts the packages upstream published, so those
files stay exactly as they are and only the registry follows them.
"""

import argparse
import hashlib
import io
import json
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = ROOT.parent / "scripts" / "upstream" / "upstream.json"


def original_providers():
    if not UPSTREAM.is_file():
        return set()
    paths = json.loads(UPSTREAM.read_text(encoding="utf-8"))["extension"].get("original", [])
    return {path.split("/")[1] for path in paths if path.startswith("sources/")}


def published_package(source, archive):
    """The package as upstream published it, which must match its sources."""
    data = archive.read_bytes()
    with ZipFile(io.BytesIO(data)) as contents:
        for name in ("manifest.json", "index.js"):
            if contents.read(name) != (source / name).read_bytes():
                raise ValueError(f"{archive.name} and sources/{source.name}/{name} differ. "
                                 "Take both unchanged from upstream.")
    return data


def provider_script(source, manifest):
    # The app runs each index.js standalone. Keep its shared ranking logic
    # identical in source-based tests and in the installed package.
    code = (source / "index.js").read_bytes()
    if any(setting.get("key") == "preferExplicit" for setting in manifest.get("settings", [])):
        begin = b"// BEGIN generated from scripts/track_versions.js\n"
        end = b"// END generated track versions"
        before, marker, rest = code.partition(begin)
        _, closing, after = rest.partition(end)
        if not marker or not closing:
            raise ValueError(f"Missing track version markers in {source.name}")
        shared = (ROOT / "scripts" / "track_versions.js").read_bytes()
        code = before + begin + shared + end + after
    return code


def package(source, script):
    manifest = json.loads((source / "manifest.json").read_text(encoding="utf-8"))
    filenames = ["manifest.json", "index.js"]
    licenses = ["LICENSE", "COPYING", "NOTICE"]
    icon = manifest.get("icon")
    if icon:
        if not isinstance(icon, str) or Path(icon).name != icon or icon in (".", "..", *licenses):
            raise ValueError("Bundled icons must be a filename inside the provider source directory")
        if icon not in filenames:
            filenames.append(icon)
    buffer = io.BytesIO()
    with ZipFile(buffer, "w") as archive:
        for filename in filenames + licenses:
            entry = ZipInfo(filename, date_time=(2020, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            path = (ROOT if filename in licenses else source) / filename
            archive.writestr(
                entry, script if filename == "index.js" else path.read_bytes(),
                compress_type=ZIP_STORED if source.name == 'amazon' else ZIP_DEFLATED,
                compresslevel=9,
            )
    return buffer.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("providers", nargs="*", help="Source directory names (default: all)")
    parser.add_argument("--check", action="store_true", help="Verify without writing")
    args = parser.parse_args()
    providers = args.providers or sorted(path.name for path in (ROOT / "sources").iterdir() if path.is_dir())
    registry_path = ROOT / "registry.json"
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    timestamp = datetime.now(timezone.utc).strftime("%Y-%m-%dT00:00:00Z")
    changed = False
    stale = []
    # Validate every selected source before writing any artifacts.
    builds = []
    originals = original_providers()
    for provider in dict.fromkeys(providers):
        if Path(provider).name != provider or provider in (".", ".."):
            parser.error(f"Invalid provider directory: {provider}")
        source = ROOT / "sources" / provider
        manifest = json.loads((source / "manifest.json").read_text(encoding="utf-8"))
        if provider not in originals and manifest.get("minAppVersion") not in (None, ""):
            parser.error(f"{provider} must not impose a minimum Mosix app version")
        matches = [entry for entry in registry["extensions"] if entry["id"] == manifest["name"]]
        if len(matches) != 1:
            parser.error(f"Expected one registry entry for {manifest['name']}")
        entry = matches[0]
        if entry.get("min_app_version") not in (None, ""):
            parser.error(f"Registry entry for {provider} must not impose a minimum Mosix app version")
        filename = Path(urlparse(entry["download_url"]).path).name
        if not filename.endswith(".sflx"):
            parser.error(f"Expected .sflx download URL for {provider}")
        destination = ROOT / "extensions" / filename
        if provider in originals:
            script = (source / "index.js").read_bytes()
            data = published_package(source, destination)
        else:
            script = provider_script(source, manifest)
            data = package(source, script)
        builds.append((provider, manifest, entry, destination, data, script))

    for provider, manifest, entry, destination, data, script in builds:
        index = ROOT / "sources" / provider / "index.js"
        if index.read_bytes() != script:
            if args.check:
                stale.append(provider)
                continue
            index.write_bytes(script)
        digest = hashlib.sha256(data).hexdigest()
        archive_matches = destination.exists() and destination.read_bytes() == data
        registry_matches = entry["version"] == manifest["version"] and entry.get("sha256") == digest
        if not archive_matches or not registry_matches:
            if args.check:
                stale.append(provider)
                continue
            destination.write_bytes(data)
            entry.update(version=manifest["version"], sha256=digest, updated_at=timestamp)
            changed = True
        print(f"{provider} {manifest['version']} {digest}")

    if stale:
        parser.exit(1, "Stale packages or registry entries: " + ", ".join(stale) + "\n")
    if changed:
        registry["updated_at"] = timestamp
        registry_path.write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
