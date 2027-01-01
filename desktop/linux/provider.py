"""Official sites run in a disposable view with no Reverb message handler."""
import hashlib
import json
import time
from sessions import SCOPES
from urllib.error import HTTPError
from urllib.parse import quote, urlencode, urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request

PATHS = {
    "ranking": "web-interface/ranking/v2", "videos": "web-interface/wbi/search/type", "video": "web-interface/view",
    "navigation": "web-interface/nav", "creators": "relation/followings", "uploads": "space/wbi/arc/search",
    "biliProfile": "web-interface/nav", "following": "polymer/web-dynamic/v1/feed/all", "captions": "player/v2",
    "daily": "v3/discovery/recommend/songs", "profile": "nuser/account/get",
    "mine": "user/playlist", "myCollection": "v6/playlist/detail",
    "songs": "cloudsearch/pc", "tags": "playlist/catalogue", "selections": "playlist/list",
    "videoStream": "player/playurl", "songStream": "song/enhance/player/url", "lyrics": "song/lyric",
    "collection": "v6/playlist/detail", "details": "v3/song/detail"
}
HOSTS = {
    "bilibili": {s + ".bilibili.com" for s in (
        "www", "m", "search", "space", "passport", "player", "t", "live", "dynamic")},
    "netease": {"music.163.com", "y.music.163.com"}
}


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


# Same read-only request format as macos/Data/BilibiliWbi.swift.
def signed_query(fields, images, timestamp):
    order = (46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35,
             27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13)
    raw = "".join(urlsplit(images[k]).path.split("/")[-1].split(".")[0] for k in ("img_url", "sub_url"))
    key = "".join(raw[i] for i in order)
    values = {k: str(v).translate(str.maketrans("", "", "!'()*")) for k, v in fields.items()}
    values["wts"] = str(timestamp)
    query = urlencode(sorted(values.items()), quote_via=quote)
    digest = hashlib.md5((query + key).encode(), usedforsecurity=False).hexdigest()
    return query + "&w_rid=" + digest


def catalog(data, accounts=None, *, candidate=None):
    if len(data) > 32768:
        raise ValueError("request too large")
    req = json.loads(data)
    op, fields = req["op"], urlencode(req["fields"])
    bili = op in ("ranking", "videos", "video", "videoStream", "captions", "following", "biliProfile", "navigation", "creators", "uploads")
    url = ("https://api.bilibili.com/x/" if bili else "https://music.163.com/api/") + PATHS[op]
    if op in ("uploads", "following"):
        nav = json.loads(catalog('{"op":"navigation","fields":{}}'))
        fields = signed_query(req["fields"], nav["data"]["wbi_img"], int(time.time()))
    headers = {"User-Agent": "Reverb/0.7", "Referer": "https://www.bilibili.com/" if bili else "https://music.163.com/"}
    private = op in ("daily", "profile", "mine", "myCollection", "following", "biliProfile", "creators")
    if private or (accounts and op in ("songStream", "videoStream")):
        name = "bilibili" if bili else "netease"
        token = candidate if op == "profile" and candidate else accounts.read(name)
        if private and not token:
            raise ValueError()
        if token:
            headers["Cookie"] = SCOPES[name][0] + "=" + token
    request = Request(url + "?" + fields if bili else url, None if bili else fields.encode(), headers)
    try:
        response = build_opener(NoRedirect).open(request, timeout=16)
    except HTTPError as error:
        if op != 'uploads' or error.code != 412:
            raise
        with error:
            return json.dumps(dict(httpStatus=412, retryAfter='Retry-After' in error.headers))
    with response as stream:
        result = stream.read((8 << 20) + 1)
        if len(result) > 8 << 20:
            raise ValueError("response too large")
        return result.decode()


def allowed(name, url):
    try:
        parts = urlsplit(url)
        return (parts.scheme == "https" and parts.hostname in HOSTS[name] and
                parts.port in (None, 443) and parts.username is None)
    except (ValueError, KeyError, TypeError):
        return False


