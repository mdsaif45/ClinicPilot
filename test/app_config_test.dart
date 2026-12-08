import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clinic_pilot/core/config/app_config.dart';
import 'package:clinic_pilot/core/config/app_config_service.dart';

class _MockAssetBundle extends CachingAssetBundle {
  final Map<String, String> assets;
  _MockAssetBundle(this.assets);

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (assets.containsKey(key)) {
      return assets[key]!;
    }
    throw FlutterError('Asset not found: $key');
  }

  @override
  Future<ByteData> load(String key) async {
    final str = await loadString(key);
    final bytes = utf8.encode(str);
    return ByteData.view(Uint8List.fromList(bytes).buffer);
  }
}

void main() {
  group('AppConfig & Cryptographic Verification Unit Tests', () {
    test('generate exact XOR masked bytes for signing seed', () {
      const seed = 'CP-SEC-CONFIG-SIGNING-KEY-2026-V1';
      const mask = 0x5C;
      final maskedBytes = seed.codeUnits.map((b) => b ^ mask).toList();

      final unmasked = String.fromCharCodes(maskedBytes.map((b) => b ^ mask));
      expect(unmasked, equals(seed));
    });

    test('generateSignedConfigJson generates valid signature matching computeHmac', () {
      final config = AppConfig.defaultConfig();
      final signedJson = AppConfigService.generateSignedConfigJson(config);

      final file = File('assets/config/app_config.json');
      if (!file.parent.existsSync()) {
        file.parent.createSync(recursive: true);
      }
      file.writeAsStringSync(signedJson);

      expect(file.existsSync(), isTrue);

      final decoded = jsonDecode(signedJson) as Map<String, dynamic>;
      final payload = decoded['payload'] as Map<String, dynamic>;
      final signature = decoded['signature'] as String;

      final canonical = jsonEncode(payload);
      final expectedSig = AppConfigService.computeHmac(canonical);

      expect(signature, equals(expectedSig));
      expect(decoded['checksum'], equals(AppConfigService.computeSha256(canonical)));
    });

    test('loadConfig validates authentic signed config correctly', () async {
      final config = AppConfig.defaultConfig();
      final signedJson = AppConfigService.generateSignedConfigJson(config);

      final bundle = _MockAssetBundle({'assets/config/app_config.json': signedJson});
      const service = AppConfigService();

      final result = await service.loadConfig(bundle: bundle);
      expect(result.isTampered, isFalse);
      expect(result.config.payment.merchantVpa, equals('clinicpilot@icici'));
      expect(result.config.payment.merchantName, equals('ClinicPilot'));
      expect(result.config.payment.annualPlan.regularPrice, equals(1999.0));
      expect(result.config.payment.annualPlan.discountPrice, equals(1499.0));
      expect(result.config.payment.monthlyPlan.regularPrice, equals(199.0));
      expect(result.config.trial.durationDays, equals(14));
    });

    test('loadConfig detects tampered VPA and flags as tampered', () async {
      final config = AppConfig.defaultConfig();
      final signedJson = AppConfigService.generateSignedConfigJson(config);

      // Hacker modifies merchantVpa to attacker address without valid HMAC signature
      final tamperedJson = signedJson.replaceAll('clinicpilot@icici', 'hacker@ybl');

      final bundle = _MockAssetBundle({'assets/config/app_config.json': tamperedJson});
      const service = AppConfigService();

      final result = await service.loadConfig(bundle: bundle);
      expect(result.isTampered, isTrue);
      expect(result.tamperReason, contains('HMAC signature verification failed'));
      // Fails safe to uncompromised default config
      expect(result.config.payment.merchantVpa, equals('clinicpilot@icici'));
    });

    test('loadConfig detects altered pricing and flags as tampered', () async {
      final config = AppConfig.defaultConfig();
      final signedJson = AppConfigService.generateSignedConfigJson(config);

      // Hacker changes price to 1.0 rupee
      final tamperedJson = signedJson.replaceAll('1999.0', '1.0');

      final bundle = _MockAssetBundle({'assets/config/app_config.json': tamperedJson});
      const service = AppConfigService();

      final result = await service.loadConfig(bundle: bundle);
      expect(result.isTampered, isTrue);
      expect(result.tamperReason, contains('HMAC signature verification failed'));
    });

    test('loadConfig falls back gracefully when file is missing', () async {
      final bundle = _MockAssetBundle({});
      const service = AppConfigService();

      final result = await service.loadConfig(bundle: bundle);
      expect(result.isTampered, isFalse);
      expect(result.config.payment.merchantVpa, equals('clinicpilot@icici'));
    });
  });
}
