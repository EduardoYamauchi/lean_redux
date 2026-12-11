import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/source/source_range.dart';

import 'types.dart';

/// Reports code in a widget, or in a widget's `State`, that reads a property
/// of lean_redux's `Store` or calls a method on it.
///
/// Widgets should get data and callbacks from a view model, built by a
/// `VmFactory` and handed over by a `StoreConnector`. Closures passed to a
/// `StoreConnector` or `StoreProvider` constructor, such as `onInit`,
/// `onDispose` and `converter`, receive the store on purpose and are not
/// reported. Passing the store along as a value, as in
/// `StoreProvider(store: store, ...)`, is fine too.
class AvoidStoreInWidgets extends AnalysisRule {
  /// The diagnostic this rule reports.
  static const LintCode code = LintCode(
    'avoid_store_in_widgets',
    "Widgets shouldn't use the store directly.",
    correctionMessage:
        'Use a StoreConnector with a VmFactory, and give the widget only '
        'data and callbacks.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// Creates the rule.
  AvoidStoreInWidgets()
    : super(
        name: 'avoid_store_in_widgets',
        description:
            "Widgets and their State shouldn't read the store or dispatch "
            'through it.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this);
    registry
      ..addMethodInvocation(this, visitor)
      ..addPrefixedIdentifier(this, visitor)
      ..addPropertyAccess(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _check(node, node.realTarget, node.target, node.methodName);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _check(node, node.prefix, node.prefix, node.identifier);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _check(node, node.realTarget, node.target, node.propertyName);
  }

  /// Reports [node] when [realTarget] is a store and [node] is in a widget.
  ///
  /// The report covers `store.member`, or only `member` in a cascade, where
  /// the written [target] is null.
  void _check(
    AstNode node,
    Expression? realTarget,
    Expression? target,
    SimpleIdentifier member,
  ) {
    if (realTarget == null || !isLeanReduxStore(realTarget.staticType)) {
      return;
    }
    if (!_isInWidgetClass(node) || _isInConnectorClosure(node)) return;
    if (target == null) {
      rule.reportAtNode(member);
    } else {
      rule.reportAtSourceRange(
        SourceRange(target.offset, member.end - target.offset),
      );
    }
  }

  /// Whether [node] is inside a class that extends Flutter's `Widget` or
  /// `State`.
  static bool _isInWidgetClass(AstNode node) {
    final element = node
        .thisOrAncestorOfType<ClassDeclaration>()
        ?.declaredFragment
        ?.element;
    if (element == null) return false;
    return isOrInheritsFrom(element, 'Widget', 'flutter') ||
        isOrInheritsFrom(element, 'State', 'flutter');
  }

  /// Whether [node] is inside a function expression that is an argument of a
  /// `StoreConnector` or `StoreProvider` constructor call.
  static bool _isInConnectorClosure(AstNode node) {
    for (AstNode? current = node; current != null; current = current.parent) {
      if (current is ClassDeclaration) return false;
      if (current is FunctionExpression && _isConnectorArgument(current)) {
        return true;
      }
    }
    return false;
  }

  static bool _isConnectorArgument(FunctionExpression function) {
    // A named argument wraps the function in one more node. Its class is
    // `NamedExpression` before analyzer 13 and `NamedArgument` after, so the
    // check doesn't name it.
    var argumentList = function.parent;
    if (argumentList is! ArgumentList) argumentList = argumentList?.parent;
    if (argumentList is! ArgumentList) return false;
    final creation = argumentList.parent;
    if (creation is! InstanceCreationExpression) return false;
    final element = creation.constructorName.type.element;
    if (element is! InterfaceElement) return false;
    return isOrInheritsFrom(element, 'StoreConnector', 'lean_redux') ||
        isOrInheritsFrom(element, 'StoreProvider', 'lean_redux');
  }
}
