"""Finalize a Flutter web build with a versioned offline shell."""
from pathlib import Path
import hashlib
import json

root = Path("build/web")
files = []
digest = hashlib.sha256()
for path in sorted(root.rglob("*")):
    if not path.is_file():
        continue
    name = path.relative_to(root).as_posix()
    if name.startswith(".") or name in {"flutter_service_worker.js","nebo-sw.js"}:
        continue
    if name.endswith((".map",".symbols")) or (name.startswith("canvaskit/") and path.name not in {"canvaskit.js","canvaskit.wasm"}):
        continue
    files.append(name)
    digest.update(name.encode())
    digest.update(path.read_bytes())
template = Path("tool/offline.js").read_text(encoding="utf-8")
digest.update(template.encode())
assert "index.html" in files and "main.dart.js" in files
assert any("assets/pets/" in name for name in files)
(root/"nebo-sw.js").write_text(template.replace("__VERSION__",digest.hexdigest()[:16]).replace("__FILES__",json.dumps(files)),encoding="utf-8")
print("Offline files:",len(files))
