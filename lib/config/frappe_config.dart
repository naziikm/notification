class FrappeConfig {
  /// ERPNext/Frappe site URL (no trailing slash).
  static const String baseUrl = 'http://3.81.88.84';

  /// Employees on this site (Employee.name → MQTT topic user/{id}):
  /// - naziya  → HR-EMP-00001 → user/HR-EMP-00001
  /// - areeb   → HR-EMP-00002 → user/HR-EMP-00002
}

/// Known employees for testing / send-notification UI.
class EmployeeIds {
  static const naziya = 'HR-EMP-00001';
  static const areeb = 'HR-EMP-00002';
}
