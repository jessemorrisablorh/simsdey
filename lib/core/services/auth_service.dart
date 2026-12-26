import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/telecom_constants.dart';
import 'currency_service.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/referral/services/referral_service.dart';

abstract class AuthServiceInterface {
  Stream<UserModel?> get authStateChanges;
  UserModel? get currentUser;

  Future<UserModel> signInWithEmailAndPassword(String email, String password);
  Future<UserModel> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String fullName,
    required String country,
    String? referralCode,
  });
  Future<UserModel> signInWithGoogle();
  Future<void> sendPasswordResetEmail(String email);
  Future<void> signOut();
  Future<void> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? country,
    String? profileImage,
  });
  Future<void> updateCurrency(String newCurrency);
  Future<void> updatePassword(String newPassword);
  Future<void> submitIdentityVerification({
    required String idDocumentUrl,
    required String selfieUrl,
    String? addressDocumentUrl,
  });
  Future<void> sendEmailVerification();
  Future<bool> reloadAndCheckEmailVerified();
  Future<void> simulateVerifyEmail();
  Future<void> deleteAccount();
}

class AuthService implements AuthServiceInterface {
  final _controller = StreamController<UserModel?>.broadcast();
  StreamSubscription<User?>? _fbAuthSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;
  UserModel? _currentUser;

  FirebaseAuth? get _auth {
    if (Firebase.apps.isNotEmpty) {
      return FirebaseAuth.instance;
    }
    return null;
  }

  FirebaseFirestore? get _firestore {
    if (Firebase.apps.isNotEmpty) {
      return FirebaseFirestore.instance;
    }
    return null;
  }

  // Pre-configured demo users for quick onboarding & verification
  static final UserModel defaultCustomer = UserModel(
    id: 'user-cust-001',
    email: 'jesse.customer@simsdey.com',
    fullName: 'Jesse Lingard',
    phoneNumber: '+14158902144',
    country: 'US',
    role: UserRole.customer,
    accountStatus: AccountStatus.active,
    verificationStatus: VerificationStatus.approved,
    isEmailVerified: true,
    createdAt: DateTime.now().subtract(const Duration(days: 45)),
  );

  static final UserModel defaultAdmin = UserModel(
    id: 'user-admin-999',
    email: 'admin@simsdey.com',
    fullName: 'Executive Admin',
    phoneNumber: '+18005550199',
    country: 'US',
    role: UserRole.superAdmin,
    accountStatus: AccountStatus.active,
    verificationStatus: VerificationStatus.approved,
    isEmailVerified: true,
    createdAt: DateTime.now().subtract(const Duration(days: 120)),
  );

  AuthService() {
    _initAuth();
  }

  void _initAuth() {
    final auth = _auth;
    if (auth != null) {
      // 1. Immediately restore from persisted Firebase session if available
      final existingUser = auth.currentUser;
      if (existingUser != null) {
        _currentUser = _mapFirebaseUser(existingUser);
        _controller.add(_currentUser);
        _listenToUserDocument(existingUser);
      } else {
        _currentUser = null;
        _controller.add(null);
      }

      // 2. Listen to real-time auth changes from Firebase Auth
      _fbAuthSub = auth.authStateChanges().listen((fbUser) async {
        if (fbUser == null) {
          _stopListeningToUserDocument();
          _currentUser = null;
          _controller.add(null);
        } else {
          _currentUser = await _loadUserProfile(fbUser);
          _controller.add(_currentUser);
          _listenToUserDocument(fbUser);
        }
      });
    } else {
      _currentUser = null;
      _controller.add(null);
    }
  }

  void _listenToUserDocument(User fbUser) {
    _userDocSub?.cancel();
    final firestore = _firestore;
    if (firestore != null) {
      _userDocSub = firestore.collection('users').doc(fbUser.uid).snapshots().listen((doc) {
        if (doc.exists && doc.data() != null) {
          _currentUser = _mapFirebaseUser(fbUser, firestoreData: doc.data());
          _controller.add(_currentUser);
        }
      }, onError: (err) {
        debugPrint('[AuthService] Real-time user document listener error: $err');
      });
    }
  }

