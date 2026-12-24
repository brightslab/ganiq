"""Builds the web app for iPhones and other browsers into dist/web.

Usage: python tool/build_web.py [--base /omnicalc/] [--work FOLDER]
--base is the folder of the site the app is served from.
"""
import argparse, hashlib, json, os, shutil, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
parser = argparse.ArgumentParser()
parser.add_argument("--base", default="/")
parser.add_argument("--out", default=os.path.join(ROOT, "dist", "web"))
args = parser.parse_args()

flutter = shutil.which("flutter") or sys.exit("Flutter is not on the PATH")
subprocess.run([flutter, "build", "web", "--release", "--no-web-resources-cdn", "--base-href", args.base], cwd=ROOT, check=True)
built = os.path.join(ROOT, "build", "web")

# Only Safari's and Firefox's engine, and Chrome's smaller one, are used.
files = {}
for folder, _, names in os.walk(built):
    for name in names:
        full = os.path.join(folder, name)
        path = os.path.relpath(full, built).replace(os.sep, "/")
        unused = path.endswith(".symbols") or path.startswith("canvaskit/") and not (
            path in ("canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm") or path.startswith("canvaskit/chromium/"))
        if unused or path in ("sw.js", ".last_build_id", "flutter_service_worker.js"):
            os.remove(full)
            continue
        if path.startswith("canvaskit/chromium/"):
            continue  # Kept for Chrome, but iPhones need not store it.
        with open(full, "rb") as f:
            files[path] = hashlib.sha256(f.read()).hexdigest()[:16]

with open(os.path.join(ROOT, "tool", "sw_template.js"), encoding="utf-8") as f:
    worker = f.read().replace("__FILES__", json.dumps(files, indent=0, sort_keys=True))
with open(os.path.join(built, "sw.js"), "w", encoding="utf-8", newline="\n") as f:
    f.write(worker)
open(os.path.join(built, ".nojekyll"), "w").close()  # GitHub Pages: serve files as they are.

if os.path.exists(args.out):
    if not os.path.exists(os.path.join(args.out, "flutter_bootstrap.js")):
        sys.exit(f"{args.out} holds something else. Choose another --out.")
    shutil.rmtree(args.out)
shutil.copytree(built, args.out)
size = sum(os.path.getsize(os.path.join(d, n)) for d, _, ns in os.walk(args.out) for n in ns)
print(f"Ready in {args.out}, {size / 1e6:.1f} MB")
