class MqttConfig {
  /// Local MQTT broker — phone must be on the same Wi‑Fi/LAN.
  /// ERPNext is at http://3.81.88.84 but MQTT runs on this LAN machine.
  static const String brokerHost = '192.168.220.60';
  static const int brokerPort = 1883;

  /// Per-user topic: user/HR-EMP-00001, user/HR-EMP-00002, etc.
  static String userTopic(String employeeId) => 'user/$employeeId';
}
