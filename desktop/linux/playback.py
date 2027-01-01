"""GStreamer output for provider tracks. GTK's main thread owns the pipeline."""
import json
from urllib.parse import urlsplit

import gi
gi.require_version("Gst", "1.0")
from gi.repository import Gst


def stream_uri(provider, source, ui):
    if provider == "guide" and source == "guide":
        return (ui / "guide.m4a").as_uri()
    uri = urlsplit(source)
    if provider == "podcast" and uri.scheme in ("http", "https") and uri.hostname and uri.username is None:
        return source
    suffixes = {"bilibili": (".bilivideo.com", ".bilivideo.cn"),
                "netease": (".music.126.net", ".music.163.com")}
    if (uri.scheme != "https" or uri.username is not None or uri.port not in (None, 443)
            or not (uri.hostname or "").endswith(suffixes[provider])):
        raise ValueError()
    return source


class Playback:
    def __init__(self, ui, media_file=None):
        self.media_file = media_file
        self.ui = ui
        self.player = None

    def stop(self):
        if self.player:
            self.player.set_state(Gst.State.NULL)
            self.player = None

    def run(self, data):
        args = json.loads(data)
        cmd, track = args["cmd"], args["id"]
        if cmd == "open":
            if args["provider"] == "local":
                path = self.media_file(args["source"])
                if not path.is_file() or path.is_symlink():
                    raise ValueError()
                uri = path.as_uri()
            else:
                uri = stream_uri(args["provider"], args["source"], self.ui)
            self.stop()
            Gst.init(None)
            self.track, self.terminal, self.rate = track, None, 1.
            player = self.player = Gst.ElementFactory.make("playbin", None)
            player.props.uri = uri
            player.props.volume = max(0., min(1., args["volume"]))
            player.props.flags = 2  # audio only
            if player.set_state(Gst.State.PAUSED) == Gst.StateChangeReturn.FAILURE:
                self.stop()
                raise ValueError()
            return "ok"
        player = self.player
        if not player or track != self.track:
            raise ValueError()

        def seconds(query):
            ok, value = query(Gst.Format.TIME)
            return value / Gst.SECOND if ok and value > 0 else 0

        if cmd == "stop":
            self.stop()
        elif cmd == "play":
            self.terminal = None
            player.set_state(Gst.State.PLAYING)
        elif cmd == "pause":
            player.set_state(Gst.State.PAUSED)
        elif cmd == "volume":
            player.props.volume = max(0., min(1., args["value"]))
        elif cmd in ("rate", "seek"):
            self.terminal = None
            at = seconds(player.query_position) if cmd == "rate" else max(0., args["value"])
            if cmd == "rate":
                self.rate = max(.5, min(3., args["value"]))
            if not player.seek(self.rate, Gst.Format.TIME, Gst.SeekFlags.FLUSH | Gst.SeekFlags.ACCURATE,
                               Gst.SeekType.SET, int(at * Gst.SECOND), Gst.SeekType.NONE, -1):
                raise ValueError()
        elif cmd == "status":
            bus = player.get_bus()
            msg = bus.pop_filtered(Gst.MessageType.ERROR | Gst.MessageType.EOS)
            if msg:
                self.terminal = "ended" if msg.type == Gst.MessageType.EOS else "error"
            state = player.get_state(0)[1]
            phase = {Gst.State.PAUSED: "paused", Gst.State.PLAYING: "playing"}.get(state, "loading")
            return json.dumps(dict(phase=self.terminal or phase, position=seconds(player.query_position),
                                   duration=seconds(player.query_duration)))
        else:
            raise ValueError()
        return "ok"
