import os, http.server, socketserver
ROOT = r"C:\Users\Administrator\Desktop\LX2160A\repo"
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self,*a,**k): super().__init__(*a, directory=ROOT, **k)
    def do_HEAD(self):
        try:
            p = self.translate_path(self.path)
            sz = os.path.getsize(p)
            self.send_response(200)
            self.send_header("Content-Length", str(sz))
            self.send_header("Content-Type","application/octet-stream")
            self.end_headers()
        except OSError:
            self.send_error(404)
    def log_message(self,*a): pass
socketserver.TCPServer.allow_reuse_address=True
srv = socketserver.ThreadingTCPServer(("0.0.0.0",8080), H)
srv.serve_forever()
