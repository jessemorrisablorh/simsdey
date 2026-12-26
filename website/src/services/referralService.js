import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  onSnapshot,
  runTransaction,
  increment,
  arrayUnion,
  serverTimestamp,
  collection,
} from 'firebase/firestore';
import { db } from '../firebase';

export const MIN_REFERRAL_ORDER_USD = 12.0;
export const WELCOME_BONUS_USD = 1.50;
export const MAX_REFERRAL_REWARD_USD = 1.25;

const round2 = (val) => Math.round((Number(val) || 0) * 100) / 100;

/**
 * One-time micro-reward paid to a referrer on their friend's VERY FIRST completed purchase.
 * Scales safely across Quick OTPs ($0.50+) and eSIMs ($5+ / $12+) while keeping admin margins intact.
 */
export function calculateOneTimeReferralRewardUsd(orderValueUsd) {
  const val = round2(orderValueUsd);
  if (val >= 12.0) return 1.25;
  if (val >= 5.0) return 0.50;
  if (val >= 2.0) return 0.25;
  if (val >= 0.50) return 0.10;
  return 0.0;
}

/**
 * Generates a clean, viral referral code matching Flutter ReferralService.generateCode:
 * e.g. SIMS-ALE-8F2B
 */
export function generateReferralCode(userId = '', fullName = '') {
  const cleanName = (fullName || '').replace(/[^a-zA-Z]/g, '').toUpperCase();
  const prefix = cleanName.length >= 3 ? cleanName.substring(0, 3) : 'VIP';
  const suffix = (userId || '').replace(/[^a-zA-Z0-9]/g, '').toUpperCase();
  const tail = suffix.length >= 4 ? suffix.substring(0, 4) : '2026';
  return `SIMS-${prefix}-${tail}`;
}

/**
 * Ensures the user has a `referrals/{uid}` profile, `referral_codes/{code}` lookup entry,
 * and `users/{uid}.referralCode` saved cleanly in Firestore.
 */
export async function ensureUserReferralProfile(userId, fullName = 'Traveler', preferredCode = '') {
  if (!userId) return null;

  try {
    const refDocRef = doc(db, 'referrals', userId);
    const refSnap = await getDoc(refDocRef);

    let resolvedCode = '';
    let resultData = null;

    if (refSnap.exists()) {
      const data = refSnap.data();
      resolvedCode = (data.referralCode || preferredCode || generateReferralCode(userId, fullName)).trim().toUpperCase();
      resultData = {
        userId,
        referralCode: resolvedCode,
        totalInvited: data.totalInvited || 0,
        totalConverted: data.totalConverted || 0,
        totalEarnedUsd: data.totalEarnedUsd || 0,
        pendingRewardsUsd: data.pendingRewardsUsd || 0,
        rewardPerReferralUsd: data.rewardPerReferralUsd || 3.0,
        isAffiliate: Boolean(data.isAffiliate),
        affiliateCommissionRate: data.affiliateCommissionRate || 0.10,
        referrals: Array.isArray(data.referrals) ? data.referrals : [],
      };
      if (!data.referralCode) {
        await setDoc(refDocRef, { referralCode: resolvedCode }, { merge: true });
      }
    } else {
      resolvedCode = (preferredCode || generateReferralCode(userId, fullName)).trim().toUpperCase();
      resultData = {
        userId,
        referralCode: resolvedCode,
        totalInvited: 0,
        totalConverted: 0,
        totalEarnedUsd: 0.0,
        pendingRewardsUsd: 0.0,
        rewardPerReferralUsd: 3.0,
        isAffiliate: false,
        affiliateCommissionRate: 0.10,
        referrals: [],
      };
      await setDoc(refDocRef, resultData, { merge: true });
    }

    // Ensure lookup document in `referral_codes/{resolvedCode}` exists
    try {
      const codeRef = doc(db, 'referral_codes', resolvedCode);
      const codeSnap = await getDoc(codeRef);
      if (!codeSnap.exists()) {
        await setDoc(codeRef, {
          userId,
          code: resolvedCode,
          createdAt: serverTimestamp(),
        });
      }
    } catch (e) {
      console.warn('[ReferralService] referral_codes sync notice:', e);
    }

    // Ensure `users/{userId}.referralCode` is synchronized
    try {
      await setDoc(
        doc(db, 'users', userId),
        { referralCode: resolvedCode },
        { merge: true }
      );
    } catch (_) { }

    return resultData;
  } catch (err) {
    console.warn('[ReferralService] ensureUserReferralProfile error:', err);
    return null;
  }
}

/**
 * Subscribe in real time to user's `referrals/{userId}` document
 */
