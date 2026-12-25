#!/usr/bin/env python3
"""Upload Afzal Academy packs + privacy to Cloudflare R2 (S3-compatible).

Credentials come ONLY from environment variables (never commit them):
  R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET
Optional: R2_PUBLIC_BASE_URL (for the verify step, e.g. https://pub-xxxx.r2.dev)

Usage:
  python3 tools/upload_r2.py --dry-run   # list what would upload
  python3 tools/upload_r2.py             # upload + verify a sample URL

Requires: pip install boto3
Safe order: upload + verify FIRST, then build the app with
  --dart-define=PACK_BASE_URL=<R2_PUBLIC_BASE_URL>/packs/
GitHub Pages remains the in-app fallback. Repo goes private LAST.
"""
import argparse
import mimetypes
import os
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKS = ROOT / "docs" / "packs"
PRIVACY = ROOT / "docs" / "privacy.html"


def collect():
    files = []
    for path in sorted(PACKS.rglob("*")):
        if path.is_file():
            files.append((path, "packs/" + str(path.relative_to(PACKS))))
    if PRIVACY.exists():
        files.append((PRIVACY, "privacy.html"))
    return files


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    files = collect()
    total = sum(p.stat().st_size for p, _ in files)
    print(f"{len(files)} files, {total / 1e6:.1f} MB")
    for path, key in files[:5]:
        print(" ", key)
    if len(files) > 5:
        print(f"  ... and {len(files) - 5} more")
    if args.dry_run:
        return 0

    missing = [v for v in ("R2_ACCOUNT_ID", "R2_ACCESS_KEY_ID",
                           "R2_SECRET_ACCESS_KEY", "R2_BUCKET")
               if not os.environ.get(v)]
    if missing:
        print("Missing env vars:", ", ".join(missing), file=sys.stderr)
        print("Create them in Cloudflare dashboard > R2 > Manage API tokens.",
              file=sys.stderr)
        return 2
    try:
        import boto3
    except ImportError:
        print("pip install boto3 first", file=sys.stderr)
        return 2

    s3 = boto3.client(
        "s3",
        endpoint_url=f"https://{os.environ['R2_ACCOUNT_ID']}.r2.cloudflarestorage.com",
        aws_access_key_id=os.environ["R2_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["R2_SECRET_ACCESS_KEY"],
        region_name="auto",
    )
    bucket = os.environ["R2_BUCKET"]
    for i, (path, key) in enumerate(files, 1):
        ctype = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
        if key.endswith(".json.gz"):
            ctype = "application/gzip"
        elif key.endswith(".json"):
            ctype = "application/json"
        s3.upload_file(str(path), bucket, key,
                       ExtraArgs={"ContentType": ctype})
        if i % 20 == 0 or i == len(files):
            print(f"uploaded {i}/{len(files)}")

    base = os.environ.get("R2_PUBLIC_BASE_URL", "").rstrip("/")
    if base:
        for probe in ("packs/syllabus.json", "privacy.html"):
            url = f"{base}/{probe}"
            req = urllib.request.Request(
                url, headers={"User-Agent": "AfzalAcademy-Upload/1.0"})
            with urllib.request.urlopen(req, timeout=30) as r:
                print("verify", url, r.status, len(r.read()), "bytes")
        print(f"\nBuild with: --dart-define=PACK_BASE_URL={base}/packs/")
    else:
        print("Set R2_PUBLIC_BASE_URL to verify public URLs.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
