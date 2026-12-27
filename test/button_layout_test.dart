import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mesatrack_app/app/theme.dart';

void main() {
  testWidgets('a themed button inside a Row lays out (kitchen freeze)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Row(children: [FilledButton(onPressed: () {}, child: const Text('Go'))]),
      ),
    ));
    expect(tester.takeException(), isNull);
  });
}
