import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:push_noti/main.dart';

void main() {
  testWidgets('App builds', (WidgetTester tester) async {
    await tester.pumpWidget(const PushNotiApp());
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
