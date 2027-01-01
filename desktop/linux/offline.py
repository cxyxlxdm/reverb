"""Optional standalone local tools. No shell, executable names or paths from the WebView."""
import os
from pathlib import Path
import subprocess
import tempfile
import threading


class Offline:
    def __init__(self, home):
        self.folder = home / "tools"
        self.cancelled = threading.Event()
        self.lock = threading.Lock()
        self.process = None

    def cancel(self):
        with self.lock:
            self.cancelled.set()
            if self.process and self.process.poll() is None:
                self.process.kill()

    def file(self, key, name):
        path = Path(os.environ.get("REVERB_" + key, self.folder / name))
        if not path.is_absolute() or not path.is_file():
            raise ValueError("tool not configured")
        return path

    def run(self, work, args, text=None):
        with self.lock:
            if self.cancelled.is_set():
                raise ValueError("cancelled")
            self.process = subprocess.Popen(
                args, cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE if text else subprocess.DEVNULL,
                stderr=subprocess.DEVNULL, env=dict(os.environ, PYTHONUTF8="1"))
        with self.process as proc:
            try:
                output, _ = proc.communicate(text.encode() if text else None, timeout=3600)
            except subprocess.TimeoutExpired:
                proc.kill()
                raise
            if proc.returncode:
                raise ValueError("tool failed")
            return output.decode() if output else ""

    def execute(self, args, media_file):
        with tempfile.TemporaryDirectory(prefix="reverb-") as tmp:
            work = Path(tmp)
            if args["action"] == "translate":
                a, b, text = args["from"], args["to"], args["text"]
                if {a, b} != {"zh", "en"} or not 0 < len(text.encode()) <= 4 << 20:
                    raise ValueError("invalid translation")
                return self.run(work, [self.file("TRANSLATOR", "argos-translate"),
                                       "--from-lang", a, "--to-lang", b], text)
            if args["action"] != "transcribe":
                raise ValueError("invalid action")
            audio = media_file(args["id"])
            if audio.is_symlink() or not audio.is_file():
                raise ValueError("invalid audio")
            model = self.file("WHISPER_MODEL", "model.bin")
            whisper = self.file("WHISPER", "whisper-cli")
            self.run(work, [self.file("FFMPEG", "ffmpeg"), "-nostdin", "-protocol_whitelist", "file",
                            "-format_whitelist", "mp3,wav,mov,flac,ogg,matroska,aac",
                            "-i", audio, "-vn", "-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", "audio.wav"])
            self.run(work, [whisper, "-m", model, "-l", "auto", "-f", "audio.wav", "-ovtt", "-of", "result"])
            result = work / "result.vtt"
            if result.stat().st_size > 4 << 20:
                raise ValueError("transcript too large")
            return result.read_text(encoding="utf8")
