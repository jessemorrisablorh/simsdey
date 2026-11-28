import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/referral_model.dart';

class ReferralService {
  final FirebaseFirestore? _firestore;

  ReferralService({FirebaseFirestore? firestore})
      : _firestore = firestore ??
            (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  /// In-memory mock database for fast tests and offline development
  static final Map<String, ReferralModel> _mockReferrals = {};
  static final Map<String, String> _codeToUserMap = {};

  /// Generates a clean, viral, memorable referral code (e.g., SIMS-ALEX-8F2B)
  static String generateCode(String userId, String fullName) {
    final cleanName = fullName.replaceAll(RegExp(r'[^a-zA-Z]'), '').toUpperCase();
    final prefix = cleanName.length >= 3 ? cleanName.substring(0, 3) : 'VIP';
    final suffix = userId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    final tail = suffix.length >= 4 ? suffix.substring(0, 4) : '2026';
    return 'SIMS-$prefix-$tail';
  }

  /// Retrieves or provisions the user's personal referral profile
  Future<ReferralModel> getOrCreateReferralData({
    required String userId,
    required String fullName,
  }) async {
    if (_firestore != null) {
      try {
        final docRef = _firestore.collection('referrals').doc(userId);
        final doc = await docRef.get();
        if (doc.exists && doc.data() != null) {
          return ReferralModel.fromMap(doc.data()!, doc.id);
        }

        final code = generateCode(userId, fullName);
        final newModel = ReferralModel(
          userId: userId,
          referralCode: code,
          rewardPerReferralUsd: 3.0,
        );

        await docRef.set(newModel.toMap());
        await _firestore.collection('referral_codes').doc(code).set({
          'userId': userId,
          'createdAt': FieldValue.serverTimestamp(),
        });

        return newModel;
      } catch (e) {
        debugPrint('[ReferralService] Firestore getOrCreate notice: $e');
      }
    }

    // In-memory fallback
    if (!_mockReferrals.containsKey(userId)) {
      final code = generateCode(userId, fullName);
      final model = ReferralModel(
        userId: userId,
        referralCode: code,
        rewardPerReferralUsd: 3.0,
      );
      _mockReferrals[userId] = model;
      _codeToUserMap[code.toUpperCase()] = userId;
    }
    return _mockReferrals[userId]!;
  }

  /// Validates and applies a friend's referral code during signup or checkout
  Future<bool> redeemReferralCode({
    required String code,
    required String refereeUserId,
    required String refereeName,
    required String refereeEmail,
  }) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) return false;

    if (_firestore != null) {
      try {
        final codeDoc = await _firestore.collection('referral_codes').doc(cleanCode).get();
        if (!codeDoc.exists) return false;

        final referrerUserId = codeDoc.data()?['userId']?.toString();
        if (referrerUserId == null || referrerUserId == refereeUserId) {
          return false; // Cannot refer oneself
        }

        final referrerDocRef = _firestore.collection('referrals').doc(referrerUserId);
        final referrerDoc = await referrerDocRef.get();
        if (!referrerDoc.exists) return false;

        final entry = ReferralEntry(
          refereeUserId: refereeUserId,
          refereeName: refereeName,
          refereeEmail: refereeEmail,
          joinedAt: DateTime.now(),
          hasPurchased: false,
          rewardEarnedUsd: 0.0,
        );

        await referrerDocRef.update({
          'totalInvited': FieldValue.increment(1),
          'pendingRewardsUsd': FieldValue.increment(3.0),
          'referrals': FieldValue.arrayUnion([entry.toMap()]),
        });

        // Record referee's sponsor
        await _firestore.collection('users').doc(refereeUserId).update({
          'referredBy': referrerUserId,
          'referralCodeUsed': cleanCode,
          'referralBonusCredit': 3.0, // $3.00 welcome bonus applied to first purchase
        });

        return true;
      } catch (e) {
        debugPrint('[ReferralService] Firestore redeem notice: $e');
      }
    }

    // In-memory fallback
    final referrerUserId = _codeToUserMap[cleanCode];
    if (referrerUserId == null || referrerUserId == refereeUserId) return false;

