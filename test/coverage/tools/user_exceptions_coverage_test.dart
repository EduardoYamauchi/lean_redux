import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  group('UserException.copyWith', () {
    const original = UserException(
      'message',
      code: 1,
      reason: 'reason',
      ifOpenDialog: true,
      errorText: 'error text',
    );

    test('Without arguments, returns an equal copy.', () {
      final copy = original.copyWith();
      expect(copy, original);
      expect(identical(copy, original), isFalse);
    });

    test('Replaces only the given fields.', () {
      final copy = original.copyWith(
        message: 'new message',
        code: 2,
        reason: 'new reason',
        ifOpenDialog: false,
        errorText: 'new error text',
      );

      expect(copy.message, 'new message');
      expect(copy.code, 2);
      expect(copy.reason, 'new reason');
      expect(copy.ifOpenDialog, isFalse);
      expect(copy.errorText, 'new error text');

      final partial = original.copyWith(reason: 'other reason');
      expect(partial.message, 'message');
      expect(partial.code, 1);
      expect(partial.reason, 'other reason');
      expect(partial.ifOpenDialog, isTrue);
      expect(partial.errorText, 'error text');
    });
  });

  group('AdvancedUserException', () {
    void onOk() {}
    void onCancel() {}
    const hardCause = FormatException('Invalid input');

    UserException advanced({String? errorText, bool ifOpenDialog = true}) =>
        UserException(
              'Invalid number',
              reason: 'Must be less than 42',
              errorText: errorText,
              ifOpenDialog: ifOpenDialog,
            )
            .addCallbacks(onOk: onOk, onCancel: onCancel)
            .addCause(hardCause)
            .addProps({'number': 42});

    void expectKeepsExtras(UserException exception) {
      expect(exception, isA<AdvancedUserException>());
      expect(exception.onOk, same(onOk));
      expect(exception.onCancel, same(onCancel));
      expect(exception.hardCause, same(hardCause));
      expect(exception.props, {'number': 42});
    }

    test('mergedWith uses the errorText of the other exception, '
        'when it has one.', () {
      final merged = advanced(
        errorText: 'mine',
      ).mergedWith(const UserException('Other', errorText: 'theirs'));

      expect(merged.errorText, 'theirs');
      expect(merged.message, 'Invalid number');
      expect(merged.reason, 'Must be less than 42\n\nReason: Other');
      expect(merged.ifOpenDialog, isTrue);
      expectKeepsExtras(merged);
    });

    test('mergedWith keeps its own errorText when the other has none, '
        'and turns off the dialog if any of them has it off.', () {
      final merged = advanced(
        errorText: 'mine',
      ).mergedWith(const UserException('Other', ifOpenDialog: false));

      expect(merged.errorText, 'mine');
      expect(merged.ifOpenDialog, isFalse);
      expectKeepsExtras(merged);

      final merged2 = advanced(
        errorText: 'mine',
        ifOpenDialog: false,
      ).mergedWith(const UserException('Other', errorText: ''));

      expect(merged2.errorText, 'mine');
      expect(merged2.ifOpenDialog, isFalse);
    });

    test('withDialog and noDialog only change ifOpenDialog.', () {
      final exception = advanced(errorText: 'text');

      final noDialog = exception.noDialog;
      expect(noDialog.ifOpenDialog, isFalse);
      expect(noDialog.message, 'Invalid number');
      expect(noDialog.reason, 'Must be less than 42');
      expect(noDialog.errorText, 'text');
      expectKeepsExtras(noDialog);

      final withDialog = noDialog.withDialog(true);
      expect(withDialog.ifOpenDialog, isTrue);
      expect(withDialog, exception);
    });

    test('withErrorText only changes the errorText.', () {
      final exception = advanced(errorText: 'old');

      final changed = exception.withErrorText('new');
      expect(changed.errorText, 'new');
      expect(changed.message, 'Invalid number');
      expect(changed.reason, 'Must be less than 42');
      expect(changed.ifOpenDialog, isTrue);
      expectKeepsExtras(changed);

      expect(changed.withErrorText('old'), exception);
    });

    test('toString appends the props, if any.', () {
      expect(
        advanced().toString(),
        'UserException{Invalid number|Reason: Must be less than 42}'
        '{number: 42}',
      );

      final noProps = const UserException(
        'Invalid number',
      ).addCallbacks(onOk: onOk).addCause(hardCause);
      expect(noProps, isA<AdvancedUserException>());
      expect(noProps.toString(), 'UserException{Invalid number}');
    });

    test('addCallbacks on an exception that already has callbacks '
        'calls the old callbacks before the new ones.', () {
      final calls = <String>[];

      final exception = const UserException('Error')
          .addCallbacks(
            onOk: () => calls.add('old ok'),
            onCancel: () => calls.add('old cancel'),
          )
          .addCause(hardCause)
          .addProps({'a': 1});

      final combined = exception.addCallbacks(
        onOk: () => calls.add('new ok'),
        onCancel: () => calls.add('new cancel'),
      );

      expect(combined.hardCause, same(hardCause));
      expect(combined.props, {'a': 1});
      expect(combined.message, 'Error');

      combined.onOk!();
      expect(calls, ['old ok', 'new ok']);

      calls.clear();
      combined.onCancel!();
      expect(calls, ['old cancel', 'new cancel']);
    });

    test('addCallbacks keeps the old callbacks when adding null callbacks, '
        'and uses the new ones when there were none.', () {
      final calls = <String>[];

      final onlyOk = const UserException(
        'Error',
      ).addCallbacks(onOk: () => calls.add('old ok'));
      expect(onlyOk.onCancel, isNull);

      final combined = onlyOk.addCallbacks(
        onCancel: () => calls.add('new cancel'),
      );

      combined.onOk!();
      expect(calls, ['old ok']);

      calls.clear();
      combined.onCancel!();
      expect(calls, ['new cancel']);
    });
  });

  group('UserExceptionAction', () {
    test('Dispatching it puts the exception in the error queue.', () async {
      final store = Store<int>(initialState: 0);

      final action = UserExceptionAction<int>(
        'Invalid number',
        code: 7,
        reason: 'Must be less than 42',
        errorText: 'Too big',
      );

      final status = await store.dispatchAndWait(action);

      expect(status.isCompletedFailed, isTrue);
      expect(store.state, 0);
      expect(store.errors.length, 1);

      final error = store.errors.first;
      expect(error.message, 'Invalid number');
      expect(error.code, 7);
      expect(error.reason, 'Must be less than 42');
      expect(error.errorText, 'Too big');
      expect(error.ifOpenDialog, isTrue);
    });

    test('Adds the cause and the props to the exception.', () {
      const cause = FormatException('Invalid input');

      final action = UserExceptionAction<int>(
        'Invalid number',
        cause: cause,
        props: {'number': 50},
        ifOpenDialog: false,
      );

      expect(action.exception.hardCause, same(cause));
      expect(action.exception.props, {'number': 50});
      expect(action.exception.ifOpenDialog, isFalse);

      final withStringCause = UserExceptionAction<int>(
        'Invalid number',
        cause: 'Some reason',
      );
      expect(withStringCause.exception.reason, 'Some reason');
    });

    test('UserExceptionAction.from throws the given exception.', () async {
      final store = Store<int>(initialState: 0);
      const exception = UserException('Given', reason: 'Some reason');

      final action = UserExceptionAction<int>.from(exception);
      expect(action.exception, same(exception));

      await store.dispatchAndWait(action);

      expect(store.errors.toList(), [exception]);
      expect(action.status.originalError, same(exception));
    });

    test(
      'A UserException with ifOpenDialog false does not go to the queue.',
      () async {
        final store = Store<int>(initialState: 0);

        final status = await store.dispatchAndWait(
          UserExceptionAction<int>('No dialog', ifOpenDialog: false),
        );

        expect(status.isCompletedFailed, isTrue);
        expect(store.errors, isEmpty);
      },
    );

    test('The onOk and onCancel callbacks are added to the exception.', () {
      void onOk() {}
      void onCancel() {}

      final action = UserExceptionAction<int>(
        'Invalid number',
        onOk: onOk,
        onCancel: onCancel,
      );

      expect(action.exception.onOk, same(onOk));
      expect(action.exception.onCancel, same(onCancel));
    });
  });

  group('ConnectionException', () {
    test('noConnectivityWithRetry uses the retry callback as onOk.', () {
      var retries = 0;
      void onRetry() => retries++;

      final exception = ConnectionException.noConnectivityWithRetry(onRetry);

      expect(exception.onOk, same(onRetry));
      expect(exception.onCancel, isNull);
      expect(exception.host, isNull);
      expect(exception.titleAndContent(), (
        'There is no Internet',
        'Please, verify your connection.',
      ));
      expect(exception.errorText, 'No Internet connection');

      exception.onOk!();
      expect(retries, 1);

      expect(ConnectionException.noConnectivityWithRetry(null).onOk, isNull);
    });

    test('addReason and mergedWith are not supported.', () {
      const exception = ConnectionException(host: 'example.com');

      expect(() => exception.addReason('reason'), throwsUnsupportedError);
      expect(
        () => exception.mergedWith(const UserException('other')),
        throwsUnsupportedError,
      );
      expect(() => exception.addCause('reason'), throwsUnsupportedError);
    });

    test(
      'withErrorText keeps the host, the retry callback and the dialog flag.',
      () {
        void onRetry() {}

        final exception = ConnectionException(
          host: 'example.com',
          onRetry: onRetry,
          ifOpenDialog: false,
        );

        final changed = exception.withErrorText('Offline');

        expect(changed, isA<ConnectionException>());
        changed as ConnectionException;
        expect(changed.errorText, 'Offline');
        expect(changed.host, 'example.com');
        expect(changed.onOk, same(onRetry));
        expect(changed.ifOpenDialog, isFalse);
        expect(
          changed.message,
          'It was not possible to connect to example.com.',
        );

        expect(
          exception.withErrorText(null).errorText,
          'No Internet connection',
        );
      },
    );
  });
}
