/// Subscription tier representing the doctor's entitlement level in ClinicPilot.
enum SubscriptionTier {
  /// Standard offline-first tier.
  /// 100% Free Forever for unlimited patients, visits, remedies, and manual backups.
  free,

  /// Active 30-day Pro beta trial. All Pro capabilities are unlocked.
  proTrial,

  /// Active paid or redeemed Pro subscription.
  proActive,

  /// Trial or subscription period ended. Gracefully drops to Free tier
  /// with zero clinical data locks.
  proExpired;

  String get displayName {
    switch (this) {
      case SubscriptionTier.free:
        return 'Free Plan';
      case SubscriptionTier.proTrial:
        return 'Pro Beta Trial';
      case SubscriptionTier.proActive:
        return 'ClinicPilot Pro';
      case SubscriptionTier.proExpired:
        return 'Trial Completed';
    }
  }
}

/// Advanced features that can be gated or badged as Pro.
enum AppFeature {
  /// Automated background sync schedule to Google Drive / WebDAV.
  cloudAutoSync,

  /// Custom prescription letterhead branding (clinic logo, doctor digital signature, colors).
  customLetterheadBranding,

  /// Advanced tax reports and yearly P&L summaries.
  taxAnalytics,

  /// Multi-clinic comparative analytics and retention benchmarking.
  multiClinicComparison,

  /// Multi-clinic practice management (managing 2 or more clinic locations).
  multiClinicManagement,

  /// Bulk Excel / XLSX export of practice records (CSV and PDF remain free).
  bulkExportXlsx,

  /// Practice Intelligence & Growth Suite (rush heatmaps, disease analytics, retention trends).
  growthHub;

  String get displayName {
    switch (this) {
      case AppFeature.cloudAutoSync:
        return 'Automated Cloud Sync';
      case AppFeature.customLetterheadBranding:
        return 'Branded Prescription Letterhead';
      case AppFeature.taxAnalytics:
        return 'Practice Tax & P&L Analytics';
      case AppFeature.multiClinicComparison:
        return 'Multi-Clinic Benchmarking';
      case AppFeature.multiClinicManagement:
        return 'Multi-Clinic Management';
      case AppFeature.bulkExportXlsx:
        return 'Bulk Excel (XLSX) Export';
      case AppFeature.growthHub:
        return 'Growth Intelligence Suite';
    }
  }

  String get description {
    switch (this) {
      case AppFeature.cloudAutoSync:
        return 'Automatic daily backup to your personal Google Drive or private cloud.';
      case AppFeature.customLetterheadBranding:
        return 'Include your clinic logo, digital signature, and credentials on printed Rx & receipts.';
      case AppFeature.taxAnalytics:
        return 'Detailed yearly tax breakdowns, expense categories, and net profit intelligence.';
      case AppFeature.multiClinicComparison:
        return 'Compare revenue, footfall, and patient retention across all your practice branches.';
      case AppFeature.multiClinicManagement:
        return 'Add and manage 2 or more clinics with independent rosters and accounting.';
      case AppFeature.bulkExportXlsx:
        return 'Export comprehensive audit-ready spreadsheets for tax and practice analysis.';
      case AppFeature.growthHub:
        return 'OPD rush heatmaps, disease analytics, patient retention rates, and practice velocity.';
    }
  }
}

/// Immutable state capturing current subscription and entitlement status.
class EntitlementState {
  static const int defaultTrialDurationDays = 14;
  static const int standardAnnualPrice = 1999;
  static const int specialPostTrialAnnualPrice = 1499;
  static const int standardMonthlyPrice = 199;

  final SubscriptionTier tier;
  final DateTime? trialStartDate;
  final int trialDurationDays;
  final DateTime? lastObservedTime;
  final DateTime? postTrialOfferExpiryDate;
  final bool hasUsedTrial;
  final DateTime? subscriptionExpiryDate;
  final String? planName;
  final String? redeemedCode;
  final String? lastPaymentUtr;

