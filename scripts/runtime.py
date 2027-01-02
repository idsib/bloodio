"""Prepare pinned runtime dependencies for Blood's native linker and packages."""
import concurrent.futures
import hashlib
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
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
GO = "go1.27.5"
GO_ARCHIVES = {
    "darwin-amd64.tar.gz": "830cfc7aa9cac957f03908131bee2a0e0e5d5b22f1596e2b5dcdd8740e1ee597",
    "darwin-arm64.tar.gz": "fc3e42ad253316ca380b8c79650e5949a2070035240bcba14020400eef19d2b0",
    "linux-amd64.tar.gz": "174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91",
    "linux-arm64.tar.gz": "6646f0fca41f88090aef3ebbfc2b93a80b33c329f16f8a140302809eea0ebbdb",
    "windows-amd64.zip": "d32fac0b088b92c35df5c230fd5e8a71f3b68c5196c5c53dd349cbcb989e1847",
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


def peer(test):
    arch = "arm64" if platform.machine().lower() in ("arm64", "aarch64") else "amd64"
    suffix = "zip" if os.name == "nt" else "tar.gz"
    key = f"{platform.system().lower()}-{arch}.{suffix}"
    exe = ".exe" if os.name == "nt" else ""
    archive = fetch(f"https://go.dev/dl/{GO}.{key}", GO_ARCHIVES[key])
    tools = CACHE / GO
    go = tools / "go/bin" / ("go" + exe)
    if not go.exists():
        tools.mkdir(exist_ok=True)
        if os.name == "nt":
            with zipfile.ZipFile(archive) as z:
                z.extractall(tools)
        else:
            subprocess.run(["tar", "xzf", archive], cwd=tools, check=True)
    env = dict(os.environ, CGO_ENABLED="0", GOTOOLCHAIN="local", GOENV="off", GOWORK="off", GOFLAGS="",
               GOROOT=str(tools / "go"))
    flags = ["-mod=readonly", "-tags=nowebtorrent,noboltdb", "-trimpath"]

    def run(verb, *args, capture=False):
        return subprocess.run([go, verb, *flags, *args, "."], env=env, cwd=ROOT / "Peer", check=True,
                              stdout=subprocess.PIPE if capture else None, text=True, encoding="utf-8").stdout

    run("build", "-ldflags=-s -w", "-o", OUT / ("bloodio-peer" + exe))
    if test:
        run("test", "-count=1", "-timeout=45s")
        run("test", "-c", "-o", OUT / ("peer-fixture" + exe))
    modules = run("list", "-deps", "-f", "{{with .Module}}{{if not .Main}}{{.Path}}@{{.Version}} {{.Dir}}{{end}}{{end}}",
                  capture=True)
    notices = [f"Go {GO} · https://go.dev/dl/", (tools / "go/LICENSE").read_text(encoding="utf-8")]
    for module in sorted(set(modules.splitlines()) - {""}):
        version, directory = module.split(" ", 1)
        licenses = sorted(p for p in Path(directory).iterdir() if p.is_file() and
                          p.name.lower().startswith(("license", "licence", "copying", "notice")))
        if not licenses:
            raise ValueError(f"Missing license for {version}")
        notices.append(f"{version}\nSource: https://pkg.go.dev/{version}")
        notices.extend(p.read_text(encoding="utf-8") for p in licenses)
    (OUT / "Peer.NOTICE").write_text("\n\n".join(notices), encoding="utf-8")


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


def build_zimg():
    archive = fetch("https://codeload.github.com/sekrit-twc/zimg/tar.gz/refs/tags/release-3.0.6",
                    "be89390f13a5c9b2388ce0f44a5e89364a20c1c57ce46d382b1fcc3967057577")
    subprocess.run(["tar", "xf", archive], cwd=CACHE, check=True)
    src = CACHE / "zimg-release-3.0.6/src/zimg"
    arch = platform.machine()
    isa = "arm" if arch == "arm64" else "x86"
    lib = CACHE / f"zimg-3.0.6-{arch}.a"
    if not lib.exists():
        # Match upstream's per-file flags: only the dispatched kernels require AVX.
        flags = {"avx": ["-mavx"], "ivb": ["-mavx", "-mf16c"], "avx2": ["-mavx2", "-mf16c", "-mfma"]}
        sources = sorted(src.glob("*/*.cpp")) + sorted(
            f for f in src.glob(f"*/{isa}/*.cpp") if "avx512" not in f.name)

        def compile_one(f):
            obj = f.with_suffix(".o")
            subprocess.run(["xcrun", "clang++", "-arch", arch, "-mmacosx-version-min=15.0", "-std=c++14",
                            "-O3", "-DNDEBUG", "-fno-fast-math", "-ffp-contract=off", f"-DZIMG_{isa.upper()}",
                            *flags.get(f.stem.split("_")[-1], []), "-I", src, "-c", f, "-o", obj], check=True)
            return obj

        with concurrent.futures.ThreadPoolExecutor(4) as pool:
            objects = list(pool.map(compile_one, sources))
        tmp = lib.with_suffix(".part")
        subprocess.run(["xcrun", "libtool", "-static", "-o", tmp, *objects], check=True)
        tmp.replace(lib)
    (CACHE / "zimg.pc").write_text(f'Name: zimg\nDescription: zimg\nVersion: 3.0.6\n'
                                   f'Cflags: -I"{src}/api"\nLibs: "{lib}"\n')
    return lib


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
                    "-Dzimg=enabled", "-Dgl=disabled", "-Dvulkan=disabled", "-Dcocoa=disabled"],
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
    archives.append(build_zimg())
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


