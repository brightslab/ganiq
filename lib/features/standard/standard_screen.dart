import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/math_engine/dec.dart';
import '../../core/math_engine/dec_math.dart';
import '../../core/math_engine/expression.dart';
import '../../core/registry/calculator_module.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../shared/screen_frame.dart';

/// Text state of the keypad, separate from the widget so it can be tested.
class KeypadModel extends ChangeNotifier {
  String expression = '';
  String? error;
  Dec? result;
  Dec answer = Dec.zero;
  Dec? memory;
  AngleUnit angle = AngleUnit.degrees;

  static final RegExp _lastToken = RegExp(
    r'(?:(?:sin|cos|tan)h?|asin|acos|atan|ln|log|exp|abs|³√|√)\($'
    r'|Ans$|mod$|.$',
  );
  static const _operators = {'+', '−', '×', '÷', '^', 'mod'};

  ExpressionEvaluator get _engine =>
      ExpressionEvaluator(angleUnit: angle, answer: answer);

  Dec? get preview => result == null ? _engine.preview(expression) : null;

  void type(String token) {
    final fresh = result != null;
    if (fresh) {
      // After "=", an operator continues from the answer; anything else
      // starts over.
      final continues =
          _operators.contains(token) || const {'!', '%', '²'}.contains(token);
      expression = continues ? 'Ans' : '';
      result = null;
    }
    error = null;
    if (expression.length + token.length > ExpressionEvaluator.maxLength) {
      return;
    }
    if (_operators.contains(token)) {
      final last = _operators.where(expression.endsWith).firstOrNull;
      if (last != null && !(token == '−' && last != '−' && last != '+')) {
        expression = expression.substring(0, expression.length - last.length);
      }
      if (expression.isEmpty && token != '−') expression = 'Ans';
    }
    if (token == '.' && RegExp(r'\d*\.\d*$').hasMatch(expression)) return;
    expression += token;
    notifyListeners();
  }

  /// One key for both brackets: opens unless there is something to close.
  void bracket() {
    if (result != null) return type('(');
    final open =
        '('.allMatches(expression).length - ')'.allMatches(expression).length;
    type(open > 0 && RegExp(r'[\d)πe!%²s.]$').hasMatch(expression) ? ')' : '(');
  }

  void backspace() {
    if (result != null || error != null) {
      result = null;
      error = null;
    } else {
      expression = expression.replaceFirst(_lastToken, '');
    }
    notifyListeners();
  }

  void clear() {
    expression = '';
    result = null;
    error = null;
    notifyListeners();
  }

  /// Returns true when a new answer was produced.
  bool equals() {
    if (expression.isEmpty || result != null) return false;
    final open =
        '('.allMatches(expression).length - ')'.allMatches(expression).length;
    if (open > 0) expression += ')' * open;
    try {
      result = answer = _engine.evaluate(expression);
      error = null;
    } on CalcException catch (e) {
      error = e.message;
    }
    notifyListeners();
    return error == null;
  }

  void setExpression(String text) {
    clear();
    expression = text.length > ExpressionEvaluator.maxLength
        ? text.substring(0, ExpressionEvaluator.maxLength)
        : text;
    notifyListeners();
  }

  void toggleAngle() {
    angle = angle == AngleUnit.degrees ? AngleUnit.radians : AngleUnit.degrees;
    if (result != null) result = null;
    notifyListeners();
  }

  Dec? get _shown => result ?? preview;

  void memoryAdd({bool subtract = false}) {
    final v = _shown;
    if (v == null) return;
    memory = (memory ?? Dec.zero) + (subtract ? -v : v);
    notifyListeners();
  }

  void memoryRecall() {
    final m = memory;
    if (m == null) return;
    final text = m.toString().replaceAll('e', 'E');
    type(m.isNegative ? '($text)' : text);
  }

  void memoryClear() {
    memory = null;
    notifyListeners();
  }
}

class StandardScreen extends StatefulWidget {
  const StandardScreen({
    super.key,
    required this.launch,
    this.scientific = false,
  });
  final ModuleLaunch launch;
  final bool scientific;

  @override
  State<StandardScreen> createState() => _StandardScreenState();
}

