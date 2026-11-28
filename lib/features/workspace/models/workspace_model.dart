enum WorkspaceRole {
  owner,
  admin,
  agent;

  String get displayName {
    switch (this) {
      case WorkspaceRole.owner:
        return 'Owner';
      case WorkspaceRole.admin:
        return 'Admin';
      case WorkspaceRole.agent:
        return 'Agent';
    }
  }

  static WorkspaceRole fromString(String? role) {
    switch (role?.toLowerCase()) {
      case 'owner':
        return WorkspaceRole.owner;
      case 'admin':
        return WorkspaceRole.admin;
      default:
        return WorkspaceRole.agent;
    }
  }
}

class WorkspaceMember {
  final String userId;
  final String email;
  final String name;
  final WorkspaceRole role;
  final String? assignedNumber;
  final String? assignedCountryCode;
  final double monthlyLimitUsd;
  final double spentThisMonthUsd;
  final String status; // 'active', 'invited', 'suspended'
  final DateTime joinedAt;

  const WorkspaceMember({
    required this.userId,
    required this.email,
    required this.name,
    this.role = WorkspaceRole.agent,
    this.assignedNumber,
    this.assignedCountryCode,
    this.monthlyLimitUsd = 100.0,
    this.spentThisMonthUsd = 0.0,
    this.status = 'active',
    required this.joinedAt,
  });

  bool get canSpendMore => (monthlyLimitUsd - spentThisMonthUsd) > 0;
  double get remainingBudget => (monthlyLimitUsd - spentThisMonthUsd).clamp(0.0, double.infinity);

  WorkspaceMember copyWith({
    String? userId,
    String? email,
    String? name,
    WorkspaceRole? role,
    String? assignedNumber,
    String? assignedCountryCode,
    double? monthlyLimitUsd,
    double? spentThisMonthUsd,
    String? status,
    DateTime? joinedAt,
  }) {
    return WorkspaceMember(
      userId: userId ?? this.userId,
      email: email ?? this.email,
      name: name ?? this.name,
      role: role ?? this.role,
      assignedNumber: assignedNumber ?? this.assignedNumber,
      assignedCountryCode: assignedCountryCode ?? this.assignedCountryCode,
      monthlyLimitUsd: monthlyLimitUsd ?? this.monthlyLimitUsd,
      spentThisMonthUsd: spentThisMonthUsd ?? this.spentThisMonthUsd,
      status: status ?? this.status,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  factory WorkspaceMember.fromMap(Map<String, dynamic> map) {
    return WorkspaceMember(
      userId: map['userId'] as String? ?? '',
      email: map['email'] as String? ?? '',
      name: map['name'] as String? ?? 'Team Member',
      role: WorkspaceRole.fromString(map['role'] as String?),
      assignedNumber: map['assignedNumber'] as String?,
      assignedCountryCode: map['assignedCountryCode'] as String?,
      monthlyLimitUsd: (map['monthlyLimitUsd'] as num?)?.toDouble() ?? 100.0,
      spentThisMonthUsd: (map['spentThisMonthUsd'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] as String? ?? 'active',
      joinedAt: map['joinedAt'] != null
          ? DateTime.tryParse(map['joinedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'email': email,
      'name': name,
      'role': role.name,
      'assignedNumber': assignedNumber,
      'assignedCountryCode': assignedCountryCode,
      'monthlyLimitUsd': monthlyLimitUsd,
      'spentThisMonthUsd': spentThisMonthUsd,
      'status': status,
      'joinedAt': joinedAt.toIso8601String(),
    };
  }
}

class WorkspaceModel {
  final String id;
  final String name;
  final String ownerId;
  final String billingEmail;
  final double sharedBalanceUsd;
  final List<String> pooledNumbers;
  final List<WorkspaceMember> members;
  final DateTime createdAt;
  final DateTime updatedAt;

  const WorkspaceModel({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.billingEmail,
    this.sharedBalanceUsd = 0.0,
    this.pooledNumbers = const [],
    this.members = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  bool isOwner(String userId) => ownerId == userId;

  bool canManage(String userId) {
    if (ownerId == userId) return true;
    final m = getMember(userId);
    return m?.role == WorkspaceRole.admin;
  }

  WorkspaceMember? getMember(String userId) {
    try {
      return members.firstWhere((m) => m.userId == userId || m.email == userId);
    } catch (_) {
      return null;
    }
  }

  int get activeLinesCount => members.where((m) => m.assignedNumber != null && m.assignedNumber!.isNotEmpty).length;

  double get totalMonthlySpend => members.fold(0.0, (sum, m) => sum + m.spentThisMonthUsd);

  double get totalMonthlyLimit => members.fold(0.0, (sum, m) => sum + m.monthlyLimitUsd);

  bool canMemberSpend(String userId, double amount) {
    if (sharedBalanceUsd < amount) return false;
    final m = getMember(userId);
    if (m == null) return false;
    if (m.role == WorkspaceRole.owner) return true;
    return (m.spentThisMonthUsd + amount) <= m.monthlyLimitUsd;
  }

  WorkspaceModel copyWith({
    String? id,
    String? name,
    String? ownerId,
    String? billingEmail,
    double? sharedBalanceUsd,
    List<String>? pooledNumbers,
    List<WorkspaceMember>? members,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WorkspaceModel(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerId: ownerId ?? this.ownerId,
      billingEmail: billingEmail ?? this.billingEmail,
      sharedBalanceUsd: sharedBalanceUsd ?? this.sharedBalanceUsd,
      pooledNumbers: pooledNumbers ?? this.pooledNumbers,
      members: members ?? this.members,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory WorkspaceModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawMembers = map['members'] as List<dynamic>? ?? [];
    final rawNumbers = map['pooledNumbers'] as List<dynamic>? ?? [];

    return WorkspaceModel(
      id: docId,
      name: map['name'] as String? ?? 'My Agency Workspace',
      ownerId: map['ownerId'] as String? ?? '',
      billingEmail: map['billingEmail'] as String? ?? '',
      sharedBalanceUsd: (map['sharedBalanceUsd'] as num?)?.toDouble() ?? 0.0,
      pooledNumbers: rawNumbers.map((e) => e.toString()).toList(),
      members: rawMembers
          .map((m) => WorkspaceMember.fromMap(m as Map<String, dynamic>))
          .toList(),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'ownerId': ownerId,
      'billingEmail': billingEmail,
      'sharedBalanceUsd': sharedBalanceUsd,
      'pooledNumbers': pooledNumbers,
      'members': members.map((m) => m.toMap()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}
