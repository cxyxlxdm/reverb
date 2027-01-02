"""临时解包，测试只向回环地址发送请求。"""
from pathlib import Path
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from streams import streams
from xml.etree import ElementTree
import functools
import hashlib
import json
import os
import threading
import wave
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
            [Windows.Forms.Cursor]::Position = New-Object Drawing.Point 1,1
            Start-Sleep -Milliseconds 250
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
    return subprocess.run(["xdotool", "search", "--name", "TEST-", "getwindowname", "%@"],
                          capture_output=True, text=True).stdout


def window_key(pid, caption="TEST-PAGEDOWN", key="Page_Down", code=0x22):
    if not WINDOWS:
        subprocess.run(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                        "--name", "^" + caption + "$", "windowfocus", "--sync", "key", key],
                       check=True, timeout=5)
        return
    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.FindWindowW.restype = w.HWND
    window = w.HWND(user.FindWindowW(None, caption))
    owner = w.DWORD()
    user.GetWindowThreadProcessId(window, ctypes.byref(owner))
    assert window and owner.value == pid
    assert user.PostMessageW(window, 0x100, code, 1)  # WM_KEYDOWN
    assert user.PostMessageW(window, 0x101, code, 0)


def swipe(pid, marker):
    # Use the OS event queue, including WinForms' message filter.
    sign = -1 if marker == "BACK" else 1
    count = 1 if marker == "SHORT" else 2
    title = "TEST-SWIPE-" + marker
    if not WINDOWS:
        window = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                                          "--name", "^" + title + "$"], text=True).split()[0]
        subprocess.run(["xdotool", "windowfocus", "--sync", window, "mousemove", "--window", window, "510", "320",
                        "keydown", "Shift_L", "click", "--repeat", str(count), "--delay", "35",
                        "5" if sign > 0 else "4", "keyup", "Shift_L"], check=True, timeout=5)
        return
    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.FindWindowW.restype = w.HWND
    user.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
    user.PostMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
    window = user.FindWindowW(None, title)
    owner = w.DWORD()
    user.GetWindowThreadProcessId(window, ctypes.byref(owner))
    assert window and owner.value == pid
    for _ in range(count):
        assert user.PostMessageW(window, 0x20E, (sign * 120 & 65535) << 16, 0)
        time.sleep(.035)


def exercise_time_slider(pid, action):
    marker = "TEST-FIT-" + action
    if not WINDOWS:
        window = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                                          "--name", "^" + marker + "$"], text=True).split()[0]
        bounds = subprocess.check_output(["xdotool", "getwindowgeometry", "--shell", window], text=True)
        geometry = dict(line.split("=", 1) for line in bounds.splitlines())
        x = (int(geometry["WIDTH"])-470)//2
        y = (int(geometry["HEIGHT"])-570)//2+102
        def move(dx):
            return ["mousemove", "--window", window, str(x+dx), str(y)]
        if action == "drag":
            commands = [*move(68), "mousedown", "1", "sleep", ".1", *move(322)]
        elif action == "edge":
            commands = [*move(57), "sleep", ".12", *move(-15)]
        else:
            commands = ["mouseup", "1", "windowfocus", "--sync", window, "key", "End"]
        subprocess.run(["xdotool", *commands], check=True, timeout=5)
        return

    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.FindWindowW.restype = w.HWND
    user.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
    user.GetClassNameW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]
    user.SendMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
    window = user.FindWindowW(None, marker)
    owner = w.DWORD()
    user.GetWindowThreadProcessId(window, ctypes.byref(owner))
    assert window and owner.value == pid and action in ("drag", "edge", "end")
    sliders = []

    @ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
    def find_slider(hwnd, _):
        name = ctypes.create_unicode_buffer(256)
        user.GetClassNameW(hwnd, name, len(name))
        if "msctls_trackbar32" in name.value.lower():
            sliders.append(hwnd)
        return True

    user.EnumChildWindows(w.HWND(window), find_slider, 0)
    assert len(sliders) == 1, sliders
    def mouse(msg, x, buttons=1):
        user.SendMessageW(sliders[0], msg, buttons, (12 << 16) | (x & 65535))
    if action == "drag":
        mouse(0x201, 48)  # press the thumb
        mouse(0x200, 302)
        return
    if action == "edge":
        mouse(0x200, -18)  # captured outside the rail
        return
    mouse(0x202, -18, 0)
    for message in (0x100, 0x101):  # WM_KEYDOWN / WM_KEYUP, VK_END
        user.SendMessageW(sliders[0], message, 0x23, 0)


