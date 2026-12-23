"""Exercise the pipe and a simulated COM port. Never open a real device."""
import json
from pathlib import Path
import subprocess
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, call, patch

# The embedded interpreter runs the copy shipped in the extracted USB directory.
helper_dir = Path(sys.executable).parent
if not (helper_dir / "usb_bridge.py").exists():
    helper_dir = Path(__file__).resolve().parents[1] / "project"
sys.path.insert(0, str(helper_dir))
import usb_bridge as usb


class BridgeTests(unittest.TestCase):
    def pipe(self, stream):
        result = subprocess.run([sys.executable, "-B", "-u", helper_dir / "usb_bridge.py"],
                                input=stream, capture_output=True, timeout=12)
        self.assertEqual(result.returncode, 0, result.stderr)
        events = [json.loads(line) for line in result.stdout.splitlines()]
        self.assertEqual(events[0], {"type": "bridge", "available": True})
        return events

    def test_real_pipe_list_quit(self):
        events = self.pipe(b'{"type":"list"}\r\n{"type":"quit"}\n')
        self.assertEqual(events[1]["type"], "ports")
        self.assertIsInstance(events[1]["ports"], list)

    def test_pipe_eof_and_malformed_command(self):
        events = self.pipe(b'bad\n{"type":"list"}\n')
        self.assertEqual([e["type"] for e in events], ["bridge", "log", "ports"])

    @patch.object(usb, "emit")
    @patch.object(usb.serial, "Serial")
    @patch.object(usb.list_ports, "comports")
    def test_mock_com_port(self, ports, open_port, emit):
        ports.return_value = [SimpleNamespace(device="COM14", description="ESP32", vid=None)]
        port = open_port.return_value
        port.write.side_effect = len
        bridge = usb.USBBridge()
        bridge.connect("COM14")
        open_port.assert_called_once_with("COM14", 115200, timeout=0, write_timeout=0.06, exclusive=True)
        drive = {"type": "drive", "values": [1, -2, 3, -4, 5, -6]}
        bridge.act(drive)
        port.write.assert_not_called()
        port.in_waiting = 32
        port.read.side_effect = [b"ROV", b"ER 1\r\nCAN running 0 3 2 63\r\n"]
        bridge.poll()
        bridge.poll()
        self.assertEqual(bridge.state, "ready")
        emit.assert_any_call("can", state="running", failed=0, errors=3, tec=2, mask=63)
        self.assertEqual(port.write.call_args_list, [call(b"?\n"), call(b"STOP\n")])
        bridge.act({"type": "drive", "values": [21] * 6})
        bridge.act({"type": "drive", "values": [True] * 6})
        bridge.act({"type": "drive", "values": [0] * 5})
        bridge.act(drive)
        bridge.act({"type": "stop"})
        bridge.disconnect()
        self.assertEqual(port.write.call_args_list[2:],
                         [call(b"DRIVE 1 -2 3 -4 5 -6\n"), call(b"STOP\n"), call(b"STOP\n")])
        port.close.assert_called_once()

    def test_timeout_stops_ready_device(self):
        bridge = usb.USBBridge()
        port = bridge.port = Mock(in_waiting=0)
        port.read.return_value = b""
        bridge.state = "ready"
        bridge.reply_deadline = 0
        with patch.object(usb, "emit"):
            bridge.poll()
        self.assertEqual(bridge.state, "offline")
        port.write.assert_called_once_with(b"STOP\n")
        port.close.assert_called_once()


if __name__ == "__main__":
    unittest.main(verbosity=2)
