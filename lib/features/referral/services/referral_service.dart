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

  static const double minQualifyingOrderUsd = 12.0;
  static const double welcomeBonusUsd = 1.50;
  static const double maxOneTimeRewardUsd = 1.25;

  static double _round2Static(double val) => (val * 100).roundToDouble() / 100.0;

  /// One-time micro-reward paid on a friend's VERY FIRST completed purchase.
  /// Scales from Quick OTPs ($0.50+) up to travel eSIMs ($12.00+) while keeping margins intact.
  static double calculateOneTimeRewardUsd(double orderValueUsd) {
    final val = _round2Static(orderValueUsd);
    if (val >= 12.0) return 1.25;
    if (val >= 5.0) return 0.50;
    if (val >= 2.0) return 0.25;
    if (val >= 0.50) return 0.10;
    return 0.0;
  }

  double _round2(double val) => (val * 100).roundToDouble() / 100.0;

  /// Calculates referral discount & final payable amount.
  /// Welcome credit only applies to qualifying orders >= `minOrderUsd` ($12.00 default)
  /// to protect margins on low-cost SMS OTPs, passes, and micro-plans.
  ({double discountUsd, double payableUsd, bool meetsMinimumOrder}) calculateDiscount({
    required double availableBonusCredit,
    required double originalPriceUsd,
    double minOrderUsd = minQualifyingOrderUsd,
  }) {
    final roundedPrice = _round2(originalPriceUsd);
    final meetsMin = roundedPrice >= minOrderUsd && roundedPrice > 0;
    if (availableBonusCredit <= 0 || roundedPrice <= 0 || !meetsMin) {
      return (
        discountUsd: 0.0,
        payableUsd: roundedPrice,
        meetsMinimumOrder: meetsMin,
      );
    }
    final discount = _round2(
      availableBonusCredit >= roundedPrice ? roundedPrice : availableBonusCredit,
    );
    final payable = _round2((roundedPrice - discount).clamp(0.0, double.infinity));
    return (
      discountUsd: discount,
      payableUsd: payable,
      meetsMinimumOrder: true,
    );
  }

  /// Atomically consumes up to `creditUsedUsd` from user's `referralBonusCredit`
  Future<double> consumeReferralBonusCredit({
    required String userId,
    required double creditUsedUsd,
  }) async {
    if (_firestore == null || userId.isEmpty || creditUsedUsd <= 0) return 0.0;
    try {
      double actuallyConsumed = 0.0;
      await _firestore.runTransaction((tx) async {
        final userRef = _firestore.collection('users').doc(userId);
        final snap = await tx.get(userRef);
        if (!snap.exists) return;
        final currentCredit =
            (snap.data()?['referralBonusCredit'] as num?)?.toDouble() ?? 0.0;
        if (currentCredit <= 0) return;

        actuallyConsumed = _round2(
          currentCredit >= creditUsedUsd ? creditUsedUsd : currentCredit,
        );
        final remaining = _round2((currentCredit - actuallyConsumed).clamp(0.0, double.infinity));
        tx.update(userRef, {
          'referralBonusCredit': remaining,
          'updatedAt': DateTime.now().toIso8601String(),
        });
      });
      return actuallyConsumed;
    } catch (e) {
      debugPrint('[ReferralService] consumeReferralBonusCredit notice: $e');
      return 0.0;
    }
  }

  /// Restores referral bonus credit if an order fails or is cancelled
  Future<void> restoreReferralBonusCredit({
    required String userId,
    required double creditToRestoreUsd,
  }) async {
    if (_firestore == null || userId.isEmpty || creditToRestoreUsd <= 0) return;
    try {
      await _firestore.collection('users').doc(userId).update({
        'referralBonusCredit': FieldValue.increment(_round2(creditToRestoreUsd)),
        'updatedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('[ReferralService] restoreReferralBonusCredit notice: $e');
    }
  }

  /// Retrieves or provisions the user's personal referral profile
  Future<ReferralModel> getOrCreateReferralData({
    required String userId,
    required String fullName,
  }) async {
    if (_firestore != null && userId.isNotEmpty) {
      try {
        final docRef = _firestore.collection('referrals').doc(userId);
        final doc = await docRef.get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final existingCode = (data['referralCode'] as String?)?.trim();
          final resolvedCode = (existingCode != null && existingCode.isNotEmpty)
              ? existingCode.toUpperCase()
              : generateCode(userId, fullName);

          // Self-heal missing referralCode or referral_codes lookup doc
          if (existingCode == null || existingCode.isEmpty) {
            await docRef.set({'referralCode': resolvedCode}, SetOptions(merge: true));
          }
          try {
            final codeDoc = await _firestore.collection('referral_codes').doc(resolvedCode).get();
            if (!codeDoc.exists) {
              await _firestore.collection('referral_codes').doc(resolvedCode).set({
                'userId': userId,
                'code': resolvedCode,
                'createdAt': FieldValue.serverTimestamp(),
              });
            }
            await _firestore.collection('users').doc(userId).set({
              'referralCode': resolvedCode,
            }, SetOptions(merge: true));
          } catch (_) {}

          return ReferralModel.fromMap({...data, 'referralCode': resolvedCode}, doc.id);
        }

        final code = generateCode(userId, fullName);
        final newModel = ReferralModel(
          userId: userId,
          referralCode: code,
          rewardPerReferralUsd: 3.0,
        );

        await docRef.set(newModel.toMap(), SetOptions(merge: true));
        await _firestore.collection('referral_codes').doc(code).set({
          'userId': userId,
          'code': code,
          'createdAt': FieldValue.serverTimestamp(),
        });
        try {
          await _firestore.collection('users').doc(userId).set({
            'referralCode': code,
          }, SetOptions(merge: true));
        } catch (_) {}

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

  /// Validates and applies a friend's referral code during signup or post-signup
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
        if (referrerUserId == null || referrerUserId.isEmpty || referrerUserId == refereeUserId) {
          return false; // Cannot refer oneself
        }

        // Prevent duplicate/double redemption by the same referee
        final refereeUserRef = _firestore.collection('users').doc(refereeUserId);
        final refereeSnap = await refereeUserRef.get();
        final existingReferrer = refereeSnap.data()?['referredBy']?.toString();
        if (existingReferrer != null && existingReferrer.isNotEmpty) {
          return false;
        }

        // 1. Record referee's sponsor & welcome bonus FIRST (required for Firestore rules)
        final refereeUpdates = <String, dynamic>{
          'referredBy': referrerUserId,
          'referralCodeUsed': cleanCode,
          'referralBonusCredit': welcomeBonusUsd,
          'updatedAt': DateTime.now().toIso8601String(),
        };
        if (!refereeSnap.exists) {
          refereeUpdates['referralRewarded'] = false;
        }
        await refereeUserRef.set(refereeUpdates, SetOptions(merge: true));

        final referrerDocRef = _firestore.collection('referrals').doc(referrerUserId);
        final referrerDoc = await referrerDocRef.get();
        final existingList = (referrerDoc.data()?['referrals'] as List<dynamic>?) ?? [];
        final alreadyInList = existingList.any(
          (item) => (item is Map && item['refereeUserId']?.toString() == refereeUserId),
        );
        final displayName = refereeName.trim().isNotEmpty ? refereeName.trim() : 'Friend';

        if (!alreadyInList) {
          final entry = ReferralEntry(
            refereeUserId: refereeUserId,
            refereeName: displayName,
            refereeEmail: refereeEmail,
            joinedAt: DateTime.now(),
            hasPurchased: false,
            rewardEarnedUsd: 0.0,
          );

          if (referrerDoc.exists) {
            await referrerDocRef.update({
              'totalInvited': FieldValue.increment(1),
              'pendingRewardsUsd': FieldValue.increment(maxOneTimeRewardUsd),
              'referrals': FieldValue.arrayUnion([entry.toMap()]),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          } else {
            await referrerDocRef.set({
              'userId': referrerUserId,
              'referralCode': cleanCode,
              'rewardPerReferralUsd': 3.0,
              'totalInvited': 1,
              'totalConverted': 0,
              'totalEarnedUsd': 0.0,
              'pendingRewardsUsd': maxOneTimeRewardUsd,
              'isAffiliate': false,
              'affiliateCommissionRate': 0.10,
              'referrals': [entry.toMap()],
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          // Notify referrer immediately when friend signs up using their code
          final signupNotifId = 'notif_ref_signup_$refereeUserId';
          final signupNotif = {
            'id': signupNotifId,
            'userId': referrerUserId,
            'title': 'New Referral Signup! 🎉',
            'body': '$displayName signed up using your code ($cleanCode). You\'ll earn up to \$${maxOneTimeRewardUsd.toStringAsFixed(2)} on their 1st purchase!',
            'type': 'referral',
            'isRead': false,
            'actionRoute': '/referrals',
            'createdAt': DateTime.now().toIso8601String(),
          };
          try {
            await _firestore
                .collection('users')
                .doc(referrerUserId)
                .collection('notifications')
                .doc(signupNotifId)
                .set(signupNotif);
          } catch (_) {}
          try {
            await _firestore.collection('notifications').doc(signupNotifId).set({
              ...signupNotif,
              'createdAt': FieldValue.serverTimestamp(),
            });
          } catch (_) {}
        }

        return true;
      } catch (e) {
        debugPrint('[ReferralService] Firestore redeem notice: $e');
        return false;
      }
    }

    // In-memory fallback
    final referrerUserId = _codeToUserMap[cleanCode];
    if (referrerUserId == null || referrerUserId == refereeUserId) return false;

    final referrer = _mockReferrals[referrerUserId];
    if (referrer != null) {
      final alreadyExists = referrer.referrals.any((r) => r.refereeUserId == refereeUserId);
      if (alreadyExists) return false;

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
        pendingRewardsUsd: referrer.pendingRewardsUsd + maxOneTimeRewardUsd,
        isAffiliate: referrer.isAffiliate,
        affiliateCommissionRate: referrer.affiliateCommissionRate,
        referrals: updatedList,
      );
      return true;
    }
    return false;
  }

  /// Triggered on completed customer purchase:
  /// - First purchase (`originalOrderUsd >= $0.50` with `purchaseAmountUsd > 0`): unlocks a
  ///   ONE-TIME micro-reward ($0.10 to $1.25 depending on order size) + 10% if affiliate.
  /// - Subsequent purchases: $0.00 for normal referrers (strictly one-time-only);
  ///   10% recurring commission on net paid if referrer is Affiliate.
  Future<void> onRefereeFirstPurchase({
    required String refereeUserId,
    required double purchaseAmountUsd,
    double? originalOrderUsd,
  }) async {
    final orderValueUsd = _round2(originalOrderUsd ?? purchaseAmountUsd);
    final netPaidUsd = _round2(purchaseAmountUsd);
    final baseMicroReward = calculateOneTimeRewardUsd(orderValueUsd);

    if (_firestore != null) {
      try {
        final userRef = _firestore.collection('users').doc(refereeUserId);
        final userDoc = await userRef.get();
        if (!userDoc.exists) return;

        final userData = userDoc.data() ?? {};
        final referrerUserId = userData['referredBy']?.toString();
        final refereeName = (userData['fullName'] as String?) ?? 'Your friend';

        if (referrerUserId == null || referrerUserId.isEmpty || referrerUserId == refereeUserId) {
          return;
        }

        final referrerDocRef = _firestore.collection('referrals').doc(referrerUserId);
        final referrerDoc = await referrerDocRef.get();
        if (!referrerDoc.exists) return;

        final refData = referrerDoc.data() ?? {};
        final isAffiliate = refData['isAffiliate'] as bool? ?? false;
        final commissionRate = (refData['affiliateCommissionRate'] as num?)?.toDouble() ?? 0.10;
        final currentPending = (refData['pendingRewardsUsd'] as num?)?.toDouble() ?? 0.0;
        final rawList = (refData['referrals'] as List<dynamic>?) ?? [];
        final alreadyInListPurchased = rawList.any(
          (item) =>
              item is Map &&
              item['refereeUserId']?.toString() == refereeUserId &&
              (item['hasPurchased'] as bool? ?? false),
        );
        final alreadyRewarded = (userData['referralRewarded'] as bool? ?? false) || alreadyInListPurchased;

        bool shouldUnlockBaseReward = !alreadyRewarded && baseMicroReward > 0 && netPaidUsd > 0;
        final baseTxId = 'tx_ref_base_$refereeUserId';
        if (shouldUnlockBaseReward) {
          try {
            final existingTx = await _firestore.collection('transactions').doc(baseTxId).get();
            if (existingTx.exists) {
              shouldUnlockBaseReward = false;
            }
          } catch (_) {}
        }

        double totalReward = 0.0;
        if (shouldUnlockBaseReward) {
          final affiliateBonus = isAffiliate && netPaidUsd > 0
              ? _round2(netPaidUsd * commissionRate)
              : 0.0;
          totalReward = _round2(baseMicroReward + affiliateBonus);
        } else if (isAffiliate && netPaidUsd > 0) {
          totalReward = _round2(netPaidUsd * commissionRate);
        }

        if (totalReward <= 0) return;

        // Record deterministic promotionCredit ledger doc FIRST for one-time unlocks
        final txId = shouldUnlockBaseReward
            ? baseTxId
            : 'tx_ref_aff_${DateTime.now().millisecondsSinceEpoch}_${refereeUserId.substring(0, refereeUserId.length >= 4 ? 4 : refereeUserId.length)}';
        await _firestore.collection('transactions').doc(txId).set({
          'userId': referrerUserId,
          'type': 'promotionCredit',
          'amount': totalReward,
          'currency': 'USD',
          'status': 'completed',
          'description': shouldUnlockBaseReward
              ? 'Referral Reward: $refereeName first order (\$${orderValueUsd.toStringAsFixed(2)})'
              : 'Affiliate 10% Commission: $refereeName purchase',
          'referenceId': refereeUserId,
          'createdAt': DateTime.now().toIso8601String(),
        });

        // Update matching entry inside referrals array
        bool foundInList = false;
        final nowIso = DateTime.now().toIso8601String();
        final updatedList = rawList.map((item) {
          if (item is Map<String, dynamic> && item['refereeUserId']?.toString() == refereeUserId) {
            foundInList = true;
            final prevEarned = (item['rewardEarnedUsd'] as num?)?.toDouble() ?? 0.0;
            final prevPurchased = item['hasPurchased'] as bool? ?? false;
            return {
              ...item,
              'hasPurchased': prevPurchased || shouldUnlockBaseReward,
              'rewardEarnedUsd': _round2(prevEarned + totalReward),
              if (shouldUnlockBaseReward) 'firstPurchasedAt': nowIso,
              if (shouldUnlockBaseReward) 'firstOrderUsd': orderValueUsd,
            };
          }
          return item;
        }).toList();

        if (shouldUnlockBaseReward && !foundInList) {
          updatedList.add({
            'refereeUserId': refereeUserId,
            'refereeName': refereeName,
            'refereeEmail': userData['email']?.toString() ?? '',
            'joinedAt': nowIso,
            'hasPurchased': true,
            'firstPurchasedAt': nowIso,
            'firstOrderUsd': orderValueUsd,
            'rewardEarnedUsd': totalReward,
          });
        }

        final Map<String, dynamic> referralUpdates = {
          'totalEarnedUsd': FieldValue.increment(totalReward),
          'referrals': updatedList,
        };
        if (shouldUnlockBaseReward) {
          referralUpdates['totalConverted'] = FieldValue.increment(1);
          referralUpdates['pendingRewardsUsd'] = _round2((currentPending - maxOneTimeRewardUsd).clamp(0.0, double.infinity));
        }

        await referrerDocRef.update(referralUpdates);

        if (shouldUnlockBaseReward) {
          try {
            await userRef.update({'referralRewarded': true});
          } catch (_) {}
        }

        // Credit referrer's wallet balance directly
        await _firestore.collection('wallets').doc(referrerUserId).set({
          'userId': referrerUserId,
          'balance': FieldValue.increment(totalReward),
          'lastUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        // Notify referrer (triggers FCM push notification via Cloud Function & web inbox)
        final notifId = 'notif_ref_${DateTime.now().millisecondsSinceEpoch}';
        final notifPayload = {
          'id': notifId,
          'userId': referrerUserId,
          'title': shouldUnlockBaseReward ? 'You Earned \$${totalReward.toStringAsFixed(2)} Referral Cash!' : 'Affiliate Commission Earned!',
          'body': shouldUnlockBaseReward
              ? '$refereeName completed their first qualifying order! \$${totalReward.toStringAsFixed(2)} USD has been credited to your wallet.'
              : '$refereeName completed an order. You earned \$${totalReward.toStringAsFixed(2)} USD commission!',
          'type': 'referral',
          'isRead': false,
          'actionRoute': '/referrals',
          'createdAt': DateTime.now().toIso8601String(),
        };

        try {
          await _firestore
              .collection('users')
              .doc(referrerUserId)
              .collection('notifications')
              .doc(notifId)
              .set(notifPayload);
        } catch (_) {}
        try {
          await _firestore.collection('notifications').doc(notifId).set({
            ...notifPayload,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}

        return;
      } catch (e) {
        debugPrint('[ReferralService] Firestore purchase reward notice: $e');
        return;
      }
    }

    // In-memory fallback
    for (final entry in _mockReferrals.entries) {
      final model = entry.value;
      final refIndex = model.referrals.indexWhere((r) => r.refereeUserId == refereeUserId);
      if (refIndex != -1) {
        final oldRef = model.referrals[refIndex];
        final shouldUnlockBaseReward = !oldRef.hasPurchased && baseMicroReward > 0 && netPaidUsd > 0;
        double totalReward = 0.0;
        if (shouldUnlockBaseReward) {
          final affiliateBonus = (model.isAffiliate && netPaidUsd > 0)
              ? _round2(netPaidUsd * model.affiliateCommissionRate)
              : 0.0;
          totalReward = _round2(baseMicroReward + affiliateBonus);
        } else if (model.isAffiliate && netPaidUsd > 0) {
          totalReward = _round2(netPaidUsd * model.affiliateCommissionRate);
        }
        if (totalReward <= 0) break;

        final updatedList = List<ReferralEntry>.from(model.referrals);
        updatedList[refIndex] = ReferralEntry(
          refereeUserId: oldRef.refereeUserId,
          refereeName: oldRef.refereeName,
          refereeEmail: oldRef.refereeEmail,
          joinedAt: oldRef.joinedAt,
          hasPurchased: oldRef.hasPurchased || shouldUnlockBaseReward,
          rewardEarnedUsd: _round2(oldRef.rewardEarnedUsd + totalReward),
        );

        _mockReferrals[entry.key] = ReferralModel(
          userId: model.userId,
          referralCode: model.referralCode,
          totalInvited: model.totalInvited,
          totalConverted: shouldUnlockBaseReward ? model.totalConverted + 1 : model.totalConverted,
          totalEarnedUsd: _round2(model.totalEarnedUsd + totalReward),
          pendingRewardsUsd: shouldUnlockBaseReward
              ? _round2((model.pendingRewardsUsd - maxOneTimeRewardUsd).clamp(0.0, double.infinity))
              : model.pendingRewardsUsd,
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
        await _firestore.collection('referrals').doc(userId).set({
          'userId': userId,
          'isAffiliate': true,
          'affiliateCommissionRate': 0.10,
        }, SetOptions(merge: true));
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
