import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yedall_flutter/main.dart';

void main() {
  testWidgets('App renders splash page', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: YeDallApp()),
    );

    // splash 页应显示 YeDall 标题
    expect(find.text('YeDall'), findsOneWidget);
    expect(find.text('AI-Native IoT Platform'), findsOneWidget);
  });
}
