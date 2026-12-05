/// Mirrors `ContactDtos.ContactResponse`.
class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.relationship,
    required this.priority,
    required this.notifyBySms,
    required this.notifyByPush,
    required this.canAcknowledge,
  });

  final String id;
  final String name;
  final String phone;
  final String? email;
  final String? relationship;
  final int priority;
  final bool notifyBySms;
  final bool notifyByPush;
  final bool canAcknowledge;

  factory EmergencyContact.fromJson(Map<String, dynamic> json) => EmergencyContact(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String?,
        relationship: json['relationship'] as String?,
        priority: (json['priority'] as num?)?.toInt() ?? 1,
        notifyBySms: json['notifyBySms'] as bool? ?? true,
        notifyByPush: json['notifyByPush'] as bool? ?? false,
        canAcknowledge: json['canAcknowledge'] as bool? ?? false,
      );

  Map<String, dynamic> toUpsertJson() => {
        'name': name,
        'phone': phone,
        'email': email,
        'relationship': relationship,
        'priority': priority,
        'notifyBySms': notifyBySms,
        'notifyByPush': notifyByPush,
        'canAcknowledge': canAcknowledge,
      };
}

/// Mirrors `ContactDtos.TestResult`. `actualEmergency` is always false —
/// a configuration test never raises a real incident.
class ContactTestResult {
  const ContactTestResult({
    required this.status,
    required this.message,
    required this.actualEmergency,
  });

  final String status;
  final String message;
  final bool actualEmergency;

  factory ContactTestResult.fromJson(Map<String, dynamic> json) => ContactTestResult(
        status: json['status'] as String? ?? 'UNKNOWN',
        message: json['message'] as String? ?? '',
        actualEmergency: json['actualEmergency'] as bool? ?? false,
      );
}
