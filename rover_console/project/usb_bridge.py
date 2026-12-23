"""Translate the local Godot pipe protocol into ESP32 USB serial commands."""

import json
import os
import re
import time
from queue import Empty, Queue
from threading import Thread

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    serial = None


def emit(event_type, **values):
    print(json.dumps({"type": event_type, **values}, separators=(",", ":")), flush=True)


def visible_ports():
    if serial is None:
        return []
    return [
        {"device": port.device, "description": port.description or "Serial connection"}
        for port in sorted(list_ports.comports(), key=lambda port: port.device)
        if port.vid is not None or "usb" in port.device.lower() or port.device.startswith("COM")
    ]


class USBBridge:
    def __init__(self):
        self.port = None
        self.state = "offline"
        self.buffer = bytearray()
        self.reply_deadline = 0.0
        self.next_probe = 0.0

    def link(self, state, message):
        self.state = state
        emit("link", state=state, message=message)

    def disconnect(self):
        port, self.port = self.port, None
        if port is not None:
            try:
                if self.state == "ready":
                    port.write(b"STOP\n")
            except (serial.SerialException, OSError):
                pass
            finally:
                try:
                    port.close()
                except (serial.SerialException, OSError):
                    pass
        self.buffer.clear()
        self.state = "offline"

    def connect(self, device):
        self.disconnect()
        if serial is None:
            self.link("offline", "Install pyserial in the Python used by Rover Console.")
            return
        if device not in {port["device"] for port in visible_ports()}:
            self.link("offline", "The selected USB port is unavailable. Refresh the list.")
            return
        self.port = serial.Serial(device, 115200, timeout=0, write_timeout=0.06, exclusive=True)
        self.port.reset_input_buffer()
        self.next_probe = 0.0
        self.reply_deadline = time.monotonic() + 6
        self.link("probe", "Waiting for an ESP32 firmware reply…")

    def write(self, data):
        if self.port.write(data) != len(data):
            raise serial.SerialTimeoutException("Incomplete USB write")

    def act(self, event):
        kind = event.get("type")
        if kind == "list":
            emit("ports", ports=visible_ports())
        elif kind == "disconnect":
            self.disconnect()
            self.link("offline", "USB disconnected.")
        elif kind == "connect":
            self.connect(event.get("port"))
        elif self.state == "ready" and kind == "stop":
            self.write(b"STOP\n")
        elif self.state == "ready" and kind == "drive":
            values = event.get("values")
            if isinstance(values, list) and len(values) == 6 and all(
                type(value) is int and -20 <= value <= 20 for value in values
            ):
                self.write(("DRIVE " + " ".join(map(str, values)) + "\n").encode("ascii"))

    def reply(self, line, now):
        if line == "ROVER 1":
            if self.state != "ready":
                self.write(b"STOP\n")
                self.link("ready", "Rover firmware detected over USB.")
            self.reply_deadline = now + 2.2
        elif line == "XBOX_READY timeout=500":
            if self.state != "legacy":
                self.link("legacy", "Legacy Robot firmware detected. Flash Rover firmware to drive.")
            self.reply_deadline = now + 2.2
        elif self.state == "ready" and (parts := re.fullmatch(
            r"CAN (running|stopped|init_failed|bus_off|recovering) (\d+) (\d+) (\d+) (\d+)", line
        )):
            state, failed, errors, tec, mask = parts.groups()
            self.reply_deadline = now + 2.2
            emit("can", state=state, failed=int(failed), errors=int(errors), tec=int(tec), mask=int(mask))
        elif line.startswith("EVENT "):
            emit("log", level="warn", message=line[6:])
        elif line:
            emit("log", level="info", message=line[:180])

    def poll(self):
        if self.port is None:
            return
        now = time.monotonic()
        self.buffer.extend(self.port.read(min(self.port.in_waiting, 4096)))
        while (newline := self.buffer.find(b"\n")) >= 0:
            line = bytes(self.buffer[:newline]).decode("utf-8", errors="replace").strip()
            del self.buffer[:newline + 1]
            self.reply(line, now)
        if len(self.buffer) > 2048:
            self.buffer.clear()

        if now >= self.reply_deadline:
            self.disconnect()
            self.link("offline", "ESP32 stopped responding. Check the USB cable and firmware.")
        elif self.state != "ready" and now >= self.next_probe:
            self.write(b"?\n")
            self.next_probe = now + (0.75 if self.state == "legacy" else 0.35)


def read_commands(inbox):
    """Read the anonymous pipe on Windows and POSIX without blocking serial polling."""
    while True:
        try:
            chunk = os.read(0, 4096)
        except OSError:
            chunk = b""
        inbox.put(chunk)
        if not chunk:
            return


def run():
    bridge = USBBridge()
    data = bytearray()
    # Only the main thread accesses the serial port. Bound pending input if USB stalls.
    inbox = Queue(maxsize=1)
    Thread(target=read_commands, args=(inbox,), daemon=True).start()
    emit("bridge", available=serial is not None)
    io_errors = (OSError, serial.SerialException) if serial is not None else (OSError,)
    try:
        while True:
            try:
                try:
                    chunk = inbox.get(timeout=0.015)
                except Empty:
                    chunk = None
                if chunk == b"":
                    return
                if chunk:
                    data.extend(chunk)
                    if len(data) > 8192:
                        return
                    while (newline := data.find(b"\n")) >= 0:
                        line = bytes(data[:newline])
                        del data[:newline + 1]
                        try:
                            event = json.loads(line)
                        except (ValueError, UnicodeError):
                            emit("log", level="warn", message="Malformed USB command ignored.")
                            continue
                        if not isinstance(event, dict):
                            continue
                        if event.get("type") == "quit":
                            return
                        bridge.act(event)
                bridge.poll()
            except (ValueError, UnicodeError):
                emit("log", level="warn", message="Malformed message ignored by USB bridge.")
            except io_errors as error:
                bridge.disconnect()
                bridge.link("offline", f"USB connection failed: {error}")
    except BrokenPipeError:
        pass
    finally:
        bridge.disconnect()


if __name__ == "__main__":
    run()
