import 'dart:convert';
import 'package:drift/drift.dart' as drift;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../database/app_database.dart';
import 'entitlement_model.dart';

const kSubscriptionTierKey = 'subscription_tier';
const kTrialStartDateKey = 'trial_start_date';
const kTrialDurationDaysKey = 'trial_duration_days';
const kLastObservedTimeKey = 'last_observed_time';
const kPostTrialOfferExpiryKey = 'post_trial_offer_expiry';
const kHasUsedTrialKey = 'has_used_trial';
const kSubscriptionExpiryKey = 'subscription_expiry_date';
const kSubscriptionPlanKey = 'subscription_plan';
const kRedeemedCodeKey = 'redeemed_access_code';
const kLastPaymentUtrKey = 'last_payment_utr';
const kLastPaymentReceiptKey = 'last_payment_receipt';

/// Known promo / access voucher codes for beta launches, conferences, and manual activations.
final Map<String, ({String plan, int durationMonths})> kValidPromoCodes = {
  'CLINICBETA2026': (plan: 'annual_promo', durationMonths: 12),
  'LIFETIMEPRO': (plan: 'lifetime', durationMonths: 1200), // 100 years
  'PRO1YEAR': (plan: 'annual_voucher', durationMonths: 12),
  'AYUSH2026': (plan: 'ayush_scholarship', durationMonths: 12),
  'TESTPRO': (plan: 'qa_testing', durationMonths: 1),
};

/// Service managing doctor subscription tiers, tamper-proof Pro trials,
/// 24-hour special offers, UPI activations, and triple-redundant persistence.
class EntitlementService {
  const EntitlementService();

  static const _allEntitlementKeys = [
    kSubscriptionTierKey,
    kTrialStartDateKey,
    kTrialDurationDaysKey,
    kLastObservedTimeKey,
    kPostTrialOfferExpiryKey,
    kHasUsedTrialKey,
    kSubscriptionExpiryKey,
    kSubscriptionPlanKey,
    kRedeemedCodeKey,
    kLastPaymentUtrKey,
    kLastPaymentReceiptKey,
  ];

  /// Persist key-value pairs to secondary and tertiary storage (FlutterSecureStorage & Hive).
  Future<void> _persistToBackup(Map<String, String> values) async {
    try {
      const storage = FlutterSecureStorage();
      for (final entry in values.entries) {
        await storage.write(key: entry.key, value: entry.value);
      }
    } catch (_) {}

    try {
      if (Hive.isBoxOpen('settings')) {
        final box = Hive.box('settings');
        for (final entry in values.entries) {
          box.put(entry.key, entry.value);
        }
      }
    } catch (_) {}
  }

  /// Parse the current entitlement state from the local SQLite settings table,
  /// with automatic anti-tamper clock check and self-healing recovery.
  Future<EntitlementState> getEntitlementState(AppDatabase db) async {
    final rows =
        await (db.select(db.settings)
          ..where((t) => t.key.isIn(_allEntitlementKeys))).get();

    var state = _parseRows(rows);

    // Self-healing: If SQLite tier is Free, check hardware secure storage and Hive
    // to verify if a valid Pro license was previously stored.
    if (state.tier == SubscriptionTier.free) {
      final recovered = await _tryRecoverFromBackup(db);
      if (recovered != null) {
        state = recovered;
      }
    }

    // Anti-tamper & trial expiry evaluation for active trials
    if (state.tier == SubscriptionTier.proTrial) {
      final now = DateTime.now();
      var highestTime = state.lastObservedTime ?? state.trialStartDate ?? now;

      // Monotonic forward-only clock: if current clock is newer, advance high-water mark
      if (now.isAfter(highestTime)) {
        highestTime = now;
        await _recordSingleSetting(
          db,
          kLastObservedTimeKey,
          highestTime.toIso8601String(),
        );
      }

      // Check if trial period has elapsed (using highest observed time to prevent rollback cheats)
      final trialStart = state.trialStartDate ?? now;
      final trialExpiry = trialStart.add(
        Duration(days: state.trialDurationDays),
      );

      if (highestTime.isAfter(trialExpiry)) {
        // Trial has expired! Transition to proExpired and trigger 24h special discount offer
        final offerExpiry =
            state.postTrialOfferExpiryDate ??
            highestTime.add(const Duration(hours: 24));

        await _recordSingleSetting(
          db,
          kSubscriptionTierKey,
          SubscriptionTier.proExpired.name,
        );
        await _recordSingleSetting(
          db,
          kPostTrialOfferExpiryKey,
          offerExpiry.toIso8601String(),
        );

        state = state.copyWith(
          tier: SubscriptionTier.proExpired,
          lastObservedTime: highestTime,
          postTrialOfferExpiryDate: offerExpiry,
        );
      } else {
        state = state.copyWith(lastObservedTime: highestTime);
      }
    }

    return state;
  }

