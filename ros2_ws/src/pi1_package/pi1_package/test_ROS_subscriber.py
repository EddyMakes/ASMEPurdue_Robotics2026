import paho.mqtt.client as mqtt
import rclpy
from rclpy.node import Node
from std_msgs.msg import String

BROKER_ADDRESS = "localhost"
BROKER_PORT = 1883
MQTT_TOPIC_NAME = "test/number"
ROS_TOPIC_NAME = "topic"


class MqttToRosBridge(Node):
    def __init__(self):
        super().__init__("mqtt_to_ros_bridge")
        self.ros_publisher = self.create_publisher(String, ROS_TOPIC_NAME, 10)

        self.mqtt_client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
        self.mqtt_client.on_connect = self.on_mqtt_connect
        self.mqtt_client.on_message = self.on_mqtt_message

        self.mqtt_client.connect(BROKER_ADDRESS, BROKER_PORT)
        # Runs the MQTT network loop in a background thread so rclpy.spin()
        # can own the main thread.
        self.mqtt_client.loop_start()

    def on_mqtt_connect(self, mqtt_client, user_data, connect_flags, reason_code, properties):
        if reason_code == 0:
            self.get_logger().info(f"Connected to broker, subscribing to {MQTT_TOPIC_NAME}")
            mqtt_client.subscribe(MQTT_TOPIC_NAME)
        else:
            self.get_logger().error(f"MQTT connection failed: {reason_code}")

    def on_mqtt_message(self, mqtt_client, user_data, incoming_message):
        payload_text = incoming_message.payload.decode()
        try:
            received_number = float(payload_text)  # validate that it's actually a number
        except ValueError:
            self.get_logger().warning(
                f"Ignoring message on {incoming_message.topic}: {payload_text!r}"
            )
            return

        ros_message = String()
        ros_message.data = str(received_number)
        self.ros_publisher.publish(ros_message)
        self.get_logger().info(f"Forwarded {received_number} from MQTT to ROS topic '{ROS_TOPIC_NAME}'")

    def shutdown_mqtt(self):
        self.mqtt_client.loop_stop()
        self.mqtt_client.disconnect()


def main(args=None):
    rclpy.init(args=args)
    bridge_node = MqttToRosBridge()
    try:
        rclpy.spin(bridge_node)
    except KeyboardInterrupt:
        pass
    finally:
        bridge_node.shutdown_mqtt()
        bridge_node.destroy_node()
        rclpy.try_shutdown()


if __name__ == "__main__":
    main()