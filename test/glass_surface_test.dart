import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bluetune/core/widgets/glass_surface.dart';

void main() {
  testWidgets('GlassSurface applies backdrop blur by default', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GlassSurface(child: Text('Glass content')),
        ),
      ),
    );

    expect(find.text('Glass content'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('GlassSurface supports a solid no-blur fallback', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GlassSurface(
            blurEnabled: false,
            child: Text('Fallback content'),
          ),
        ),
      ),
    );

    expect(find.text('Fallback content'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('GlassSurface handles tap interaction', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlassSurface(
            onTap: () => tapped = true,
            child: const Text('Tap me'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Tap me'));
    await tester.pumpAndSettle();

    expect(tapped, isTrue);
  });
}