  void _stopListeningToUserDocument() {
    _userDocSub?.cancel();
    _userDocSub = null;
  }

  UserModel _mapFirebaseUser(User fbUser, {Map<String, dynamic>? firestoreData}) {
    final isVerifiedInFirestore = (firestoreData?['verified'] as bool?) == true ||
        (firestoreData?['isEmailVerified'] as bool?) == true ||
        firestoreData?['verificationStatus'] == 'approved';
    final isVerified = fbUser.emailVerified || isVerifiedInFirestore;

    if (firestoreData != null) {
      final model = UserModel.fromMap(firestoreData, fbUser.uid);
      return model.copyWith(
        isEmailVerified: isVerified,
        verificationStatus:
            isVerified ? VerificationStatus.approved : model.verificationStatus,
      );
    }

    final email = fbUser.email ?? '';
    return UserModel(
      id: fbUser.uid,
      email: email,
      fullName: fbUser.displayName?.isNotEmpty == true
          ? fbUser.displayName!
          : (email.isNotEmpty ? email.split('@').first : 'User'),
      phoneNumber: fbUser.phoneNumber,
      country: 'US',
      role: UserRole.customer,
      accountStatus: AccountStatus.active,
      verificationStatus:
          isVerified ? VerificationStatus.approved : VerificationStatus.notStarted,
      isEmailVerified: isVerified,
      createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
    );
  }

