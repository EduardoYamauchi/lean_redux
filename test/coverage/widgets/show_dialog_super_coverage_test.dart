import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// The dialog functions are not exported by the package library.
import 'package:lean_redux/src/show_dialog_super.dart';

/// Pumps an app and returns a context below its Navigator.
Future<BuildContext> pumpApp(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          captured = context;
          return const Scaffold(body: Text('home'));
        },
      ),
    ),
  );
  return captured;
}

Widget materialDialog(BuildContext context) => AlertDialog(
  content: const Text('material dialog'),
  actions: [
    TextButton(
      onPressed: () => Navigator.of(context).pop('ok'),
      child: const Text('OK'),
    ),
  ],
);

Widget cupertinoDialog(BuildContext context) => CupertinoAlertDialog(
  content: const Text('cupertino dialog'),
  actions: [
    CupertinoDialogAction(
      onPressed: () => Navigator.of(context).pop('ok'),
      child: const Text('OK'),
    ),
  ],
);

void main() {
  group('showDialogSuper', () {
    testWidgets(
      'returns the popped result and passes it to onDismissed when closed',
      (tester) async {
        final context = await pumpApp(tester);
        final dismissed = <String?>[];

        final future = showDialogSuper<String>(
          context: context,
          builder: materialDialog,
          onDismissed: dismissed.add,
        );
        await tester.pumpAndSettle();
        expect(find.text('material dialog'), findsOneWidget);
        expect(dismissed, isEmpty);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.text('material dialog'), findsNothing);
        expect(dismissed, ['ok']);
        expect(await future, 'ok');
      },
    );

    testWidgets('tapping the barrier dismisses it with a null result', (
      tester,
    ) async {
      final context = await pumpApp(tester);
      final dismissed = <String?>[];

      final future = showDialogSuper<String>(
        context: context,
        builder: materialDialog,
        onDismissed: dismissed.add,
      );
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.text('material dialog'), findsNothing);
      expect(dismissed, [null]);
      expect(await future, isNull);
    });

    testWidgets(
      'with barrierDismissible false, tapping the barrier keeps it open',
      (tester) async {
        final context = await pumpApp(tester);
        final dismissed = <String?>[];

        showDialogSuper<String>(
          context: context,
          barrierDismissible: false,
          builder: materialDialog,
          onDismissed: dismissed.add,
        );
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.text('material dialog'), findsOneWidget);
        expect(dismissed, isEmpty);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(dismissed, ['ok']);
      },
    );

    testWidgets('works without onDismissed', (tester) async {
      final context = await pumpApp(tester);

      final future = showDialogSuper<String>(
        context: context,
        builder: materialDialog,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(await future, 'ok');
    });
  });

  group('showCupertinoDialogSuper', () {
    testWidgets(
      'returns the popped result and passes it to onDismissed when closed',
      (tester) async {
        final context = await pumpApp(tester);
        final dismissed = <String?>[];

        final future = showCupertinoDialogSuper<String>(
          context: context,
          builder: cupertinoDialog,
          onDismissed: dismissed.add,
        );
        await tester.pumpAndSettle();
        expect(find.text('cupertino dialog'), findsOneWidget);
        expect(find.byType(CupertinoAlertDialog), findsOneWidget);
        expect(dismissed, isEmpty);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.text('cupertino dialog'), findsNothing);
        expect(dismissed, ['ok']);
        expect(await future, 'ok');
      },
    );

    testWidgets(
      'with barrierDismissible false, tapping the barrier keeps it open',
      (tester) async {
        final context = await pumpApp(tester);
        final dismissed = <String?>[];

        showCupertinoDialogSuper<String>(
          context: context,
          barrierDismissible: false,
          builder: cupertinoDialog,
          onDismissed: dismissed.add,
        );
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.text('cupertino dialog'), findsOneWidget);
        expect(dismissed, isEmpty);
      },
    );

    testWidgets(
      'with barrierDismissible true, tapping the barrier dismisses it with '
      'a null result',
      (tester) async {
        final context = await pumpApp(tester);
        final dismissed = <String?>[];

        showCupertinoDialogSuper<String>(
          context: context,
          barrierDismissible: true,
          builder: cupertinoDialog,
          onDismissed: dismissed.add,
        );
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.text('cupertino dialog'), findsNothing);
        expect(dismissed, [null]);
      },
    );

    group('by default', () {
      testWidgets('tapping the barrier dismisses it', (tester) async {
        final context = await pumpApp(tester);

        showCupertinoDialogSuper<String>(
          context: context,
          builder: cupertinoDialog,
        );
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(find.text('cupertino dialog'), findsNothing);
      });
    });
  });
}