def fonts(OUT=OUT, *, captions_only=False):
    folder = OUT / "CaptionFonts"
    folder.mkdir(exist_ok=True)
    with zipfile.ZipFile(fetch("https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip",
                               "9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e")) as z:
        for weight in ("Regular", "Medium", "SemiBold", "Bold"):
            name = f"Inter-{weight}.ttf"
            if weight in ("Regular", "Bold"):
                (folder / name).write_bytes(z.read("extras/ttf/" + name))
            if not captions_only and platform.system() != "Darwin":
                (OUT / name).write_bytes(z.read("extras/ttf/" + name))
        (OUT / "Inter.OFL").write_bytes(z.read("LICENSE.txt"))
    base = "https://raw.githubusercontent.com/googlefonts/opensans/6cbc400d4855abee59d85c4ed871d510399bce7b/"
    for weight, digest in (
        ("Regular", "c53aceea2dcf5b4098099c0c4d0a061d17e178a049317b42a422b1a9f7f8eb59"),
        ("Bold", "27da758f4dcac9a65abe914c13b463b42982b9909bc65713424099f4810bd1e6"),
    ):
        name = f"OpenSans-{weight}.ttf"
        shutil.copyfile(fetch(base + "fonts/ttf/" + name, digest), folder / name)
    shutil.copyfile(fetch(base + "OFL.txt", "01cd5ffb3a528c219a86e49a814c6c53bd8a69b9a3c305dd237074ba1c811af7"), OUT / "OpenSans.OFL")
    with zipfile.ZipFile(fetch("https://github.com/googlefonts/roboto-3-classic/releases/download/v3.016/Roboto_v3.016.zip",
                               "1653dbe12f248da8fb0b9920db7b9496cd677ed3981154f6f15285c8bd4e334f")) as z:
        for weight in ("Regular", "Bold"):
            name = f"Roboto-{weight}.ttf"
            (folder / name).write_bytes(z.read("hinted/static/" + name))
    shutil.copyfile(fetch("https://raw.githubusercontent.com/googlefonts/roboto-3-classic/v3.016/OFL.txt",
                          "061402327a96aadb0bfb694a960ed289ecd38d383e396243831ab81feb109c41"), OUT / "Roboto.OFL")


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
    peer("test" in sys.argv[1:])
    fonts()
    if platform.system() == "Darwin":
        macos()
    elif os.name == "nt":
        windows()