class _StandardScreenState extends State<StandardScreen> {
  final KeypadModel m = KeypadModel();
  final FocusNode _focus = FocusNode(debugLabel: 'keypad');
  late bool _scientific = widget.scientific;
  bool _second = false;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    m.angle = AppScope.of(context).settings.angleUnit;
    final saved = widget.launch.restored?['expression'];
    if (saved is String) m.setExpression(saved);
  }

  @override
  void dispose() {
    _focus.dispose();
    m.dispose();
    super.dispose();
  }

  void _equals() {
    if (!m.equals()) return;
    final s = AppScope.of(context);
    final f = AppScope.formatterOf(context);
    // "Ans" means nothing once reopened, so store its value instead.
    s.remember(
      widget.launch.module.id,
      '${m.expression} = ${f.number(m.result!)}',
      {
        'expression': m.expression.contains('Ans')
            ? m.result!.toString().replaceAll('e', 'E')
            : m.expression,
      },
    );
  }

  Future<void> _copy() async {
    final v = m.result ?? m.preview;
    if (v == null) return;
    await Clipboard.setData(
      ClipboardData(text: v.roundSignificant(15).toString()),
    );
    if (mounted) showNote(context, 'Answer copied');
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    final clean = text
        .replaceAll('*', '×')
        .replaceAll('/', '÷')
        .replaceAll('-', '−')
        .replaceAll(RegExp(r'[^\d+−×÷^().%!πeE]'), '');
    if (clean.isNotEmpty) m.setExpression(m.expression + clean);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed) {
      if (key == LogicalKeyboardKey.keyC) {
        _copy();
      } else if (key == LogicalKeyboardKey.keyV) {
        _paste();
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    // With a key slab focused by Tab, Enter and Space press that slab.
    if (!_focus.hasPrimaryFocus && (enter || key == LogicalKeyboardKey.space)) {
      return KeyEventResult.ignored;
    }
    if (enter || e.character == '=') {
      _equals();
    } else if (key == LogicalKeyboardKey.backspace) {
      m.backspace();
    } else if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.delete) {
      m.clear();
    } else {
      final token = switch (e.character) {
        '*' || 'x' => '×',
        '/' => '÷',
        '-' => '−',
        ',' => '.',
        final String c when RegExp(r'^[\d+.()^%!]$').hasMatch(c) => c,
        _ => null,
      };
      if (token == null) return KeyEventResult.ignored;
      m.type(token);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      title: _scientific ? 'Scientific' : 'Calculator',
      module: widget.launch.module,
      actions: [
        SlabIconButton(
          icon: Icons.functions_rounded,
          label: _scientific ? 'Hide scientific keys' : 'Show scientific keys',
          selected: _scientific,
          paintwork: _scientific ? Candy.rose : null,
          onPressed: () => setState(() => _scientific = !_scientific),
        ),
      ],
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 720 && _scientific;
            final sciRow = wide ? null : 44.0;
            final need =
                128.0 + 52 + 5 * 58 + (_scientific && !wide ? 5 * 44 : 0) + 40;
            final body = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListenableBuilder(listenable: m, builder: _display),
                const SizedBox(height: Space.s),
                SizedBox(
                  height: 44,
                  child: ListenableBuilder(listenable: m, builder: _memoryRow),
                ),
                const SizedBox(height: Space.s),
                Expanded(
                  child: wide
                      ? Row(
                          children: [
                            Expanded(flex: 5, child: _scientificKeys(sciRow)),
                            const SizedBox(width: Space.m),
                            Expanded(flex: 4, child: _basicKeys()),
                          ],
                        )
                      : Column(
                          children: [
                            if (_scientific)
                              SizedBox(
                                height: sciRow! * 5,
                                child: _scientificKeys(sciRow),
                              ),
                            Expanded(child: _basicKeys()),
                          ],
                        ),
                ),
              ],
            );
            final height = box.maxHeight - Space.l;
            final sized = Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: wide ? 980 : 520,
                  maxHeight: 760 > need ? 760 : need,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.l),
                  child: body,
                ),
              ),
            );
            return height >= need
                ? Padding(
                    padding: const EdgeInsets.only(bottom: Space.l),
                    child: sized,
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: Space.l),
                    child: SizedBox(height: need, child: sized),
                  );
          },
        ),
      ),
    );
  }

  Widget _display(BuildContext context, Widget? _) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final f = AppScope.formatterOf(context);
    final done = m.result != null;
    final live = done ? null : m.preview;
    final typed = Text(
      m.expression.isEmpty ? '0' : m.expression,
      maxLines: 1,
      style: done ? t.titleLarge : t.displayMedium,
    );
    return SizedBox(
      height: 128,
      child: Well(
        radius: Radii.card,
        padding: const EdgeInsets.symmetric(
          horizontal: Space.l,
          vertical: Space.m,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.bottomRight,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: typed,
                ),
              ),
            ),
            const SizedBox(height: Space.xs),
            Semantics(
              liveRegion: done || m.error != null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  m.error ??
                      (done
                          ? '= ${f.number(m.result!, significant: 15)}'
                          : live == null
                          ? ' '
                          : '= ${f.number(live)}'),
                  style: m.error != null
                      ? t.titleMedium!.copyWith(color: c.danger)
                      : done
                      ? t.displayMedium
                      : t.titleLarge!.copyWith(color: c.inkMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _memoryRow(BuildContext context, Widget? _) {
    final has = m.memory != null;
    final usable = (m.result ?? m.preview) != null;
    Widget key(String label, String spoken, VoidCallback? tap) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: TactileButton(
          onPressed: tap,
          depth: Depth.chip,
          radius: 12,
          padding: EdgeInsets.zero,
          expand: true,
          semanticLabel: spoken,
          child: Text(label),
        ),
      ),
    );
    return Row(
      children: [
        key('MC', 'Memory clear', has ? m.memoryClear : null),
        key('MR', 'Memory recall', has ? m.memoryRecall : null),
        key('M+', 'Memory add', usable ? m.memoryAdd : null),
        key(
          'M−',
          'Memory subtract',
          usable ? () => m.memoryAdd(subtract: true) : null,
        ),
        key('Copy', 'Copy answer', usable ? _copy : null),
      ],
    );
  }

  Widget _grid(List<List<_Key>> rows, {double gap = 5}) => Column(
    children: [
      for (final row in rows)
        Expanded(
          child: Row(
            children: [
              for (final k in row)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(gap),
                    child: SizedBox.expand(
                      child: TactileButton(
                        onPressed: k.onTap,
                        paintwork: k.paint,
                        selected: k.selected,
                        depth: gap < 4 ? Depth.chip : Depth.key + 1,
                        radius: gap < 4 ? 12 : Radii.key,
                        padding: EdgeInsets.zero,
                        expand: true,
                        semanticLabel: k.spoken ?? k.label,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: k.icon != null
                              ? Icon(k.icon, size: 24)
                              : Text(
                                  k.label,
                                  style: TextStyle(
                                    fontSize: gap < 4 ? 16 : 25,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
    ],
  );

  Widget _basicKeys() {
    _Key d(String s) => _Key(s, () => m.type(s));
    _Key op(String s, String spoken) =>
        _Key(s, () => m.type(s), paint: Candy.tangerine, spoken: spoken);
    return _grid([
      [
        _Key('C', m.clear, paint: Candy.rose, spoken: 'Clear'),
        _Key(
          '⌫',
          m.backspace,
          paint: Candy.rose,
          spoken: 'Backspace',
          icon: Icons.backspace_rounded,
        ),
        _Key('%', () => m.type('%'), paint: Candy.aqua, spoken: 'Percent'),
        op('÷', 'Divide'),
      ],
      [d('7'), d('8'), d('9'), op('×', 'Multiply')],
      [d('4'), d('5'), d('6'), op('−', 'Subtract')],
      [d('1'), d('2'), d('3'), op('+', 'Add')],
      [
        _Key('( )', m.bracket, paint: Candy.aqua, spoken: 'Bracket'),
        d('0'),
        _Key('.', () => m.type('.'), spoken: 'Decimal point'),
        _Key('=', _equals, paint: Candy.sun, spoken: 'Equals'),
      ],
    ]);
  }

  Widget _scientificKeys(double? _) => ListenableBuilder(
    listenable: m,
    builder: (context, _) {
      _Key k(String s, [String? token, String? spoken]) =>
          _Key(s, () => m.type(token ?? s), spoken: spoken);
      final inv = _second;
      return _grid(gap: 3, [
        [
          _Key(
            '2nd',
            () => setState(() => _second = !_second),
            selected: inv,
            paint: inv ? Candy.sun : null,
            spoken: 'Inverse functions',
          ),
          _Key(
            m.angle == AngleUnit.degrees ? 'DEG' : 'RAD',
            () {
              m.toggleAngle();
              AppScope.of(context).settings
                  .update((s) => s.angleUnit = m.angle);
            },
            paint: Candy.azure,
            spoken: m.angle == AngleUnit.degrees
                ? 'Degrees. Switch to radians'
                : 'Radians. Switch to degrees',
          ),
          for (final (f, name) in [
            ('sin', 'Sine'),
            ('cos', 'Cosine'),
            ('tan', 'Tangent'),
          ])
            inv
                ? k('a$f', 'a$f(', 'Inverse ${name.toLowerCase()}')
                : k(f, '$f(', name),
        ],
        [
          k('ln', 'ln(', 'Natural logarithm'),
          k('log', 'log(', 'Logarithm base 10'),
          k('√', '√(', 'Square root'),
          k('x²', '²', 'Squared'),
          k('xⁿ', '^', 'To the power'),
        ],
        [
          k('π', 'π', 'Pi'),
          k('e', 'e', "Euler's number"),
          k('x!', '!', 'Factorial'),
          k('EE', 'E', 'Times ten to the power'),
          k('Ans', 'Ans', 'Last answer'),
        ],
        [
          k('sinh', 'sinh(', 'Hyperbolic sine'),
          k('cosh', 'cosh(', 'Hyperbolic cosine'),
          k('tanh', 'tanh(', 'Hyperbolic tangent'),
          k('³√', '³√(', 'Cube root'),
          k('1/x', '^(−1)', 'Reciprocal'),
        ],
        [
          k('exp', 'exp(', 'e to the power'),
          k('|x|', 'abs(', 'Absolute value'),
          k('mod', 'mod', 'Remainder'),
          k('(', '(', 'Open bracket'),
          k(')', ')', 'Close bracket'),
        ],
      ]);
    },
  );
}

class _Key {
  const _Key(
    this.label,
    this.onTap, {
    this.paint,
    this.spoken,
    this.icon,
    this.selected,
  });
  final String label;
  final VoidCallback onTap;
  final Paintwork? paint;
  final String? spoken;
  final IconData? icon;
  final bool? selected;
}
