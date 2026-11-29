import os
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
UNINSTALL = ROOT / "uninstall.sh"

APP_FILES = (
    "usr/sbin/owrt-remote",
    "usr/lib/owrt-remote/wan.sh",
    "usr/lib/owrt-remote/control.sh",
    "usr/lib/owrt-remote/tachyon.sh",
    "usr/lib/owrt-remote/retire-logs.sh",
    "usr/lib/owrt-remote/panel-update.sh",
    "usr/lib/owrt-remote/panel-download.sh",
    "usr/share/owrt-remote/panel-version",
    "etc/init.d/owrt-remote",
    "etc/hotplug.d/iface/99-owrt-remote",
    "www/cgi-bin/owrt-remote",
    "www/luci-static/resources/view/owrt_remote.js",
    "www/luci-static/resources/owrt_remote_effects.js",
    "www/luci-static/resources/owrt_remote_update.js",
    "usr/share/luci/menu.d/luci-app-owrt-remote.json",
    "usr/share/rpcd/acl.d/luci-app-owrt-remote.json",
)


class UninstallTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        for path in APP_FILES:
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("test file\n", encoding="utf-8")
        for path in (
            "etc/config/owrtremote",
            "etc/owrt-remote/web.key",
            "etc/owrt-remote/xray-cache/core.gz",
            "etc/xray/owrt-remote-client.json",
            "tmp/owrt-xray/xray",
            "tmp/owrt-remote-control/output",
            "tmp/owrt-remote-panel-update/state",
        ):
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("test state\n", encoding="utf-8")

    def run_uninstall(self, purge):
        env = os.environ.copy()
        env.update(ROOT=str(self.root), PURGE="1" if purge else "0")
        return subprocess.run(
            ["sh", str(UNINSTALL)],
            check=True,
            capture_output=True,
            text=True,
            env=env,
        )

    def test_removes_client_files_and_temporary_xray_but_keeps_configuration(self):
        self.run_uninstall(purge=False)
        for path in APP_FILES:
            self.assertFalse((self.root / path).exists(), path)
        for path in ("tmp/owrt-xray", "tmp/owrt-remote-control", "tmp/owrt-remote-panel-update"):
            self.assertFalse((self.root / path).exists(), path)
        for path in (
            "etc/config/owrtremote",
            "etc/owrt-remote/web.key",
            "etc/owrt-remote/xray-cache/core.gz",
            "etc/xray/owrt-remote-client.json",
        ):
            self.assertTrue((self.root / path).exists(), path)

    def test_purge_removes_client_configuration_and_xray_cache(self):
        self.run_uninstall(purge=True)
        for path in (
            "etc/config/owrtremote",
            "etc/owrt-remote",
            "etc/xray/owrt-remote-client.json",
            "tmp/owrt-xray",
        ):
            self.assertFalse((self.root / path).exists(), path)


if __name__ == "__main__":
    unittest.main()
