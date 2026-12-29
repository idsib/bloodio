"""Prepare pinned runtime dependencies for Blood's native linker and packages."""
import concurrent.futures
import hashlib
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".build/runtime"
OUT = ROOT / ".build/desktop"
LIB = ROOT / "Core/.build/lib"
VERSIONS = {
    "libavcodec": "63.24.100", "libavfilter": "12.8.100", "libavformat": "63.16.100",
    "libavutil": "61.19.100", "libswresample": "7.6.100", "libswscale": "10.5.100",
    "libplacebo": "7.387.0", "libass": "0.17.5",
}


def fetch(url, digest):
    dest = CACHE / digest
    if not dest.exists():
        tmp = dest.with_suffix(".part")
        subprocess.run(["curl", "--proto", "=https", "--proto-redir", "=https",
                        "-fsSL", "--retry", "3", "--max-time", "180", "-o", tmp, url], check=True)
        if hashlib.sha256(tmp.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Bad digest: {url}")
        tmp.replace(dest)
    elif hashlib.sha256(dest.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Corrupt cache: {dest}")
    return dest


def framework(entry):
    name, url, digest = entry
    with zipfile.ZipFile(fetch(url, digest)) as z:
        binary, = [p for p in z.namelist() if "/macos-" in p and
                   (p.endswith(f"/Versions/A/{name}") or p.endswith(".a"))]
        archive = CACHE / f"{name}.a"
        archive.write_bytes(z.read(binary))
        lib = name.lower()
        if lib in VERSIONS:
            for path in z.namelist():
                if "/macos-" in path and "/Headers/" in path and path.endswith(".h"):
                    header = path.split("/Headers/")[-1]
                    dest = CACHE / "include" / ("" if lib == "libass" else lib) / header
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(z.read(path))
            (CACHE / f"{lib}.pc").write_text(
                f"Name: {lib}\nDescription: MPVKit {lib}\nVersion: {VERSIONS[lib]}\n"
                f'Cflags: -I"{CACHE}/include"\nLibs: "{archive}"\n')
        return archive


def build_mpv():
    tools = CACHE / "tools"
    if not (tools / "bin/meson").exists():
        subprocess.run(["python3", "-m", "venv", tools], check=True)
        subprocess.run([tools / "bin/pip", "install", "--no-deps", "--only-binary=:all:",
                        "--require-hashes", "-r", ROOT / "scripts/mpv-requirements.txt"], check=True)
    if not (tools / "bin/pkgconf").exists():
        pkg = fetch("https://distfiles.ariadne.space/pkgconf/pkgconf-2.5.1.tar.xz",
                    "cd05c9589b9f86ecf044c10a2269822bc9eb001eced2582cfffd658b0a50c243")
        subprocess.run(["tar", "xf", pkg], cwd=CACHE, check=True)
        for cmd in (["./configure", f"--prefix={tools}", "--disable-shared"], ["make", "-j4", "install"]):
            subprocess.run(cmd, cwd=CACHE / "pkgconf-2.5.1", stdout=subprocess.DEVNULL, check=True)
    src = fetch("https://codeload.github.com/mpv-player/mpv/tar.gz/refs/tags/v0.42.0",
                "bcfebbfa2b65a6d88dc97ea18117831072373e38b5785a2afb874ed4df5070dd")
    subprocess.run(["tar", "xf", src], cwd=CACHE, check=True)
    env = dict(os.environ, PATH=f"{tools}/bin:" + os.environ["PATH"], PKG_CONFIG=str(tools / "bin/pkgconf"),
               PKG_CONFIG_LIBDIR=str(CACHE), PKG_CONFIG_PATH="", MACOSX_DEPLOYMENT_TARGET="15.0")
    subprocess.run(["meson", "setup", "--reconfigure", "player", "mpv-0.42.0", "--buildtype=release", "--wrap-mode=nodownload",
                    "-Ddefault_library=static", "-Dgpl=false", "-Dcplayer=false", "-Dauto_features=disabled",
                    "-Dcoreaudio=enabled", "-Diconv=enabled", "-Dlua=disabled", "-Dswift-build=disabled",
                    "-Dgl=disabled", "-Dvulkan=disabled", "-Dcocoa=disabled"],
                   env=env, cwd=CACHE, check=True)
    subprocess.run(["ninja", "-C", "player", "-j4", "libmpv.a"], env=env, cwd=CACHE, check=True)


def macos():
    # Read the checksums as data. No Swift toolchain or third-party build script.
    manifest = fetch(
        "https://raw.githubusercontent.com/mpvkit/MPVKit/a92e5605ec66108cb9d11ec8e5d9165feba0b255/Package.swift",
        "8742ef2e742a96f8bcc46838e17be81ef709f8cc89381d3d324cbd7bf010d0da")
    entries = re.findall(r'name: "(\w+)",\s*url: "(https://github.com/mpvkit/[^"]+)",\s*checksum: "([a-f0-9]{64})"', manifest.read_text())
    entries = [e for e in entries if e[0] not in ("Libsmbclient", "Libmpv", "Libluajit", "Libuchardet", "Libavdevice")]
    if len(entries) != 25:
        raise ValueError("Unexpected MPVKit 1.1.1 dependencies")
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        archives = list(pool.map(framework, entries))
    build_mpv()
    binary = LIB / "libmpv.dylib"
    args = ["xcrun", "clang", "-dynamiclib", "-arch", platform.machine(), "-mmacosx-version-min=15.0",
            # CoreAudio uses these two CFString helpers even without the Swift/Cocoa front end.
            "-I", CACHE / "mpv-0.42.0", "-I", CACHE / "player", CACHE / "mpv-0.42.0/osdep/utils-mac.c",
            "-install_name", "@rpath/libmpv.dylib", "-Wl,-dead_strip", "-Wl,-exported_symbol,_mpv_*",
            "-Wl,-force_load," + str(CACHE / "player/libmpv.a"), *archives,
            "-lbz2", "-liconv", "-lexpat", "-lresolv", "-lxml2", "-lz", "-lc++", "-o", binary]
    for fw in ("Cocoa IOKit QuartzCore CoreMedia AVFoundation CoreFoundation CoreAudio AudioUnit "
               "AudioToolbox OpenGL CoreVideo Metal VideoToolbox Security IOSurface").split():
        args.extend(["-framework", fw])
    subprocess.run(args, check=True)
    (OUT / "lib").mkdir(exist_ok=True)
    shutil.copy2(binary, OUT / "lib")


def windows():
    path = fetch("https://github.com/mpv-player/mpv/releases/download/v0.42.0/libmpv-v0.42.0-x86_64-w64-mingw32-lgpl.zip",
                 "8e5f77430efc53ef175804ba6618527e3af0448a0dcabf04d3cc72659d1a6fce")
    with zipfile.ZipFile(path) as z:
        for name in ("libmpv-2.dll", "LICENSE.LGPL"):
            (OUT / name).write_bytes(z.read(name))
    # LLD needs short COFF imports for /DELAYLOAD; the upstream MinGW archive embeds eager thunks.
    symbols = re.findall(r'"(mpv_\w+)"', (ROOT / "Core/package.blood").read_text(encoding="utf-8"))
    (LIB / "mpv.def").write_text("LIBRARY libmpv-2.dll\nEXPORTS\n" + "\n".join(symbols) + "\n", encoding="ascii")
    subprocess.run(["lld-link", "/lib", "/machine:x64", "/def:mpv.def", "/out:mpv.lib"], cwd=LIB, check=True)


if __name__ == "__main__":
    for folder in (CACHE, OUT, LIB):
        folder.mkdir(parents=True, exist_ok=True)
    if platform.system() == "Darwin":
        macos()
    else:
        if os.name == "nt":
            windows()
        with zipfile.ZipFile(fetch("https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip",
                                   "9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e")) as z:
            for weight in ("Regular", "Medium", "SemiBold", "Bold"):
                name = f"Inter-{weight}.ttf"
                (OUT / name).write_bytes(z.read("extras/ttf/" + name))
            (OUT / "Inter.OFL").write_bytes(z.read("LICENSE.txt"))