  Future<UserModel> _loadUserProfile(User fbUser) async {
    final firestore = _firestore;
    if (firestore != null) {
      try {
        final doc = await firestore.collection('users').doc(fbUser.uid).get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final mapped = _mapFirebaseUser(fbUser, firestoreData: data);
          if ((mapped.referralCode == null || mapped.referralCode!.isEmpty)) {
            ReferralService(firestore: firestore).getOrCreateReferralData(
              userId: mapped.id,
              fullName: mapped.fullName,
            );
          }
          return mapped;
        } else {
          // Initialize Firestore profile (e.g. first-time Google Sign-In)
          final mapped = _mapFirebaseUser(fbUser);
          final ownCode = ReferralService.generateCode(mapped.id, mapped.fullName);
          final now = DateTime.now();
          await firestore.collection('users').doc(fbUser.uid).set({
            'userId': fbUser.uid,
            'id': fbUser.uid,
            'email': mapped.email,
            'fullName': mapped.fullName,
            'country': mapped.country,
            'role': mapped.role == UserRole.customer ? 'user' : mapped.role.name,
            'verified': mapped.isEmailVerified,
            'isEmailVerified': mapped.isEmailVerified,
            'datesignup': now.toIso8601String(),
            'createdAt': now.toIso8601String(),
            'updatedAt': now.toIso8601String(),
            'accountStatus': 'active',
            'verificationStatus': mapped.verificationStatus.name,
            'currency': mapped.currency,
            'referralCode': ownCode,
            'referralBonusCredit': 0.0,
            'referralRewarded': false,
          }, SetOptions(merge: true));
          await ReferralService(firestore: firestore).getOrCreateReferralData(
            userId: mapped.id,
            fullName: mapped.fullName,
          );
          unawaited(_triggerWelcomeEmail(fbUser));
          return mapped.copyWith(referralCode: ownCode);
        }
      } catch (e) {
        debugPrint('Notice loading user profile from Firestore: $e');
      }
    }
    return _mapFirebaseUser(fbUser);
  }

  @override
  Stream<UserModel?> get authStateChanges => _controller.stream;

  @override
  UserModel? get currentUser => _currentUser;

  @override
  Future<UserModel> signInWithEmailAndPassword(String email, String password) async {
    final auth = _auth;
    final firestore = _firestore;
    final cleanEmail = email.trim().toLowerCase();

    if (auth != null) {
      try {
        final cred = await auth.signInWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser == null) {
          throw Exception('Sign in failed: no user returned from Firebase.');
        }

        try {
          await fbUser.reload();
        } catch (_) {}

        final refreshedUser = auth.currentUser ?? fbUser;
        _currentUser = await _loadUserProfile(refreshedUser);
        _controller.add(_currentUser);
        return _currentUser!;
      } on FirebaseAuthException catch (e) {
        // If Firebase Auth returned 'invalid-credential' (due to email enumeration protection),
        // check Firestore to distinguish if the account exists (wrong password) or not (user not found).
        if ((e.code == 'invalid-credential' || e.code == 'invalid-credentials') && firestore != null) {
          try {
            final userQuery = await firestore
                .collection('users')
                .where('email', isEqualTo: cleanEmail)
                .limit(1)
                .get();

            if (userQuery.docs.isNotEmpty) {
              throw FirebaseAuthException(
                code: 'wrong-password',
                message: 'Wrong password. Please check your password and try again.',
              );
            } else {
              throw FirebaseAuthException(
                code: 'user-not-found',
                message: 'No account found with this email. Please check your email or create an account.',
              );
            }
          } on FirebaseAuthException {
            rethrow;
          } catch (_) {
            rethrow;
          }
        }
        rethrow;
      }
    } else {
      // Fallback for headless testing
      await Future.delayed(const Duration(milliseconds: 100));
      final trimmed = cleanEmail;
      if (password == 'wrong_password') {
        throw FirebaseAuthException(
          code: 'wrong-password',
          message: 'Wrong password. Please check your password and try again.',
        );
      }
      if (trimmed == 'notfound@example.com') {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'No account found with this email. Please check your email or register.',
        );
      }
      if (trimmed == 'invalid@example.com') {
        throw FirebaseAuthException(
          code: 'invalid-credential',
          message: 'Invalid credentials. Please verify your email and password and try again.',
        );
      }
      _currentUser = defaultCustomer.copyWith(email: trimmed);
      _controller.add(_currentUser);
      return _currentUser!;
    }
  }

  @override
  Future<UserModel> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String fullName,
    required String country,
    String? referralCode,
  }) async {
    final auth = _auth;
    final firestore = _firestore;
    final cleanEmail = email.trim().toLowerCase();

    if (auth != null) {
      // Pre-check if email already exists in Firestore
      if (firestore != null) {
        try {
          final existing = await firestore
              .collection('users')
              .where('email', isEqualTo: cleanEmail)
              .limit(1)
              .get();
          if (existing.docs.isNotEmpty) {
            throw FirebaseAuthException(
              code: 'email-already-in-use',
              message: 'This email address is already registered. Please sign in instead.',
            );
          }
        } on FirebaseAuthException {
          rethrow;
        } catch (e) {
          debugPrint('Notice pre-checking email in Firestore: $e');
        }
      }

      // 1. Create user in Firebase Authentication
      final cred = await auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final fbUser = cred.user;
      if (fbUser == null) {
        throw Exception('Registration failed: no user returned from Firebase.');
      }

      // 2. Set Firebase Auth display name
      if (fullName.trim().isNotEmpty) {
        try {
          await fbUser.updateDisplayName(fullName.trim());
        } catch (_) {}
      }

      // 3. Send email verification link
      try {
        await fbUser.sendEmailVerification();
      } catch (e) {
        debugPrint('Notice sending verification email: $e');
      }

      // 4. Construct user profile with unique referral code
      final initialCurrency = CurrencyService.getCurrencyForCountry(country).code;
      final ownReferralCode = ReferralService.generateCode(fbUser.uid, fullName.trim());
      final now = DateTime.now();
      var userModel = UserModel(
        id: fbUser.uid,
        email: email.trim().toLowerCase(),
        fullName: fullName.trim(),
        country: country,
        currency: initialCurrency,
        role: UserRole.customer,
        accountStatus: AccountStatus.active,
        verificationStatus: VerificationStatus.notStarted,
        isEmailVerified: fbUser.emailVerified,
        createdAt: now,
        referralCode: ownReferralCode,
      );

      // 5. Save comprehensive user profile to Cloud Firestore
      if (firestore != null) {
        try {
          final firestoreData = <String, dynamic>{
            'userId': fbUser.uid,
            'id': fbUser.uid,
            'email': email.trim().toLowerCase(),
            'fullName': fullName.trim(),
            'country': country,
            'role': 'user', // create role as user
            'verified': fbUser.emailVerified, // verified boolean
            'isEmailVerified': fbUser.emailVerified,
            'datesignup': now.toIso8601String(), // datesignup
            'createdAt': now.toIso8601String(),
            'updatedAt': now.toIso8601String(),
            'lastLoginAt': now.toIso8601String(),
            'accountStatus': 'active',
            'verificationStatus': 'notStarted',
            'phoneNumber': null,
            'profileImage': null,
            'walletBalance': 0.0,
            'currency': initialCurrency,
            'authProvider': 'password',
            'activeEsimsCount': 0,
            'activeNumbersCount': 0,
            'referralCode': ownReferralCode,
            'referralBonusCredit': 0.0,
            'referralRewarded': false,
          };

          String? linkedReferrerId;
          String? usedCode;

          // Validate friend's referral code if provided (Get $1.50 Bonus)
          if (referralCode != null && referralCode.trim().isNotEmpty) {
            final cleanCode = referralCode.trim().toUpperCase();
            try {
              final codeDoc = await firestore.collection('referral_codes').doc(cleanCode).get();
              if (codeDoc.exists) {
                final referrerUserId = codeDoc.data()?['userId']?.toString();
                if (referrerUserId != null &&
                    referrerUserId.isNotEmpty &&
                    referrerUserId != fbUser.uid) {
                  linkedReferrerId = referrerUserId;
                  usedCode = cleanCode;
                  firestoreData['referredBy'] = referrerUserId;
                  firestoreData['referralCodeUsed'] = cleanCode;
                  firestoreData['referralBonusCredit'] = ReferralService.welcomeBonusUsd;
                  userModel = userModel.copyWith(
                    referredBy: referrerUserId,
                    referralCodeUsed: cleanCode,
                    referralBonusCredit: ReferralService.welcomeBonusUsd,
                  );
                }
              }
            } catch (refErr) {
              debugPrint('Notice looking up referral code: $refErr');
            }
          }

          // Save user doc FIRST so Firestore security rules recognize `referredBy`
          await firestore.collection('users').doc(fbUser.uid).set(firestoreData);

          // Register user's own referral code in referral_codes & referrals
          try {
            await firestore.collection('referral_codes').doc(ownReferralCode).set({
              'userId': fbUser.uid,
              'code': ownReferralCode,
              'createdAt': FieldValue.serverTimestamp(),
            });
            await firestore.collection('referrals').doc(fbUser.uid).set({
              'userId': fbUser.uid,
              'referralCode': ownReferralCode,
              'totalInvited': 0,
              'totalConverted': 0,
              'totalEarnedUsd': 0.0,
              'pendingRewardsUsd': 0.0,
              'rewardPerReferralUsd': 3.0,
              'isAffiliate': false,
              'affiliateCommissionRate': 0.10,
              'referrals': [],
            }, SetOptions(merge: true));
          } catch (ownRefErr) {
            debugPrint('Notice initializing own referral profile: $ownRefErr');
          }

          // Link referral entry on referrer's account
          if (linkedReferrerId != null && usedCode != null) {
            try {
              final displayName = fullName.trim().isNotEmpty ? fullName.trim() : 'Friend';
              final entry = {
                'refereeUserId': fbUser.uid,
                'refereeName': displayName,
                'refereeEmail': cleanEmail,
                'joinedAt': now.toIso8601String(),
                'hasPurchased': false,
                'rewardEarnedUsd': 0.0,
              };

              final referrerDocRef = firestore.collection('referrals').doc(linkedReferrerId);
              final referrerSnap = await referrerDocRef.get();
              if (referrerSnap.exists) {
                await referrerDocRef.update({
                  'totalInvited': FieldValue.increment(1),
                  'pendingRewardsUsd': FieldValue.increment(ReferralService.maxOneTimeRewardUsd),
                  'referrals': FieldValue.arrayUnion([entry]),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
              } else {
                await referrerDocRef.set({
                  'userId': linkedReferrerId,
                  'referralCode': usedCode,
                  'rewardPerReferralUsd': 3.0,
                  'totalInvited': 1,
                  'totalConverted': 0,
                  'totalEarnedUsd': 0.0,
                  'pendingRewardsUsd': ReferralService.maxOneTimeRewardUsd,
                  'isAffiliate': false,
                  'affiliateCommissionRate': 0.10,
                  'referrals': [entry],
                  'updatedAt': FieldValue.serverTimestamp(),
                });
              }

              // Notify referrer immediately on signup
              final signupNotifId = 'notif_ref_signup_${fbUser.uid}';
              final signupNotif = {
                'id': signupNotifId,
                'userId': linkedReferrerId,
                'title': 'New Referral Signup! 🎉',
                'body': '$displayName signed up using your code ($usedCode). You\'ll earn up to \$${ReferralService.maxOneTimeRewardUsd.toStringAsFixed(2)} on their 1st purchase!',
                'type': 'referral',
                'isRead': false,
                'actionRoute': '/referrals',
                'createdAt': now.toIso8601String(),
              };
              try {
                await firestore
                    .collection('users')
                    .doc(linkedReferrerId)
                    .collection('notifications')
                    .doc(signupNotifId)
                    .set(signupNotif);
              } catch (_) {}
              try {
                await firestore.collection('notifications').doc(signupNotifId).set({
                  ...signupNotif,
                  'createdAt': FieldValue.serverTimestamp(),
                });
              } catch (_) {}
            } catch (refLinkErr) {
              debugPrint('Notice linking referral entry: $refLinkErr');
            }
          }

          // Initialize empty wallet document for user
          await firestore.collection('wallets').doc(fbUser.uid).set({
            'userId': fbUser.uid,
            'balance': 0.0,
            'currency': initialCurrency,
            'isFrozen': false,
            'lastUpdatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } catch (e) {
          debugPrint('Notice saving user to Firestore: $e');
        }
      }

      _currentUser = userModel;
      _controller.add(_currentUser);
      unawaited(_triggerWelcomeEmail(fbUser));
      return userModel;
    } else {
      // Fallback for headless testing
      await Future.delayed(const Duration(milliseconds: 100));
      final cleanEmail = email.trim().toLowerCase();
      if (cleanEmail == 'existing@example.com' ||
          cleanEmail == defaultCustomer.email ||
          cleanEmail == defaultAdmin.email) {
        throw FirebaseAuthException(
          code: 'email-already-in-use',
          message: 'This email address is already registered. Please sign in instead.',
        );
      }
      final initialCurrency = CurrencyService.getCurrencyForCountry(country).code;
      _currentUser = UserModel(
        id: 'user-${DateTime.now().millisecondsSinceEpoch}',
        email: email.trim().toLowerCase(),
        fullName: fullName.trim(),
        country: country,
        currency: initialCurrency,
        role: UserRole.customer,
        accountStatus: AccountStatus.active,
        verificationStatus: VerificationStatus.notStarted,
        isEmailVerified: false,
        createdAt: DateTime.now(),
      );
      _controller.add(_currentUser);
      return _currentUser!;
    }
  }

  Future<void> _triggerWelcomeEmail(User fbUser) async {
    if (kIsWeb) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final token = await fbUser.getIdToken();
      if (token == null || token.isEmpty) return;
      final req = await client.postUrl(
        Uri.parse('https://simsdey.com/api/proxy.php?action=send_welcome_email'),
      );
      req.headers.set('Authorization', 'Bearer $token');
      req.headers.set('Content-Type', 'application/json');
      req.add(utf8.encode('{}'));
      await req.close().timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('[AuthService] Welcome email trigger notice: $e');
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    final auth = _auth;
    if (auth != null) {
      final fbUser = auth.currentUser;
      if (fbUser != null) {
        await fbUser.sendEmailVerification();
      }
    }
  }

  @override
  Future<bool> reloadAndCheckEmailVerified() async {
    final auth = _auth;
    final firestore = _firestore;
    bool isVerified = false;

    if (auth != null) {
      final fbUser = auth.currentUser;
      if (fbUser != null) {
        try {
          await fbUser.reload();
        } catch (_) {}
        final refreshed = auth.currentUser ?? fbUser;
        isVerified = refreshed.emailVerified;

        // Also verify against Cloud Firestore document
        if (!isVerified && firestore != null) {
          try {
            final doc = await firestore.collection('users').doc(fbUser.uid).get();
            if (doc.exists && doc.data() != null) {
              final data = doc.data()!;
              isVerified = (data['verified'] as bool?) == true ||
                  (data['isEmailVerified'] as bool?) == true ||
                  data['verificationStatus'] == 'approved';
            }
          } catch (_) {}
        }

        if (isVerified && _currentUser != null) {
          _currentUser = _currentUser!.copyWith(
            isEmailVerified: true,
            verificationStatus: VerificationStatus.approved,
            updatedAt: DateTime.now(),
          );
          if (firestore != null) {
            try {
              await firestore.collection('users').doc(fbUser.uid).update({
                'isEmailVerified': true,
                'verified': true,
                'verificationStatus': 'approved',
                'updatedAt': DateTime.now().toIso8601String(),
              });
            } catch (_) {}
          }
          _controller.add(_currentUser);
          return true;
        }
      }
    } else {
      isVerified = _currentUser?.isEmailVerified ?? false;
    }
    return isVerified;
  }

  @override
  Future<void> simulateVerifyEmail() async {
    if (_currentUser == null) return;
    _currentUser = _currentUser!.copyWith(
      isEmailVerified: true,
      verificationStatus: VerificationStatus.approved,
      updatedAt: DateTime.now(),
    );
    final firestore = _firestore;
    if (firestore != null) {
      try {
        await firestore.collection('users').doc(_currentUser!.id).update({
          'isEmailVerified': true,
          'verified': true,
          'verificationStatus': 'approved',
          'updatedAt': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
    }
    _controller.add(_currentUser);
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    final auth = _auth;
    if (auth != null) {
      final googleProvider = GoogleAuthProvider();
      UserCredential cred;
      if (kIsWeb) {
        cred = await auth.signInWithPopup(googleProvider);
      } else {
        cred = await auth.signInWithProvider(googleProvider);
      }
      final fbUser = cred.user;
      if (fbUser == null) {
        throw Exception('Google Sign-in failed: no user returned.');
      }
      _currentUser = await _loadUserProfile(fbUser);
      _controller.add(_currentUser);
      return _currentUser!;
    } else {
      await Future.delayed(const Duration(milliseconds: 300));
      _currentUser = UserModel(
        id: 'google-user-${DateTime.now().millisecondsSinceEpoch}',
        email: 'google.user@example.com',
        fullName: 'Google User',
        country: 'US',
        role: UserRole.customer,
        accountStatus: AccountStatus.active,
        verificationStatus: VerificationStatus.approved,
        createdAt: DateTime.now(),
      );
      _controller.add(_currentUser);
      return _currentUser!;
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    final auth = _auth;
    if (auth != null) {
      await auth.sendPasswordResetEmail(email: email.trim());
    }
  }

  @override
  Future<void> signOut() async {
    _stopListeningToUserDocument();
    final auth = _auth;
    if (auth != null) {
      await auth.signOut();
    }
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? country,
    String? profileImage,
  }) async {
    if (_currentUser == null) return;
    final updated = _currentUser!.copyWith(
      fullName: fullName,
      phoneNumber: phoneNumber,
      country: country,
      profileImage: profileImage,
      updatedAt: DateTime.now(),
    );

    final auth = _auth;
    if (auth != null && auth.currentUser != null) {
      if (fullName != null && fullName.isNotEmpty) {
        try {
          await auth.currentUser!.updateDisplayName(fullName);
        } catch (_) {}
      }
    }

    final firestore = _firestore;
    if (firestore != null) {
      try {
        await firestore.collection('users').doc(_currentUser!.id).update(updated.toMap());
      } catch (_) {}
    }

    _currentUser = updated;
    _controller.add(_currentUser);
  }

  @override
  Future<void> updateCurrency(String newCurrency) async {
    if (_currentUser == null) return;
    final updated = _currentUser!.copyWith(
      currency: newCurrency,
      updatedAt: DateTime.now(),
    );

    final firestore = _firestore;
    if (firestore != null && _currentUser != null) {
      try {
        await firestore.collection('users').doc(_currentUser!.id).update({
          'currency': newCurrency,
          'updatedAt': DateTime.now().toIso8601String(),
        });
        await firestore.collection('wallets').doc(_currentUser!.id).set({
          'currency': newCurrency,
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Notice updating currency in Firestore: $e');
      }
    }

    _currentUser = updated;
    _controller.add(_currentUser);
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    final auth = _auth;
    if (auth != null && auth.currentUser != null) {
      await auth.currentUser!.updatePassword(newPassword);
    }
    final firestore = _firestore;
    if (firestore != null && _currentUser != null) {
      try {
        await firestore.collection('users').doc(_currentUser!.id).update({
          'updatedAt': DateTime.now().toIso8601String(),
        });
      } catch (e) {
        debugPrint('Notice updating password in Firestore: $e');
      }
    }
  }

  @override
  Future<void> submitIdentityVerification({
    required String idDocumentUrl,
    required String selfieUrl,
    String? addressDocumentUrl,
  }) async {
    if (_currentUser == null) return;
    final updated = _currentUser!.copyWith(
      verificationStatus: VerificationStatus.pending,
      idDocumentUrl: idDocumentUrl,
      selfieUrl: selfieUrl,
      addressDocumentUrl: addressDocumentUrl,
      updatedAt: DateTime.now(),
    );

    final firestore = _firestore;
    if (firestore != null) {
      try {
        await firestore.collection('users').doc(_currentUser!.id).update({
          'verificationStatus': VerificationStatus.pending.name,
          'idDocumentUrl': idDocumentUrl,
          'selfieUrl': selfieUrl,
          'addressDocumentUrl': addressDocumentUrl,
          'updatedAt': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
    }

    _currentUser = updated;
    _controller.add(_currentUser);
  }

  @override
  Future<void> deleteAccount() async {
    final auth = _auth;
    final firestore = _firestore;
    if (auth != null && auth.currentUser != null) {
      final uid = auth.currentUser!.uid;
      if (firestore != null) {
        try {
          await firestore.collection('users').doc(uid).delete();
        } catch (_) {}
      }
      await auth.currentUser!.delete();
    }
    _currentUser = null;
    _controller.add(null);
  }

  /// Switch user role for testing Admin and Customer portals
  void switchDemoUserRole(UserRole role) {
    if (role == UserRole.superAdmin || role == UserRole.admin) {
      _currentUser = defaultAdmin.copyWith(role: role);
    } else {
      _currentUser = defaultCustomer.copyWith(role: role);
    }
    _controller.add(_currentUser);
  }

  void dispose() {
    _fbAuthSub?.cancel();
    _controller.close();
  }
}
