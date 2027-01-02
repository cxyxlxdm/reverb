"""Only linux-account.sh starts this probe inside the isolated Linux keyring."""
from pathlib import Path
import json
import os
import secrets
import shutil
import subprocess
import sys
import tempfile
import time

base = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(base / 'linux'))
from streams import streams
from login import Login
from provider import catalog
from sessions import Sessions

home = Path(os.environ["XDG_DATA_HOME"]) / "reverb-desktop"
name = sys.argv[1]
if (sys.stdout.isatty() or os.environ.get('CI') or name not in ('bilibili', 'netease')
        or not str(home.resolve()).startswith('/dev/shm/reverb-test.')):
    sys.exit(2)
vault = Sessions(home)


def profile():
    op = "biliProfile" if name == "bilibili" else "profile"
    data = json.loads(catalog(json.dumps(dict(op=op, fields={})), vault))
    if name == "bilibili":
        return bool((data.get('data') or {}).get('isLogin'))
    return bool((data.get('account') or {}).get('id') or (data.get('profile') or {}).get('userId'))


def interop():
    # Launch the actual Linux host in a private display. Only the bundled voice
    # and synthetic cues enter the decoder. Do not fetch media or read playlists.
    subprocess.run(['pulseaudio','--start','--exit-idle-time=15'], check=True, capture_output=True)
    with tempfile.TemporaryDirectory() as tmp, streams(base / 'build/Reverb/ui/guide.m4a') as url:
        app = Path(tmp) / 'Reverb'
        shutil.copytree(base / 'linux', app)
        shutil.copytree(base / 'build/Reverb/ui', app / 'ui')
        (home / 'library-v1.json').write_text(json.dumps(dict(consent=1, feeds=[], history=[], prefs=dict(autoCheck=False))))
        checks = (base / 'tests/continuous.js').read_text()
        checks = checks.replace('STREAM_BASE', url).replace('PROVIDER_NAME', name)
        checks = checks.replace("    const host=call;", """
    if (await siteCall('saved','PROVIDER')!=='yes') throw Error('account');
    const host=call;""".replace('PROVIDER', name))
        with (app / 'ui/model.cjs').open('a') as f:
            f.write('\n' + (base / "tests/clock.js").read_text() + "\n" + checks)
        env = os.environ.copy()
        process = subprocess.Popen([app / 'reverb'], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            for _ in range(100):
                if process.poll() is not None:
                    return False
                status = subprocess.run(['xdotool', 'search', '--name', '^TEST-PASS native-clock two-tracks$'],
                                        capture_output=True)
                if status.returncode == 0:
                    return True
                time.sleep(.4)
            return False
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=5)


def verify():
    if not profile():
        return 'unverified'
    print('account-ok', flush=True)
    # A new process must restore a working session without access to the
    # original challenge, HTTP object, or any cookie on the command line.
    result = subprocess.run([sys.executable, __file__, name, 'restore'], stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, timeout=45)
    if result.returncode:
        return 'restore-error'
    print('restored', flush=True)
    if (base / 'build/Reverb/ui/guide.m4a').exists() and shutil.which('xvfb-run'):
        result = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1360x900x24', sys.executable,
                                 __file__, name, 'play'], stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL, timeout=55)
        return 'played' if not result.returncode else 'play-error'
    return 'persistent'


def sms():
    if name != 'bilibili' or sys.stdin.isatty():
        return 'cancelled'
    auth = Login(vault)
    flow = secrets.token_hex(16)

    def step(cmd, **fields):
        return auth.run(json.dumps(dict(provider=name, cmd=cmd, flow=flow, **fields)))

    print('ready', flush=True)
    tel = input()
    if not (tel.isascii() and tel.isdecimal() and len(tel) == 11 and tel.startswith('1') and tel[1] >= '3'):
        return 'cancelled'
    challenge = step('sms-begin')
    if not challenge.startswith('{'):
        return challenge
    # Only public challenge parameters go to the local browser helper.
    print(challenge, flush=True)
    proof = json.loads(input())
    if not proof:
        return 'verify-failed'
    result = step('sms-send', tel=tel, **proof)
    if result != 'sent':
        return result
    while result in ('sent', 'wrong-code'):
        print(result, flush=True)
        result = step('sms-code', code=input())
    return verify() if result == 'saved' else result


def run():
    qr = Login(vault)
    def send(cmd):
        return qr.run(json.dumps(dict(provider=name, cmd=cmd)))
    url = send('begin')
    if not url.startswith('https://'):
        return url
    print(url, flush=True)
    for _ in range(72):
        time.sleep(2.5)
        status = send('poll')
        if status == 'saved':
            return verify()
        if status not in ('waiting', 'confirm'):
            return status
        print(status, flush=True)
    return 'expired'


if sys.argv[2:] == ['restore']:
    sys.exit(0 if vault.read(name) and profile() else 1)
if sys.argv[2:] == ['play']:
    sys.exit(0 if interop() else 1)
try:
    status = sms() if sys.argv[2:] == ['sms'] else run()
except EOFError:
    status = 'cancelled'
except Exception:
    status = 'network-error'
finally:
    vault.forget(name)
    if vault.read(name) is not None:
        status = 'clear-error'
print(status, flush=True)
