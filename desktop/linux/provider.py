"""Read-only catalog. Official links open only by explicit user action."""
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
    "recommendedLists": "personalized/playlist",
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