class Website:
    def __init__(self, stack, app, accounts, pool):
        self.pool = pool
        self.accounts = accounts
        self.stack = stack
        self.app = app
        self.name = self.panel = self.view = None

    def dismiss(self, end):
        if not self.panel:
            return
        self.stack.set_visible_child_name("library")
        if end:
            self.view.stop_loading()
            self.panel.destroy()
            self.name = self.panel = self.view = None
        self.app.grab_focus()
        script = "siteEvent('end')" if end else "siteEvent('hide')"
        self.app.evaluate_javascript(script, -1, None, None, None, None, None)

    def request(self, data, reply):
        from gi.repository import GLib, Soup
        args = json.loads(data)
        name, cmd = args["provider"], args["cmd"]
        if cmd in ("hide", "end"):
            return reply(self.run(data))
        key, domain, origin = SCOPES[name]
        if cmd == "forget":
            if name == self.name:
                self.dismiss(True)
            self.accounts.forget(name)
            return reply("ok")
        if cmd == "saved":
            return reply("yes" if self.accounts.read(name) else "no")
        if cmd == "remember":
            view = self.view
            if view is None or name != self.name:
                return reply(None)

            def save(value, expiry, check=None):
                if self.view is not view:
                    return reply(None)
                try:
                    if check:
                        profile = json.loads(check.result())
                        if profile.get('code') != 200 or not ((profile.get('account') or {}).get('id')
                                                             or (profile.get('profile') or {}).get('userId')):
                            return reply('unverified')
                    self.accounts.save(name, value, expiry)
                    return reply('ok')
                except Exception:
                    return reply(None)

            def remember(manager, result, *unused):
                try:
                    cookies = manager.get_cookies_finish(result)
                    if self.view is not view:
                        return reply(None)
                    cookie = next(c for c in cookies if c.get_name() == key)
                    until = cookie.get_expires()
                    expiry = until.to_unix() if until else int(time.time()) + 2592000
                    value = cookie.get_value()
                    if name == 'netease':
                        query = '{"op":"profile","fields":{}}'
                        self.pool.submit(catalog, query, candidate=value).add_done_callback(
                            lambda job: GLib.idle_add(save, value, expiry, job))
                        return
                    return save(value, expiry)
                except (GLib.Error, StopIteration, ValueError, OSError):
                    return reply(None)
            view.get_context().get_cookie_manager().get_cookies(origin, None, remember, None)
            return
        if cmd == "open" and not self.view and allowed(name, args["url"]):
            token = self.accounts.read(name)
            if token:
                self.run(json.dumps(dict(args, cmd="prepare")))
                view = self.view
                cookie = Soup.Cookie.new(key, token, domain, "/", -1)
                cookie.set_secure(True)
                cookie.set_http_only(True)

                def restored(manager, result, *unused):
                    try:
                        if manager.add_cookie_finish(result) and self.view is view:
                            return reply(self.run(data))
                    except (GLib.Error, ValueError):
                        pass
                    if self.view is view:
                        self.dismiss(True)
                    return reply(None)
                view.get_context().get_cookie_manager().add_cookie(cookie, None, restored, None)
                return
        return reply(self.run(data))

    def run(self, data):
        from gi.repository import Gtk, WebKit2
        args = json.loads(data)
        cmd = args["cmd"]
        if cmd in ("hide", "end"):
            self.dismiss(cmd == "end")
            return "ok"
        name, target = args["provider"], args["url"]
        if cmd != "resume" and not allowed(name, target):
            raise ValueError("unsupported site")
        if cmd == "validate":
            return "ok"
        if cmd not in ("open", "resume", "prepare") or (cmd == "resume" and self.name != name):
            raise ValueError("invalid operation")
        if self.name and self.name != name:
            raise ValueError("end previous session first")
        if not self.panel:
            context = WebKit2.WebContext.new_ephemeral()
            context.connect("download-started", lambda _, item: item.cancel())
            view = WebKit2.WebView.new_with_context(context)
            if args.get('verify'):
                view.get_settings().set_media_playback_requires_user_gesture(True)
                view.set_is_muted(True)
                view.get_settings().set_enable_webgl(False)
            view.connect("permission-request", lambda _, req: (req.deny(), True)[1])
            view.connect("context-menu", lambda *_: True)
            view.connect("close", lambda *_: self.dismiss(True) if view == self.view else None)
            view.connect("script-dialog", lambda *_: True)
            panel = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            bar = Gtk.Box(spacing=6, margin=6)
            host = Gtk.Label(label=urlsplit(target).hostname)

            def policy(_, decision, kind):
                if kind not in (WebKit2.PolicyDecisionType.NAVIGATION_ACTION,
                                WebKit2.PolicyDecisionType.NEW_WINDOW_ACTION):
                    return False
                action = decision.get_navigation_action()
                url = action.get_request().get_uri()
                if not allowed(name, url):
                    decision.ignore()
                    return True
                if kind == WebKit2.PolicyDecisionType.NEW_WINDOW_ACTION:
                    decision.ignore()
                    if action.is_user_gesture():
                        view.load_uri(url)
                    return True
                return False

            def update(_, prop):
                url = view.get_uri()
                if url and allowed(name, url):
                    host.set_text(urlsplit(url).hostname)

            def add(text, fn):
                btn = Gtk.Button(label=text)
                btn.connect("clicked", lambda _: fn())
                bar.pack_start(btn, False, False, 0)

            view.connect("decide-policy", policy)
            view.connect("notify::uri", update)
            add("←", view.go_back)
            add("→", view.go_forward)
            add("↻", view.reload)
            bar.pack_start(host, True, True, 0)
            add(args["hide"], lambda: self.dismiss(False))
            add(args["end"], lambda: self.dismiss(True))
            panel.pack_start(bar, False, False, 0)
            panel.pack_start(view, True, True, 0)
            self.panel, self.view, self.name = panel, view, name
            self.stack.add_named(panel, "provider")
            panel.show_all()
        if cmd != "prepare":
            self.stack.set_visible_child(self.panel)
            if cmd == "open":
                self.view.load_uri(target)
            self.view.grab_focus()
        return "ok"
