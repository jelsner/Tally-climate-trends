"""Download/verify a local-only NOAA GHCNh airport snapshot using system curl.

Run: python3 hourly-coverage/download.py
All downloaded files and manifests live below the Git-ignored local-data/ tree.
"""
from pathlib import Path
import argparse
import datetime as dt
import hashlib
import json
import subprocess
import xml.etree.ElementTree as ET

REPO = Path(__file__).resolve().parent.parent
BASE = "https://www.ncei.noaa.gov/oa/global-historical-climatology-network"
NAME = "GHCNh_USW00093805_por.psv"


def digest(path, algorithm="sha256"):
    h = hashlib.new(algorithm)
    with path.open("rb") as f:
        for block in iter(lambda: f.read(4 * 1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def fetch(url, path):
    partial = path.with_name(path.name + ".partial")
    subprocess.run([
        "curl", "-fsSL", "--retry", "2", "--connect-timeout", "15",
        "--max-time", "1800", "-D", str(path) + ".headers", "-o", str(partial), url
    ], check=True)
    partial.replace(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", default="2026-12-15")
    args = parser.parse_args()
    dt.date.fromisoformat(args.release)
    root = REPO / "local-data" / "hourly-weather" / ("ghcnh-" + args.release)
    root.mkdir(parents=True, exist_ok=True)
    # Refuse to put the raw archive in a tracked path or one without an ignore rule.
    probe = root / NAME
    tracked = subprocess.run(["git", "ls-files", "--", str(probe)], cwd=REPO,
                             capture_output=True, text=True, check=True).stdout.strip()
    ignored = subprocess.run(["git", "check-ignore", "-q", str(probe)], cwd=REPO)
    if tracked or ignored.returncode:
        raise SystemExit("The download destination must be untracked and Git-ignored.")
    manifest_path = root / "download_manifest.json"
    if manifest_path.exists():
        old = json.loads(manifest_path.read_text())
        for item in old["files"]:
            p = root / item["file"]
            if not p.is_file() or digest(p) != item["sha256"]:
                raise SystemExit("Saved snapshot hash mismatch: " + str(p))
        print("Verified existing local snapshot:", root)
        return

    listing = root / "station-object-list.xml"
    listing_url = BASE + "?list-type=2&prefix=hourly/access/by-station/GHCNh_USW00093805"
    if not listing.exists():
        fetch(listing_url, listing)
    ns = {"s": "http://s3.amazonaws.com/doc/2006-03-01/"}
    objects = ET.parse(listing).getroot().findall("s:Contents", ns)
    objects = [o for o in objects if o.find("s:Key", ns).text.endswith("/" + NAME)]
    if len(objects) != 1:
        raise SystemExit("Expected exactly one airport period-of-record object.")
    obj = objects[0]
    expected = int(obj.find("s:Size", ns).text)
    etag = obj.find("s:ETag", ns).text.strip('"')
    url = BASE + "/" + obj.find("s:Key", ns).text
    file_specs = [
        (NAME, url),
        ("ghcnh-station-list.txt", BASE + "/hourly/doc/ghcnh-station-list.txt"),
        ("ghcnh_DOCUMENTATION.pdf", BASE + "/hourly/doc/ghcnh_DOCUMENTATION.pdf"),
    ]
    records = []
    for name, source in file_specs:
        path = root / name
        if not path.exists():
            print("Downloading", name, flush=True)
            fetch(source, path)
        if name == NAME:
            if path.stat().st_size != expected:
                raise SystemExit("Downloaded file size differs from saved object listing.")
            # A plain ETag is the MD5 for this particular single-object upload.
            if "-" not in etag and digest(path, "md5") != etag:
                raise SystemExit("Archive differs from saved object ETag; preserve it for review.")
            with path.open() as f:
                header = f.readline()
            if not header.startswith("STATION|Station_name|DATE|"):
                raise SystemExit("Unexpected archive header.")
        records.append(dict(file=name, url=source, bytes=path.stat().st_size,
                            sha256=digest(path)))
    records.append(dict(file=listing.name, url=listing_url, bytes=listing.stat().st_size,
                        sha256=digest(listing)))
    manifest = dict(
        station="USW00093805", release=args.release,
        retrieval_completed_utc=dt.datetime.now(dt.timezone.utc).isoformat(),
        archive_last_modified=obj.find("s:LastModified", ns).text,
        archive_etag=etag, files=records,
        storage="Git-ignored local-data/; raw file retained unchanged",
    )
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n")
    print("Downloaded and verified:", root, flush=True)
    print("Archive bytes:", expected)


if __name__ == "__main__":
    main()