export function subscribeToReferralData(userId, callback) {
  if (!userId) {
    callback(null);
    return () => { };
  }

  const refDocRef = doc(db, 'referrals', userId);
  return onSnapshot(
    refDocRef,
    (snap) => {
      if (snap.exists()) {
        const data = snap.data();
        callback({
          userId: snap.id,
          referralCode: data.referralCode || generateReferralCode(userId, ''),
          totalInvited: data.totalInvited || 0,
          totalConverted: data.totalConverted || 0,
          totalEarnedUsd: data.totalEarnedUsd || 0,
          pendingRewardsUsd: data.pendingRewardsUsd || 0,
          rewardPerReferralUsd: data.rewardPerReferralUsd || 3.0,
          isAffiliate: Boolean(data.isAffiliate),
          affiliateCommissionRate: data.affiliateCommissionRate || 0.10,
          referrals: Array.isArray(data.referrals) ? data.referrals : [],
        });
      } else {
        callback({
          userId,
          referralCode: generateReferralCode(userId, ''),
          totalInvited: 0,
          totalConverted: 0,
          totalEarnedUsd: 0,
          pendingRewardsUsd: 0,
          rewardPerReferralUsd: 3.0,
          isAffiliate: false,
          affiliateCommissionRate: 0.10,
          referrals: [],
        });
      }
    },
    (err) => {
      console.warn('[ReferralService] subscribeToReferralData error:', err);
    }
  );
}

/**
 * Validate and apply a friend's referral code during signup or post-signup on /referrals
 */
export async function redeemReferralCode({
  code,
  refereeUserId,
  refereeName,
  refereeEmail,
}) {
  const cleanCode = (code || '').trim().toUpperCase();
  if (!cleanCode || !refereeUserId) {
    return { success: false, message: 'Please enter a valid referral code.' };
  }

  try {
    const codeSnap = await getDoc(doc(db, 'referral_codes', cleanCode));
    if (!codeSnap.exists()) {
      return { success: false, message: 'Referral code not found. Double-check and try again.' };
    }

    const referrerUserId = codeSnap.data()?.userId;
    if (!referrerUserId) {
      return { success: false, message: 'Invalid referral code owner.' };
    }
    if (referrerUserId === refereeUserId) {
      return { success: false, message: 'You cannot redeem your own referral code.' };
    }

    const refereeRef = doc(db, 'users', refereeUserId);
    const refereeSnap = await getDoc(refereeRef);
    const existingReferrer = refereeSnap.exists() ? refereeSnap.data()?.referredBy : null;
    if (existingReferrer) {
      return { success: false, message: 'You have already redeemed a referral welcome bonus.' };
    }

    // 1. Write referredBy + welcome bonus on referee FIRST so Firestore rules permit updating referrer
    await setDoc(
      refereeRef,
      {
        referredBy: referrerUserId,
        referralCodeUsed: cleanCode,
        referralBonusCredit: WELCOME_BONUS_USD,
        referralRewarded: false,
        updatedAt: new Date().toISOString(),
      },
      { merge: true }
    );

    // 2. Record pending referral on referrer's `referrals/{referrerUserId}` document
    const referrerRef = doc(db, 'referrals', referrerUserId);
    const referrerSnap = await getDoc(referrerRef);
    const existingList = referrerSnap.exists() && Array.isArray(referrerSnap.data()?.referrals)
      ? referrerSnap.data().referrals
      : [];
    const alreadyListed = existingList.some((r) => r?.refereeUserId === refereeUserId);

    if (!alreadyListed) {
      const entry = {
        refereeUserId,
        refereeName: (refereeName || '').trim() || 'Friend',
        refereeEmail: (refereeEmail || '').trim().toLowerCase(),
        joinedAt: new Date().toISOString(),
        hasPurchased: false,
        rewardEarnedUsd: 0.0,
      };

      await setDoc(
        referrerRef,
        {
          userId: referrerUserId,
          referralCode: cleanCode,
          rewardPerReferralUsd: 3.0,
          totalInvited: increment(1),
          pendingRewardsUsd: increment(MAX_REFERRAL_REWARD_USD),
          referrals: arrayUnion(entry),
        },
        { merge: true }
      );
    }

    return {
      success: true,
      referrerUserId,
      welcomeBonusUsd: WELCOME_BONUS_USD,
      message: `$${WELCOME_BONUS_USD.toFixed(2)} welcome bonus activated! It applies on your first $${MIN_REFERRAL_ORDER_USD.toFixed(0)}+ order, and your friend earns on your first purchase.`,
    };
  } catch (err) {
    console.error('[ReferralService] redeemReferralCode error:', err);
    return { success: false, message: 'Unable to redeem code right now. Please try again.' };
  }
}

