import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/workspace_model.dart';

class WorkspaceService {
  final FirebaseFirestore? _firestore;

  WorkspaceService({FirebaseFirestore? firestore})
      : _firestore = firestore ??
            (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  /// In-memory mock database for fast tests and offline operation
  static final Map<String, WorkspaceModel> _mockWorkspaces = {};

  /// Resets mock database (for testing)
  static void resetMockData() {
    _mockWorkspaces.clear();
  }

  /// Retrieves the workspace for a user (either as owner or member)
  Future<WorkspaceModel?> getWorkspace(String userId) async {
    if (_firestore != null) {
      try {
        // First check if owner
        final ownerQuery = await _firestore
            .collection('workspaces')
            .where('ownerId', isEqualTo: userId)
            .limit(1)
            .get();

        if (ownerQuery.docs.isNotEmpty) {
          final doc = ownerQuery.docs.first;
          return WorkspaceModel.fromMap(doc.data(), doc.id);
        }

        // Check if member by userId or email
        final memberQuery = await _firestore
            .collection('workspaces')
            .where('memberIds', arrayContains: userId)
            .limit(1)
            .get();

        if (memberQuery.docs.isNotEmpty) {
          final doc = memberQuery.docs.first;
          return WorkspaceModel.fromMap(doc.data(), doc.id);
        }
      } catch (e) {
        debugPrint('[WorkspaceService] Firestore getWorkspace notice: $e');
      }
    }

    // In-memory fallback
    for (final ws in _mockWorkspaces.values) {
      if (ws.ownerId == userId || ws.members.any((m) => m.userId == userId || m.email == userId)) {
        return ws;
      }
    }
    return null;
  }

  /// Creates a new B2B agency / company workspace
  Future<WorkspaceModel> createWorkspace({
    required String userId,
    required String name,
    required String email,
    required String ownerName,
  }) async {
    final now = DateTime.now();
    final workspaceId = 'ws_${userId}_${now.millisecondsSinceEpoch}';

    final ownerMember = WorkspaceMember(
      userId: userId,
      email: email,
      name: ownerName.isNotEmpty ? ownerName : 'Company Admin',
      role: WorkspaceRole.owner,
      monthlyLimitUsd: 10000.0,
      spentThisMonthUsd: 0.0,
      status: 'active',
      joinedAt: now,
    );

    final newWorkspace = WorkspaceModel(
      id: workspaceId,
      name: name.trim().isNotEmpty ? name.trim() : 'Company Workspace',
      ownerId: userId,
      billingEmail: email,
      sharedBalanceUsd: 0.0,
      pooledNumbers: const [],
      members: [ownerMember],
      createdAt: now,
      updatedAt: now,
    );

    if (_firestore != null) {
      try {
        final data = newWorkspace.toMap();
        data['memberIds'] = [userId, email];
        await _firestore.collection('workspaces').doc(workspaceId).set(data);
      } catch (e) {
        debugPrint('[WorkspaceService] Firestore createWorkspace notice: $e');
      }
    }

    _mockWorkspaces[workspaceId] = newWorkspace;
    return newWorkspace;
  }

  /// Invites a new employee or agency operator to the workspace
  Future<WorkspaceModel> inviteMember({
    required String workspaceId,
    required String inviterUserId,
    required String email,
    required String name,
    WorkspaceRole role = WorkspaceRole.agent,
    double monthlyLimitUsd = 100.0,
  }) async {
    final ws = await _loadWorkspace(workspaceId);
    if (ws == null) {
      throw Exception('Workspace not found');
    }

    if (!ws.canManage(inviterUserId)) {
      throw Exception('Only workspace Owners and Admins can invite team members.');
    }

    final cleanEmail = email.trim().toLowerCase();
    if (ws.members.any((m) => m.email.toLowerCase() == cleanEmail)) {
      throw Exception('Member with email $cleanEmail is already in this workspace.');
    }

    final newMember = WorkspaceMember(
      userId: 'usr_${cleanEmail.hashCode.abs()}',
      email: cleanEmail,
      name: name.trim().isNotEmpty ? name.trim() : 'Team Member',
      role: role,
      monthlyLimitUsd: monthlyLimitUsd,
      spentThisMonthUsd: 0.0,
      status: 'invited',
      joinedAt: DateTime.now(),
    );

    final updatedMembers = List<WorkspaceMember>.from(ws.members)..add(newMember);
    final updated = ws.copyWith(
      members: updatedMembers,
      updatedAt: DateTime.now(),
    );

    await _saveWorkspace(updated);
    return updated;
  }

  /// Removes a member from the workspace
  Future<WorkspaceModel> removeMember({
    required String workspaceId,
    required String operatorUserId,
    required String memberEmail,
  }) async {
    final ws = await _loadWorkspace(workspaceId);
    if (ws == null) throw Exception('Workspace not found');

    if (!ws.canManage(operatorUserId)) {
      throw Exception('Permission denied: cannot remove members.');
    }

    final target = ws.members.firstWhere(
      (m) => m.email.toLowerCase() == memberEmail.toLowerCase(),
      orElse: () => throw Exception('Member not found'),
    );

    if (target.role == WorkspaceRole.owner) {
      throw Exception('The workspace owner cannot be removed.');
    }

    final updatedMembers = ws.members.where((m) => m.email.toLowerCase() != memberEmail.toLowerCase()).toList();
    final updated = ws.copyWith(
      members: updatedMembers,
      updatedAt: DateTime.now(),
    );

    await _saveWorkspace(updated);
    return updated;
  }

  /// Assigns a pooled virtual number to a specific team member
  Future<WorkspaceModel> assignNumber({
    required String workspaceId,
    required String operatorUserId,
    required String memberEmail,
    required String phoneNumber,
    String? countryCode,
  }) async {
    final ws = await _loadWorkspace(workspaceId);
    if (ws == null) throw Exception('Workspace not found');

    if (!ws.canManage(operatorUserId)) {
      throw Exception('Permission denied: cannot assign phone lines.');
    }

    final cleanEmail = memberEmail.trim().toLowerCase();
    final updatedMembers = ws.members.map((m) {
      if (m.email.toLowerCase() == cleanEmail) {
        return m.copyWith(
          assignedNumber: phoneNumber,
          assignedCountryCode: countryCode,
        );
      }
      return m;
    }).toList();

    final pooled = List<String>.from(ws.pooledNumbers);
    if (!pooled.contains(phoneNumber)) {
      pooled.add(phoneNumber);
    }

    final updated = ws.copyWith(
      members: updatedMembers,
      pooledNumbers: pooled,
      updatedAt: DateTime.now(),
    );

    await _saveWorkspace(updated);
    return updated;
  }

  /// Adds a newly purchased virtual number to the pooled corporate line list
  Future<WorkspaceModel> addPooledNumber({
    required String workspaceId,
    required String phoneNumber,
  }) async {
    final ws = await _loadWorkspace(workspaceId);
    if (ws == null) throw Exception('Workspace not found');

    if (ws.pooledNumbers.contains(phoneNumber)) return ws;

    final pooled = List<String>.from(ws.pooledNumbers)..add(phoneNumber);
    final updated = ws.copyWith(
      pooledNumbers: pooled,
      updatedAt: DateTime.now(),
    );

    await _saveWorkspace(updated);
    return updated;
  }

  /// Deposits funds into the corporate shared balance
  Future<WorkspaceModel> depositSharedBalance({
    required String workspaceId,
    required double amount,
  }) async {
    if (amount <= 0) throw Exception('Deposit amount must be positive');

    final ws = await _loadWorkspace(workspaceId);
    if (ws == null) throw Exception('Workspace not found');

    final updated = ws.copyWith(
      sharedBalanceUsd: ws.sharedBalanceUsd + amount,
      updatedAt: DateTime.now(),
    );

    await _saveWorkspace(updated);
    return updated;
  }

  /// Records member spend from the corporate pool with spend limit protection
  Future<WorkspaceModel> recordSpend({
    required String workspaceId,
    required String userId,
    required double amount,
  }) async {
    final ws = await _loadWorkspace(workspaceId);
    if (ws == null) throw Exception('Workspace not found');

    if (!ws.canMemberSpend(userId, amount)) {
      throw Exception('Spend denied: Exceeds member monthly budget or company shared balance.');
    }

    final updatedMembers = ws.members.map((m) {
      if (m.userId == userId || m.email == userId) {
        return m.copyWith(spentThisMonthUsd: m.spentThisMonthUsd + amount);
      }
      return m;
    }).toList();

    final updated = ws.copyWith(
      sharedBalanceUsd: (ws.sharedBalanceUsd - amount).clamp(0.0, double.infinity),
      members: updatedMembers,
      updatedAt: DateTime.now(),
    );

    await _saveWorkspace(updated);
    return updated;
  }

  Future<WorkspaceModel?> _loadWorkspace(String workspaceId) async {
    if (_firestore != null) {
      try {
        final doc = await _firestore.collection('workspaces').doc(workspaceId).get();
        if (doc.exists && doc.data() != null) {
          return WorkspaceModel.fromMap(doc.data()!, doc.id);
        }
      } catch (e) {
        debugPrint('[WorkspaceService] Load error: $e');
      }
    }
    return _mockWorkspaces[workspaceId];
  }

  Future<void> _saveWorkspace(WorkspaceModel ws) async {
    if (_firestore != null) {
      try {
        final data = ws.toMap();
        data['memberIds'] = ws.members.map((m) => m.userId.isNotEmpty ? m.userId : m.email).toList();
        await _firestore.collection('workspaces').doc(ws.id).set(data);
      } catch (e) {
        debugPrint('[WorkspaceService] Save error: $e');
      }
    }
    _mockWorkspaces[ws.id] = ws;
  }
}