def exercise_timeline(pid, plain=False):
    title = "TEST-PLAIN-DRAG" if plain else "TEST-MARK-LIST"
    if not WINDOWS:
        win = subprocess.check_output(["xdotool","search","--onlyvisible","--all","--pid",str(pid),
                                       "--name","^"+title+"$"],text=True).split()[0]
        geom = subprocess.check_output(["xdotool","getwindowgeometry","--shell",win],text=True)
        bounds = dict(line.split("=",1) for line in geom.splitlines())
        width, height = int(bounds["WIDTH"]), int(bounds["HEIGHT"])
        if plain:
            y = str(height-79)
            subprocess.run(["xdotool","windowfocus","--sync",win,
                            "mousemove","--window",win,"95",y,"mousedown","1",
                            "mousemove","--window",win,"250",y,"key","Escape","mouseup","1","sleep",".15",
                            "mousemove","--window",win,"125",y,"mousedown","1",
                            "mousemove","--window",win,str(width//2),y,"mouseup","1",
                            "mousemove","--window",win,"95","180"],check=True,timeout=6)
            return
        y = str(height-84)
        # Cancel one gesture by pulling down, another with Esc after the
        # long-press delay. Neither may seek or dismiss the page.
        subprocess.run(["xdotool","windowfocus","--sync",win,
                        "mousemove","--window",win,"95",y,"mousedown","1",
                        "mousemove","--window",win,"181",str(height-20),"mouseup","1","sleep",".15",
                        "mousemove","--window",win,"95",y,"mousedown","1","sleep",".45",
                        "key","Escape","mouseup","1","sleep",".15",
                        "key","Right","sleep",".2","key","Left","sleep",".2",
                        "mousemove","--window",win,str(width-18),y,"click","1"],check=True,timeout=6)
        return
    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.FindWindowW.restype = user.ChildWindowFromPoint.restype = w.HWND
    main = w.HWND(user.FindWindowW(None,title))
    owner = w.DWORD()
    user.GetWindowThreadProcessId(main,ctypes.byref(owner))
    assert main and owner.value==pid
    bounds = w.RECT()
    user.GetClientRect(main,ctypes.byref(bounds))
    pt = w.POINT(bounds.right-14,bounds.bottom-(77 if plain else 75))
    target = main
    for _ in range(5):
        child = user.ChildWindowFromPoint(target,pt)
        if not child or child==target.value:break
        user.MapWindowPoints(target,w.HWND(child),ctypes.byref(pt),1)
        target = w.HWND(child)
    assert target.value!=main.value
    if plain:
        user.GetClientRect(target,ctypes.byref(bounds))
        assert bounds.right>500 and bounds.bottom<40, (bounds.right,bounds.bottom)
        def mouse(message,x):
            user.SendMessageW(target,message,int(message!=0x202),pt.y<<16|x)
        mouse(0x201,95)
        mouse(0x200,250)
        user.SendMessageW(target,0x1F,0,0)  # WM_CANCELMODE releases mouse capture
        mouse(0x202,250)
        mouse(0x201,125)
        mouse(0x200,bounds.right//2)
        mouse(0x202,bounds.right//2)
        return
    for message,buttons in ((0x201,1),(0x202,0)):
        user.SendMessageW(target,message,buttons,pt.y<<16|pt.x)


def exercise_controls(pid, media=False, entry=None):
    # Find real child widgets on the isolated test desktop.
    marker = "TEST-ENTRY-"+entry if entry else "TEST-MEDIA" if media else "TEST-CONTROLS"
    sample = {"PHONE": "13000000000", "CODE": "111111", "RADIO": "city"}.get(entry, "")
    if not WINDOWS:
        window = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                                          "--name", "^" + marker + "$"], text=True).split()[0]
        if entry:
            subprocess.run(["xdotool","windowfocus","--sync",window,"type","--delay","35",sample],
                           check=True,timeout=5)
            return
        geometry = subprocess.check_output(["xdotool", "getwindowgeometry", "--shell", window], text=True)
        bounds = dict(line.split("=", 1) for line in geometry.splitlines())
        width, height = int(bounds["WIDTH"]), int(bounds["HEIGHT"])
        if media:
            subprocess.run(["xdotool", "mousemove", "--window", window, "200", str(height-34),
                            "click", "1"], check=True, timeout=5)
            return
        subprocess.run(["xdotool", "windowfocus", "--sync", window, "mousemove", "--window", window,
                        str(width // 2), "76", "click", "1", "type", "--delay", "50", "reverb42"], check=True)
        subprocess.run(["xdotool", "mousemove", "--window", window, str(width // 2 + 100), "25",
                        "click", "1"], check=True)
        return
    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.FindWindowW.restype = w.HWND
    user.GetClassNameW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]
    user.GetWindowRect.argtypes = [w.HWND, ctypes.POINTER(w.RECT)]
    user.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
    window = user.FindWindowW(None, marker)
    owner = w.DWORD()
    user.GetWindowThreadProcessId(window, ctypes.byref(owner))
    assert window and owner.value == pid
    edits, buttons = [], []
    bounds = w.RECT()
    user.GetWindowRect(window, ctypes.byref(bounds))

    @ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
    def visit(hwnd, _):
        name = ctypes.create_unicode_buffer(256)
        user.GetClassNameW(hwnd, name, len(name))
        cls = name.value.lower()
        rect = w.RECT()
        user.GetWindowRect(hwnd, ctypes.byref(rect))
        if "windowsforms" in cls and ".edit." in cls:
            edits.append(hwnd)
        if "windowsforms" in cls and ".button." in cls:
            if media and rect.bottom >= bounds.bottom-42 and rect.top >= bounds.bottom-82:
                buttons.append((rect.right-rect.left, hwnd))
            elif not media:
                # Border and caption height differ on the two Windows runners.
                # Get the topmost button row, independent of the media rows below.
                if rect.right-rect.left >= 65:
                    buttons.append((rect.top, rect.left, hwnd))
        return True
    user.EnumChildWindows(w.HWND(window), visit, 0)
    user.SendMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
    if entry:
        assert len(edits)==1
        if entry=="CODE":
            assert user.SendMessageW(edits[0],0xd2,0,0)!=0, "SMS code must be masked"
        if entry=="RADIO":
            rect = w.RECT()
            user.GetWindowRect(edits[0], ctypes.byref(rect))
            assert rect.top < bounds.top+52 and rect.left > (bounds.left+bounds.right)//2, "radio search outside toolbar"
        for char in sample:
            user.SendMessageW(edits[0],0x102,ord(char),1)
        return
    if media:
        # The title is the only wide button below the progress strip.
        wide = [hwnd for width, hwnd in buttons if 210 < width < bounds.right-bounds.left-70]
        assert len(wide) == 1, buttons
        user.SendMessageW(wide[0], 0xf5, 0, 0)
        return
    # Exclude the taller toolbar icons before finding the navigation row.
    middle = [(y, x, hwnd) for y, x, hwnd in buttons if bounds.left+125 < x < bounds.right-155]
    top = min(y for y, x, hwnd in middle)
    buttons = [(x, hwnd) for y, x, hwnd in middle if y == top]
    assert len(edits) == 1 and len(buttons) == 3, (len(edits), len(buttons))
    value = ctypes.create_unicode_buffer("reverb42")
    assert user.SendMessageW(edits[0], 12, 0, ctypes.addressof(value))  # WM_SETTEXT
    user.SendMessageW(max(buttons)[1], 0xf5, 0, 0)  # BM_CLICK


def drag_queue(pid):
    if WINDOWS:
        import ctypes
        from ctypes import wintypes as w
        user=ctypes.windll.user32
        user.FindWindowW.restype=w.HWND
        drag_rows(pid, user.FindWindowW(None, "TEST-QUEUE-DRAG"), queue=True)
        return
    window=subprocess.check_output(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                                    "--name", "^TEST-QUEUE-DRAG$"], text=True).split()[0]
    # 100% text, full sidebar, first to third 60-point row.
    move=["mousemove","--window",window,"480"]
    cmd=["xdotool","windowfocus","--sync",window,*move,"224","mousedown","1"]
    for y in range(234,345,10):
        cmd.extend([*move,str(y),"sleep","0.05"])
    subprocess.run([*cmd,"mouseup","1"],check=True,timeout=5)


def drag_rows(pid, window, queue=False):
    """Exercise actual OLE drag/drop on the interactive x64 CI desktop."""
    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.WindowFromPoint.argtypes = [w.POINT]
    user.WindowFromPoint.restype = w.HWND
    user.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
    user.GetWindowRect.argtypes = [w.HWND, ctypes.POINTER(w.RECT)]
    user.SendMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
    owner = w.DWORD()
    user.GetWindowThreadProcessId(window, ctypes.byref(owner))
    assert window and owner.value == pid
    handles = []

    @ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
    def visit(hwnd, _):
        text = ctypes.create_unicode_buffer(64)
        user.SendMessageW(hwnd, 0x000d, len(text), ctypes.addressof(text))  # WM_GETTEXT
        r = w.RECT()
        user.GetWindowRect(hwnd, ctypes.byref(r))
        if (queue and r.bottom-r.top==60 and r.right-r.left>220) or (not queue and text.value=="☰"):
            handles.append(((r.top + r.bottom) // 2, (r.left + r.right) // 2))
        return True

    user.EnumChildWindows(w.HWND(window), visit, 0)
    assert len(handles) == 3, handles
    handles.sort()
    first, x = handles[0]
    if queue:x = handles[-1][1]
    last = handles[-1][0]
    for y in (first, last):
        target = user.WindowFromPoint(w.POINT(x, y))
        assert user.GetWindowThreadProcessId(target, ctypes.byref(owner)) and owner.value == pid, (x, y, owner.value)
    user.SetCursorPos(x, first)
    time.sleep(.12)
    user.mouse_event(2, 0, 0, 0, 0)
    try:
        for i in range(1, 13):
            user.SetCursorPos(x, first + (last-first)*i//12)
            time.sleep(.055)
    finally:
        user.mouse_event(4, 0, 0, 0, 0)


def choose_theme(pid):
    # Drive the separate OS window, not a DOM replacement or injected event.
    if not WINDOWS:
        windows = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                                           "--name", "^Settings$"], text=True).split()
        assert len(windows) == 1
        subprocess.run(["xdotool", "windowfocus", "--sync", windows[0], "key", "Down"], check=True, timeout=5)
        return
    import ctypes
    from ctypes import wintypes as w
    user = ctypes.windll.user32
    user.FindWindowW.restype = w.HWND
    user.GetParent.restype = w.HWND
    user.GetParent.argtypes = [w.HWND]
    user.SendMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
    user.GetDlgCtrlID.argtypes = [w.HWND]
    user.GetClassNameW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]
    user.GetWindowRect.argtypes = [w.HWND, ctypes.POINTER(w.RECT)]
    user.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
    window = user.FindWindowW(None, "Settings")
    owner = w.DWORD()
    user.GetWindowThreadProcessId(window, ctypes.byref(owner))
    assert owner.value == pid
    combos = []

    @ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
    def visit(hwnd, _):
        name = ctypes.create_unicode_buffer(256)
        user.GetClassNameW(hwnd, name, len(name))
        if "combobox" in name.value.lower():
            rect = w.RECT()
            user.GetWindowRect(hwnd, ctypes.byref(rect))
            combos.append((rect.top, hwnd))
        return True
    user.EnumChildWindows(w.HWND(window), visit, 0)
    assert len(combos) >= 4
    combo = min(combos)[1]
    assert user.SendMessageW(combo, 0x014e, 1, 0) == 1  # CB_SETCURSEL
    command = (1 << 16) | (user.GetDlgCtrlID(combo) & 0xffff)  # CBN_SELCHANGE
    user.SendMessageW(user.GetParent(combo), 0x0111, command, combo)
    return window


def compact_window(pid):
    if WINDOWS:
        import ctypes
        from ctypes import wintypes as w
        user = ctypes.windll.user32
        user.FindWindowW.restype = w.HWND
        window = w.HWND(user.FindWindowW(None, "TEST-COMPACT"))
        owner = w.DWORD()
        user.GetWindowThreadProcessId(window, ctypes.byref(owner))
        assert window and owner.value == pid
        assert user.MoveWindow(window, 0, 0, 840, 620, True)
    else:
        subprocess.run(["xdotool", "search", "--onlyvisible", "--pid", str(pid), "--name",
                        "^TEST-COMPACT$", "windowsize", "820", "580"], check=True, timeout=5)


def widget_window(pid, stage, action=None):
    layout = json.loads((BASE / "ui/widget-layout.json").read_text()).get(stage.removeprefix("widget-"))
    if WINDOWS:
        import ctypes
        from ctypes import wintypes as w
        user = ctypes.windll.user32
        user.FindWindowW.restype = w.HWND
        card = user.FindWindowW(None, "Reverb Widget")
        owner = w.DWORD()
        if card:
            user.GetWindowThreadProcessId(w.HWND(card), ctypes.byref(owner))
            assert pid == owner.value
            rect = w.RECT()
            user.GetClientRect(w.HWND(card), ctypes.byref(rect))
            size = [rect.right, rect.bottom]
            assert user.IsWindowVisible(w.HWND(card))
    else:
        hits = subprocess.run(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(pid),
                               "--name", "^Reverb Widget$"], text=True, capture_output=True).stdout.split()
        assert len(hits) <= 1, hits
        card = hits[0] if hits else None
        if card:
            geometry = subprocess.check_output(["xdotool", "getwindowgeometry", "--shell", card], text=True)
            bounds = dict(line.split("=", 1) for line in geometry.splitlines())
            size = [int(bounds[k]) for k in ("WIDTH", "HEIGHT")]
    assert bool(layout) == bool(card), (stage, card)
    if not card:
        return
    assert size == layout["size"], (stage, size)
    if not action:
        return card
    x, y, width, height = layout["art" if action == "open" else "play"]
    x, y = x+width//2, y+height//2
    if WINDOWS:
        user.SendMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
        if action == "open":
            main = user.FindWindowW(None, "TEST-WIDGET-open")
            assert main
            # SC_CLOSE exercises the caption button / Alt+F4 path. A bare WM_CLOSE
            # is also used by Task Manager, which must be allowed to exit.
            user.SendMessageW(main, 0x112, 0xf060, 0)
            assert not user.IsWindowVisible(w.HWND(main)), "caption close did not hide the player"
            assert user.IsWindowVisible(w.HWND(card)), "caption close hid the independent card"
            user.SendMessageW(card, 0x201, 1, y << 16 | x)
            user.SendMessageW(card, 0x202, 0, y << 16 | x)
            assert user.IsWindowVisible(w.HWND(main)), "cover did not restore the player"
        else:
            user.ChildWindowFromPoint.restype = w.HWND
            button = user.ChildWindowFromPoint(w.HWND(card), w.POINT(x, y))
            assert button and button != card
            user.SendMessageW(button, 0xf5, 0, 0)
    else:
        subprocess.run(["xdotool", "windowraise", card, "mousemove", "--window", card,
                        str(x), str(y), "click", "1"], check=True)


def widget_tests(app, original, headless):
    checks = (BASE / "tests/clock.js").read_text(encoding="utf8") + "\n" + (BASE / "tests/widget.js").read_text(encoding="utf8")
    previous = "off"
    for size in ("small", "medium", "large", "strip", "off"):
        test = checks.replace("WIDGET_SIZE", size).replace("PREVIOUS_SIZE", previous).replace("HEADLESS_AUDIO", json.dumps(headless))
        (app / "ui/model.cjs").write_text(original + "\n" + test, encoding="utf8")
        run(app, "widget-" + size)
        previous = size



def run(app, stage):
    exe = app / ("Reverb.exe" if WINDOWS else "reverb")
    env = os.environ.copy()
    native_capture = WINDOWS
    if native_capture:
        env["REVERB_TEST_VIEW"] = "1"
        picture = Path(env["REVERB_TEST_PROFILE"]) / "Reverb/Desktop/capture.png"
    proc = subprocess.Popen([exe], cwd=app, env=env)
    try:
        settings_window = None
        dragged = False
        exercised = False
        expanded = False
        selected = False
        resized = False
        clicked = set()
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            time.sleep(.25)
            assert proc.poll() is None, proc.returncode
            status = title(proc.pid)
            if "TEST-ARTICLE-BACK" in status and "article" not in clicked:
                window_key(proc.pid, "关于余音", "Escape", 0x1b)
                clicked.add("article")
            for marker, key, code in (("PAGEDOWN","Page_Down",0x22), ("PAGEUP","Page_Up",0x21),
                                      ("END","End",0x23), ("HOME","Home",0x24), ("END-AGAIN","End",0x23)):
                if "TEST-"+marker in status.split() and marker not in clicked:
                    window_key(proc.pid, "TEST-"+marker, key, code)
                    clicked.add(marker)
            if "TEST-CHIP-" in status and "chip" not in clicked:
                key = status.split("TEST-CHIP-")[1].split()[0]
                assert not WINDOWS and key in ("Left", "Right")
                subprocess.run(["xdotool", "search", "--onlyvisible", "--all", "--pid", str(proc.pid),
                                "--name", "^TEST-CHIP-" + key + "$", "windowfocus", "--sync", "key", key],
                               check=True, timeout=5)
                clicked.add("chip")
            if "TEST-FIT-" in status:
                action = status.split("TEST-FIT-")[1].split()[0]
                if action not in clicked:
                    time.sleep(.3)
                    exercise_time_slider(proc.pid, action)
                    clicked.add(action)
            if "TEST-PLAIN-DRAG" in status and "plain" not in clicked:
                time.sleep(.35)
                exercise_timeline(proc.pid, plain=True)
                clicked.add("plain")
            if "TEST-MARK-LIST" in status and "marks" not in clicked:
                time.sleep(.45)
                exercise_timeline(proc.pid)
                clicked.add("marks")
            if "TEST-FIND-RADIO" in status and "radio-find" not in clicked:
                window_key(proc.pid, "TEST-FIND-RADIO", "ctrl+f")
                clicked.add("radio-find")
            if "TEST-RADIO-CLEAR" in status and "radio-clear" not in clicked:
                window_key(proc.pid, "TEST-RADIO-CLEAR", "Escape", 0x1b)
                clicked.add("radio-clear")
            if "TEST-ENTRY-" in status:
                entry=status.split("TEST-ENTRY-")[1].split()[0]
                if entry not in clicked:
                    time.sleep(.2)
                    exercise_controls(proc.pid,entry=entry)
                    clicked.add(entry)
            if "TEST-SWIPE-" in status:
                marker = status.split("TEST-SWIPE-")[1].split()[0]
                if marker not in clicked:
                    swipe(proc.pid, marker)
                    clicked.add(marker)
            if "TEST-WIDGET-" in status:
                action = status.split("TEST-WIDGET-")[1].split()[0]
                if action not in clicked:
                    time.sleep(.25)
                    widget_window(proc.pid, stage, action)
                    clicked.add(action)
            if "TEST-COMPACT" in status and not resized:
                compact_window(proc.pid)
                resized = True
            if "TEST-CONTROLS" in status and not exercised:
                exercise_controls(proc.pid)
                exercised = True
            if "TEST-MEDIA" in status and not expanded:
                # The title moves into the client area during its 320 ms spring.
                time.sleep(.48)
                exercise_controls(proc.pid, True)
                expanded = True
            if "TEST-QUEUE-DRAG" in status and not dragged:
                time.sleep(.45)
                drag_queue(proc.pid)
                dragged=True
            if "TEST-DRAG" in status and not dragged and WINDOWS and os.getenv("GITHUB_ACTIONS"):
                drag_rows(proc.pid, settings_window)
                dragged = True
            if "TEST-PREFERENCES" in status and not selected:
                settings_window = choose_theme(proc.pid)
                selected = True
            if "TEST-FAIL" in status or "TEST-PASS" in status:
                break
        time.sleep(.5)
        image = BASE / "build" / (stage + ".png")
        card = widget_window(proc.pid, stage) if stage.startswith("widget-") and "TEST-PASS" in status else None
        if native_capture:
            for _ in range(50):
                if picture.exists():
                    break
                time.sleep(.1)
            if picture.exists():
                # Windows 的临时配置在 C 盘，工作区可能挂载在 D 盘。
                shutil.move(str(picture), str(image))
            else:
                raise AssertionError("Missing native screenshot: " + ascii(status))
        elif card:
            # Xvfb has no compositor. XGetImage returns black for obscured pixels,
            # including the button tooltip and the newly opened player.
            subprocess.run(["xdotool", "mousemove", "1", "1", "windowraise", card], check=True)
            time.sleep(.3)
            subprocess.run(["import", "-window", card, image], check=True)
            pixels = subprocess.check_output(["convert", image, "-depth", "8", "rgb:-"])
            assert pixels.count(bytes(3)) < len(pixels)//300, "obscured widget: " + stage
        else:
            if stage.startswith("channel-"):
                subprocess.run(["xdotool", "mousemove", "1", "1"], check=True)
                time.sleep(.25)
            capture(image)
        print(ascii(status))
        assert "TEST-PASS" in status, ascii(status)
        print(stage, "passed")
    finally:
        if not WINDOWS and stage == "fit-time" and "drag" in clicked and "end" not in clicked:
            subprocess.run(["xdotool", "mouseup", "1"], timeout=5)
        proc.terminate()
        proc.wait(timeout=10)
        if WINDOWS:
            errors = Path(env["REVERB_TEST_PROFILE"]) / "native-errors.txt"
            if errors.exists():
                print(errors.read_text(encoding="utf8")[:2400])
            time.sleep(2)


class FixtureHandler(SimpleHTTPRequestHandler):
    def do_POST(self):
        action = self.headers["SOAPACTION"].strip('"').split("#")[-1]
        assert self.path == "/control" and action in ("SetAVTransportURI", "Play", "Pause", "Stop")
        doc = ElementTree.fromstring(self.rfile.read(int(self.headers["Content-Length"])))
        if action == "SetAVTransportURI":
            assert doc.find(".//CurrentURI").text == "https://example.org/test?a=1&b=2"
        response = ("<" + action + "Response/>").encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/xml")
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response)

    def do_GET(self):
        if self.path == "/peer-ready":
            self.server.peer_ready.set()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.end_headers()
            self.wfile.write(b"ready")
            return
        if self.path != "/audio.wav":
            return super().do_GET()
        audio = (Path(self.directory) / "audio.wav").read_bytes()
        partial = self.headers.get("Range")
        start, end = 0, len(audio) - 1
        if partial:
            left, right = partial.removeprefix("bytes=").split("-")
            start, end = int(left or 0), min(end, int(right or end))
        self.send_response(206 if partial else 200)
        self.send_header("Content-Type", "audio/wav")
        self.send_header("Content-Length", str(end - start + 1))
        self.send_header("Accept-Ranges", "bytes")
        if partial:
            self.send_header("Content-Range", f"bytes {start}-{end}/{len(audio)}")
        self.end_headers()
        try:
            self.wfile.write(audio[start:end+1])
        except (BrokenPipeError, ConnectionResetError):
            pass  # Seek/stop may abandon a range before the loopback server finishes writing.


def fixture(root):
    (root / "renderer.xml").write_text("""<root xmlns="urn:schemas-upnp-org:device-1-0">
    <device><friendlyName>Desk</friendlyName><serviceList><service>
    <serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType>
    <controlURL>/control</controlURL></service></serviceList></device></root>""", encoding="utf8")
    (root / "feed.xml").write_text("""<?xml version="1.0"?>
    <rss version="2.0" xmlns:podcast="https://podcastindex.org/namespace/1.0"><channel><title>Every echo lingers</title>
    <item><title>A walk by the sea</title><guid>sea-1</guid>
    <podcast:transcript url="test.vtt"/><podcast:chapters url="chapters.json"/><enclosure url="audio.wav" type="audio/wav"/></item>
    <item><title>Duplicate</title><enclosure url="audio.wav"/></item>
    <item><title>Unsafe</title><enclosure url="file:///private"/></item>
    <item><title><![CDATA[<img src=x>]]></title><enclosure url="other.wav"/></item>
    </channel></rss>""", encoding="utf8")
    (root / "test.vtt").write_text("WEBVTT\n\n00:01.000 --> 00:04.000\nWind\n\n00:08.000 --> 00:10.000\nWaves", encoding="utf8")
    (root / "chapters.json").write_text('{"chapters":[{"startTime":7,"title":"Sea"}]}', encoding="utf8")
    # 部分日更节目的完整 RSS 超过 10 MiB，检查从网络到原生窗口的整个传递过程。
    small = (root / "feed.xml").read_text(encoding="utf8")
    padding = "<item><description>" + "x" * 32768 + "</description></item>"
    (root / "large.xml").write_text(small.replace("</channel>", padding * 352 + "</channel>"), encoding="utf8")
    with wave.open(str(root / "audio.wav"), "wb") as wav:
        wav.setparams((1, 2, 16000, 0, "NONE", ""))
        wav.writeframes(bytes(16000 * 2 * 25))
    server = ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(FixtureHandler, directory=str(root)))
    server.peer_ready = threading.Event()
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def offline_fixture(root):
    # No installed models or executable downloads. Exercise subprocess I/O and
    # path handling with a stand-in that accepts only the synthetic fixture.
    tools = root / "local tools"
    tools.mkdir()
    model = tools / "model.bin"
    model.write_bytes(b"test")
    if WINDOWS:
        cli = tools / "out/Fixture.exe"
        (tools / "Fixture.csproj").write_text("""<Project Sdk="Microsoft.NET.Sdk">
        <PropertyGroup><TargetFramework>net10.0</TargetFramework><OutputType>Exe</OutputType></PropertyGroup>
        </Project>""", encoding="utf8")
        (tools / "Program.cs").write_text(r"""
using System;
using System.IO;
using System.Text;
Console.OutputEncoding = new UTF8Encoding(false);
Console.InputEncoding = new UTF8Encoding(false);
if (args[0] == "-nostdin") File.Copy(args[Array.IndexOf(args,"-i")+1], "audio.wav");
else if (args[0] == "-m" && File.Exists(args[1]) && File.ReadAllBytes("audio.wav")[0] == 82)
    File.WriteAllText("result.vtt","WEBVTT\n\n00:08.000 --> 00:09.000\nWind");
else if (args[0] == "--from-lang" && args[1]=="en" && args[3]=="zh" && Console.In.ReadToEnd()=="Wind")
    Console.WriteLine("风");
else Environment.Exit(1);
""", encoding="utf8")
        subprocess.run(["dotnet", "build", "-o", "out"], cwd=tools, check=True)
    else:
        cli = tools / "fixture"
        cli.write_text(r"""#!/usr/bin/python3
from pathlib import Path
import shutil, sys
args = sys.argv[1:]
if args[0] == "-nostdin":
    shutil.copyfile(args[args.index("-i")+1], "audio.wav")
elif args[0] == "-m" and Path(args[1]).exists() and Path("audio.wav").read_bytes()[:4] == b"RIFF":
    Path("result.vtt").write_text("WEBVTT\n\n00:08.000 --> 00:09.000\nWind")
elif args == ["--from-lang","en","--to-lang","zh"] and sys.stdin.read()=="Wind":
    print("风")
else:
    sys.exit(1)
""", encoding="utf8")
        cli.chmod(0o700)
    for name in ("TRANSLATOR", "WHISPER", "FFMPEG"):
        os.environ["REVERB_" + name] = str(cli)
    os.environ["REVERB_WHISPER_MODEL"] = str(model)


