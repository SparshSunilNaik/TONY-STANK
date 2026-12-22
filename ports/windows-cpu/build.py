"""Builds the CPU-rendered Windows package of TONY STANK. Run on Windows x64:

    python ports\\windows-cpu\\build.py [--tools DIR] [--out DIR]

Needs Python 3.10+ and an internet connection the first time. Everything it
downloads is pinned, checked and kept in --tools; nothing is installed.
"""
import argparse, concurrent.futures as cf, hashlib, io, os, re, shutil, struct, subprocess, sys, urllib.request, zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
VERSION = "0.1.0"
NAME = f"TONY-STANK-v{VERSION}-windows-x64-cpu"
GODOT = "https://github.com/godotengine/godot/releases/download/4.8-stable/"
FILES = {
    "godot.zip": (GODOT + "Godot_v4.8-stable_win64.exe.zip", "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001"),
    "mesa.7z": ("https://github.com/pal1000/mesa-dist-win/releases/download/26.3.2/mesa3d-26.3.2-release-msvc.7z", "c84f03ab5732298821e9d72c9d459f5301a1f1a98ce9a195f0e5fabfc8056d08"),
    "zig.zip": ("https://ziglang.org/download/0.17.1/zig-x86_64-windows-0.17.1.zip", "b03f477a1943673e02aca0f570e8030dffd536ce1f45cbc4d3326ec31159562e"),
}
# Licence texts shipped with the package, at the versions used.
NOTICES = [
    ("Godot Engine 4.8", "https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt"),
    ("Third-party code inside Godot Engine", "https://raw.githubusercontent.com/godotengine/godot/4.8-stable/COPYRIGHT.txt"),
    ("Mesa 3D 26.3.2 (mesagl32.dll, libgallium_wgl.dll)", "https://gitlab.freedesktop.org/mesa/mesa/-/raw/mesa-26.3.2/docs/license.rst"),
    ("LLVM 23 (linked into libgallium_wgl.dll)", "https://raw.githubusercontent.com/llvm/llvm-project/llvmorg-23.1.7/llvm/LICENSE.TXT"),
]


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def fetch(name, dl):
    url, want = FILES[name]
    p = dl / name
    if not p.exists():
        print("downloading", name, flush=True)
        with urllib.request.urlopen(url, timeout=60) as r, open(p, "wb") as f:
            shutil.copyfileobj(r, f, 1 << 20)
    if sha(p) != want:
        sys.exit(f"{p} does not match its published SHA-256. Delete it and try again.")
    return p


