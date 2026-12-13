import 'dart:convert';

/// Immutable model representing the strongly typed application configuration.
class AppConfig {
  final PaymentConfig payment;
  final TrialConfig trial;
  final SupportConfig support;

  const AppConfig({
    required this.payment,
    required this.trial,
    required this.support,
  });

  /// Default production fallback configuration.
  factory AppConfig.defaultConfig() {
    return const AppConfig(
      payment: PaymentConfig(
        merchantVpa: 'clinicpilot@icici',
        merchantName: 'ClinicPilot',
        currency: 'INR',
        annualPlan: PlanConfig(
          id: 'annual_pro',
          title: 'Annual Pro Plan',
          regularPrice: 1999.0,
          discountPrice: 1499.0,
          billingPeriodMonths: 12,
        ),
        monthlyPlan: PlanConfig(
          id: 'monthly_pro',
          title: 'Monthly Pro Plan',
          regularPrice: 199.0,
          discountPrice: null,
          billingPeriodMonths: 1,
        ),
      ),
      trial: TrialConfig(durationDays: 14, postTrialOfferHours: 24),
      support: SupportConfig(
        helpEmail: 'support@clinicpilot.com',
        helpPhone: '+919876543210',
      ),
    );
  }

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      payment: PaymentConfig.fromJson(
        json['payment'] as Map<String, dynamic>? ?? {},
      ),
      trial: TrialConfig.fromJson(json['trial'] as Map<String, dynamic>? ?? {}),
      support: SupportConfig.fromJson(
        json['support'] as Map<String, dynamic>? ?? {},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'payment': payment.toJson(),
    'trial': trial.toJson(),
    'support': support.toJson(),
  };

  /// Canonical JSON representation for HMAC generation and verification.
  String toCanonicalJson() {
    return jsonEncode(toJson());
  }
}

class PaymentConfig {
  final String merchantVpa;
  final String merchantName;
  final String currency;
  final PlanConfig annualPlan;
  final PlanConfig monthlyPlan;

  const PaymentConfig({
    required this.merchantVpa,
    required this.merchantName,
    required this.currency,
    required this.annualPlan,
    required this.monthlyPlan,
  });

  factory PaymentConfig.fromJson(Map<String, dynamic> json) {
    return PaymentConfig(
      merchantVpa: json['merchantVpa'] as String? ?? 'clinicpilot@icici',
      merchantName: json['merchantName'] as String? ?? 'ClinicPilot',
      currency: json['currency'] as String? ?? 'INR',
      annualPlan:
          json['annualPlan'] != null
              ? PlanConfig.fromJson(json['annualPlan'] as Map<String, dynamic>)
              : const PlanConfig(
                id: 'annual_pro',
                title: 'Annual Pro Plan',
                regularPrice: 1999.0,
                discountPrice: 1499.0,
                billingPeriodMonths: 12,
              ),
      monthlyPlan:
          json['monthlyPlan'] != null
              ? PlanConfig.fromJson(json['monthlyPlan'] as Map<String, dynamic>)
              : const PlanConfig(
                id: 'monthly_pro',
                title: 'Monthly Pro Plan',
                regularPrice: 199.0,
                discountPrice: null,
                billingPeriodMonths: 1,
              ),
    );
  }

  Map<String, dynamic> toJson() => {
    'merchantVpa': merchantVpa,
    'merchantName': merchantName,
    'currency': currency,
    'annualPlan': annualPlan.toJson(),
    'monthlyPlan': monthlyPlan.toJson(),
  };
}

class PlanConfig {
  final String id;
  final String title;
  final double regularPrice;
  final double? discountPrice;
  final int billingPeriodMonths;

  const PlanConfig({
    required this.id,
    required this.title,
    required this.regularPrice,
    this.discountPrice,
    required this.billingPeriodMonths,
  });

  factory PlanConfig.fromJson(Map<String, dynamic> json) {
    return PlanConfig(
      id: json['id'] as String? ?? 'annual_pro',
      title: json['title'] as String? ?? 'Pro Plan',
      regularPrice: (json['regularPrice'] as num?)?.toDouble() ?? 1999.0,
      discountPrice: (json['discountPrice'] as num?)?.toDouble(),
      billingPeriodMonths: (json['billingPeriodMonths'] as num?)?.toInt() ?? 12,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'regularPrice': regularPrice,
    if (discountPrice != null) 'discountPrice': discountPrice,
    'billingPeriodMonths': billingPeriodMonths,
  };
}

class TrialConfig {
  final int durationDays;
  final int postTrialOfferHours;

  const TrialConfig({
    required this.durationDays,
    required this.postTrialOfferHours,
  });

  factory TrialConfig.fromJson(Map<String, dynamic> json) {
    return TrialConfig(
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 14,
      postTrialOfferHours: (json['postTrialOfferHours'] as num?)?.toInt() ?? 24,
    );
  }

  Map<String, dynamic> toJson() => {
    'durationDays': durationDays,
    'postTrialOfferHours': postTrialOfferHours,
  };
}

class SupportConfig {
  final String helpEmail;
  final String helpPhone;

  const SupportConfig({required this.helpEmail, required this.helpPhone});

  factory SupportConfig.fromJson(Map<String, dynamic> json) {
    return SupportConfig(
      helpEmail: json['helpEmail'] as String? ?? 'support@clinicpilot.com',
      helpPhone: json['helpPhone'] as String? ?? '+919876543210',
    );
  }

  Map<String, dynamic> toJson() => {
    'helpEmail': helpEmail,
    'helpPhone': helpPhone,
  };
}
