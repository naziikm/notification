class UserSession {
  const UserSession({
    required this.username,
    required this.employeeId,
    required this.employeeName,
    required this.siteUrl,
  });

  final String username;
  final String employeeId;
  final String employeeName;
  final String siteUrl;

  Map<String, dynamic> toJson() => {
        'username': username,
        'employee_id': employeeId,
        'employee_name': employeeName,
        'site_url': siteUrl,
      };

  factory UserSession.fromJson(Map<String, dynamic> json) => UserSession(
        username: json['username'] as String,
        employeeId: json['employee_id'] as String,
        employeeName: json['employee_name'] as String? ?? '',
        siteUrl: json['site_url'] as String,
      );
}
