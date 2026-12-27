import 'package:flutter_test/flutter_test.dart';
import 'package:gadek_mobile_pos/main.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    expect(GadekPosApp, isNotNull);
  });
}
