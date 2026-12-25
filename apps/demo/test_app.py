import threading
import unittest
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer

import app


class DemoTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), app.Handler)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def request(self, path, method="GET"):
        connection = HTTPConnection(*self.server.server_address, timeout=5)
        self.addCleanup(connection.close)
        connection.request(method, path)
        response = connection.getresponse()
        return response, response.read().decode()

    def test_page_shows_version_and_commit(self):
        response, body = self.request("/")
        self.assertEqual(response.status, 200)
        self.assertIn(app.VERSION, body)
        self.assertIn(app.COMMIT, body)
        self.assertIn("default-src 'none'", response.headers["Content-Security-Policy"])

    def test_proof(self):
        self.fail('made-up failure: nothing must be deployed')

    def test_health(self):
        response, body = self.request("/healthz")
        self.assertEqual((response.status, body), (200, "ok\n"))

    def test_other_paths_are_not_found(self):
        for path in ("/nope", "/../app.py", "/.env"):
            self.assertEqual(self.request(path)[0].status, 404, path)

    def test_head_has_no_body(self):
        response, body = self.request("/", "HEAD")
        self.assertEqual((response.status, body), (200, ""))


if __name__ == "__main__":
    unittest.main()
