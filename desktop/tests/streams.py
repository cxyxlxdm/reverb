"""Two distinct HTTP requests for the project's own spoken introduction."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import re
import threading


@contextmanager
def streams(guide):
    content = guide.read_bytes()
    received = set()

    class Audio(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_HEAD(self):
            self.do_GET(False)

        def do_GET(self, body=True):
            if self.path not in ('/guide1.m4a', '/guide2.m4a'):
                return self.send_error(404)
            start, end = 0, len(content)-1
            header = self.headers.get('Range')
            if header:
                match = re.fullmatch(r'bytes=(\d+)-(\d*)', header)
                if not match:
                    return self.send_error(416)
                start = int(match[1])
                end = min(end, int(match[2] or end))
                if start > end:
                    return self.send_error(416)
            self.send_response(206 if header else 200)
            self.send_header('Content-Type', 'audio/mp4')
            self.send_header('Accept-Ranges', 'bytes')
            self.send_header('Content-Length', str(end+1-start))
            if header:
                self.send_header('Content-Range', f'bytes {start}-{end}/{len(content)}')
            self.end_headers()
            if body:
                received.add(self.path)
                try:
                    self.wfile.write(content[start:end+1])
                except (BrokenPipeError, ConnectionResetError):
                    pass  # Seeking cancels an in-flight read.

    with ThreadingHTTPServer(('127.0.0.1', 0), Audio) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            yield f'http://127.0.0.1:{server.server_port}'
            if len(received) != 2:
                raise RuntimeError('Both HTTP tracks must reach the decoder')
        finally:
            server.shutdown()