/**
 * Submit Creator & Affiliate Partner application (queued as 'pending' for admin approval)
 */
export async function applyForAffiliate({
  userId,
  channelOrProfileLink,
  estimatedAudience,
}) {
  if (!userId) throw new Error('Please sign in first.');

  await setDoc(
    doc(db, 'affiliate_applications', userId),
    {
      userId,
      channel: (channelOrProfileLink || '').trim(),
      audience: (estimatedAudience || '').trim(),
      status: 'pending',
      appliedAt: serverTimestamp(),
    },
    { merge: true }
  );

  return true;
}

/**
 * Calculate $3.00 welcome bonus discount against an order's USD price.
 * Only applies when original order price >= MIN_REFERRAL_ORDER_USD ($12.00)
 * so margins on SMS OTPs, micro-passes, and small plans stay protected.
 */
export function calculateReferralDiscount(
  userProfile,
  originalPriceUsd,
  minOrderUsd = MIN_REFERRAL_ORDER_USD
) {
  const original = round2(originalPriceUsd);
  const availableCredit = Number(userProfile?.referralBonusCredit || 0);
  const meetsMinimumOrder = original >= minOrderUsd && original > 0;
  if (availableCredit <= 0 || original <= 0 || !meetsMinimumOrder) {
    return {
      originalPriceUsd: original,
      discountUsd: 0,
      payableUsd: original,
      meetsMinimumOrder,
      minOrderUsd,
    };
  }
  const discountUsd = round2(Math.min(availableCredit, original));
  const payableUsd = round2(Math.max(0, original - discountUsd));
  return {
    originalPriceUsd: original,
    discountUsd,
    payableUsd,
    meetsMinimumOrder: true,
    minOrderUsd,
  };
}

/**
 * Atomically deduct used referral bonus credit from `users/{userId}`
 */
export async function consumeReferralBonusCredit(userId, creditUsedUsd) {
  if (!userId || !creditUsedUsd || creditUsedUsd <= 0) return 0;
  try {
    let consumed = 0;
    await runTransaction(db, async (tx) => {
      const userRef = doc(db, 'users', userId);
      const snap = await tx.get(userRef);
      if (!snap.exists()) return;
      const currentCredit = Number(snap.data()?.referralBonusCredit || 0);
      if (currentCredit <= 0) return;

      consumed = round2(Math.min(currentCredit, creditUsedUsd));
      const remaining = round2(Math.max(0, currentCredit - consumed));
      tx.update(userRef, {
        referralBonusCredit: remaining,
        updatedAt: new Date().toISOString(),
      });
    });
    return consumed;
  } catch (err) {
    console.warn('[ReferralService] consumeReferralBonusCredit notice:', err);
    return 0;
  }
}

/**
 * Reward referrer upon referee purchase:
 * - First completed purchase >= $0.50: unlocks a ONE-TIME micro-reward
 *   ($0.10 for $0.50-$1.99, $0.25 for $2.00-$4.99, $0.50 for $5.00-$11.99, $1.25 for $12.00+).
 * - Subsequent purchases: $0.00 for standard users (one-time only);
 *   10% commission on net cash paid if referrer is an approved Affiliate.
 */
