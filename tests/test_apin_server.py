import tempfile
import unittest
from pathlib import Path

from apin_server import VirtualOS


class VirtualOSTest(unittest.TestCase):
    def setUp(self):
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.state_file = Path(self.temporary_directory.name) / "state.json"
        self.machine = VirtualOS(self.state_file)

    def tearDown(self):
        self.temporary_directory.cleanup()

    def test_filesystem_commands_and_path_traversal_stay_in_virtual_root(self):
        self.assertEqual(self.machine.run("mkdir -p projects/demo"), "")
        self.assertEqual(self.machine.run("cd projects/demo"), "")
        self.assertEqual(self.machine.run("touch notes.txt"), "")
        self.assertEqual(self.machine.run("pwd"), "/home/ubuntu/projects/demo")
        self.assertEqual(self.machine.path("../../../../etc/passwd"), "/etc/passwd")
        self.assertEqual(self.machine.run("rm -rf /"), "apin-server: refusing to remove '/'")
        self.assertIn("/home/ubuntu/projects/demo", self.machine.state["dirs"])

    def test_packages_and_services_persist(self):
        self.assertEqual(self.machine.run("sudo apt install nginx"), "Setting up nginx ...")
        self.assertIn("nginx", self.machine.state["packages"])
        self.assertTrue(self.machine.state["services"]["nginx.service"])
        self.assertIn("active (running)", self.machine.run("systemctl status nginx"))
        self.machine.save()

        restored = VirtualOS(self.state_file)
        self.assertIn("nginx", restored.state["packages"])
        self.assertTrue(restored.state["services"]["nginx.service"])

    def test_unknown_commands_do_not_execute_on_host(self):
        self.assertEqual(self.machine.run("echo hello"), "hello")
        self.assertEqual(self.machine.run("reboot"), "apin-server: reboot: command not found")


if __name__ == "__main__":
    unittest.main()