  /// Watch reactive entitlement state changes via Drift stream.
  Stream<EntitlementState> watchEntitlementState(AppDatabase db) {
    return (db.select(db.settings)
      ..where((t) => t.key.isIn(_allEntitlementKeys))).watch().map(_parseRows);
  }

  EntitlementState _parseRows(List<Setting> rows) {
    String? tierStr;
    DateTime? trialStart;
    int trialDuration = EntitlementState.defaultTrialDurationDays;
    DateTime? lastObserved;
    DateTime? offerExpiry;
    bool hasUsedTrial = false;
    DateTime? expiry;
    String? plan;
    String? code;
    String? utr;

    for (final row in rows) {
      if (row.key == kSubscriptionTierKey) tierStr = row.value;
      if (row.key == kTrialStartDateKey && row.value.isNotEmpty) {
        trialStart = DateTime.tryParse(row.value);
      }
      if (row.key == kTrialDurationDaysKey && row.value.isNotEmpty) {
        trialDuration =
            int.tryParse(row.value) ??
            EntitlementState.defaultTrialDurationDays;
      }
      if (row.key == kLastObservedTimeKey && row.value.isNotEmpty) {
        lastObserved = DateTime.tryParse(row.value);
      }
      if (row.key == kPostTrialOfferExpiryKey && row.value.isNotEmpty) {
        offerExpiry = DateTime.tryParse(row.value);
      }
      if (row.key == kHasUsedTrialKey) {
        hasUsedTrial = row.value == 'true';
      }
      if (row.key == kSubscriptionExpiryKey && row.value.isNotEmpty) {
        expiry = DateTime.tryParse(row.value);
      }
      if (row.key == kSubscriptionPlanKey) plan = row.value;
      if (row.key == kRedeemedCodeKey) code = row.value;
      if (row.key == kLastPaymentUtrKey) utr = row.value;
    }

    SubscriptionTier tier = SubscriptionTier.free;
    if (tierStr != null) {
      switch (tierStr) {
        case 'proActive':
        case 'pro':
          tier = SubscriptionTier.proActive;
          break;
        case 'proTrial':
        case 'trial':
          tier = SubscriptionTier.proTrial;
          break;
        case 'proExpired':
        case 'expired':
          tier = SubscriptionTier.proExpired;
          break;
        default:
          tier = SubscriptionTier.free;
      }
    }

    // If trial start is present, user has used trial
    if (trialStart != null) {
      hasUsedTrial = true;
    }

    return EntitlementState(
      tier: tier,
      trialStartDate: trialStart,
      trialDurationDays: trialDuration,
      lastObservedTime: lastObserved,
      postTrialOfferExpiryDate: offerExpiry,
      hasUsedTrial: hasUsedTrial,
      subscriptionExpiryDate: expiry,
      planName: plan,
      redeemedCode: code,
      lastPaymentUtr: utr,
    );
  }

  /// Start a Pro evaluation trial explicitly (e.g. from onboarding or locked feature CTA).
  Future<void> startTrial(AppDatabase db, {int durationDays = 14}) async {
    final now = DateTime.now();
    final values = {
      kSubscriptionTierKey: SubscriptionTier.proTrial.name,
      kTrialStartDateKey: now.toIso8601String(),
      kTrialDurationDaysKey: durationDays.toString(),
      kLastObservedTimeKey: now.toIso8601String(),
      kHasUsedTrialKey: 'true',
      kSubscriptionPlanKey: 'beta_${durationDays}day_trial',
    };

    for (final entry in values.entries) {
      await db
          .into(db.settings)
          .insert(
            SettingsCompanion.insert(
              key: entry.key,
              value: entry.value,
              updatedAt: drift.Value(now),
            ),
            mode: drift.InsertMode.insertOrReplace,
          );
    }
    await _persistToBackup(values);
  }