def instrument(ui, server):
    port = server.server_port
    import socket
    listener = socket.socket()
    listener.bind(("127.0.0.1", 0))
    sync_port = listener.getsockname()[1]
    listener.listen(1)

    # Keep the inbound test port reserved while the decoder builds and the
    # browser opens outbound sockets, until just before we finish the echo.
    probe = socket.socket()
    probe.bind(("127.0.0.1", 0))
    receive_port = probe.getsockname()[1]

    def echo():
        with listener, listener.accept()[0] as conn:
            with conn.makefile("rb") as source:
                header = source.read(4)
                body = source.read(int.from_bytes(header, "big"))
                conn.sendall(header[:2])
                probe.close()
                conn.sendall(header[2:] + body)
                conn.settimeout(10)
                try:
                    assert source.read(1) == b""
                except ConnectionResetError:
                    pass  # Windows may reset an already consumed stream on disposal.
        # Do not race an unbound port. The host explicitly signals after listen()
        # and closes each stream once the complete frame has been read.
        assert server.peer_ready.wait(15)
        with socket.create_connection(("127.0.0.1", receive_port), timeout=10) as conn:
            conn.sendall(b"\x00\x00\x00\x04test")
            assert conn.recv(1) == b""
    threading.Thread(target=echo, daemon=True).start()
    script = (BASE / "tests/workflow.js").read_text(encoding="utf8")
    outputs = 1
    if WINDOWS:
        import ctypes
        outputs = ctypes.windll.winmm.waveOutGetNumDevs()
        print("Windows render endpoints:", outputs)
        subprocess.run(["dotnet", "run", "--project", BASE / "tests/decoder/Decode.csproj",
                        "--", ui / "guide.m4a"], check=True)
        if not outputs:
            print("No audio endpoint. Testing MediaPlayer failure and scheduled Media Foundation PCM.")
            if not Path(os.environ.get("REVERB_PCM_TEST", "")).is_file():
                raise RuntimeError("Build tests/decoder/pcm.cpp and set REVERB_PCM_TEST to its path")
            script = script.replace("const headless=false", "const headless=true")
    with (ui / "model.cjs").open("a", encoding="utf8") as out:
        out.write("\n" + (BASE / "tests/clock.js").read_text(encoding="utf8") + "\n" + script.replace("SYNC_PORT", str(sync_port)).replace("RECEIVE_PORT", str(receive_port)).replace("PORT", str(port)))
    return not outputs