  const EntitlementState({
    this.tier = SubscriptionTier.free,
    this.trialStartDate,
    this.trialDurationDays = defaultTrialDurationDays,
    this.lastObservedTime,
    this.postTrialOfferExpiryDate,
    this.hasUsedTrial = false,
    this.subscriptionExpiryDate,
    this.planName,
    this.redeemedCode,
    this.lastPaymentUtr,
  });

  /// The effective current time accounting for device clock anti-tamper.
  /// If the device clock is moved backwards, effective time cannot regress
  /// behind the highest observed timestamp ([lastObservedTime]).
  DateTime get effectiveCurrentTime {
    final now = DateTime.now();
    if (lastObservedTime != null && lastObservedTime!.isAfter(now)) {
      return lastObservedTime!;
    }
    return now;
  }

  /// Whether the doctor currently has Pro access (active subscription or active trial).
  bool get isPro {
    if (tier == SubscriptionTier.proActive) {
      if (subscriptionExpiryDate != null) {
        return effectiveCurrentTime.isBefore(subscriptionExpiryDate!);
      }
      return true; // Lifetime or open subscription
    }
    if (tier == SubscriptionTier.proTrial) {
      return !isTrialExpired;
    }
    return false;
  }

  /// Whether the doctor is in the trial tier.
  bool get isTrial => tier == SubscriptionTier.proTrial;

  /// Whether the trial period has elapsed (evaluating against anti-tamper monotonic time).
  bool get isTrialExpired {
    if (tier == SubscriptionTier.proExpired) return true;
    if (tier != SubscriptionTier.proTrial) return false;
    if (trialStartDate == null) return false;

    final expiry = trialStartDate!.add(Duration(days: trialDurationDays));
    return effectiveCurrentTime.isAfter(expiry);
  }

  /// Exact expiry time for the active trial.
  DateTime? get trialExpiryDate {
    if (trialStartDate == null) return null;
    return trialStartDate!.add(Duration(days: trialDurationDays));
  }

  /// Number of whole days remaining in the trial.
  int get daysRemainingInTrial {
    if (trialStartDate == null) return trialDurationDays;
    final expiry = trialStartDate!.add(Duration(days: trialDurationDays));
    final diff = expiry.difference(effectiveCurrentTime).inDays;
    return diff < 0 ? 0 : (diff + 1); // +1 so the last day shows 1 day left
  }