  /// Ensure a 30-day Pro trial is initialized if no trial was previously started.
  /// Preserved for backwards compatibility with existing unit tests and legacy installs.
  Future<void> initializeTrialIfNeeded(AppDatabase db) async {
    final existingStart =
        await (db.select(db.settings)
          ..where((t) => t.key.equals(kTrialStartDateKey))).getSingleOrNull();

    if (existingStart == null) {
      await startTrial(db, durationDays: 30);
    }
  }

  /// Activate a paid subscription via UPI, In-App Purchase, or Razorpay with
  /// triple-layer infallible persistence and digital receipt logging.
  Future<void> activateSubscription(
    AppDatabase db, {
    required String plan,
    int durationMonths = 12,
    String? utr,
    String? paymentMethod,
    double? amountPaid,
  }) async {
    final now = DateTime.now();
    final expiry = now.add(Duration(days: durationMonths * 30));
    final utrValue = utr?.trim() ?? 'UPI-${now.millisecondsSinceEpoch}';
    final amount = amountPaid ?? (plan == 'monthly_pro' ? 199.0 : 1999.0);

    final receipt = {
      'invoiceId': 'CP-INV-${now.millisecondsSinceEpoch}',
      'plan': plan,
      'durationMonths': durationMonths,
      'amount': amount,
      'currency': 'INR',
      'paymentMethod': paymentMethod ?? 'UPI',
      'utr': utrValue,
      'activatedAt': now.toIso8601String(),
      'expiresAt': expiry.toIso8601String(),
      'status': 'ACTIVE',
    };

    final values = {
      kSubscriptionTierKey: SubscriptionTier.proActive.name,
      kSubscriptionPlanKey: plan,
      kSubscriptionExpiryKey: expiry.toIso8601String(),
      kLastPaymentUtrKey: utrValue,
      kLastPaymentReceiptKey: jsonEncode(receipt),
    };

    for (final entry in values.entries) {
      await db
          .into(db.settings)
          .insert(
            SettingsCompanion.insert(
              key: entry.key,
              value: entry.value,
              updatedAt: drift.Value(now),
            ),
            mode: drift.InsertMode.insertOrReplace,
          );
    }

    await _persistToBackup(values);
  }

  /// Redeem an access or promo code. Returns true if valid and applied.
  Future<bool> redeemAccessCode(AppDatabase db, String rawCode) async {
    final normalized = rawCode.trim().toUpperCase();
    final promo = kValidPromoCodes[normalized];
    if (promo == null) {
      return false;
    }

    final now = DateTime.now();
    final expiry = now.add(Duration(days: promo.durationMonths * 30));

    final values = {
      kSubscriptionTierKey: SubscriptionTier.proActive.name,
      kSubscriptionPlanKey: promo.plan,
      kSubscriptionExpiryKey: expiry.toIso8601String(),
      kRedeemedCodeKey: normalized,
    };

    for (final entry in values.entries) {
      await db
          .into(db.settings)
          .insert(
            SettingsCompanion.insert(
              key: entry.key,
              value: entry.value,
              updatedAt: drift.Value(now),
            ),
            mode: drift.InsertMode.insertOrReplace,
          );
    }

    await _persistToBackup(values);
    return true;
  }

  /// Cancel active subscription or trial and revert to Free tier.
  /// Upholds Doctor Data Guarantee: does not touch trial history or clinical data.
  Future<void> cancelSubscription(AppDatabase db) async {
    final now = DateTime.now();
    await (db.delete(db.settings)..where(
      (t) => t.key.isIn([
        kSubscriptionTierKey,
        kSubscriptionExpiryKey,
        kSubscriptionPlanKey,
        kRedeemedCodeKey,
      ]),
    )).go();

    final values = {kSubscriptionTierKey: SubscriptionTier.free.name};

    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(
            key: kSubscriptionTierKey,
            value: SubscriptionTier.free.name,
            updatedAt: drift.Value(now),
          ),
          mode: drift.InsertMode.insertOrReplace,
        );

