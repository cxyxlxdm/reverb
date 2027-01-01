"""First-party QR sign-in. Only the displayed QR address and status go to the UI."""
import json
import re
import threading
import time
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, HTTPRedirectHandler, build_opener

from sessions import SCOPES


def cookie_value(headers, name):
    """Use only the named cookie and its own lifetime, ignoring deletion markers."""
    for header in headers:
        if not isinstance(header, str):
            continue
        for pair in re.split(r',\s*(?=[^,;\s=]+=)', header):
            match = re.search(r'(?:^|;\s*)' + name + r'=([^;,\s]+)', pair)
            if not match:
                continue
            age = re.search(r';\s*max-age=(-?\d+)', pair[match.end():], flags=re.I)
            ttl = min(int(age.group(1)), 2592000) if age else 2592000
            if ttl > 0 and re.fullmatch(r'[!-~]{1,8191}', match.group(1)):
                return match.group(1), ttl
    return None, 0


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def verification_url(data):
    # Never accept an arbitrary destination from the UI or a QR code.
    url = data.get('redirectUrl')
    if isinstance(url, str) and len(url) <= 2048 and re.fullmatch(
            r'https://qa-yyy\.igame\.163\.com/anquanhuanjingfengxian/?(?:\?[a-zA-Z0-9_.~%=&+-]+)?', url):
        return url
    return None


def request(name, key=None, identity=None, device=None):
    bili = name == 'bilibili'
    if bili:
        path = 'poll?' + urlencode({'qrcode_key': key}) if key else 'generate?source=main-web'
        url = 'https://passport.bilibili.com/x/passport-login/web/qrcode/' + path
        body = None
    else:
        url = 'https://music.163.com/api/login/qrcode/' + ('client/login' if key else 'unikey')
        body = urlencode({**({'key': key} if key else {}), 'type': '3'}).encode()
    req = Request(url, body, headers={'User-Agent': 'Reverb/0.7', 'Referer': SCOPES[name][2]})
    if not bili:
        req.add_header('Content-Type', 'application/x-www-form-urlencoded; charset=utf-8')
        # Match the Mac desktop QR protocol from the first request onwards.
        cookie = ('os=pc; appver=3.0.6; osver=10.0.19045; channel=netease; '
                  f'deviceId={device}; buildver={int(time.time())}')
        if key and identity:
            cookie += '; NMTID=' + identity
        req.add_header('Cookie', cookie)
    with build_opener(NoRedirect).open(req, timeout=12) as stream:
        data = json.loads(stream.read(256 * 1024))
        headers = stream.headers.get_all('Set-Cookie', [])
    if bili:
        if data.get('code') != 0:
            raise ValueError()
        data = data['data']
    return data, headers


class Login:
    def __init__(self, accounts):
        self.accounts = accounts
        self.active = {}
        self.lock = threading.Lock()

    def clear(self, name=None):
        with self.lock:
            if name:
                self.active.pop(name, None)
            else:
                self.active.clear()

    def verification(self):
        with self.lock:
            pending = self.active.get('netease')
            if pending and time.monotonic() - pending['start'] <= 180:
                return pending.get('verification')

    def run(self, raw):
        args = json.loads(raw)
        name, cmd = args['provider'], args['cmd']
        token_name = SCOPES[name][0]
        bili = name == 'bilibili'
        if cmd == 'cancel':
            self.clear(name)
            return 'ok'
        with self.lock:
            if cmd == 'begin':
                pending = {'start': time.monotonic()}
                if not bili:
                    pending['device'] = self.accounts.device_id()
                self.active[name] = pending
            elif cmd == 'poll':
                pending = self.active.get(name)
                if not pending or 'key' not in pending or time.monotonic() - pending['start'] > 180:
                    self.active.pop(name, None)
                    return 'expired'
            else:
                raise ValueError()
        data, headers = request(name, pending.get('key'), pending.get('identity'), pending.get('device'))
        with self.lock:
            if self.active.get(name) is not pending:
                return 'expired'
            if time.monotonic() - pending['start'] > 180:
                self.active.pop(name, None)
                return 'expired'
            if not bili:
                identity, _ = cookie_value(headers, 'NMTID')
                if identity:
                    pending['identity'] = identity
            pending.pop('verification', None)
            if not bili and str(data.get('code')) == '8821':
                if cmd == 'begin':
                    self.active.pop(name, None)
                    return 'official-login'
                pending['verification'] = verification_url(data)
                return 'verify-site' if pending['verification'] else 'verify-phone'
            if cmd == 'begin':
                key = data.get('qrcode_key' if bili else 'unikey', '')
                if not isinstance(key, str) or not re.fullmatch(r'[a-zA-Z0-9_-]{8,160}', key):
                    self.active.pop(name, None)
                    return 'invalid-qr'
                url = data['url'] if bili else 'https://music.163.com/login?codekey=' + key
                uri = urlsplit(url)
                if bili and (uri.scheme != 'https' or uri.netloc != 'account.bilibili.com' or key not in uri.query):
                    raise ValueError()
                pending['key'] = key
                return url
            code = int(data['code'])
            if code == (86101 if bili else 801):
                return 'waiting'
            if code == (86090 if bili else 802):
                return 'confirm'
            self.active.pop(name, None)
            if code == (86038 if bili else 800):
                return 'expired'
            if code != (0 if bili else 803):
                return 'rejected'
            value, ttl = cookie_value(headers + [data.get('cookie')], token_name)
            if not value:
                return 'no-session'
            try:
                self.accounts.save(name, value, int(time.time()) + ttl)
            except (OSError, ValueError):
                return 'storage-error'
            return 'saved'
