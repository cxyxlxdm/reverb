"""临时解包，测试只向回环地址发送请求。"""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

BASE = Path(__file__).resolve().parents[1]
WINDOWS = sys.platform == "win32"


def capture(path):
    if WINDOWS:
        subprocess.run(["powershell", "-NoProfile", "-Command", """
            Add-Type -AssemblyName System.Windows.Forms
            Add-Type -AssemblyName System.Drawing
            $r = [Windows.Forms.Screen]::PrimaryScreen.Bounds
            $img = New-Object Drawing.Bitmap $r.Width,$r.Height
            $g = [Drawing.Graphics]::FromImage($img)
            $g.CopyFromScreen(0,0,0,0,$r.Size)
            $img.Save('""" + str(path) + """',[Drawing.Imaging.ImageFormat]::Png)
        """], check=True)
    else:
        subprocess.run(["import", "-window", "root", path], check=True)


def title(pid):
    if WINDOWS:
        import ctypes
        from ctypes import wintypes as w
        user = ctypes.windll.user32
        found = []

        @ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
        def visit(hwnd, _):
            owner = w.DWORD()
            user.GetWindowThreadProcessId(w.HWND(hwnd), ctypes.byref(owner))
            if owner.value == pid:
                buf = ctypes.create_unicode_buffer(512)
                user.GetWindowTextW(w.HWND(hwnd), buf, len(buf))
                found.append(buf.value)
            return True
        user.EnumWindows(visit, 0)
        return " ".join(found)
    return subprocess.run(["xdotool", "search", "--pid", str(pid), "getwindowname", "%@"],
                          capture_output=True, text=True).stdout


def run(app, stage):
    exe = app / ("Reverb.exe" if WINDOWS else "reverb")
    proc = subprocess.Popen([exe], cwd=app)
    try:
        for _ in range(150):
            time.sleep(.4)
            assert proc.poll() is None, proc.returncode
            status = title(proc.pid)
            if "TEST-FAIL" in status or "TEST-PASS" in status:
                break
        time.sleep(.5)
        capture(BASE / "build" / (stage + ".png"))
        assert "TEST-PASS" in status, ascii(status)
        print(stage, "passed")
    finally:
        proc.terminate()
        proc.wait(timeout=10)


with tempfile.TemporaryDirectory() as tmp:
    shutil.unpack_archive(next((BASE / "dist").glob("Reverb-*")), tmp)
    app = Path(tmp) / "Reverb"
    ui = app / "ui"
    (ui / "app.js").write_text("""
        window.receive = ({value}) => document.title = value ? 'TEST-PASS' : 'TEST-FAIL';
        window.chrome?.webview?.addEventListener('message', e => receive(e.data));
        (window.chrome?.webview || window.webkit.messageHandlers.reverb).postMessage(
            JSON.stringify({op:'load', id:1, data:''}));
    """)
    run(app, "bridge")
