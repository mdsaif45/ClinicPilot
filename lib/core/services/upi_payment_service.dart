import 'dart:math';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Supported popular UPI applications in India.
enum UpiApp {
  phonePe,
  googlePay,
  paytm,
  bhim,
  generic;

  String get displayName {
    switch (this) {
      case UpiApp.phonePe:
        return 'PhonePe';
      case UpiApp.googlePay:
        return 'Google Pay';
      case UpiApp.paytm:
        return 'Paytm';
      case UpiApp.bhim:
        return 'BHIM UPI';
      case UpiApp.generic:
        return 'Any UPI App';
    }
  }

  String get packageOrScheme {
    switch (this) {
      case UpiApp.phonePe:
        return 'com.phonepe.app';
      case UpiApp.googlePay:
        return 'com.google.android.apps.nbu.paisa.user';
      case UpiApp.paytm:
        return 'net.one97.paytm';
      case UpiApp.bhim:
        return 'in.org.npci.upiapp';
      case UpiApp.generic:
        return '';
    }
  }
}

/// Service managing UPI payment deep-linking, QR payload formatting,
/// and transaction reference generation.
class UpiPaymentService {
  /// Default official ClinicPilot merchant VPA (UPI ID).
  static const String defaultMerchantVpa = 'clinicpilot@icici';
  static const String defaultMerchantName = 'ClinicPilot';

  const UpiPaymentService();

  /// Generate a unique transaction reference ID.
  /// Format: CP-{PLAN}-{TIMESTAMP}-{RANDOM}
  String generateTransactionRef(String plan) {
    final prefix = plan == 'monthly_pro' ? 'MO' : 'AN';
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString().substring(5);
    final random = (1000 + Random().nextInt(9000)).toString();
    return 'CP-$prefix-$timestamp-$random';
  }

  /// Build a standard NPCI UPI URI.
  /// Example: `upi://pay?pa=clinicpilot@icici&pn=ClinicPilot&am=1499.00&cu=INR&tn=ClinicPilot+Pro+Subscription&tr=CP-AN-123456-7890`
  Uri buildUpiUri({
    required double amount,
    required String transactionRef,
    required String transactionNote,
    String merchantVpa = defaultMerchantVpa,
    String merchantName = defaultMerchantName,
    UpiApp app = UpiApp.generic,
  }) {
    final queryParams = {
      'pa': merchantVpa,
      'pn': merchantName,
      'am': amount.toStringAsFixed(2),
      'cu': 'INR',
      'tn': transactionNote,
      'tr': transactionRef,
    };

    String scheme = 'upi';
    switch (app) {
      case UpiApp.phonePe:
        scheme = 'phonepe';
        break;
      case UpiApp.googlePay:
        scheme = 'tez';
        break;
      case UpiApp.paytm:
        scheme = 'paytmmp';
        break;
      case UpiApp.bhim:
      case UpiApp.generic:
        scheme = 'upi';
        break;
    }

    return Uri(
      scheme: scheme,
      host: 'pay',
      queryParameters: queryParams,
    );
  }

  /// Launch the payment intent using the specified [UpiApp] or generic chooser.
  Future<bool> launchUpiPayment({
    required double amount,
    required String transactionRef,
    required String transactionNote,
    UpiApp app = UpiApp.generic,
    String merchantVpa = defaultMerchantVpa,
    String merchantName = defaultMerchantName,
  }) async {
    final uri = buildUpiUri(
      amount: amount,
      transactionRef: transactionRef,
      transactionNote: transactionNote,
      merchantVpa: merchantVpa,
      merchantName: merchantName,
      app: app,
    );

    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      // Fallback: If custom scheme (e.g. tez:// or phonepe://) failed, try standard upi:// scheme
      if (app != UpiApp.generic) {
        final fallbackUri = buildUpiUri(
          amount: amount,
          transactionRef: transactionRef,
          transactionNote: transactionNote,
          merchantVpa: merchantVpa,
          merchantName: merchantName,
          app: UpiApp.generic,
        );
        if (await canLaunchUrl(fallbackUri)) {
          return await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Copy Merchant UPI ID to clipboard.
  Future<void> copyUpiIdToClipboard([String upiId = defaultMerchantVpa]) async {
    await Clipboard.setData(ClipboardData(text: upiId));
  }

  /// Validate a 12-digit UPI Reference Number / UTR.
  bool isValidUtr(String utr) {
    final cleaned = utr.trim();
    // In India, bank UTRs are 12 digits (or alphanumeric in some netbanking/UPI gateways)
    final regex = RegExp(r'^[0-9]{12}$');
    return regex.hasMatch(cleaned);
  }
}