def article_tests(app, original):
    checks = (BASE / "tests/article.js").read_text(encoding="utf8")
    for stage in ("about", "licenses"):
        test = checks.replace("ARTICLE_STAGE", stage)
        (app / "ui/model.cjs").write_text(original + "\n" + test, encoding="utf8")
        run(app, stage)


def consent_tests(app, original, library):
    checks = (BASE / "tests/consent.js").read_text(encoding="utf8")
    model = app / "ui/model.cjs"
    assert not library.exists()
    try:
        for stage in ("privacy", "privacy-bottom"):
            model.write_text(original + "\n" + checks.replace("CONSENT_STAGE", stage), encoding="utf8")
            run(app, stage)
            assert not library.exists(), "a preference or failed save bypassed consent"
    finally:
        model.write_text(original, encoding="utf8")


def library_tests(app, original, library):
    checks = (BASE / "tests/library.js").read_text(encoding="utf8")
    baseline = library.read_bytes()
    try:
        for stage in ("inbox-empty", "inbox-unavailable", "subscriptions-empty", "favorites-empty",
                      "downloads-empty", "recent-empty", "notes-empty", "stamps-empty", "reading-return"):
            library.write_text(json.dumps(dict(consent=1, feeds=[], history=[])), encoding="utf8")
            test = checks.replace("LIBRARY_STAGE", stage)
            (app / "ui/model.cjs").write_text(original + "\n" + test, encoding="utf8")
            run(app, stage)
    finally:
        library.write_bytes(baseline)


