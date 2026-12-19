import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';

void main() {
  group('Severity', () {
    test('accepts values 1 through 5', () {
      for (var value = 1; value <= 5; value++) {
        final severity = Severity(value);
        expect(severity.value, value);
        expect(Severity.tryParse(value), severity);
      }
    });

    test('rejects values outside 1-5', () {
      expect(() => Severity(0), throwsFormatException);
      expect(() => Severity(6), throwsFormatException);
      expect(Severity.tryParse(0), isNull);
      expect(Severity.tryParse(6), isNull);
    });
  });
}
