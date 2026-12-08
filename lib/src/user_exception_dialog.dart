// Developed by Marcelo Glasberg (2019) https://glasberg.dev and https://github.com/marcglasberg
// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux

import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:lean_redux/lean_redux.dart';

/// Use it like this:
///
/// ```
/// class MyApp extends StatelessWidget {
///   @override
///   Widget build(BuildContext context)
///     => StoreProvider<AppState>(
///       store: store,
///       child: MaterialApp(
///           home: UserExceptionDialog<AppState>(
///             child: MyHomePage(),
///           )));
/// }
///
/// ```
///
/// The default dialog is built with Flutter's widgets layer only, so
/// lean_redux doesn't need Material or Cupertino. It follows the platform
/// (iOS style on iOS, Material style elsewhere) and the light or dark mode,
/// but not your app's theme. To use your own dialog, pass
/// [onShowUserExceptionDialog]:
///
/// ```
/// UserExceptionDialog<AppState>(
///   onShowUserExceptionDialog: (context, exception, useLocalContext) {
///     var (title, content) = exception.titleAndContent();
///     showDialog(
///       context: context,
///       builder: (context) => AlertDialog(
///         title: Text(title),
///         content: Text(content),
///       ),
///     );
///   },
///   child: MyHomePage(),
/// );
/// ```
///
/// For more info: https://asyncredux.com AND https://pub.dev/packages/async_redux
///
class UserExceptionDialog<St> extends StatelessWidget {
  final Widget child;
  final ShowUserExceptionDialog? onShowUserExceptionDialog;

  /// If false (the default), the dialog will appear in the context of the
  /// [NavigateAction.navigatorKey]. If you don't set up that key, or if you
  /// pass `true` here, it will use the local context of the
  /// [UserExceptionDialog] widget.
  ///
  /// Make sure this is `false` if you are putting the [UserExceptionDialog] in
  /// the `builder` parameter of the [MaterialApp] widget, because in this case
  /// the [UserExceptionDialog] will be above the app's [Navigator], and if
  /// you open the dialog in the local context you won't be able to use the
  /// Android back-button to close it.
  final bool useLocalContext;

  UserExceptionDialog({
    required this.child,
    this.onShowUserExceptionDialog,
    this.useLocalContext = false,
  });

  @override
  Widget build(BuildContext context) {
    //
    return StoreConnector<St, _Vm>(
      vm: () => _Factory<St>(),
      builder: (context, vm) {
        //
        Event<UserException>? errorEvent = //
            (_Factory._errorEvents.isEmpty) //
            ? null
            : _Factory._errorEvents.removeFirst();

        return _UserExceptionDialogWidget(
          child,
          errorEvent,
          onShowUserExceptionDialog,
          useLocalContext,
        );
      },
    );
  }
}

class _UserExceptionDialogWidget extends StatefulWidget {
  final Widget child;
  final Event<UserException>? errorEvent;
  final ShowUserExceptionDialog onShowUserExceptionDialog;
  final bool useLocalContext;

  _UserExceptionDialogWidget(
    this.child,
    this.errorEvent,
    ShowUserExceptionDialog? onShowUserExceptionDialog,
    this.useLocalContext,
  ) : onShowUserExceptionDialog = //
          onShowUserExceptionDialog ?? _defaultUserExceptionDialog;

  static void _defaultUserExceptionDialog(
    BuildContext context,
    UserException userException,
    bool useLocalContext,
  ) {
    if (!useLocalContext) {
      var navigatorContext = NavigateAction.navigatorKey?.currentContext;
      if (navigatorContext != null) context = navigatorContext;
    }

    var iosStyle = !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS);
    var (title, content) = userException.titleAndContent();

    _showErrorDialog(
      context: context,
      iosStyle: iosStyle,
      title: title,
      content: content,
      hasCancel: userException.onCancel != null,
    ).then((int? result) {
      if (result == 1) {
        userException.onOk?.call();
      } else if (result == 2) {
        userException.onCancel?.call();
      } else {
        if (userException.onCancel == null) {
          userException.onOk?.call();
        } else {
          userException.onCancel?.call();
        }
      }
    });
  }

  @override
  _UserExceptionDialogState createState() => _UserExceptionDialogState();
}