    final referrer = _mockReferrals[referrerUserId];
    if (referrer != null) {
      final updatedList = List<ReferralEntry>.from(referrer.referrals)
        ..add(ReferralEntry(
          refereeUserId: refereeUserId,
          refereeName: refereeName,
          refereeEmail: refereeEmail,
          joinedAt: DateTime.now(),
          hasPurchased: false,
          rewardEarnedUsd: 0.0,
        ));
      _mockReferrals[referrerUserId] = ReferralModel(
        userId: referrer.userId,
        referralCode: referrer.referralCode,
        totalInvited: referrer.totalInvited + 1,
        totalConverted: referrer.totalConverted,
        totalEarnedUsd: referrer.totalEarnedUsd,
        pendingRewardsUsd: referrer.pendingRewardsUsd + 3.0,
        isAffiliate: referrer.isAffiliate,
        affiliateCommissionRate: referrer.affiliateCommissionRate,
        referrals: updatedList,
      );
      return true;
    }
    return false;
  }

  /// Triggered on first customer purchase: releases $3.00 cash reward to referrer
  Future<void> onRefereeFirstPurchase({
    required String refereeUserId,
    required double purchaseAmountUsd,
  }) async {
    if (_firestore != null) {
      try {
        final userDoc = await _firestore.collection('users').doc(refereeUserId).get();
        final referrerUserId = userDoc.data()?['referredBy']?.toString();
        final alreadyRewarded = userDoc.data()?['referralRewarded'] as bool? ?? false;

        if (referrerUserId != null && !alreadyRewarded) {
          final referrerDocRef = _firestore.collection('referrals').doc(referrerUserId);
          final referrerDoc = await referrerDocRef.get();

          if (referrerDoc.exists) {
            final isAffiliate = referrerDoc.data()?['isAffiliate'] as bool? ?? false;
            final commissionRate = (referrerDoc.data()?['affiliateCommissionRate'] as num?)?.toDouble() ?? 0.10;

            final baseReward = 3.00;
            final affiliateBonus = isAffiliate ? (purchaseAmountUsd * commissionRate) : 0.0;
            final totalReward = baseReward + affiliateBonus;

            await referrerDocRef.update({
              'totalConverted': FieldValue.increment(1),
              'totalEarnedUsd': FieldValue.increment(totalReward),
              'pendingRewardsUsd': FieldValue.increment(-3.0),
            });

            // Credit referrer's wallet balance directly
            await _firestore.collection('wallets').doc(referrerUserId).update({
              'balance': FieldValue.increment(totalReward),
            });

            await _firestore.collection('users').doc(refereeUserId).update({
              'referralRewarded': true,
            });
            return;
          }
        }
      } catch (e) {
        debugPrint('[ReferralService] Firestore purchase reward notice: $e');
      }
    }

    // In-memory fallback
    for (final entry in _mockReferrals.entries) {
      final model = entry.value;
      final refIndex = model.referrals.indexWhere((r) => r.refereeUserId == refereeUserId);
      if (refIndex != -1 && !model.referrals[refIndex].hasPurchased) {
        final baseReward = 3.00;
        final affiliateBonus = model.isAffiliate ? (purchaseAmountUsd * model.affiliateCommissionRate) : 0.0;
        final totalReward = baseReward + affiliateBonus;

        final updatedList = List<ReferralEntry>.from(model.referrals);
        final oldRef = updatedList[refIndex];
        updatedList[refIndex] = ReferralEntry(
          refereeUserId: oldRef.refereeUserId,
          refereeName: oldRef.refereeName,
          refereeEmail: oldRef.refereeEmail,
          joinedAt: oldRef.joinedAt,
          hasPurchased: true,
          rewardEarnedUsd: totalReward,
        );

        _mockReferrals[entry.key] = ReferralModel(
          userId: model.userId,
          referralCode: model.referralCode,
          totalInvited: model.totalInvited,
          totalConverted: model.totalConverted + 1,
          totalEarnedUsd: model.totalEarnedUsd + totalReward,
          pendingRewardsUsd: (model.pendingRewardsUsd - 3.0).clamp(0.0, double.infinity),
          rewardPerReferralUsd: model.rewardPerReferralUsd,
          isAffiliate: model.isAffiliate,
          affiliateCommissionRate: model.affiliateCommissionRate,
          referrals: updatedList,
        );
        break;
      }
    }
  }

  /// Upgrades content creators & travel vloggers to Affiliate status (10% recurring commission)
  Future<bool> applyForAffiliate({
    required String userId,
    required String channelOrProfileLink,
    required String estimatedAudience,
  }) async {
    if (_firestore != null) {
      try {
        await _firestore.collection('affiliate_applications').doc(userId).set({
          'userId': userId,
          'channel': channelOrProfileLink,
          'audience': estimatedAudience,
          'status': 'approved', // Auto-approved for fast-growth viral traction
          'appliedAt': FieldValue.serverTimestamp(),
        });
        await _firestore.collection('referrals').doc(userId).update({
          'isAffiliate': true,
          'affiliateCommissionRate': 0.10,
        });
        return true;
      } catch (e) {
        debugPrint('[ReferralService] Affiliate application notice: $e');
      }
    }

    if (_mockReferrals.containsKey(userId)) {
      final old = _mockReferrals[userId]!;
      _mockReferrals[userId] = ReferralModel(
        userId: old.userId,
        referralCode: old.referralCode,
        totalInvited: old.totalInvited,
        totalConverted: old.totalConverted,
        totalEarnedUsd: old.totalEarnedUsd,
        pendingRewardsUsd: old.pendingRewardsUsd,
        isAffiliate: true,
        affiliateCommissionRate: 0.10,
        referrals: old.referrals,
      );
      return true;
    }
    return true;
  }
}
