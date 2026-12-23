"""Build the portable x64 Windows release with Godot 4.7.2 and standard Python 3.11+."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "project"
BUILD = ROOT / "build/windows"
CACHE = Path(os.getenv("ROVER_DOWNLOAD_DIR", BUILD / "downloads")).resolve()
DIST = ROOT / "dist"
NAME = "Rover-Console-2.0.0-Windows-x64.zip"
GODOT_URL = "https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_"
WINDOWS = sys.platform == "win32"


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def fetch(name, url, digest):
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / name
    if not path.is_file():
        print(f"Downloading {name}", flush=True)
        partial = path.with_suffix(".partial")
        with urlopen(url, timeout=150) as src, partial.open("wb") as dst:
            shutil.copyfileobj(src, dst, 1024 * 1024)
        partial.replace(path)
    if sha256(path) != digest:
        raise RuntimeError(f"Checksum mismatch for {path}. Remove the cached file and retry.")
    return path


def godot_path():
    if os.getenv("GODOT"):
        return Path(os.environ["GODOT"]).resolve()
    if not WINDOWS:
        raise SystemExit("Set GODOT to your Godot 4.7.2 editor executable.")
    editor = fetch("godot-win64.zip", GODOT_URL + "win64.exe.zip",
                   "731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953")
    with ZipFile(editor) as archive:
        archive.extractall(BUILD / "editor")
    return BUILD / "editor/Godot_v4.7.2-stable_win64.exe"


def bundle_usb(folder):
    runtime = fetch("python-3.14.11-embed-amd64.zip",
                    "https://www.python.org/ftp/python/3.14.11/python-3.14.11-embed-amd64.zip",
                    "52b9775fe08eb7344068fb2ea161482cd78fdccbbe921603271cd60aaaec5964")
    wheel = "pyserial-3.5-py2.py3-none-any.whl"
    serial = fetch(wheel, "https://files.pythonhosted.org/packages/07/bc/"
                   "587a445451b253b285629263eb51c2d8e9bcea4fc97826266d186f96f558/" + wheel,
                   "c4451db6ba391ca6ca299fb3ec7bae67a5c55dde170964c7a14ceefec02f2cf0")
    with ZipFile(runtime) as archive:
        archive.extractall(folder)
    with ZipFile(serial) as archive:
        archive.extractall(folder, [p for p in archive.namelist() if p.startswith("serial/")])
    shutil.copyfile(PROJECT / "usb_bridge.py", folder / "usb_bridge.py")
    shutil.copyfile(ROOT / "packaging/pyserial-LICENSE.txt", folder / "pyserial-LICENSE.txt")


def export(app):
    templates = fetch("templates.tpz", GODOT_URL + "export_templates.tpz",
                      "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011")
    with ZipFile(templates) as archive:
        archive.extract("templates/windows_release_x86_64.exe", BUILD)
    godot = [godot_path(), "--headless", "--path", PROJECT]

    def run(*args):
        subprocess.run([*godot, *args], cwd=PROJECT, check=True, timeout=180)

    run("--editor", "--import")
    run("--export-release", "Rover Windows", app / "Rover Console.exe")
    run("--script", ROOT / "packaging/licenses.gd", "--", app / "Godot notices.txt")
    bundle_usb(app / "usb")
    shutil.copyfile(ROOT / "packaging/windows-readme.txt", app / "Start here.txt")


def check_zip(path, scratch):
    with ZipFile(path) as archive:
        damaged = archive.testzip()
        if damaged:
            raise RuntimeError(f"Damaged entry: {damaged}")
        archive.extractall(scratch)
    app = scratch / "Rover Console"
    for name in ("Rover Console.exe", "usb/python.exe"):
        with (app / name).open("rb") as exe:
            exe.seek(0x3C)
            exe.seek(int.from_bytes(exe.read(4), "little"))
            if exe.read(6) != b"PE\0\0\x64\x86":
                raise RuntimeError(f"Not a Windows x64 executable: {name}")
    for name in ("Rover Console.pck", "Godot notices.txt", "usb/serial/serialwin32.py",
                 "usb/python314._pth", "usb/usb_bridge.py", "usb/LICENSE.txt", "usb/pyserial-LICENSE.txt"):
        if not (app / name).stat().st_size:
            raise RuntimeError(f"Missing {name}")
    if not WINDOWS:
        print("Archive checked. Native runtime checks require Windows.")
        return

    # Use the actual unzipped runtime outside the source tree. Disable Python fallback.
    subprocess.run([app / "usb/python.exe", "-B", ROOT / "tests/test_usb_bridge.py"],
                   cwd=scratch, check=True, timeout=45)
    log = scratch / "rover-test.log"
    command = [app / "Rover Console.exe", "--headless", "--quit-after", "3000",
               "--log-file", log, "--script", ROOT / "tests/verify.gd"]
    result = subprocess.run(command, cwd=scratch, env={**os.environ, "ROVER_PYTHON": "missing.exe"},
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=75)
    output = result.stdout.decode("utf-8", errors="replace")
    if log.exists():
        output += log.read_text(encoding="utf-8", errors="replace")
    print(output)
    result.check_returncode()
    if "SCRIPT ERROR" in output or "ROVER_V2_VERIFIED" not in output or "USB_SCAN_OK" not in output:
        raise RuntimeError("Packaged console verification failed")


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    DIST.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=BUILD) as work:
        temp = Path(work)
        app = temp / "Rover Console"
        app.mkdir()
        export(app)
        path = temp / NAME
        with ZipFile(path, "w", ZIP_DEFLATED, compresslevel=6) as archive:
            for item in sorted(app.rglob("*")):
                if item.is_file():
                    archive.write(item, item.relative_to(temp))
        check_zip(path, temp / "Extracted app")
        digest = sha256(path)
        path.replace(DIST / NAME)
        (DIST / (NAME + ".sha256")).write_text(f"{digest}  {NAME}\n", encoding="ascii", newline="\n")
        print(f"Verified {NAME}  SHA256 {digest}")


if __name__ == "__main__":
    main()