    await _persistToBackup(values);
  }

  /// Change active subscription billing plan (e.g. Annual <-> Monthly).
  Future<void> changePlan(AppDatabase db, {required String newPlan}) async {
    final now = DateTime.now();
    final durationMonths = newPlan == 'annual_pro' ? 12 : 1;
    final expiry = now.add(Duration(days: durationMonths * 30));

    final values = {
      kSubscriptionPlanKey: newPlan,
      kSubscriptionExpiryKey: expiry.toIso8601String(),
    };

    for (final entry in values.entries) {
      await db
          .into(db.settings)
          .insert(
            SettingsCompanion.insert(
              key: entry.key,
              value: entry.value,
              updatedAt: drift.Value(now),
            ),
            mode: drift.InsertMode.insertOrReplace,
          );
    }

    await _persistToBackup(values);
  }

  /// Restore subscription from hardware secure storage and Hive backup.
  /// Returns the restored state if successful, or null if no backup license was found.
  Future<EntitlementState?> restoreSubscription(AppDatabase db) async {
    final recovered = await _tryRecoverFromBackup(db);
    return recovered;
  }

  /// Helper to recover subscription from FlutterSecureStorage or Hive.
  Future<EntitlementState?> _tryRecoverFromBackup(AppDatabase db) async {
    String? tier;
    String? plan;
    String? expiryStr;
    String? utr;
    String? receipt;

    try {
      const storage = FlutterSecureStorage();
      tier = await storage.read(key: kSubscriptionTierKey);
      plan = await storage.read(key: kSubscriptionPlanKey);
      expiryStr = await storage.read(key: kSubscriptionExpiryKey);
      utr = await storage.read(key: kLastPaymentUtrKey);
      receipt = await storage.read(key: kLastPaymentReceiptKey);
    } catch (_) {}

    if (tier == null) {
      try {
        if (Hive.isBoxOpen('settings')) {
          final box = Hive.box('settings');
          tier = box.get(kSubscriptionTierKey) as String?;
          plan = box.get(kSubscriptionPlanKey) as String?;
          expiryStr = box.get(kSubscriptionExpiryKey) as String?;
          utr = box.get(kLastPaymentUtrKey) as String?;
          receipt = box.get(kLastPaymentReceiptKey) as String?;
        }
      } catch (_) {}
    }

    if (tier == SubscriptionTier.proActive.name && plan != null) {
      final now = DateTime.now();
      final values = {
        kSubscriptionTierKey: SubscriptionTier.proActive.name,
        kSubscriptionPlanKey: plan,
        if (expiryStr != null) kSubscriptionExpiryKey: expiryStr,
        if (utr != null) kLastPaymentUtrKey: utr,
        if (receipt != null) kLastPaymentReceiptKey: receipt,
      };

      for (final entry in values.entries) {
        await db
            .into(db.settings)
            .insert(
              SettingsCompanion.insert(
                key: entry.key,
                value: entry.value,
                updatedAt: drift.Value(now),
              ),
              mode: drift.InsertMode.insertOrReplace,
            );
      }

      final rows =
          await (db.select(db.settings)
            ..where((t) => t.key.isIn(_allEntitlementKeys))).get();
      return _parseRows(rows);
    }
    return null;
  }

  Future<void> _recordSingleSetting(
    AppDatabase db,
    String key,
    String value,
  ) async {
    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(
            key: key,
            value: value,
            updatedAt: drift.Value(DateTime.now()),
          ),
          mode: drift.InsertMode.insertOrReplace,
        );
    await _persistToBackup({key: value});
  }

  /// Reset entitlement back to Free for testing or downgrades.
  Future<void> resetForTesting(AppDatabase db) async {
    final now = DateTime.now();
    await (db.delete(db.settings)
      ..where((t) => t.key.isIn(_allEntitlementKeys))).go();

    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(
            key: kSubscriptionTierKey,
            value: SubscriptionTier.free.name,
            updatedAt: drift.Value(now),
          ),
          mode: drift.InsertMode.insertOrReplace,
        );
  }
}
