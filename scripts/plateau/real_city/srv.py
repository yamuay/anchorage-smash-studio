import http.server,os
os.chdir('C:/tmp/plateau-real/run/serve');os.makedirs('out',exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def do_POST(s):
        b=s.rfile.read(int(s.headers['Content-Length']));open('out/'+os.path.basename(s.path),'wb').write(b);s.send_response(200);s.end_headers();s.wfile.write(b'ok')
    def log_message(s,*a):pass
http.server.ThreadingHTTPServer(('127.0.0.1',8797),H).serve_forever()
