"""Standalone website distribution service. Never served from the public web root."""
import csv
import hashlib
import hmac
import json
import os
import re
import secrets
import socket
import sqlite3
import sys
import time
from contextlib import closing
from http.cookies import SimpleCookie
from http.server import BaseHTTPRequestHandler, HTTPServer

START, END = 1798700400, 1806476400
DB = '/var/lib/reverb-promo/alpha.sqlite'
COOKIE = '__Host-rvAlpha'
HOST = 'https://cxyxl.cn'


def seed(db, codes):
    with closing(sqlite3.connect(db)) as con, con:
        con.execute('CREATE TABLE IF NOT EXISTS codes(code TEXT PRIMARY KEY, owner TEXT UNIQUE)')
        con.execute('CREATE TABLE IF NOT EXISTS config(id INTEGER PRIMARY KEY, secret BLOB)')
        con.execute('INSERT OR IGNORE INTO config VALUES (1,?)', (secrets.token_bytes(32),))
        con.executemany('INSERT OR IGNORE INTO codes(code) VALUES (?)', [(c,) for c in codes])
        if con.execute('SELECT count(*) FROM codes').fetchone()[0] != len(codes):
            raise ValueError('Campaign mismatch')


def allocate(db, owner, claim, now):
    with closing(sqlite3.connect(db)) as con, con:
        con.execute('BEGIN IMMEDIATE' if claim else 'BEGIN')
        if now < START or now >= END:
            return dict(state='early' if now < START else 'expired')
        if claim:
            con.execute('UPDATE codes SET owner=? WHERE rowid=(SELECT min(rowid) FROM codes WHERE owner IS NULL) AND NOT EXISTS(SELECT 1 FROM codes WHERE owner=?)', (owner, owner))
        found = con.execute('SELECT code FROM codes WHERE owner=?', (owner,)).fetchone()
        left = con.execute('SELECT count(*) FROM codes WHERE owner IS NULL').fetchone()[0]
        return dict(state='mine' if found else ('ready' if left else 'empty'),
                    remaining=left, code=found[0] if found else None)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, data, token=None):
        out = json.dumps(data).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Cache-Control', 'private, no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Cross-Origin-Resource-Policy', 'same-origin')
        if token:
            self.send_header('Set-Cookie', f'{COOKIE}={token}; Path=/; Expires=Wed, 31 Mar 2027 07:00:00 GMT; Secure; HttpOnly; SameSite=Strict')
        self.send_header('Content-Length', str(len(out)))
        self.end_headers()
        self.wfile.write(out)

    def process(self, claim):
        if self.path != '/reverb/alpha-api' or self.headers.get('X-Reverb') != 'alpha':
            return self.reply(403, {})
        jar = SimpleCookie()
        jar.load(self.headers.get('Cookie',''))
        token = jar[COOKIE].value if COOKIE in jar else ''
        def sign(value):
            return hmac.digest(self.server.secret, value.encode(), 'sha256').hex()
        valid = bool(re.fullmatch('[a-f0-9]{96}', token)) and hmac.compare_digest(token[32:], sign(token[:32]))
        if claim:
            if not valid or self.headers.get('Origin') != HOST or self.headers.get('Content-Length') != '8' or self.rfile.read(8) != b'eligible':
                return self.reply(403, {})
        elif not valid:
            value = secrets.token_hex(16)
            token = value + sign(value)
        result = allocate(DB, hashlib.sha256(token.encode()).hexdigest(), claim, time.time())
        self.reply(200, result, None if valid else token)

    def do_GET(self):
        self.process(False)

    def do_POST(self):
        self.process(True)


class Service(HTTPServer):
    address_family = socket.AF_UNIX


if __name__ == '__main__':
    os.umask(0o077)
    if sys.argv[1:] == ['seed']:
        codes = [r[0] for r in csv.reader(sys.stdin) if r and r != ['Promotion code']]
        if len(codes) != 50 or len(set(codes)) != 50 or not all(re.fullmatch('[A-Za-z0-9]{23}', c) for c in codes):
            sys.exit('Invalid code inventory')
        seed(DB, codes)
        print('Verified 50 unique entries')
    else:
        server = Service('', Handler, bind_and_activate=False)
        server.socket.close()
        server.socket = socket.socket(fileno=3)
        with closing(sqlite3.connect(DB)) as conn:
            server.secret = conn.execute('SELECT secret FROM config WHERE id=1').fetchone()[0]
        server.serve_forever()
