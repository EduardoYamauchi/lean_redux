import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'types.dart';

/// Reports a concrete subclass of lean_redux's `ReduxAction` whose name does
/// not end with `Action`.
///
/// In debug mode, lean_redux asserts this when an action is dispatched. This
/// rule finds the same mistake while you type. Abstract classes and mixins
/// are skipped, because they are never dispatched themselves.
class ActionNameSuffix extends AnalysisRule {
  /// The diagnostic this rule reports.
  static const LintCode code = LintCode(
    'action_name_suffix',
    "The action class '{0}' doesn't end with 'Action'.",
    correctionMessage: "Rename it to end with 'Action', like '{0}Action'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// Creates the rule.
  ActionNameSuffix()
    : super(
        name: 'action_name_suffix',
        description:
            'Concrete ReduxAction subclasses must have a name that ends '
            'with Action.',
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
      ..addClassDeclaration(this, visitor)
      ..addClassTypeAlias(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _check(node.declaredFragment?.element, node.namePart.typeName);
  }

  @override
  void visitClassTypeAlias(ClassTypeAlias node) {
    _check(node.declaredFragment?.element, node.name);
  }

  void _check(ClassElement? element, Token name) {
    if (element == null || element.isAbstract) return;
    if (name.lexeme.endsWith('Action')) return;
    if (!isOrInheritsFrom(element, 'ReduxAction', 'lean_redux')) return;
    rule.reportAtToken(name, arguments: [name.lexeme]);
  }
}
