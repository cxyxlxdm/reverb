"""DLNA MediaRenderer discovery and AVTransport, without redirects or a proxy."""
from http.client import HTTPConnection
import json
import re
import socket
import time
from urllib.parse import urlsplit

from peer import local

SEARCH = (b'M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: "ssdp:discover"\r\n'
          b'MX: 2\r\nST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n\r\n')


def discover():
    found = set()
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_TTL, 1)
        sock.sendto(SEARCH, ("239.255.255.250", 1900))
        end = time.monotonic() + 2.5
        while time.monotonic() < end and len(found) < 16:
            sock.settimeout(max(.01, end - time.monotonic()))
            try:
                packet, (ip, _) = sock.recvfrom(8192)
                match = re.search(r"(?im)^location:[ \t]*(\S+)", packet.decode("ascii", "ignore"))
                if match and local(ip) and ip == urlsplit(match[1]).hostname:
                    found.add(match[1])
            except TimeoutError:
                break
            except ValueError:
                continue
    return json.dumps(sorted(found))


def cast(data):
    args = json.loads(data)
    action = args["action"]
    if action == "discover":
        return discover()
    url = urlsplit(args["url"])
    if url.scheme != "http" or url.username is not None or not local(url.hostname):
        raise ValueError("local IPv4 only")
    path = url.path or "/"
    if url.query:
        path += "?" + url.query
    conn = HTTPConnection(url.hostname, url.port or 80, timeout=5)
    try:
        if action == "describe":
            conn.request("GET", path)
        elif action in ("SetAVTransportURI", "Play", "Pause", "Stop"):
            conn.request("POST", path, args["xml"].encode(), {
                "Content-Type": "text/xml; charset=utf-8",
                "SOAPACTION": '"urn:schemas-upnp-org:service:AVTransport:1#' + action + '"'})
        else:
            raise ValueError("invalid operation")
        reply = conn.getresponse()
        result = reply.read(524289)
        if reply.status != 200 or len(result) > 524288:
            raise ValueError("renderer error")
        return result.decode("utf8")
    finally:
        conn.close()
