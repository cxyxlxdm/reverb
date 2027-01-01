"""A single, explicitly initiated LAN pairing. No discovery or background listener."""
import fcntl
from ipaddress import IPv4Address, IPv4Network
import json
import socket
import struct
import threading

NETWORKS = tuple(map(IPv4Network, ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "127.0.0.0/8")))


def local(host):
    return any(IPv4Address(host) in net for net in NETWORKS)


def addresses():
    result = []
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        for _, name in socket.if_nameindex():
            try:
                req = struct.pack("256s", name.encode()[:15])
                ip = socket.inet_ntoa(fcntl.ioctl(sock.fileno(), 0x8915, req)[20:24])
                if local(ip) and not ip.startswith("127.") and ip not in result:
                    result.append(ip)
            except OSError:
                continue
    return json.dumps(result)


class Peer:
    def __init__(self):
        self.sock = socket.socket()
        self.lock = threading.Lock()
        self.closed = False

    def close(self):
        with self.lock:
            self.closed = True
            try:
                self.sock.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            self.sock.close()

    def run(self, request):
        op, data = request["op"], request["data"]
        sock = self.sock
        sock.settimeout(90)
        if op in ("connect", "listen"):
            host, port = data.split(":")
            if not local(host) or not 1024 <= int(port) <= 65535:
                raise ValueError("invalid address")
            if op == "connect":
                sock.settimeout(7)
                sock.connect((host, int(port)))
            else:
                sock.bind((host, int(port)))
                sock.listen(1)
        elif op == "accept":
            client, address = sock.accept()
            with self.lock:
                if self.closed or not local(address[0]):
                    client.close()
                    raise ValueError("invalid peer")
                sock.close()
                self.sock = client
        elif op == "write":
            buf = data.encode()
            if not 0 < len(buf) <= 8 << 20:
                raise ValueError("invalid frame")
            sock.sendall(struct.pack(">I", len(buf)) + buf)
        elif op == "read":
            def read(size):
                buf = bytearray()
                while len(buf) < size:
                    part = sock.recv(size - len(buf))
                    if not part:
                        raise EOFError()
                    buf.extend(part)
                return buf
            size = struct.unpack(">I", read(4))[0]
            if not 0 < size <= 8 << 20:
                raise ValueError("invalid frame")
            return read(size).decode()
        else:
            raise ValueError("invalid operation")
        return "ok"
