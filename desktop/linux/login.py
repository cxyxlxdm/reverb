"""First-party QR sign-in. Only the displayed QR address and status go to the UI."""
import json
import re
import threading
import time
from urllib.parse import urlencode, urlsplit
from urllib.request import Request, HTTPRedirectHandler, build_opener

from sessions import SCOPES


class MissingSession(ValueError):
    pass


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def request(name, key=None):
    bili = name == 'bilibili'
    if bili:
        path = 'poll?' + urlencode({'qrcode_key': key}) if key else 'generate?source=main-web'
        url = 'https://passport.bilibili.com/x/passport-login/web/qrcode/' + path
        body = None
    else:
        url = 'https://music.163.com/api/login/qrcode/' + ('client/login' if key else 'unikey')
        body = urlencode({'type': '3', **({'key': key} if key else {})}).encode()
    req = Request(url, body, headers={'User-Agent': 'Reverb/0.7', 'Referer': SCOPES[name][2]})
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
                self.active[name] = pending
            elif cmd == 'poll':
                pending = self.active.get(name)
                if not pending or 'key' not in pending or time.monotonic() - pending['start'] > 180:
                    return 'expired'
            else:
                raise ValueError()
        data, headers = request(name, pending.get('key'))
        with self.lock:
            if self.active.get(name) is not pending:
                return 'expired'
            if cmd == 'begin':
                key = data['qrcode_key' if bili else 'unikey']
                if not re.fullmatch(r'[a-zA-Z0-9_-]{8,160}', key):
                    raise ValueError()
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
                raise ValueError()
            for header in headers + [data.get('cookie') or '']:
                # Some responses combine cookies or contain non-standard attributes.
                # Only read the exact session name and its own lifetime.
                match = re.search(r'(?:^|[;,]\s*)' + token_name + r'=([^;,\s]+)', header)
                if match:
                    tail = re.split(r',\s*[^,;\s=]+=', header[match.end():], maxsplit=1)[0]
                    age = re.search(r';\s*max-age=(-?\d+)', tail, flags=re.I)
                    ttl = min(int(age.group(1)), 2592000) if age else 2592000
                    self.accounts.save(name, match.group(1), int(time.time()) + ttl)
                    return 'saved'
            raise MissingSession()
