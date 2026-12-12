import 'package:flutter_test/flutter_test.dart';
import 'package:nearby_places/utils/format.dart';

void main() {
  test('formatDistance', () {
    expect(formatDistance(450), '450 m');
    expect(formatDistance(1500), '1.5 km');
  });
}
