enum MemberRole {
  owner('Owner', 'Full access, billing and members'),
  manager('Manager', 'Runs operations, edits everything except billing'),
  accountant('Accountant', 'Finance, inventory and reports'),
  supervisor('Supervisor', 'Activities, workers and fields'),
  viewer('Viewer', 'Read-only access to dashboards');

  const MemberRole(this.label, this.description);
  final String label;
  final String description;
}

class FarmMember {
  const FarmMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.lastActive,
    this.phone,
    this.invited = false,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;
  final MemberRole role;
  final String lastActive;
  final bool invited;

  FarmMember copyWith({MemberRole? role}) => FarmMember(
    id: id,
    name: name,
    email: email,
    phone: phone,
    role: role ?? this.role,
    lastActive: lastActive,
    invited: invited,
  );
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.monthly,
    required this.tagline,
    required this.features,
    this.highlighted = false,
  });

  final String id;
  final String name;

  /// PKR per month; 0 for free.
  final int monthly;
  final String tagline;
  final List<String> features;
  final bool highlighted;
}
