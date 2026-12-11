// Ported from the original UserException tests. The i18n tests were replaced, since
// lean_redux does not depend on i18n_extension_core.
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_redux/lean_redux.dart';

void main() {
  test('toString', () {
    expect(const UserException('').toString(), 'UserException{}');

    expect(const UserException('m').toString(), 'UserException{m}');

    expect(
      const UserException('m', reason: 'r').toString(),
      'UserException{m|Reason: r}',
    );

    expect(const UserException('', reason: 'r').toString(), 'UserException{r}');

    expect(
      const UserException('m', reason: 'r', code: 42).toString(),
      'UserException{42|Reason: r}',
    );

    expect(
      const UserException('', reason: 'r', code: 42).toString(),
      'UserException{42|Reason: r}',
    );

    expect(
      const UserException('m', reason: 'r', ifOpenDialog: false).toString(),
      'UserException{m|Reason: r, ifOpenDialog: false}',
    );

    expect(
      const UserException(
        'm',
        reason: 'r',
        ifOpenDialog: false,
        errorText: 'et',
      ).toString(),
      'UserException{m|Reason: r, ifOpenDialog: false, errorText: "et"}',
    );

    expect(
      const UserException('m', reason: 'r', errorText: 'et').toString(),
      'UserException{m|Reason: r, errorText: "et"}',
    );
  });

  test('Creates UserException with correct properties', () {
    var exception = const UserException('message', reason: 'reason', code: 123);

    expect(exception.message, 'message');
    expect(exception.reason, 'reason');
    expect(exception.code, 123);
    expect(exception.ifOpenDialog, true);
    expect(exception.errorText, isNull);

    // ---

    exception = const UserException(
      '',
      reason: 'reason',
      code: 123,
      errorText: 'my error text',
      ifOpenDialog: false,
    );

    expect(exception.message, '');
    expect(exception.reason, 'reason');
    expect(exception.code, 123);
    expect(exception.ifOpenDialog, false);
    expect(exception.errorText, 'my error text');

    exception = exception.withErrorText('my error text 2');
    expect(exception.errorText, 'my error text 2');

    exception = exception.withErrorText(null);
    expect(exception.errorText, isNull);

    // ---

    exception = const UserException(
      '',
      reason: '',
      errorText: 'my error text',
    ).noDialog;

    expect(exception.message, '');
    expect(exception.reason, '');
    expect(exception.code, isNull);
    expect(exception.ifOpenDialog, false);
    expect(exception.errorText, 'my error text');

    exception = exception.mergedWith(const UserException('Extra'));
    expect(exception.ifOpenDialog, false);
    expect(exception.errorText, 'my error text');

    exception = exception.addReason('Extra');
    expect(exception.ifOpenDialog, false);
    expect(exception.errorText, 'my error text');

    expect(
      exception.toString(),
      'UserException{Extra|Reason: Extra, ifOpenDialog: false, errorText: "my error text"}',
    );

    // ---

    exception = const UserException('');
    expect(exception.ifOpenDialog, isTrue);
    exception = exception.mergedWith(const UserException('Extra'));
    expect(exception.ifOpenDialog, isTrue);
    exception = exception.mergedWith(
      const UserException('Extra', ifOpenDialog: false),
    );
    expect(exception.ifOpenDialog, isFalse);

    exception = const UserException('', ifOpenDialog: false);
    expect(exception.ifOpenDialog, isFalse);
    exception = exception.mergedWith(
      const UserException('Extra', ifOpenDialog: true),
    );
    expect(exception.ifOpenDialog, isFalse);

    // ---

    // null + null
    exception = const UserException('');
    exception = exception.mergedWith(const UserException('Extra'));
    expect(exception.errorText, isNull);

    // errorText
    exception = const UserException('', errorText: 'my error text');
    expect(exception.errorText, 'my error text');

    // errorText + null
    exception = exception.mergedWith(const UserException('Extra'));
    expect(exception.errorText, 'my error text');

    // errorText + errorText
    exception = exception.mergedWith(
      const UserException('Extra', errorText: 'another error text'),
    );
    expect(exception.errorText, 'another error text');

    // null + errorText
    exception = const UserException('');
    exception = exception.mergedWith(
      const UserException('Extra', errorText: 'yet another error text'),
    );
    expect(exception.errorText, 'yet another error text');
  });

  // Test all combinations:
  // 1) msg provided, reason NOT provided, code NOT provided
  // 2) msg NOT provided, reason provided, code NOT provided
  // 3) msg NOT provided, reason NOT provided, code provided
  // 4) msg provided, reason provided, code provided
  // 5) msg provided, reason provided, code NOT provided
  // 6) msg NOT provided, reason NOT provided, code NOT provided
  // 7) msg provided, reason NOT provided, code provided
  // 8) msg NOT provided, reason provided, code provided
  test('dialogTitle and dialogContent1', () {
    //
    // 1) - `msg` is provided
    //    - `reason` is NOT provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `msg`
    //
    var exception = const UserException('message');
    expect(exception.titleAndContent(), ('', 'message'));

    // 2) - `msg` is NOT provided
    //    - `reason` is provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `reason`
    //
    exception = const UserException(null, reason: 'reason');
    expect(exception.titleAndContent(), ('', 'reason'));

    // 3) - `msg` is NOT provided
    //    - `reason` is NOT provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `reason`
    //
    exception = const UserException(null, code: 123);
    expect(exception.titleAndContent(), ('', '123'));

    // 4) - `msg` is provided
    //    - `reason` is provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: `code`
    //    - Dialog content: `reason`
    //    - Ignored: `msg`
    //
    exception = const UserException('message', reason: 'reason', code: 123);
    expect(exception.titleAndContent(), ('123', 'reason'));

    // 5) - `msg` is provided
    //    - `reason` is provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: `msg`
    //    - Dialog content: `reason`
    //
    exception = const UserException('message', reason: 'reason');
    expect(exception.titleAndContent(), ('message', 'reason'));

    // 6) - `msg` is NOT provided
    //    - `reason` is NOT provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `msg`
    //
    exception = const UserException(null);
    expect(exception.titleAndContent(), ('User Error', ''));

    // 7) - `msg` is provided
    //    - `reason` is NOT provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `code`
    //    - Ignored: `msg`
    //
    exception = const UserException('message', code: 123);
    expect(exception.titleAndContent(), ('', '123'));

    // 8) - `msg` is NOT provided
    //    - `reason` is provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: `code`
    //    - Dialog content: `reason`
    //    - Ignored: `msg`
    //
    exception = const UserException(null, reason: 'reason', code: 123);
    expect(exception.titleAndContent(), ('123', 'reason'));
  });

  test('Added reason', () {
    //
    var joinStr = UserException.defaultJoinString();

    // 1) - `msg` is provided
    //    - `reason` is NOT provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `msg`
    //
    var exception = const UserException('message').addReason('Extra');
    expect(exception.titleAndContent(), ('message', 'Extra'));

    // 2) - `msg` is NOT provided
    //    - `reason` is provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `reason`
    //
    exception = const UserException(null, reason: 'reason').addReason('Extra');
    expect(exception.titleAndContent(), ('reason', 'Extra'));

    // 3) - `msg` is NOT provided
    //    - `reason` is NOT provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `reason`
    //
    exception = const UserException(null, code: 123).addReason('Extra');
    expect(exception.titleAndContent(), ('123', 'Extra'));

    // 4) - `msg` is provided
    //    - `reason` is provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: `code`
    //    - Dialog content: `reason`
    //    - Ignored: `msg`
    //
    exception = const UserException(
      'message',
      reason: 'reason',
      code: 123,
    ).addReason('Extra');
    expect(exception.titleAndContent(), ('123', 'reason${joinStr}Extra'));

    // 5) - `msg` is provided
    //    - `reason` is provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: `msg`
    //    - Dialog content: `reason`
    //
    exception = const UserException(
      'message',
      reason: 'reason',
    ).addReason('Extra');
    expect(exception.titleAndContent(), ('message', 'reason${joinStr}Extra'));

    // 6) - `msg` is NOT provided
    //    - `reason` is NOT provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `msg`
    //
    exception = const UserException(null).addReason('Extra');
    expect(exception.titleAndContent(), ('', 'Extra'));

    // 7) - `msg` is provided
    //    - `reason` is NOT provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `code`
    //    - Ignored: `msg`
    //
    exception = const UserException('message', code: 123).addReason('Extra');
    expect(exception.titleAndContent(), ('123', 'Extra'));

    // 8) - `msg` is NOT provided
    //    - `reason` is provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: `code`
    //    - Dialog content: `reason`
    //    - Ignored: `msg`
    //
    exception = const UserException(
      null,
      reason: 'reason',
      code: 123,
    ).addReason('Extra');
    expect(exception.titleAndContent(), ('123', 'reason${joinStr}Extra'));
  });

  test('Merged UserException', () {
    //
    var joinStr = UserException.defaultJoinString();

    // 1) - `msg` is provided
    //    - `reason` is NOT provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `msg`
    //
    var exception = const UserException(
      'message',
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('message', 'Extra'));

    // 2) - `msg` is NOT provided
    //    - `reason` is provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `reason`
    //
    exception = const UserException(
      null,
      reason: 'reason',
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('reason', 'Extra'));

    // 3) - `msg` is NOT provided
    //    - `reason` is NOT provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `reason`
    //
    exception = const UserException(
      null,
      code: 123,
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('123', 'Extra'));

    // 4) - `msg` is provided
    //    - `reason` is provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: `code`
    //    - Dialog content: `reason`
    //    - Ignored: `msg`
    //
    exception = const UserException(
      'message',
      reason: 'reason',
      code: 123,
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('123', 'reason${joinStr}Extra'));

    // 5) - `msg` is provided
    //    - `reason` is provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: `msg`
    //    - Dialog content: `reason`
    //
    exception = const UserException(
      'message',
      reason: 'reason',
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('message', 'reason${joinStr}Extra'));

    // 6) - `msg` is NOT provided
    //    - `reason` is NOT provided
    //    - `code` is NOT provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `msg`
    //
    exception = const UserException(
      null,
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('', 'Extra'));

    // 7) - `msg` is provided
    //    - `reason` is NOT provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: NÃO TEM
    //    - Dialog content: `code`
    //    - Ignored: `msg`
    //
    exception = const UserException(
      'message',
      code: 123,
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('123', 'Extra'));

    // 8) - `msg` is NOT provided
    //    - `reason` is provided
    //    - `code` is provided
    // Then:
    //    - Dialog title: `code`
    //    - Dialog content: `reason`
    //    - Ignored: `msg`
    //
    exception = const UserException(
      null,
      reason: 'reason',
      code: 123,
    ).mergedWith(const UserException('Extra'));
    expect(exception.titleAndContent(), ('123', 'reason${joinStr}Extra'));
  });

  test('The "Reason" text can be replaced, for example to translate it.', () {
    expect(UserException.defaultJoinString(), '\n\nReason: ');

    final original = UserException.defaultJoinString;
    addTearDown(() => UserException.defaultJoinString = original);

    UserException.defaultJoinString = () => '\n\nMotivo: ';
    var exception = const UserException(
      'Title',
      reason: 'One',
    ).addReason('Two');
    expect(exception.titleAndContent(), ('Title', 'One\n\nMotivo: Two'));
  });

  test('By default, the code itself is used as text.', () {
    var exception = const UserException('message', code: 123);
    expect(exception.titleAndContent(), ('', '123'));
  });

  test('The code is associated with a text using `translateCode`.', () {
    final original = UserException.translateCode;
    addTearDown(() => UserException.translateCode = original);

    UserException.translateCode = (int? code) => switch (code) {
      1 => 'Code One',
      _ => '',
    };

    // There is a text for the code.
    var exception = const UserException('message', code: 1);
    expect(exception.titleAndContent(), ('', 'Code One'));

    // When the code has no text, the message is used.
    exception = const UserException('message', code: 123);
    expect(exception.titleAndContent(), ('', 'message'));
  });

  test('toJson and fromJson round trip.', () {
    const exception = UserException(
      'message',
      code: 1,
      reason: 'reason',
      ifOpenDialog: false,
      errorText: 'errorText',
    );
    expect(exception.toJson(), {
      'message': 'message',
      'code': 1,
      'reason': 'reason',
      'ifOpenDialog': false,
      'errorText': 'errorText',
    });
    expect(UserException.fromJson(exception.toJson()), exception);
  });
}
