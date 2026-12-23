#include <Arduino.h>
#include "driver/twai.h"

namespace {

constexpr gpio_num_t CAN_TX_PIN = GPIO_NUM_4;
constexpr gpio_num_t CAN_RX_PIN = GPIO_NUM_5;
constexpr uint8_t FIRST_CAN_ID = 11;
constexpr uint8_t MOTOR_COUNT = 6;
constexpr int MAX_OUTPUT_PERCENT = 20;
constexpr uint32_t COMMAND_TIMEOUT_MS = 500;
constexpr uint32_t MOTOR_STATUS_TIMEOUT_MS = 1500;

int motorOutput[MOTOR_COUNT] = {};
uint32_t motorSeenAt[MOTOR_COUNT] = {};
uint32_t lastCommand = 0;
uint8_t heardMask = 0;
bool motionRequested = false;
bool canInstalled = false;
// A new connection sends STOP before the board can accept nonzero output.
bool faultLatched = true;

bool sendFrame(uint32_t id, const uint8_t (&data)[8]) {
    twai_message_t frame = {};
    frame.identifier = id;
    frame.extd = 1;
    frame.ss = 1;
    frame.data_length_code = sizeof(data);
    memcpy(frame.data, data, sizeof(data));
    return twai_transmit(&frame, 0) == ESP_OK;
}

bool sendMotor(uint8_t index) {
    // SPARK MAX duty-cycle command used by the existing Robot firmware.
    uint8_t data[8] = {0, 0, 0, 0, 0, 0, 0x80, 0xFD};
    const float output = motorOutput[index] / 100.0f;
    memcpy(data, &output, sizeof(output));
    return sendFrame(0x02050080 | (FIRST_CAN_ID + index), data);
}

bool sendHeartbeat() {
    // Send the existing SPARK enable heartbeat on the dedicated robot bus.
    constexpr uint8_t data[8] = {255, 255, 255, 255, 255, 255, 255, 255};
    return sendFrame(0x02052C80, data);
}

void stopMotion() {
    memset(motorOutput, 0, sizeof(motorOutput));
    motionRequested = false;
}

twai_status_info_t canStatus() {
    twai_status_info_t status = {};
    status.state = TWAI_STATE_STOPPED;
    if (canInstalled) {
        twai_get_status_info(&status);
    }
    return status;
}

uint8_t onlineMask(uint32_t now) {
    uint8_t mask = 0;
    for (uint8_t i = 0; i < MOTOR_COUNT; ++i) {
        if ((heardMask & (1U << i)) && now - motorSeenAt[i] < MOTOR_STATUS_TIMEOUT_MS) {
            mask |= 1U << i;
        }
    }
    return mask;
}

bool canDrive(const twai_status_info_t &status, uint8_t requested, uint32_t now) {
    return status.state == TWAI_STATE_RUNNING && status.tx_error_counter < 96 &&
           (onlineMask(now) & requested) == requested;
}

const char *stateName(twai_state_t state) {
    if (!canInstalled) return "init_failed";
    switch (state) {
        case TWAI_STATE_RUNNING: return "running";
        case TWAI_STATE_BUS_OFF: return "bus_off";
        case TWAI_STATE_RECOVERING: return "recovering";
        default: return "stopped";
    }
}

void reportStatus(uint32_t now) {
    const auto status = canStatus();
    Serial.printf("CAN %s %lu %lu %lu %u\n", stateName(status.state),
                  static_cast<unsigned long>(status.tx_failed_count),
                  static_cast<unsigned long>(status.bus_error_count),
                  static_cast<unsigned long>(status.tx_error_counter),
                  static_cast<unsigned>(onlineMask(now)));
}

void receiveCAN(uint32_t now) {
    twai_message_t frame;
    for (int i = 0; i < 16 && twai_receive(&frame, 0) == ESP_OK; ++i) {
        const uint32_t id = frame.identifier & 0x3f;
        // FRC extended frame, REV manufacturer and motor-controller device type.
        if (frame.extd && (frame.identifier & 0x1fff0000) == 0x02050000 &&
            id >= FIRST_CAN_ID && id < FIRST_CAN_ID + MOTOR_COUNT) {
            const uint8_t index = id - FIRST_CAN_ID;
            heardMask |= 1U << index;
            motorSeenAt[index] = now;
        }
    }
}

uint8_t activeMotors(const int (&outputs)[MOTOR_COUNT]) {
    uint8_t mask = 0;
    for (uint8_t i = 0; i < MOTOR_COUNT; ++i) {
        if (outputs[i]) mask |= 1U << i;
    }
    return mask;
}

void handleCommand(const char *line) {
    if (!strcmp(line, "?")) {
        Serial.println("ROVER 1");
        reportStatus(millis());
        return;
    }
    if (!strcmp(line, "STOP")) {
        stopMotion();
        faultLatched = false;
        return;
    }
    if (strncmp(line, "DRIVE ", 6) != 0) return;

    int outputs[MOTOR_COUNT] = {};
    const char *field = line + 6;
    for (uint8_t i = 0; i < MOTOR_COUNT; ++i) {
        char *end = nullptr;
        const long value = strtol(field, &end, 10);
        const char delimiter = (i + 1 == MOTOR_COUNT) ? '\0' : ' ';
        if (end == field || *end != delimiter ||
            value < -MAX_OUTPUT_PERCENT || value > MAX_OUTPUT_PERCENT) {
            return;
        }
        outputs[i] = static_cast<int>(value);
        field = end + 1;
    }

    const uint32_t now = millis();
    const uint8_t mask = activeMotors(outputs);
    if (mask && faultLatched) {
        Serial.println("EVENT Drive stopped. Disarm and arm the drive again.");
        return;
    }
    if (mask && !canDrive(canStatus(), mask, now)) {
        stopMotion();
        faultLatched = true;
        Serial.println("EVENT Drive stopped because CAN feedback was lost.");
        return;
    }
    memcpy(motorOutput, outputs, sizeof(motorOutput));
    lastCommand = now;
    motionRequested = mask != 0;
}

void receiveSerial() {
    static char line[64];
    static size_t used = 0;
    static bool overflow = false;
    for (int i = 0; i < 128 && Serial.available(); ++i) {
        const char byte = Serial.read();
        if (byte == '\n' || byte == '\r') {
            if (used && !overflow) {
                line[used] = '\0';
                handleCommand(line);
            }
            used = 0;
            overflow = false;
        } else if (used < sizeof(line) - 1) {
            line[used++] = byte;
        } else {
            overflow = true;
        }
    }
}

}  // namespace

