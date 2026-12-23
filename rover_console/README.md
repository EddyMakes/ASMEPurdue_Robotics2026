# Rover Console 2.0

Rover Console connects to an ESP32-C3 over USB for manual drive and CAN diagnostics. The 3D view shows the team's six-wheel rocker-bogie rover with its front arm. The six route previews run entirely in simulation.

[Download for Windows x64](https://github.com/EddyMakes/ASMEPurdue_Robotics2026/releases/download/rover-console-v2.0.0/Rover-Console-2.0.0-Windows-x64.zip) · [Download for Apple Silicon Macs](https://github.com/EddyMakes/ASMEPurdue_Robotics2026/releases/download/rover-console-v2.0.0/Rover-Console-2.0.0-macOS-arm64.zip) · [Release notes and checksums](https://github.com/EddyMakes/ASMEPurdue_Robotics2026/releases/tag/rover-console-v2.0.0)

![The 3D route planner with an adjustable camera and preview timeline](preview.png)

## Try the app without a rover

Both downloads include Godot, Python and the USB bridge.

- **Windows 10 or 11, Intel or AMD x64** — Right-click the ZIP, choose **Extract All**, open the extracted folder and double-click **Rover Console.exe**. Keep the `.pck` file and `usb` folder beside the executable. This build is unsigned.
- **Apple Silicon Mac** — Unzip and drag **Rover Console.app** to Applications. The build has an ad hoc signature and has not been notarized by Apple. If macOS blocks it, review [Apple’s guidance for downloaded apps](https://support.apple.com/en-us/102445) or run from source below.

Choose **Open demo mode** for simulated manual controls. Select motors, choose **Arm drive**, then hold WASD, an arrow key or an on-screen direction. Release to stop. **Esc** or **Stop all** also disarms drive.

Choose **Autonomous** to preview a route. Pick a maneuver, then play, pause or drag the timeline. Drag the view to orbit, scroll to zoom or select **Follow** or **Top**. The distance and heading are simulated. Previews send no drive commands.

## Connect hardware

The matching [PlatformIO firmware](firmware/) targets an ESP32-C3 with USB serial at 115200 baud, CAN TX on GPIO 4, RX on GPIO 5 and SPARK MAX controller IDs 11–16 at 1 Mbit/s. The app expects the `ROVER 1` serial protocol. The older Xbox firmware needs a different controller application.

**Hardware testing is pending.** Confirm the hardware mapping with the team before using live drive. Start with the rover supported, the wheels clear and the physical stop accessible. Closing a serial monitor frees the port for Rover Console.

- In **Connect**, refresh the port list, select the ESP32 and choose **Connect ESP32**. On Windows, look for the COM port that appears after plugging in the board. If it is missing, check Device Manager and the USB data cable.
- In **Drive**, select a single motor showing **SEEN**. Set a low output limit, arm and briefly hold **Jog** to identify it. Set its wheel group and reverse direction if needed. Changing a motor setting disarms drive. Repeat for each motor. Steering requires selected motors assigned to both sides. Output is the requested command, not measured speed.
- In **Diagnostics**, check link status, CAN state, recent motor feedback, transmit failures, bus errors and the current transmit error counter. **Warnings only** filters the log. Clearing the log leaves device counters intact.

## Build or edit on Windows

From the `rover_console` directory, run `python packaging/build-windows.py` with Python 3.11 or later. The script downloads and checks the pinned Godot editor, templates, embedded Python runtime and pySerial wheel. It exports the app, unzips it and runs offline tests, including a COM port scan. The ZIP and its checksum appear in `dist/`. The Windows workflow on the `rover-console` branch runs the same build.

For live editing, install Godot 4.7.2, then run these commands in PowerShell and import `project/project.godot` in the editor that opens.

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r project/requirements.txt
$env:ROVER_PYTHON = (Resolve-Path .\.venv\Scripts\python.exe).Path
& "C:\path\to\Godot.exe" --editor --path project
```

## Run from source on macOS

Open a terminal in `rover_console`. The project was tested with Godot 4.7.2 and Python 3.14.

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r project/requirements.txt
export GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path project --editor --import
"$GODOT" --path project
```

Adjust `GODOT` if the editor is installed elsewhere. The helper uses `python3` on the current PATH or an explicit `ROVER_PYTHON` executable. To edit in Godot, import [project.godot](project/project.godot). The maneuver menu reads `plan_requests` in [console.gd](project/console.gd). The runtime model is [rover.glb](project/assets/rover.glb). Geometry, arm placement and wire routing are visual estimates for preview use.

## Test and build on macOS

From the same activated environment, run the offline test. It checks demo controls, disarming, all six routes, wheel rotation, cameras, log filtering and simulated CAN faults.

```sh
"$GODOT" --headless --path project --script "$PWD/tests/verify.gd"
python tests/test_usb_bridge.py
```

For the Apple Silicon bundle, use the universal Godot editor, Apple command line tools and an arm64 Python installation. The script creates an ad hoc signed zip and SHA-256 checksum in `dist/`.

```sh
python -m pip install -r packaging/requirements.txt
./packaging/build-macos.sh
```

Godot, Python, pySerial and PyInstaller notices ship in the app's Resources folder.