export async function rewardReferrerOnPurchase({
  refereeUserId,
  purchaseAmountUsd,
  originalOrderUsd,
}) {
  if (!refereeUserId) return;

  const orderValueUsd = round2(originalOrderUsd ?? purchaseAmountUsd);
  const netPaidUsd = round2(purchaseAmountUsd);
  const baseMicroReward = calculateOneTimeReferralRewardUsd(orderValueUsd);

  try {
    const userRef = doc(db, 'users', refereeUserId);
    const userSnap = await getDoc(userRef);
    if (!userSnap.exists()) return;

    const userData = userSnap.data() || {};
    const referrerUserId = userData.referredBy;
    const refereeName = userData.fullName || 'Your friend';

    if (!referrerUserId || referrerUserId === refereeUserId) return;

    const referrerRef = doc(db, 'referrals', referrerUserId);
    const referrerSnap = await getDoc(referrerRef);
    if (!referrerSnap.exists()) return;

    const refData = referrerSnap.data() || {};
    const isAffiliate = Boolean(refData.isAffiliate);
    const commissionRate = Number(refData.affiliateCommissionRate || 0.10);
    const currentPending = Number(refData.pendingRewardsUsd || 0);
    const rawList = Array.isArray(refData.referrals) ? refData.referrals : [];
    const alreadyConvertedInList = rawList.some(
      (item) => item && item.refereeUserId === refereeUserId && item.hasPurchased === true
    );
    const alreadyRewarded = Boolean(userData.referralRewarded) || alreadyConvertedInList;

    let shouldUnlockBaseReward = !alreadyRewarded && baseMicroReward > 0 && netPaidUsd > 0;
    const baseTxId = `tx_ref_base_${refereeUserId}`;
    const baseTxRef = doc(db, 'transactions', baseTxId);
    if (shouldUnlockBaseReward) {
      try {
        const existingTx = await getDoc(baseTxRef);
        if (existingTx.exists()) {
          shouldUnlockBaseReward = false;
        }
      } catch (_) { }
    }

    let totalReward = 0;
    if (shouldUnlockBaseReward) {
      const affiliateBonus = isAffiliate && netPaidUsd > 0 ? round2(netPaidUsd * commissionRate) : 0;
      totalReward = round2(baseMicroReward + affiliateBonus);
    } else if (isAffiliate && netPaidUsd > 0) {
      totalReward = round2(netPaidUsd * commissionRate);
    }

    if (totalReward <= 0) return;

    // Record deterministic ledger transaction FIRST on one-time base unlock so duplicate payout is rejected
    const txId = shouldUnlockBaseReward
      ? baseTxId
      : `tx_ref_aff_${Date.now()}_${refereeUserId.substring(0, 4)}`;
    await setDoc(doc(db, 'transactions', txId), {
      userId: referrerUserId,
      type: 'promotionCredit',
      amount: totalReward,
      currency: 'USD',
      status: 'completed',
      description: shouldUnlockBaseReward
        ? `Referral Reward: ${refereeName} first order ($${orderValueUsd.toFixed(2)})`
        : `Affiliate 10% Commission: ${refereeName} purchase`,
      referenceId: refereeUserId,
      createdAt: serverTimestamp(),
    });

    // Update referee entry inside `referrals` array
    let found = false;
    const updatedList = rawList.map((item) => {
      if (item && item.refereeUserId === refereeUserId) {
        found = true;
        return {
          ...item,
          hasPurchased: Boolean(item.hasPurchased) || shouldUnlockBaseReward,
          rewardEarnedUsd: round2(Number(item.rewardEarnedUsd || 0) + totalReward),
        };
      }
      return item;
    });

    if (shouldUnlockBaseReward && !found) {
      updatedList.push({
        refereeUserId,
        refereeName,
        refereeEmail: userData.email || '',
        joinedAt: new Date().toISOString(),
        hasPurchased: true,
        rewardEarnedUsd: totalReward,
      });
    }

    const refUpdates = {
      totalEarnedUsd: increment(totalReward),
      referrals: updatedList,
    };
    if (shouldUnlockBaseReward) {
      refUpdates.totalConverted = increment(1);
      refUpdates.pendingRewardsUsd = round2(Math.max(0, currentPending - MAX_REFERRAL_REWARD_USD));
    }

    await updateDoc(referrerRef, refUpdates);

    if (shouldUnlockBaseReward) {
      try {
        await updateDoc(userRef, { referralRewarded: true });
      } catch (_) { }
    }

    // Credit referrer's wallet balance directly
    await setDoc(
      doc(db, 'wallets', referrerUserId),
      {
        userId: referrerUserId,
        balance: increment(totalReward),
        lastUpdatedAt: serverTimestamp(),
      },
      { merge: true }
    );

    // Notify referrer across both mobile (subcollection -> FCM trigger) & web
    const notifId = `notif_ref_${Date.now()}`;
    const notifPayload = {
      id: notifId,
      userId: referrerUserId,
      title: shouldUnlockBaseReward
        ? `You Earned $${totalReward.toFixed(2)} Referral Cash!`
        : 'Affiliate Commission Earned!',
      body: shouldUnlockBaseReward
        ? `${refereeName} completed their first qualifying order! $${totalReward.toFixed(2)} USD has been credited to your wallet.`
        : `${refereeName} completed an order. You earned $${totalReward.toFixed(2)} USD commission!`,
      type: 'referral',
      isRead: false,
      actionRoute: '/referrals',
      createdAt: new Date().toISOString(),
    };

    try {
      await setDoc(doc(db, 'users', referrerUserId, 'notifications', notifId), notifPayload);
    } catch (_) { }
    try {
      await setDoc(doc(collection(db, 'notifications'), notifId), {
        ...notifPayload,
        createdAt: serverTimestamp(),
      });
    } catch (_) { }
  } catch (err) {
    console.warn('[ReferralService] rewardReferrerOnPurchase notice:', err);
  }
}
