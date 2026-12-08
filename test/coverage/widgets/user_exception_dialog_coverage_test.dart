import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

/// Fails with a [UserException] that has the given callbacks.
class FailAction extends ReduxAction<int> {
  final VoidCallback? onOk;
  final VoidCallback? onCancel;

  FailAction({this.onOk, this.onCancel});

  @override
  int reduce() => throw const UserException(
    'Title text',
    reason: 'Content',
  ).addCallbacks(onOk: onOk, onCancel: onCancel);
}

class RecordingModelObserver implements ModelObserver<Object?> {
  final List<Object?> models = [];

  @override
  void observe({
    required Object? modelPrevious,
    required Object? modelCurrent,
    bool? isDistinct,
    StoreConnectorInterface? storeConnector,
    int? reduceCount,
    int? dispatchCount,
  }) {
    models.add(modelCurrent);
  }
}

Future<Store<int>> pumpApp(
  WidgetTester tester, {
  ModelObserver? observer,
}) async {
  final store = Store<int>(initialState: 0, modelObserver: observer);
  await tester.pumpWidget(
    StoreProvider<int>(
      store: store,
      child: MaterialApp(
        home: UserExceptionDialog<int>(
          child: const Scaffold(body: Text('home')),
        ),
      ),
    ),
  );
  return store;
}

final dialogTitle = find.text('Title text');

/// Records the calls to the onOk and onCancel callbacks.
class Callbacks {
  final List<String> calls = [];

  void onOk() => calls.add('ok');

  void onCancel() => calls.add('cancel');
}

