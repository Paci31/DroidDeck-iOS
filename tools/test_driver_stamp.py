# SPDX-License-Identifier: GPL-3.0-only
"""Run the Windows packer against a disposable Docker layout, without building Mesa."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile


def test_pack():
    wine = Path(__file__).resolve().parents[1] / "wine"
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        source = root / "ours/kosmickrisp"
        shutil.copytree(wine / "kosmickrisp", source)
        mesa = root / "work/Madeira/build/mesa-ios"
        (mesa / "patches").mkdir(parents=True)
        for i in range(1, 4):
            (mesa / "patches" / f"kosmickrisp-ios-{i:04}-test.patch").write_text(str(i))
        (mesa / "build-kosmickrisp.sh").write_text("fixture")
        for name in ["ours/out", "app", "to"]:
            (root / name).mkdir(parents=True)
        for name in ["ours.txt", "without.txt"]:
            (root / "ours" / name).write_text("# test\n")
        driver = root / "ours/out/libvulkan_kosmickrisp.dylib"
        driver.write_bytes(b"driver")
        script = root / "ours/pack.py"
        text = (wine / "pack.py").read_text()
        for path in ["/ours", "/app", "/madeira", "/to"]:
            text = text.replace('"' + path, '"' + root.as_posix() + path)
        script.write_text(text)
        stamp = source / "receipt.py"
        if stamp.exists():
            stamp.write_text(stamp.read_text().replace('"/work/', '"' + root.as_posix() + '/work/'))
            key = subprocess.check_output([sys.executable, stamp], text=True).strip()
            (driver.parent / (driver.name + ".stamp")).write_text(key + " " + hashlib.sha256(driver.read_bytes()).hexdigest() + "\n")

        def pack(*args):
            return subprocess.run([sys.executable, script, *args], capture_output=True, text=True)

        result = pack()
        assert result.returncode == 0, result.stderr
        manifest = root / "app/windows-pack.json"
        saved = manifest.read_bytes()
        with zipfile.ZipFile(root / "to" / Path(json.loads(saved)["url"]).name) as z:
            assert z.namelist() == [driver.name, "without.txt"]
            assert z.read(driver.name) == driver.read_bytes()
        assert pack("dev").returncode == 0
        for path in [source / "added.patch", source / "sdk.py", mesa / "build-kosmickrisp.sh", driver]:
            prev = path.read_bytes() if path.exists() else None
            path.write_bytes(b"changed")
            for args in [(), ("dev",)]:
                result = pack(*args)
                assert result.returncode and "stale KosmicKrisp" in result.stderr, path.name
                assert manifest.read_bytes() == saved
            if prev is None:
                path.unlink()
            else:
                path.write_bytes(prev)
        assert pack().returncode == 0 and manifest.read_bytes() == saved
        print("Matched release and dev packs, rejected eight stale inputs, preserved manifest")


if __name__ == "__main__":
    test_pack()
