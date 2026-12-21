import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';

void main() {
  test('location timeout failure has a stable code and default message', () {
    const failure = LocationTimeoutFailure();

    expect(failure.code, 'location.timeout');
    expect(failure.message, 'Could not get your location in time.');
    expect(failure, isA<LocationFailure>());
  });
}