def listening_tests(app, original, library):
    checks = (BASE / "tests/listening.js").read_text(encoding="utf8")
    baseline = library.read_bytes()
    media = library.parent / "media"
    media.mkdir(exist_ok=True)
    try:
        shutil.copyfile(app / "ui/guide.m4a", media / "11111111111111111111111111111111.m4a")
        (media / "22222222222222222222222222222222.m4a").touch()
        for stage in ("fit-time", "fit-offline", "stats-channel", "stats-day", "stats-empty"):
            profile = dict(consent=1, feeds=[], history=[])
            if stage == "fit-time":
                # A previous launch imported a position but no visible history.
                key = hashlib.sha256("岛屿/未听完".encode()).hexdigest()[:16]
                profile["resumePoints"] = {key: dict(positionMs=360500, durationMs=450500, updatedAtMs=2000)}
            library.write_text(json.dumps(profile), encoding="utf8")
            test = checks.replace("LISTEN_STAGE", stage)
            (app / "ui/model.cjs").write_text(original + "\n" + test, encoding="utf8")
            run(app, stage)
    finally:
        (media / "11111111111111111111111111111111.m4a").unlink(missing_ok=True)
        (media / "22222222222222222222222222222222.m4a").unlink(missing_ok=True)
        library.write_bytes(baseline)