void setup() {
    Serial.begin(115200);
    Serial.setTxTimeoutMs(5);
    twai_general_config_t config = TWAI_GENERAL_CONFIG_DEFAULT(CAN_TX_PIN, CAN_RX_PIN, TWAI_MODE_NORMAL);
    config.tx_queue_len = 0;
    config.rx_queue_len = 24;
    const twai_timing_config_t timing = TWAI_TIMING_CONFIG_1MBITS();
    const twai_filter_config_t filter = TWAI_FILTER_CONFIG_ACCEPT_ALL();
    if (twai_driver_install(&config, &timing, &filter) == ESP_OK) {
        canInstalled = twai_start() == ESP_OK;
        if (!canInstalled) twai_driver_uninstall();
    }
}

void loop() {
    const uint32_t now = millis();
    if (canInstalled) receiveCAN(now);
    receiveSerial();

    // Read time after serial processing, which can accept and timestamp a new command.
    const uint32_t current = millis();
    if (motionRequested && current - lastCommand >= COMMAND_TIMEOUT_MS) {
        stopMotion();
        faultLatched = true;
        Serial.println("EVENT Drive stopped by the 500 ms command watchdog.");
    }
    if (motionRequested && !canDrive(canStatus(), activeMotors(motorOutput), current)) {
        stopMotion();
        faultLatched = true;
        Serial.println("EVENT Drive stopped because CAN feedback was lost.");
    }

    static uint32_t nextReportAt = 0;
    static uint32_t lastHeartbeat = 0;
    static uint32_t lastFrame = 0;
    static uint8_t nextMotor = 0;
    if (canInstalled) {
        if (motionRequested && current - lastHeartbeat >= 20 && sendHeartbeat()) {
            lastHeartbeat = current;
        } else if (current - lastFrame >= 2 && sendMotor(nextMotor)) {
            lastFrame = current;
            nextMotor = (nextMotor + 1) % MOTOR_COUNT;
        }
    }
    if (static_cast<int32_t>(current - nextReportAt) >= 0) {
        reportStatus(current);
        nextReportAt = current + 400;
    }
    delay(1);
}
