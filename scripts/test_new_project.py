import contextlib
import importlib.machinery
import importlib.util
import io
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
loader = importlib.machinery.SourceFileLoader("new_project", str(ROOT / "scripts/new-project"))
new_project = importlib.util.module_from_spec(importlib.util.spec_from_loader("new_project", loader))
loader.exec_module(new_project)


class NewProjectTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for folder in ("ansible/roles", "platform", "clusters", "docs"):
            shutil.copytree(ROOT / folder, self.root / folder)

    def content(self):
        return {path: path.read_text() for path in self.root.rglob("*") if path.is_file()}

    def run_command(self, name="test-blog", host="test-blog", repository="someone/blog", check=lambda repository: None):
        domain = new_project.re.search(r"hostname: [^.]+\.(\S+)", (self.root / new_project.TUNNEL).read_text())[1]
        with contextlib.redirect_stdout(io.StringIO()):
            new_project.main([name, f"{host}.{domain}", repository], self.root, check)

    def assert_refused(self, *arguments, **options):
        before = self.content()
        with self.assertRaisesRegex(SystemExit, "Refused"):
            self.run_command(*arguments, **options)
        self.assertEqual(before, self.content())

    def test_declares_the_project_everywhere(self):
        memory, cpu = new_project.totals((self.root / new_project.NAMESPACES).read_text())
        self.run_command()
        files = {str(path.relative_to(self.root)): text for path, text in self.content().items()}
        self.assertIn("  - name: test-blog\n", files[new_project.NAMESPACES])
        self.assertIn(f"{memory + 192}Mi of memory limits, {cpu + 30}m", files[new_project.NAMESPACES])
        self.assertIn(f"| **{memory + 192}** | **{cpu + 30}** |", files[new_project.BUDGET])
        self.assertRegex(files[new_project.ACCESS], r"namespaces: argocd,.*,test-blog\n")
        self.assertEqual(files[new_project.ACCESS].count("namespace: test-blog}"), 2)
        self.assertIn("sourceRepos: [https://github.com/someone/blog.git]", files[new_project.PROJECTS])
        self.assertIn("project: test-blog\n", files["clusters/oracle/apps/test-blog.yaml"])
        self.assertIn("metadata.name: test-blog}", files[new_project.TUNNEL_NETWORK])
        tunnel = files[new_project.TUNNEL]
        self.assertLess(tunnel.index("http://site.test-blog.svc"), tunnel.index("http_status:404"))

    def test_refuses_without_writing(self):
        for name in ("Blog", "-blog", "kube-system", "argocd", "a b", "../x", "demo", "null"):
            with self.subTest(name):
                self.assert_refused(name)
        self.assert_refused(host="demo")
        self.assert_refused(host="two.levels")
        self.assert_refused(repository="https://github.com/someone/blog")

        def private(repository):
            raise new_project.Refused("private")
        self.assert_refused(check=private)

    def test_refuses_the_same_project_twice_and_a_full_server(self):
        self.run_command()
        self.assert_refused()
        room = (new_project.MAX_MEMORY - new_project.totals((self.root / new_project.NAMESPACES).read_text())[0]) // 192
        for i in range(room):
            self.run_command(f"test-{i}", f"test-{i}")
        self.assert_refused("test-last", "test-last")


if __name__ == "__main__":
    unittest.main()