def notes_tests(app, original, library, headless, audio_only=False):
    checks = (BASE / "tests/clock.js").read_text(encoding="utf8") + "\n" + (BASE / "tests/notes.js").read_text(encoding="utf8")
    baseline = library.read_bytes()
    stages = ("notes-marks","notes-list", "notes-pick", "notes-playing", "stamps-gallery", "stamps-month", "stamps-poster", "stamps-print")
    try:
        for stage in (("notes-playing",) if audio_only else stages):
            library.write_text(json.dumps(dict(consent=1, feeds=[], history=[])), encoding="utf8")
            test = checks.replace("NOTES_STAGE", stage).replace("HEADLESS_AUDIO", json.dumps(headless))
            (app / "ui/model.cjs").write_text(original + "\n" + test, encoding="utf8")
            run(app, stage)
            if os.getenv("GITHUB_ACTIONS") and stage in ("stamps-poster", "stamps-print"):
                profile = Path(os.environ["REVERB_TEST_PROFILE"])
                shutil.copyfile(profile / (stage + ".png"), BASE / "build" / (stage + "-export.png"))
    finally:
        library.write_bytes(baseline)


def podcast_mix(app, original, headless, library):
    baseline = library.read_bytes()
    try:
        library.write_text(json.dumps(dict(consent=1, feeds=[], history=[])), encoding="utf8")
        checks = (BASE / "tests/clock.js").read_text(encoding="utf8") + "\n" + (BASE / "tests/mix.js").read_text(encoding="utf8")
        if headless:
            checks = checks.replace("const noOutput=false", "const noOutput=true")
        with streams(app / "ui/guide.m4a") as url:
            (app / "ui/model.cjs").write_text(original + "\n" + checks.replace("STREAM_BASE", url), encoding="utf8")
            run(app, "discover-mix")
    finally:
        library.write_bytes(baseline)


