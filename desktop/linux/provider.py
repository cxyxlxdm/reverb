"""Official sites run in a disposable view with no Reverb message handler."""
import json
from urllib.parse import urlencode, urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request

PATHS = {
    "ranking": "ranking/v2", "videos": "wbi/search/type", "video": "view",
    "songs": "cloudsearch/pc", "tags": "playlist/catalogue", "selections": "playlist/list",
    "videoStream": "../player/playurl", "songStream": "song/enhance/player/url", "lyrics": "song/lyric",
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


def catalog(data):
    if len(data) > 32768:
        raise ValueError("request too large")
    req = json.loads(data)
    op, fields = req["op"], urlencode(req["fields"])
    bili = op in ("ranking", "videos", "video", "videoStream")
    url = ("https://api.bilibili.com/x/web-interface/" if bili else "https://music.163.com/api/") + PATHS[op]
    if op == "videoStream":
        url = "https://api.bilibili.com/x/player/playurl"
    headers = {"User-Agent": "Reverb/0.6", "Referer": "https://www.bilibili.com/" if bili else "https://music.163.com/"}
    request = Request(url + "?" + fields if bili else url, None if bili else fields.encode(), headers)
    with build_opener(NoRedirect).open(request, timeout=16) as stream:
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
    def __init__(self, stack, app):
        self.stack = stack
        self.app = app
        self.name = self.panel = self.view = None

    def dismiss(self, end):
        if not self.panel:
            return
        self.stack.set_visible_child(self.app)
        if end:
            self.view.stop_loading()
            self.panel.destroy()
            self.name = self.panel = self.view = None
        self.app.grab_focus()
        script = "siteEvent('end')" if end else "siteEvent('hide')"
        self.app.evaluate_javascript(script, -1, None, None, None, None, None)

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