void main() {
  group('Material dialog', () {
    testWidgets('shows the title and content, and only OK without onCancel', (
      tester,
    ) async {
      final store = await pumpApp(tester);
      final callbacks = Callbacks();

      store.dispatch(FailAction(onOk: callbacks.onOk));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsOneWidget);
      expect(find.text('Title text'), findsOneWidget);
      expect(find.text('Content'), findsOneWidget);
      expect(find.text('OK'), findsOneWidget);
      expect(find.text('CANCEL'), findsNothing);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsNothing);
      expect(callbacks.calls, ['ok']);
    });

    testWidgets('with onCancel, shows CANCEL before OK, and OK calls onOk', (
      tester,
    ) async {
      final store = await pumpApp(tester);
      final callbacks = Callbacks();

      store.dispatch(
        FailAction(onOk: callbacks.onOk, onCancel: callbacks.onCancel),
      );
      await tester.pumpAndSettle();

      final cancelX = tester.getCenter(find.text('CANCEL')).dx;
      final okX = tester.getCenter(find.text('OK')).dx;
      expect(cancelX, lessThan(okX));

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsNothing);
      expect(callbacks.calls, ['ok']);
    });

    testWidgets('CANCEL calls onCancel only', (tester) async {
      final store = await pumpApp(tester);
      final callbacks = Callbacks();

      store.dispatch(
        FailAction(onOk: callbacks.onOk, onCancel: callbacks.onCancel),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsNothing);
      expect(callbacks.calls, ['cancel']);
    });

    testWidgets('tapping the barrier calls onOk when there is no onCancel', (
      tester,
    ) async {
      final store = await pumpApp(tester);
      final callbacks = Callbacks();

      store.dispatch(FailAction(onOk: callbacks.onOk));
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsNothing);
      expect(callbacks.calls, ['ok']);
    });

    testWidgets('tapping the barrier calls onCancel when there is one', (
      tester,
    ) async {
      final store = await pumpApp(tester);
      final callbacks = Callbacks();

      store.dispatch(
        FailAction(onOk: callbacks.onOk, onCancel: callbacks.onCancel),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsNothing);
      expect(callbacks.calls, ['cancel']);
    });

    testWidgets('the view-model hashCode follows its rebuild flag, so it is '
        'consistent with the models the connector observes', (tester) async {
      final observer = RecordingModelObserver();
      final store = await pumpApp(tester, observer: observer);

      store.dispatch(FailAction());
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // The model created when an error is queued asks for a rebuild.
      final hashCodes = observer.models.map((m) => m.hashCode).toList();
      expect(hashCodes, contains(true.hashCode));
      expect(hashCodes, everyElement(anyOf(true.hashCode, false.hashCode)));
    });
  });

  group('Cupertino dialog on iOS', () {
    testWidgets(
      'shows the title, content and OK, and OK calls onOk',
      (tester) async {
        final store = await pumpApp(tester);
        final callbacks = Callbacks();

        store.dispatch(FailAction(onOk: callbacks.onOk));
        await tester.pumpAndSettle();

        expect(dialogTitle, findsOneWidget);
        expect(find.text('Title text'), findsOneWidget);
        expect(find.text('Content'), findsOneWidget);
        expect(find.text('CANCEL'), findsNothing);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(dialogTitle, findsNothing);
        expect(callbacks.calls, ['ok']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'with onCancel, shows OK before CANCEL, and CANCEL calls onCancel',
      (tester) async {
        final store = await pumpApp(tester);
        final callbacks = Callbacks();

        store.dispatch(
          FailAction(onOk: callbacks.onOk, onCancel: callbacks.onCancel),
        );
        await tester.pumpAndSettle();

        final okX = tester.getCenter(find.text('OK')).dx;
        final cancelX = tester.getCenter(find.text('CANCEL')).dx;
        expect(okX, lessThan(cancelX));

        await tester.tap(find.text('CANCEL'));
        await tester.pumpAndSettle();

        expect(dialogTitle, findsNothing);
        expect(callbacks.calls, ['cancel']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'tapping the barrier calls onOk when there is no onCancel',
      (tester) async {
        final store = await pumpApp(tester);
        final callbacks = Callbacks();

        store.dispatch(FailAction(onOk: callbacks.onOk));
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(dialogTitle, findsNothing);
        expect(callbacks.calls, ['ok']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'tapping the barrier calls onCancel when there is one',
      (tester) async {
        final store = await pumpApp(tester);
        final callbacks = Callbacks();

        store.dispatch(
          FailAction(onOk: callbacks.onOk, onCancel: callbacks.onCancel),
        );
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        expect(dialogTitle, findsNothing);
        expect(callbacks.calls, ['cancel']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  group('default dialog', () {
    testWidgets('works without Material, and its text has no error style', (
      tester,
    ) async {
      final store = Store<int>(initialState: 0);
      final callbacks = Callbacks();
      await tester.pumpWidget(
        StoreProvider<int>(
          store: store,
          child: WidgetsApp(
            color: const Color(0xFF000000),
            pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
              pageBuilder: (context, _, _) => builder(context),
            ),
            home: UserExceptionDialog<int>(child: const Text('home')),
          ),
        ),
      );

      store.dispatch(FailAction(onOk: callbacks.onOk));
      await tester.pumpAndSettle();

      expect(dialogTitle, findsOneWidget);
      final style = DefaultTextStyle.of(tester.element(find.text('Content')));
      expect(style.style.decoration, TextDecoration.none);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(dialogTitle, findsNothing);
      expect(callbacks.calls, ['ok']);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        'follows the dark mode on ${platform.name}',
        (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );

          final store = await pumpApp(tester);
          store.dispatch(FailAction());
          await tester.pumpAndSettle();

          final style = DefaultTextStyle.of(
            tester.element(find.text('Content')),
          );
          expect(dialogTitle, findsOneWidget);
          expect(style.style.color!.computeLuminance(), greaterThan(0.5));

          await tester.tap(find.text('OK'));
          await tester.pumpAndSettle();
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }

    testWidgets('onShowUserExceptionDialog replaces the default dialog', (
      tester,
    ) async {
      final store = Store<int>(initialState: 0);
      final shown = <String>[];
      await tester.pumpWidget(
        StoreProvider<int>(
          store: store,
          child: MaterialApp(
            home: UserExceptionDialog<int>(
              onShowUserExceptionDialog:
                  (context, exception, useLocalContext) =>
                      shown.add(exception.titleAndContent().$1),
              child: const Scaffold(body: Text('home')),
            ),
          ),
        ),
      );

      store.dispatch(FailAction());
      await tester.pumpAndSettle();

      expect(shown, ['Title text']);
      expect(dialogTitle, findsNothing);
    });
  });
}
