"""Measure the native player with a fixed, silent, local H.264 workload."""
import ctypes
import json
import os
from pathlib import Path
import platform
import plistlib
import subprocess
import sys
import tempfile
import threading
import time

root = Path(__file__).resolve().parents[1]
build = root / ".build"
mac = sys.platform == "darwin"
win = os.name == "nt"
app = build / "desktop" / ("Bloodio.exe" if win else "Bloodio")


def stats(proc):
    if not win:
        _, status, usage = os.wait4(proc.pid, 0)
        proc.returncode = os.waitstatus_to_exitcode(status)
        return usage.ru_utime + usage.ru_stime, usage.ru_maxrss * (1 if mac else 1024)
    proc.wait(timeout=55)
    handle = ctypes.c_void_p(int(proc._handle))
    times = [ctypes.c_ulonglong() for _ in range(4)]
    if not ctypes.windll.kernel32.GetProcessTimes(handle, *(ctypes.byref(t) for t in times)):
        raise ctypes.WinError()
    # PROCESS_MEMORY_COUNTERS starts with two DWORDs followed by eight SIZE_Ts.
    memory = (ctypes.c_uint64 * 9)()
    memory[0] = ctypes.sizeof(memory)
    if not ctypes.windll.psapi.GetProcessMemoryInfo(handle, memory, ctypes.sizeof(memory)):
        raise ctypes.WinError()
    return (times[2].value + times[3].value) / 10_000_000, memory[1]


def gpu_samples(stop, values):
    while not stop.wait(0.5):
        data = subprocess.check_output(["ioreg", "-r", "-c", "IOAccelerator", "-d", "1", "-a"])
        for row in plistlib.loads(data):
            busy = row.get("PerformanceStatistics", {}).get("Device Utilization %")
            if busy is not None:
                values.append(busy)


def measure(clip, software):
    env = dict(os.environ, BLOODIO_BENCH_CLIP=str(clip))
    gpu = []
    stop = threading.Event()
    monitor = threading.Thread(target=gpu_samples, args=(stop, gpu))
    if mac:
        monitor.start()
    try:
        with tempfile.TemporaryFile() as output:
            start = time.monotonic_ns()
            with subprocess.Popen([app, "--benchmark-software" if software else "--benchmark"],
                                  env=env, stdout=output) as proc:
                cpu, peak = stats(proc)
                wall = time.monotonic_ns() - start
                if proc.returncode:
                    raise SystemExit(f"Playback benchmark failed: {proc.returncode}")
            output.seek(0)
            data = json.load(output)
    finally:
        stop.set()
        if mac:
            monitor.join()
    raw = data["render_upload_ns"]
    stamps = data["uploaded_at_ns"]
    assert (data["width"], data["height"]) == (1920, 1080), "Expected a full 1080p upload"
    assert len(raw) == len(stamps) == 120 and stamps == sorted(stamps)
    assert sorted(raw)[113] // 1000 == data["p95_us"] and data["span_us"] > 0
    data.update(os=platform.system(), version=platform.mac_ver()[0] if mac else platform.release(),
                arch=platform.machine(), logical_cpus=os.cpu_count(), cpu=platform.processor(),
                mode="software" if software else "auto-copy", cpu_s=cpu, peak_bytes=peak,
                wall_ns=wall, device_busy_pct=gpu, warp=os.getenv("BLOOD_UI_FORCE_WARP") == "1")
    if mac:
        data["cpu"] = subprocess.check_output(["sysctl", "-n", "machdep.cpu.brand_string"], text=True).strip()
    elif not win:
        for line in Path("/proc/cpuinfo").read_text().splitlines():
            if line.startswith("model name"):
                data["cpu"] = line.split(":", 1)[1].strip()
                break
    print(json.dumps(data, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    ffmpeg, = (build / "benchmark/imageio_ffmpeg/binaries").glob("ffmpeg-*")
    with tempfile.TemporaryDirectory(dir=build) as temp:
        clip = Path(temp) / "pattern.mp4"
        subprocess.run([ffmpeg, "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=1920x1080:rate=24",
                        "-t", "24", "-an", "-c:v", "libx264", "-threads", "2", "-preset", "ultrafast",
                        "-crf", "22", "-g", "48", "-pix_fmt", "yuv420p", clip], check=True)
        for software in (False, True):
            measure(clip, software)
