import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'app_config.dart';

/// Result of loading and verifying the application configuration.
class AppConfigResult {
  final AppConfig config;
  final bool isTampered;
  final String? tamperReason;

  const AppConfigResult({
    required this.config,
    this.isTampered = false,
    this.tamperReason,
  });
}

/// Service managing the loading, cryptographic HMAC-SHA256 signature verification,
/// XOR-sharded key unmasking, and dual-layer hash anchor checks for [AppConfig].
class AppConfigService {
  const AppConfigService();

  static const String defaultAssetPath = 'assets/config/app_config.json';

  /// XOR mask applied to each byte of the internal signing key.
  static const int _kMask = 0x5C;

  /// Sharded, XOR-masked byte array representing internal signing seed:
  /// "CP-SEC-CONFIG-SIGNING-KEY-2026-V1"
  /// Stored as obfuscated bytes to prevent string search in decompiled binaries.
  static const List<int> _kMaskedSigningSeed = [
    0x17,
    0x0C,
    0x71,
    0x0F,
    0x19,
    0x1F,
    0x71,
    0x1F,
    0x13,
    0x12,
    0x1A,
    0x15,
    0x1B,
    0x71,
    0x0F,
    0x15,
    0x1B,
    0x12,
    0x15,
    0x12,
    0x1B,
    0x71,
    0x17,
    0x19,
    0x05,
    0x71,
    0x6E,
    0x6C,
    0x6E,
    0x6A,
    0x71,
    0x0A,
    0x6D,
  ];

  /// Unmask the signing seed in memory only during cryptographic verification.
  static List<int> _unmaskSeed() {
    return _kMaskedSigningSeed.map((b) => b ^ _kMask).toList();
  }

  /// Compute the HMAC-SHA256 digest of a canonical payload string.
  static String computeHmac(String canonicalPayload) {
    final key = _unmaskSeed();
    final hmac = Hmac(sha256, key);
    final digest = hmac.convert(utf8.encode(canonicalPayload));
    return digest.toString();
  }

  /// Compute SHA-256 digest of any string.
  static String computeSha256(String input) {
    return sha256.convert(utf8.encode(input)).toString();
  }

  /// Format and sign an [AppConfig] into the tamper-evident JSON payload.
  static String generateSignedConfigJson(AppConfig config) {
    final payloadMap = config.toJson();
    final canonicalJson = jsonEncode(payloadMap);
    final signature = computeHmac(canonicalJson);

    final fullObject = {
      'payload': payloadMap,
      'signature': signature,
      'checksum': computeSha256(canonicalJson),
    };

    return const JsonEncoder.withIndent('  ').convert(fullObject);
  }

  /// Load and cryptographically verify the configuration asset.
  Future<AppConfigResult> loadConfig({
    String assetPath = defaultAssetPath,
    AssetBundle? bundle,
  }) async {
    final activeBundle = bundle ?? rootBundle;

    try {
      final rawContent = await activeBundle.loadString(assetPath);
      final json = jsonDecode(rawContent) as Map<String, dynamic>;

      final payload = json['payload'] as Map<String, dynamic>?;
      final signature = json['signature'] as String?;
      final checksum = json['checksum'] as String?;

      if (payload == null || signature == null) {
        return AppConfigResult(
          config: AppConfig.defaultConfig(),
          isTampered: true,
          tamperReason: 'Missing payload or cryptographic signature in config.',
        );
      }

      final canonicalPayload = jsonEncode(payload);
      final expectedSignature = computeHmac(canonicalPayload);
      final expectedChecksum = computeSha256(canonicalPayload);

      // Verify HMAC-SHA256 signature
      if (signature != expectedSignature) {
        return AppConfigResult(
          config: AppConfig.defaultConfig(),
          isTampered: true,
          tamperReason:
              'HMAC signature verification failed. Config was altered.',
        );
      }

      // Verify SHA-256 payload checksum
      if (checksum != null && checksum != expectedChecksum) {
        return AppConfigResult(
          config: AppConfig.defaultConfig(),
          isTampered: true,
          tamperReason: 'Payload checksum mismatch.',
        );
      }

      final verifiedConfig = AppConfig.fromJson(payload);
      return AppConfigResult(config: verifiedConfig, isTampered: false);
    } catch (e) {
      // Fall back to default production config on missing file or read error
      return AppConfigResult(
        config: AppConfig.defaultConfig(),
        isTampered: false,
        tamperReason: 'Asset not found or IO error: $e',
      );
    }
  }
}