class _UserExceptionDialogState extends State<_UserExceptionDialogWidget> {
  @override
  void didUpdateWidget(_UserExceptionDialogWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    UserException? userException = widget.errorEvent?.consume();

    if (userException != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onShowUserExceptionDialog(
          context,
          userException,
          widget.useLocalContext,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Factory<St> extends VmFactory<St, UserExceptionDialog, _Vm> {
  static final Queue<Event<UserException>> _errorEvents = Queue();

  @override
  _Vm fromStore() {
    UserException? error = getAndRemoveFirstError();

    if (error != null) _errorEvents.add(Event(error));

    return _Vm(rebuild: (error != null));
  }
}

class _Vm extends Vm {
  //
  final bool rebuild;

  _Vm({required this.rebuild});

  /// Does not respect equals contract:
  /// Is not equal when it should rebuild.
  @override
  bool operator ==(Object other) => !rebuild;

  @override
  int get hashCode => rebuild.hashCode;
}

typedef ShowUserExceptionDialog =
    void Function(
      BuildContext context,
      UserException userException,
      bool useLocalContext,
    );

/// Shows the default error dialog, and completes with 1 for OK, 2 for CANCEL,
/// or null when the user taps outside it.
Future<int?> _showErrorDialog({
  required BuildContext context,
  required bool iosStyle,
  required String title,
  required String content,
  required bool hasCancel,
}) {
  final dark = MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);

  return navigator.push<int>(
    RawDialogRoute<int>(
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: iosStyle
          ? (dark ? const Color(0x7A000000) : const Color(0x33000000))
          : const Color(0x8A000000),
      transitionDuration: iosStyle
          ? const Duration(milliseconds: 250)
          : const Duration(milliseconds: 150),
      pageBuilder: (context, animation, secondaryAnimation) => themes.wrap(
        SafeArea(
          child: _ErrorDialog(
            iosStyle: iosStyle,
            dark: dark,
            title: title,
            content: content,
            hasCancel: hasCancel,
          ),
        ),
      ),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOut,
        );
        if (!iosStyle) return FadeTransition(opacity: curved, child: child);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 1.2, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// An alert with a title, a message, OK and, if [hasCancel], CANCEL. Built
/// with the widgets layer only.
class _ErrorDialog extends StatelessWidget {
  final bool iosStyle;
  final bool dark;
  final String title;
  final String content;
  final bool hasCancel;

  const _ErrorDialog({
    required this.iosStyle,
    required this.dark,
    required this.title,
    required this.content,
    required this.hasCancel,
  });

  Color get _background => iosStyle
      ? (dark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7))
      : (dark ? const Color(0xFF2B2930) : const Color(0xFFFFFFFF));

  Color get _text => dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);

  Color get _secondaryText =>
      dark ? const Color(0xB3FFFFFF) : const Color(0xB3000000);

  Color get _accent => iosStyle
      ? (dark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF))
      : (dark ? const Color(0xFFD0BCFF) : const Color(0xFF6750A4));

  Color get _divider =>
      dark ? const Color(0x33FFFFFF) : const Color(0x33000000);

  void _pop(BuildContext context, int result) =>
      Navigator.of(context).pop(result);

  @override
  Widget build(BuildContext context) {
    final text = TextStyle(
      color: _text,
      fontSize: iosStyle ? 13 : 14,
      fontWeight: FontWeight.normal,
      decoration: TextDecoration.none,
      height: 1.4,
    );

    return Center(
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        namesRoute: true,
        label: title,
        child: DefaultTextStyle(
          style: text,
          child: iosStyle ? _buildIos(context, text) : _buildMaterial(context),
        ),
      ),
    );
  }

  Widget _buildMaterial(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _background,
          borderRadius: const BorderRadius.all(Radius.circular(28)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: TextStyle(color: _text, fontSize: 24)),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(content, style: TextStyle(color: _secondaryText)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (hasCancel)
                    _DialogButton('CANCEL', _accent, () => _pop(context, 2)),
                  _DialogButton('OK', _accent, () => _pop(context, 1)),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _buildIos(BuildContext context, TextStyle text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: SizedBox(
      width: 270,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        child: ColoredBox(
          color: _background,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                  child: Column(
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _text,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(content, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 0.5, child: ColoredBox(color: _divider)),
              SizedBox(
                height: 44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _DialogButton(
                        'OK',
                        _accent,
                        () => _pop(context, 1),
                        expand: true,
                      ),
                    ),
                    if (hasCancel) ...[
                      SizedBox(width: 0.5, child: ColoredBox(color: _divider)),
                      Expanded(
                        child: _DialogButton(
                          'CANCEL',
                          _accent,
                          () => _pop(context, 2),
                          expand: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DialogButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool expand;

  const _DialogButton(
    this.label,
    this.color,
    this.onTap, {
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: expand
            ? Center(child: _label())
            : ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48),
                child: _label(),
              ),
      ),
    ),
  );

  Widget _label() => Text(
    label,
    textAlign: TextAlign.center,
    style: TextStyle(
      color: color,
      fontSize: expand ? 17 : 14,
      fontWeight: FontWeight.w500,
    ),
  );
}
