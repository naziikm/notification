class MqttConfig {
  static const String brokerHost = '192.168.220.60';
  static const int brokerPort = 1883;

  /// Per-user topic: user/HR-EMP-00001, user/HR-EMP-00002, etc.
  static String userTopic(String employeeId) => 'user/$employeeId';
}
