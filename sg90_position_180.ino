#include <ESP32Servo.h>

Servo servo;
const int servoPin = 4;
const int joystickY = 1;
const int minPulseUs = 500;
const int maxPulseUs = 2500;
const int deadband = 40;       // ADC counts on a 0-1023 scale
const int maxSpeed = 300;      // Commanded degrees per second
const int direction = 1;       // Set to -1 to reverse up/down
const int updateMs = 15;

int center;
float angle = 90;

void setup() {
  analogReadResolution(10);    // Same 0-1023 scale as the example
  int sum = 0;
  for (int i = 0; i < 32; i++) {
    sum += analogRead(joystickY);
    delay(5);
  }
  center = sum / 32;

  servo.setPeriodHertz(50);
  servo.attach(servoPin, minPulseUs, maxPulseUs);
  servo.write(90);
}

void loop() {
  int y = analogRead(joystickY);
  int speed = 0;
  if (y > center + deadband) {
    speed = map(y, center + deadband, 1023, 0, maxSpeed);
  } else if (y < center - deadband) {
    speed = map(y, center - deadband, 0, 0, -maxSpeed);
  }

  angle += direction * speed * (updateMs / 1000.0f);
  angle = constrain(angle, 0.0f, 180.0f);
  servo.write(round(angle));
  delay(updateMs);
}
