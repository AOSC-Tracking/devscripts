#!/usr/bin/python3

import sys
import logging
import http.server
from http import HTTPStatus


class StandardHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        logging.error(self.headers)
        super().do_GET()


class TooManyHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        self.send_header("Retry-After", "10")
        self.send_error(HTTPStatus.TOO_MANY_REQUESTS)
        self.end_headers()
        logging.error(self.headers)
        return None


def test(opt):
    handler = StandardHandler
    if opt == "--code429":
        handler = TooManyHandler

    httpd = http.server.HTTPServer(('', 0), handler)

    sa = httpd.socket.getsockname()
    with open('port', 'w') as f:
        f.write(str(sa[1]))

    httpd.serve_forever()


if __name__ == '__main__':
    try:
        opt = sys.argv[1]
    except IndexError:
        opt = False
    else:
        if opt != "--code429":
            logging.error("unknwon opt: %", opt)
            sys.exit(1)
    test(opt)
