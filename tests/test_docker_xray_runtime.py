import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
STATE = tempfile.TemporaryDirectory(prefix="owrt-docker-xray-")
spec = importlib.util.spec_from_file_location("docker_runtime_hub", ROOT / "vps/owrt-remote-hub.py")
hub = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = hub
with mock.patch.dict(os.environ, {"OWRT_REMOTE_STATE_DIR": STATE.name}):
    spec.loader.exec_module(hub)


class DockerXrayRuntimeTests(unittest.TestCase):
    def test_restart_uses_configured_container_command(self):
        completed = subprocess.CompletedProcess(args=[], returncode=0, stdout="", stderr="")
        with mock.patch.dict(os.environ, {
                "OWRT_REMOTE_XRAY_RESTART_COMMAND": "/usr/local/bin/owrt-xray-control restart"}):
            with mock.patch.object(hub.subprocess, "run", return_value=completed) as run:
                self.assertEqual(hub.restart_vps_xray(), {"service": "owrt-remote-xray"})
        self.assertEqual(run.call_args.args[0], ["/usr/local/bin/owrt-xray-control", "restart"])
        self.assertEqual(run.call_args.kwargs["timeout"], 20)

    def test_restart_keeps_systemd_default_for_vps_installs(self):
        completed = subprocess.CompletedProcess(args=[], returncode=0, stdout="", stderr="")
        with mock.patch.dict(os.environ, {}, clear=False):
            os.environ.pop("OWRT_REMOTE_XRAY_RESTART_COMMAND", None)
            with mock.patch.object(hub.subprocess, "run", return_value=completed) as run:
                hub.restart_vps_xray()
        self.assertEqual(run.call_args.args[0], ["systemctl", "restart", "owrt-remote-xray"])

    def test_reload_writes_config_before_restarting_container_xray(self):
        completed = subprocess.CompletedProcess(args=[], returncode=0, stdout="", stderr="")
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / "xray.json"
            db = Path(directory) / "hub.db"
            with mock.patch.dict(os.environ, {
                    "OWRT_REMOTE_XRAY_CONFIG": str(config),
                    "OWRT_REMOTE_XRAY_RESTART_COMMAND": "/usr/local/bin/owrt-xray-control restart"}):
                with mock.patch.object(hub.subprocess, "run", return_value=completed) as run:
                    result = hub.reload_vps_xray(str(db))
            self.assertEqual(result["config"], str(config))
            self.assertEqual(run.call_args.args[0], ["/usr/local/bin/owrt-xray-control", "restart"])
            self.assertEqual(json.loads(config.read_text())["inbounds"][0]["port"], 8443)


if __name__ == "__main__":
    unittest.main()
