Rover Console 2.0.0  |  Windows x64

Use Extract All on the ZIP. Open the resulting Rover Console folder and
double-click Rover Console.exe. Keep its .pck file and usb folder beside it.
To launch from the desktop, make a shortcut to the executable.

Godot, Python and pySerial are included. This build is unsigned.

Try it offline
Choose Open demo mode. Use the Drive tab for simulated manual controls or
Autonomous for six 3D previews. These previews send no drive commands.

Connect to the rover
Use a USB data cable and close any serial monitor using the ESP32. In Connect,
refresh the list, select the COM port that appears and choose Connect ESP32.
If the port is missing, check Windows Device Manager and the board's USB driver.

Live hardware verification is pending. Confirm the firmware, wiring, controller
IDs and physical stop with the team before attempting motion. Begin with the
wheels clear, a low output limit and a single motor selected.

Setup, firmware and source
https://github.com/EddyMakes/ASMEPurdue_Robotics2026/tree/rover-console/rover_console