  /// Exact duration remaining in the trial.
  Duration get trialRemainingDuration {
    final expiry = trialExpiryDate;
    if (expiry == null) return Duration.zero;
    final diff = expiry.difference(effectiveCurrentTime);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Progress fraction (from 0.0 to 1.0) of trial remaining for visual progress bars.
  double get trialRemainingFraction {
    final remaining = daysRemainingInTrial;
    return (remaining / trialDurationDays).clamp(0.0, 1.0);
  }

  /// Whether the 24-hour special discount offer (₹1,499 vs ₹1,999) is currently active.
  bool get isPostTrialOfferActive {
    if (postTrialOfferExpiryDate == null) return false;
    return effectiveCurrentTime.isBefore(postTrialOfferExpiryDate!);
  }

  /// Remaining duration for the 24-hour special offer.
  Duration get postTrialOfferRemaining {
    if (postTrialOfferExpiryDate == null) return Duration.zero;
    final diff = postTrialOfferExpiryDate!.difference(effectiveCurrentTime);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Current effective price for the annual plan in INR (₹1,499 during 24h offer, else ₹1,999).
  int get annualPlanPrice =>
      isPostTrialOfferActive
          ? specialPostTrialAnnualPrice
          : standardAnnualPrice;

  /// Standard regular price for the annual plan in INR (₹1,999).
  int get annualPlanRegularPrice => standardAnnualPrice;

  /// Standard monthly plan price in INR (₹199).
  int get monthlyPlanPrice => standardMonthlyPrice;

  /// Badge label for UI chips.
  String get badgeLabel {
    if (tier == SubscriptionTier.proActive) return 'PRO';
    if (isTrial && !isTrialExpired) return 'PRO TRIAL';
    return 'FREE';
  }

  /// Human-readable title for the active or current plan.
  String get formattedPlanName {
    if (tier == SubscriptionTier.free) return 'Free Plan';
    if (isTrial) return 'Pro Beta Trial';
    switch (planName) {
      case 'annual_pro':
        return 'Annual Pro Plan';
      case 'monthly_pro':
        return 'Monthly Pro Plan';
      case 'annual_promo':
        return 'Annual Partner License';
      case 'lifetime':
        return 'Enterprise Lifetime License';
      case 'annual_voucher':
        return 'Annual Prepaid Voucher';
      case 'ayush_scholarship':
        return 'AYUSH Professional Grant';
      case 'qa_testing':
        return 'Professional QA License';
      default:
        return 'ClinicPilot Pro';
    }
  }

  /// Human-readable billing frequency or pricing descriptor.
  String get formattedBillingCycle {
    if (tier == SubscriptionTier.free) return 'Free Forever';
    if (isTrial) return '$trialDurationDays-Day Evaluation';
    if (planName == 'monthly_pro') return '₹199 / month';
    if (planName == 'annual_pro') return '₹1,999 / year';
    if (planName == 'lifetime') return 'One-Time License';
    if (redeemedCode != null) return 'Partner Voucher';
    return '₹1,999 / year';
  }

  /// Human-readable expiry or renewal description.
  String get formattedExpiryDescription {
    if (planName == 'lifetime') return 'Indefinite (Lifetime License)';
    if (subscriptionExpiryDate == null) {
      if (tier == SubscriptionTier.free) return 'No expiration (Free Forever)';
      return 'Active';
    }
    final date = subscriptionExpiryDate!;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final formatted = '${date.day} ${months[date.month - 1]} ${date.year}';
    final diff = date.difference(effectiveCurrentTime).inDays;
    if (diff > 0) {
      return '$formatted ($diff days remaining)';
    } else if (diff == 0) {
      return '$formatted (Renews today)';
    } else {
      return '$formatted (Expired)';
    }
  }

  /// Check whether a specific feature is unlocked for this entitlement state.
  bool isFeatureUnlocked(AppFeature feature) {
    // Pro users get everything unlocked.
    if (isPro) return true;

    // Free users have core clinical features (unlimited patients/visits/cases),
    // but Pro convenience features require Pro.
    return false;
  }

  EntitlementState copyWith({
    SubscriptionTier? tier,
    DateTime? trialStartDate,
    int? trialDurationDays,
    DateTime? lastObservedTime,
    DateTime? postTrialOfferExpiryDate,
    bool? hasUsedTrial,
    DateTime? subscriptionExpiryDate,
    String? planName,
    String? redeemedCode,
    String? lastPaymentUtr,
  }) {
    return EntitlementState(
      tier: tier ?? this.tier,
      trialStartDate: trialStartDate ?? this.trialStartDate,
      trialDurationDays: trialDurationDays ?? this.trialDurationDays,
      lastObservedTime: lastObservedTime ?? this.lastObservedTime,
      postTrialOfferExpiryDate:
          postTrialOfferExpiryDate ?? this.postTrialOfferExpiryDate,
      hasUsedTrial: hasUsedTrial ?? this.hasUsedTrial,
      subscriptionExpiryDate:
          subscriptionExpiryDate ?? this.subscriptionExpiryDate,
      planName: planName ?? this.planName,
      redeemedCode: redeemedCode ?? this.redeemedCode,
      lastPaymentUtr: lastPaymentUtr ?? this.lastPaymentUtr,
    );
  }
}