class Remote(io.RawIOBase):
    """Reads single members of the 1.3 GB template bundle without fetching it all."""

    def __init__(self, url):
        r = urllib.request.urlopen(urllib.request.Request(url, method="HEAD"))
        self.url, self.size, self.pos = r.url, int(r.headers["Content-Length"]), 0

    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.pos

    def seek(self, off, whence=0):
        self.pos = [0, self.pos, self.size][whence] + off
        return self.pos

    def readinto(self, b):
        if self.pos >= self.size:
            return 0
        end = min(self.pos + len(b), self.size) - 1
        d = urllib.request.urlopen(urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"}), timeout=60).read()
        b[:len(d)] = d
        self.pos += len(d)
        return len(d)


def templates(dest):
    want = ["windows_release_x86_64.exe", "version.txt"]
    if not all((dest / n).exists() for n in want):
        dest.mkdir(parents=True, exist_ok=True)
        print("fetching the Windows export template", flush=True)
        z = zipfile.ZipFile(io.BufferedReader(Remote(GODOT + "Godot_v4.8-stable_export_templates.tpz"), 1 << 23))
        for n in want:   # zipfile checks each member's CRC
            (dest / n).write_bytes(z.read("templates/" + n))


def exports(dll):
    """Names in a 64-bit DLL's export table."""
    d = Path(dll).read_bytes()
    pe = struct.unpack_from("<I", d, 0x3C)[0]
    count, opt = struct.unpack_from("<H", d, pe + 6)[0], struct.unpack_from("<H", d, pe + 20)[0]
    secs = [struct.unpack_from("<IIII", d, pe + 24 + opt + 40 * i + 8) for i in range(count)]
    at = lambda rva: next(rva - va + raw for vs, va, rs, raw in secs if va <= rva < va + max(vs, rs))
    table = at(struct.unpack_from("<I", d, pe + 24 + 112)[0])
    n, names = struct.unpack_from("<I", d, table + 24)[0], at(struct.unpack_from("<I", d, table + 32)[0])
    out = []
    for i in range(n):
        s = at(struct.unpack_from("<I", d, names + 4 * i)[0])
        out.append(d[s:d.index(b"\0", s)].decode())
    return out


def build_adapters(tools, mesa):
    work = tools / "shim"
    work.mkdir(exist_ok=True)
    lines = ["LIBRARY opengl32.dll", "EXPORTS"]
    for e in exports(mesa / "opengl32.dll"):
        lines.append(f"  {e}=shim_{e}" if e == "wglSetPixelFormat" else f"  {e}=mesagl32.{e}")
    (work / "opengl32.def").write_text("\n".join(lines) + "\n")
    zig = next(tools.glob("zig-*/zig.exe"))
    env = {**os.environ, "ZIG_GLOBAL_CACHE_DIR": str(tools / "zigcache"), "ZIG_LOCAL_CACHE_DIR": str(tools / "zigcache")}
    subprocess.run([zig, "cc", "-target", "x86_64-windows-gnu", "-shared", "-O2", "-s", "-o", work / "opengl32.dll",
                    HERE / "opengl32_shim.c", work / "opengl32.def"], check=True, env=env)
    subprocess.run([zig, "cc", "-target", "x86_64-windows-gnu", "-shared", "-O2", "-s", "-o", work / "nvapi64.dll",
                    HERE / "nvapi_stub.c"], check=True, env=env)
    return work / "opengl32.dll", work / "nvapi64.dll"


def godot(tools, *args):
    # A private APPDATA keeps the editor out of the user's own Godot settings.
    exe = tools / "godot" / "Godot_v4.8-stable_win64_console.exe"
    env = {**os.environ, "APPDATA": str(tools / "appdata")}
    r = subprocess.run([exe, "--headless", "--path", REPO, *args], env=env, capture_output=True, text=True, encoding="utf8", errors="replace")
    log = r.stdout + r.stderr
    bad = [l for l in log.splitlines() if re.search(r"SCRIPT ERROR|Parse Error|^ERROR|WARNING", l)]
    if bad:
        print("\n".join(bad[:20]))
    if r.returncode or any("SCRIPT ERROR" in l or "Parse Error" in l for l in bad):
        sys.exit("Godot failed: " + " ".join(map(str, args)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tools", type=Path, default=REPO.parent / "toolchain")
    ap.add_argument("--out", type=Path, default=REPO / "build" / "windows-cpu")
    a = ap.parse_args()
    tools, out = a.tools.resolve(), a.out.resolve()
    dl = tools / "dl"
    dl.mkdir(parents=True, exist_ok=True)
    (tools / ".gdignore").touch()
    tpl = tools / "appdata" / "Godot" / "export_templates" / "4.8.stable"
    with cf.ThreadPoolExecutor(4) as ex:
        jobs = [ex.submit(fetch, n, dl) for n in FILES] + [ex.submit(templates, tpl)]
        [j.result() for j in jobs]
    if not (tools / "godot").exists():
        zipfile.ZipFile(dl / "godot.zip").extractall(tools / "godot")
    if not list(tools.glob("zig-*/zig.exe")):
        zipfile.ZipFile(dl / "zig.zip").extractall(tools)
    mesa = tools / "mesa" / "x64"
    if not mesa.exists():
        (tools / "mesa").mkdir(exist_ok=True)
        subprocess.run([r"C:\Windows\System32\tar.exe", "-xf", dl / "mesa.7z", "-C", tools / "mesa"], check=True)

    adapters = build_adapters(tools, mesa)
    stage = out / "TONY STANK"
    if stage.exists():
        shutil.rmtree(stage)
    stage.mkdir(parents=True)
    godot(tools, "--import")
    godot(tools, "--export-release", "Windows CPU", str(stage / "TONY STANK.exe"))
    for dll in adapters:
        shutil.copy2(dll, stage)
    shutil.copy2(mesa / "opengl32.dll", stage / "mesagl32.dll")
    shutil.copy2(mesa / "libgallium_wgl.dll", stage)
    shutil.copy2(HERE / "PLAYER_README.txt", stage / "README.txt")

    notices = ["TONY STANK uses the following third-party software and fonts.\n"]
    texts = [(t, urllib.request.urlopen(u, timeout=60).read().decode("utf8")) for t, u in NOTICES]
    texts.append(("Chakra Petch (font)", (REPO / "assets/fonts/ChakraPetch-OFL.txt").read_text("utf8")))
    for title, text in texts:
        notices.append(f"\n{'=' * 78}\n{title}\n{'=' * 78}\n\n{text.strip()}\n")
    (stage / "THIRD_PARTY_NOTICES.txt").write_text("".join(notices), "utf8")

    package = out / f"{NAME}.zip"
    with zipfile.ZipFile(package, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for p in sorted(stage.iterdir()):
            z.write(p, f"TONY STANK/{p.name}")
    if zipfile.ZipFile(package).testzip():
        sys.exit("the archive failed its integrity check")
    (out / f"{NAME}.zip.sha256").write_text(f"{sha(package)}  {package.name}\n")
    for p in [*sorted(stage.iterdir()), package]:
        print(f"{p.stat().st_size:>12,}  {sha(p)[:16]}  {p.name}")
    print("BUILD OK", package)


if __name__ == "__main__":
    main()