def continuous(app, original, headless):
    checks = (BASE / "tests/clock.js").read_text(encoding="utf8") + "\n" + (BASE / "tests/continuous.js").read_text(encoding="utf8")
    if headless:
        checks = checks.replace("const noOutput=false", "const noOutput=true")
    for provider in ("netease", "bilibili"):
        with streams(app / "ui/guide.m4a") as url:
            test = checks.replace("STREAM_BASE", url).replace("PROVIDER_NAME", provider)
            (app / "ui/model.cjs").write_text(original + "\n" + test, encoding="utf8")
            run(app, "lyrics" if provider == "netease" else "captions")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        os.environ["XDG_DATA_HOME"] = tmp
        os.environ["REVERB_TEST_PROFILE"] = str(Path(tmp) / "profile")
        shutil.unpack_archive(next((BASE / "dist").glob("Reverb-*.zip" if WINDOWS else "Reverb-*.tar.gz")), tmp)
        app = Path(tmp) / "Reverb"
        if sys.argv[1:] == ["--windows-render"]:
            assert WINDOWS and os.environ["GITHUB_ACTIONS"] and Path(os.environ["REVERB_METER"]).is_file()
            home = Path(os.environ["REVERB_TEST_PROFILE"]) / "Reverb/Desktop"
            home.mkdir(parents=True)
            (home / "library-v1.json").write_text(json.dumps(dict(consent=1,feeds=[],history=[])), encoding="utf8")
            original = (app / "ui/model.cjs").read_text(encoding="utf8")
            notes_tests(app, original, home / "library-v1.json", False, audio_only=True)
            podcast_mix(app, original, False, home / "library-v1.json")
            continuous(app, original, False)
            widget_tests(app, original, False)
            sys.exit(0)
        root = Path(tmp) / "rss"
        root.mkdir()
        offline_fixture(Path(tmp))
        server = fixture(root)
        original = (app / "ui/model.cjs").read_text(encoding="utf8")
        home = Path(os.environ["REVERB_TEST_PROFILE"]) / "Reverb/Desktop" if WINDOWS else Path(tmp) / "reverb-desktop"
        consent_tests(app, original, home / "library-v1.json")
        headless = instrument(app / "ui", server)
        run(app, "podcast")
        server.shutdown()
        server.server_close()
        run(app, "restored")
        # 写入 0.1 的旧结构，走宿主读取、升级与保存，不复用当前的内存对象。
        library = home / "library-v1.json"
        saved = json.loads(library.read_text(encoding="utf8"))
        assert len(saved["feeds"]) == 1 and saved["history"][0]["position"] >= 8
        old = {"consent": 1, "feeds": [{"source": "https://example.org/feed", "title": "Preview 0.1", "episodes": []}],
               "history": [{"media": "https://example.org/old.wav", "title": "From 0.1", "position": 12}]}
        library.write_text(json.dumps(old), encoding="utf8")
        run(app, "upgrade")
        upgraded = json.loads(library.read_text(encoding="utf8"))
        assert upgraded["schemaVersion"] == 6 and upgraded["history"] == old["history"] and upgraded["feeds"] == old["feeds"]
        # 仅在临时解包目录加入无网络、无音频的目录样例，复用真正的音阁渲染和输入处理。
        catalog = (BASE / "preview/catalog.js").read_text(encoding="utf8")
        checks = (BASE / "tests/providers.js").read_text(encoding="utf8")
        for provider in ("bilibili", "netease"):
            (app / "ui/model.cjs").write_text(original + "\n" + catalog + "\n" +
                checks.replace("PROVIDER_NAME", provider), encoding="utf8")
            run(app, provider)

        # A restored podcast would leave a mini player on the music-only
        # reference pages. Exercise restoration separately above.
        before_music = library.read_bytes()
        checks = (BASE / "tests/music-home.js").read_text(encoding="utf8")
        for stage in ("music-home", "music-genres", "music-compact", "music-audius"):
            library.write_text(json.dumps(dict(consent=1, feeds=[], history=[])), encoding="utf8")
            test = checks.replace("SHOW_GENRES", json.dumps(stage == "music-genres"))
            test = test.replace("SHOW_AUDIUS", json.dumps(stage == "music-audius"))
            test = test.replace("SMALL_WINDOW", json.dumps(stage == "music-compact"))
            (app / "ui/model.cjs").write_text(original + "\n" + catalog + "\n" + test, encoding="utf8")
            run(app, stage)
        library.write_bytes(before_music)
        library_tests(app, original, library)
        listening_tests(app, original, library)
        notes_tests(app, original, library, headless)
        podcast_mix(app, original, headless, library)
        continuous(app, original, headless)
        checks = (BASE / "tests/preferences.js").read_text(encoding="utf8")
        if WINDOWS and os.getenv("GITHUB_ACTIONS") and os.getenv("RUNNER_ARCH") == "X64":
            checks = checks.replace("const testDrag=false", "const testDrag=true")
        (app / "ui/model.cjs").write_text(original + "\n" + checks, encoding="utf8")
        run(app, "preferences")
        article_tests(app, original)
        assert json.loads(library.read_text(encoding="utf8"))["prefs"]["theme"] == "light"

        widget_tests(app, original, headless)

        checks = (BASE / "tests/parity.js").read_text(encoding="utf8")
        profile = Path(os.environ["REVERB_TEST_PROFILE"])
        profile.mkdir(parents=True, exist_ok=True)
        for stage in ("modes", "following", "poster-song", "poster-lyrics", "poster-scaled"):
            (app / "ui/model.cjs").write_text(original + "\n" + checks.replace("PARITY_STAGE", stage), encoding="utf8")
            run(app, stage)
            if os.getenv("GITHUB_ACTIONS") and stage.startswith("poster-"):
                shutil.copyfile(profile / (stage + ".png"), BASE / "build" / (stage + "-export.png"))

        checks = (BASE / "tests/destinations.js").read_text(encoding="utf8")
        for stage in ("bili-search", "bili-creator", "bili-uploads", "bili-parts", "music-recommended",
                      "music-cloud", "music-search", "music-lists", "music-mine", "music-history"):
            test = checks.replace("DESTINATION_STAGE", stage)
            (app / "ui/model.cjs").write_text(original + "\n" + catalog + "\n" + test, encoding="utf8")
            run(app, stage)

        checks = (BASE / "tests/playlist-nav.js").read_text(encoding="utf8")
        baseline = library.read_bytes()
        try:
            library.write_text(json.dumps(dict(consent=1, feeds=[], history=[])), encoding="utf8")
            for stage in ("music-pin", "music-pinned", "music-queue"):
                test = checks.replace("PLAYLIST_STAGE", stage)
                (app / "ui/model.cjs").write_text(original + "\n" + catalog + "\n" + test, encoding="utf8")
                run(app, stage)
        finally:
            library.write_bytes(baseline)

        checks = (BASE / "tests/interaction.js").read_text(encoding="utf8")
        # Searching saves onlineCatalog. Never let a subsequent offline scenario
        # start a real catalog refresh before the mock transport is mounted.
        baseline = library.read_bytes()
        try:
            for stage in ("discover-guide", "discover-resume", "discover-history", "discover-results", "discover-order", "channel-empty", "channel-unavailable", "channel-transfers"):
                library.write_text(json.dumps(dict(consent=1, feeds=[], history=[], prefs=dict(onlineCatalog=False))), encoding="utf8")
                test = checks.replace("INTERACTION_STAGE", stage)
                (app / "ui/model.cjs").write_text(original + "\n" + catalog + "\n" + test, encoding="utf8")
                run(app, stage)
        finally:
            library.write_bytes(baseline)
        for stage in ("radio-home", "radio-search", "radio-edit", "queue-library", "queue-sheet", "queue-stop", "channel-detail", "channel-pick", "list-inbox", "list-favorites", "list-downloads", "list-recent",
                      "local-empty", "bili-login", "music-login", "bili-sms", "bili-refused", "bili-code"):
            test = checks.replace("INTERACTION_STAGE", stage)
            if stage=="queue-library" and (not WINDOWS or
                    os.getenv("GITHUB_ACTIONS") and os.getenv("RUNNER_ARCH")=="X64"):
                test="const nativeQueueDrag=true;\n"+test
            if stage=="bili-code":
                test="const nativeSmsInput=true;\n"+test
            (app / "ui/model.cjs").write_text(original + "\n" + catalog + "\n" + test, encoding="utf8")
            run(app, stage)
