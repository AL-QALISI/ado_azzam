import 'package:abu_azzam/core/mobile.dart';
import 'package:abu_azzam/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Yemen follows store config for all input formats', () {
    final cfg = StoreConfig.fromJson({'phone_countries': 'ye'});
    expect(cfg.phoneKeys, '+967');
    for (final raw in ['777123456', '٧٧٧١٢٣٤٥٦', '+967 777-123-456', '00967777123456', '967777123456']) {
      expect(mobileE164(raw, cfg.phoneCountries), '+967777123456');
      expect(mobileE164(raw, 'both'), '+967777123456');
      expect(mobileE164(raw, 'sa'), isNull);
    }
  });

  test('Existing Saudi numbers and invalid country combinations', () {
    final cfg = StoreConfig.fromJson({});
    for (final raw in ['0551234567', '551234567', '00966551234567', '+966551234567']) {
      expect(mobileE164(raw, cfg.phoneCountries), '+966551234567');
      expect(mobileE164(raw, 'ye'), isNull);
    }
    for (final raw in ['+966777123456', '+967551234567', '77712345', '+971551234567', 'abc777123456']) {
      expect(mobileE164(raw, 'both'), isNull);
    }
  });
}
