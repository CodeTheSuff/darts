import 'package:material_ui/material_ui.dart';

import '../data/sound.dart';

import '../games/engine.dart';
import 'theme.dart';

/// Eingabe pro Pfeil. Je nach Modus ([InputSpec]):
/// - full:    Zahlen 1–20 in 4 Spalten, rechts Zurück, 0, 25, 50; unten Double/Triple
///            (optional fest auf Double oder Triple eingestellt)
/// - numbers: nur bestimmte Zahlen (z. B. Cricket 15–20 + Bull) mit Schaltern
/// - buttons: wenige große Treffer-Tasten + Miss (z. B. Around the Clock)
class Keypad extends StatefulWidget {
  const Keypad({
    super.key,
    required this.onDart,
    required this.onUndo,
    required this.canUndo,
    this.spec = const InputSpec.full(),
    this.color,
    this.enabled = true,
    this.onWasher,
    this.washerEnabled = true,
  });

  final void Function(int field, int mult) onDart;
  final VoidCallback onUndo;
  final bool canUndo;
  final InputSpec spec;
  final Color? color;
  final bool enabled;

  /// Waschmaschinen-Taste (5, 20, 1 in einer Aufnahme). Null = keine Taste.
  /// Sie sitzt unter der 50; Double und Triple werden dafür schmaler.
  final VoidCallback? onWasher;
  final bool washerEnabled;

  @override
  State<Keypad> createState() => _KeypadState();
}

/// Symbol für Double/Triple/Miss im Farbschwäche-Modus.
IconData? multIcon(int m) => switch (m) {
      2 => Icons.diamond_rounded,
      3 => Icons.change_history_rounded,
      0 => Icons.close_rounded,
      _ => null,
    };

class _KeypadState extends State<Keypad> {
  int _mult = 1;
  static const gap = 7.0;

  /// Ecken der Tasten (Broadcast-Stil: kantig statt rund).
  static const keyRadius = 8.0;

  int get _effMult => widget.spec.lockedMult ?? _mult;

  void _toggle(int m) {
    Haptics.selection();
    setState(() => _mult = _mult == m ? 1 : m);
  }

  void _hit(int field, [int? mult]) {
    if (!widget.enabled) return;
    final m = field == 0 ? 1 : (mult ?? _effMult);
    if (field == 25 && m == 3) return;
    Haptics.light();
    setState(() => _mult = 1);
    widget.onDart(field, m);
  }

  // ---------------------------------------------------------------- Bausteine

  Widget _pad(Widget child, {int flex = 1}) => Expanded(
        flex: flex,
        child: Padding(padding: const EdgeInsets.all(gap / 2), child: child),
      );

  /// Getönter Hintergrund für farbige Tasten (0, 25, 50, Double, Triple).
  static Color _tint(Color c, [double a = 0.13]) => Color.alphaBlend(c.withValues(alpha: a), C.surface2);

  Widget _toggleBtn(String label, int m, Color color, Color dark) {
    final on = _mult == m;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(gap / 2),
        child: Key3(
          semantics: '$label${on ? ' aktiv' : ''}',
          onTap: () => _toggle(m),
          color: on ? color : _tint(color, 0.10),
          borderColor: on ? color : color.withValues(alpha: 0.45),
          radius: keyRadius,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (C.cb) ...[
                Icon(multIcon(m), size: 18, color: on ? dark : color),
                const SizedBox(width: 6),
              ],
              Text(label.toUpperCase(),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1, color: on ? dark : color)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toggles({bool washer = false}) {
    final toggles = [
      _toggleBtn('Double', 2, C.dbl, const Color(0xFF06150D)),
      _toggleBtn('Triple', 3, C.trp, const Color(0xFF2A1203)),
    ];
    return SizedBox(
      height: 52 + gap,
      child: washer
          ? Row(
              children: [
                // Gleiche Aufteilung wie oben: 4 Zahlenspalten, rechts die Spalte mit 0/25/50.
                Expanded(flex: 4, child: Row(children: toggles)),
                Expanded(child: _washerKey()),
              ],
            )
          : Row(children: toggles),
    );
  }

  /// Waschmaschine: trägt 5, 20 und 1 als ganze Aufnahme ein (nur vor dem ersten Pfeil).
  Widget _washerKey() {
    final on = widget.enabled && widget.washerEnabled && _mult == 1;
    final tone = C.text;
    return Padding(
      padding: const EdgeInsets.all(gap / 2),
      child: Key3(
        semantics: 'Waschmaschine: 5, 20 und 1 eintragen',
        enabled: on,
        onTap: () {
          if (!on) return;
          Haptics.medium();
          widget.onWasher!();
        },
        color: C.surface3,
        borderColor: on ? C.line : C.border,
        radius: keyRadius,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.local_laundry_service_rounded, size: 24, color: tone),
                Text('5·20·1',
                    style: TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w800, color: C.muted2, fontFeatures: tabular)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleBar(String text, Color tone) => Padding(
        padding: const EdgeInsets.all(gap / 2),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tone.withValues(alpha: 0.5)),
          ),
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tone, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
      );

  ({Color bg, Color border, Color? tone, String prefix}) _style() {
    final m = _effMult;
    final tone = m == 2 ? C.dbl : m == 3 ? C.trp : null;
    return (
      bg: tone != null ? _tint(tone, 0.14) : C.surface2,
      border: tone != null ? tone.withValues(alpha: 0.45) : C.border,
      tone: tone,
      prefix: m == 2 ? 'D' : m == 3 ? 'T' : '',
    );
  }

  /// Zahlentaste 1–20; bei aktivem Double/Triple mit Präfix D bzw. T in Tastenfarbe.
  Widget _numKey(int n, {double fontSize = 30}) {
    final s = _style();
    final m = _effMult;
    return _pad(Key3(
      semantics: '${m == 2 ? 'Double ' : m == 3 ? 'Triple ' : ''}$n',
      onTap: () => _hit(n),
      color: s.bg,
      borderColor: s.border,
      radius: keyRadius,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text.rich(
            TextSpan(children: [
              if (C.cb && m > 1)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(multIcon(m), size: fontSize * 0.45, color: s.tone),
                  ),
                ),
              if (s.prefix.isNotEmpty)
                TextSpan(
                  text: s.prefix,
                  style: TextStyle(fontSize: fontSize * 0.55, fontWeight: FontWeight.w800, color: s.tone),
                ),
              TextSpan(text: '$n'),
            ]),
            style: TextStyle(
                fontFamily: numFont,
                fontSize: fontSize * 1.15,
                fontWeight: FontWeight.w600,
                color: C.text,
                fontFeatures: tabular),
          ),
        ),
      ),
    ));
  }

  /// Farbige Sondertaste (0 rot, 25 grün, 50 orange). Gesperrt: abgedunkelt und neutral.
  Widget _colorKey({
    required String label,
    required String semantics,
    required Color tone,
    required VoidCallback onTap,
    bool enabled = true,
    IconData? cbIcon,
    double fontSize = 30,
    int flex = 1,
  }) =>
      _pad(
        Key3(
          semantics: semantics,
          enabled: enabled,
          onTap: onTap,
          color: enabled ? _tint(tone) : C.surface2,
          borderColor: enabled ? tone.withValues(alpha: 0.35) : C.border,
          radius: keyRadius,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (C.cb && cbIcon != null) ...[
                    Icon(cbIcon, size: fontSize * 0.6, color: enabled ? tone : C.text),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: numFont,
                      fontSize: fontSize * 1.15,
                      fontWeight: FontWeight.w700,
                      color: enabled ? tone : C.text,
                      fontFeatures: tabular,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        flex: flex,
      );

  /// Miss bzw. 0 ist immer rot.
  Widget _missKey({String label = '0', int flex = 1, bool enabled = true, double fontSize = 30}) => _colorKey(
        label: label,
        semantics: 'Miss',
        tone: C.miss,
        cbIcon: Icons.close_rounded,
        enabled: enabled,
        fontSize: fontSize,
        flex: flex,
        onTap: () => _hit(0),
      );

  /// Bull als feste Taste: 25 grün, 50 (Bullseye) orange.
  Widget _bullKey(int mult, {bool enabled = true, double fontSize = 30}) => _colorKey(
        label: mult == 2 ? '50' : '25',
        semantics: mult == 2 ? 'Bullseye 50' : '25',
        tone: mult == 2 ? C.trp : C.dbl,
        enabled: enabled,
        fontSize: fontSize,
        onTap: () => _hit(25, mult),
      );

  /// Zurück-Taste (letzten Pfeil rückgängig), etwas heller als die Zahlentasten.
  Widget _undoKey({int flex = 1}) => _pad(
        Key3(
          semantics: 'Letzten Pfeil rückgängig machen',
          // Optisch immer aktiv (wie im Layout); ohne Pfeil zum Zurücknehmen passiert nichts.
          onTap: () {
            if (!widget.canUndo) return;
            Haptics.medium();
            setState(() => _mult = 1);
            widget.onUndo();
          },
          color: C.surface3,
          borderColor: C.surface3,
          radius: keyRadius,
          child: Icon(Icons.arrow_back_ios_new_rounded, size: 30, color: C.text),
        ),
        flex: flex,
      );

  // ---------------------------------------------------------------- Layouts

  Widget _full() {
    final locked = widget.spec.lockedMult;
    // Mit gewähltem Double/Triple sind 0, 25 und 50 gesperrt. Im festen Double-
    // bzw. Triple-Training bleibt Miss möglich, Bull nur als Double (50).
    final free = locked == null && _mult == 1;
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    for (var row = 0; row < 5; row++)
                      Expanded(
                        child: Row(children: [for (var col = 1; col <= 4; col++) _numKey(row * 4 + col)]),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    _undoKey(flex: 2),
                    _missKey(enabled: free || locked != null),
                    _bullKey(1, enabled: free),
                    _bullKey(2, enabled: free || locked == 2),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (locked == null)
          _toggles(washer: widget.onWasher != null)
        else
          _titleBar(
            widget.spec.title ?? (locked == 2 ? 'Nur Doubles' : 'Nur Triples'),
            locked == 2 ? C.dbl : C.trp,
          ),
      ],
    );
  }

  Widget _numbers() {
    // Bull erscheint als zwei feste Tasten: 25 und 50 (Index 50 = Bull 50).
    final nums = [for (final n in widget.spec.numbers) ...(n == 25 ? const [25, 50] : [n])];
    final rows = <List<int>>[];
    for (var i = 0; i < nums.length; i += 4) {
      rows.add(nums.sublist(i, (i + 4).clamp(0, nums.length)));
    }
    final free = _mult == 1;
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    for (final r in rows)
                      Expanded(
                        child: Row(children: [
                          for (final n in r)
                            n == 25
                                ? _bullKey(1, enabled: free)
                                : n == 50
                                    ? _bullKey(2, enabled: free)
                                    : _numKey(n, fontSize: 34),
                          for (var k = r.length; k < 4; k++) const Expanded(child: SizedBox()),
                        ]),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    _undoKey(flex: rows.length > 1 ? rows.length - 1 : 1),
                    _missKey(enabled: free),
                  ],
                ),
              ),
            ],
          ),
        ),
        _toggles(),
      ],
    );
  }

  Widget _quick(QuickButton b) {
    // Treffer-Tasten in Spielerfarbe (Killer: Farbe des Ziel-Spielers).
    // Bei mehreren Tasten: Single hell, Double mittel, Triple kräftig.
    final tone = b.color != null ? Color(b.color!) : (widget.color ?? C.text);
    final multi = widget.spec.buttons.where((x) => x.field == b.field).length > 1 && b.color == null;
    final level = multi ? b.mult.clamp(1, 3) : 2;
    final bgA = const [0.0, 0.08, 0.17, 0.30][level];
    final brA = const [0.0, 0.35, 0.65, 0.95][level];
    return _pad(Key3(
      semantics: '${b.label}${b.sub != null ? ', ${b.sub}' : ''}',
      onTap: () => _hit(b.field, b.mult),
      color: Color.alphaBlend(tone.withValues(alpha: bgA), C.surface2),
      borderColor: tone.withValues(alpha: brA),
      radius: 20,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(b.label,
                  style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: C.text, fontFeatures: tabular)),
              if (b.sub != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (C.cb && b.mult > 1) ...[
                      Icon(multIcon(b.mult), size: 14, color: tone),
                      const SizedBox(width: 4),
                    ],
                    Text(b.sub!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: tone)),
                  ],
                ),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buttons() {
    final bs = widget.spec.buttons;
    final perRow = bs.length == 4 ? 2 : bs.length.clamp(1, 3);
    final rows = <List<QuickButton>>[];
    for (var i = 0; i < bs.length; i += perRow) {
      rows.add(bs.sublist(i, (i + perRow).clamp(0, bs.length)));
    }
    return Column(
      children: [
        if (widget.spec.title != null) _titleBar(widget.spec.title!, widget.color ?? C.text),
        Expanded(
          flex: 3,
          child: Column(
            children: [
              for (final r in rows) Expanded(child: Row(children: [for (final b in r) _quick(b)])),
            ],
          ),
        ),
        Expanded(
          flex: rows.length == 1 ? 2 : 1,
          child: Row(children: [_missKey(label: 'Miss', flex: 2, fontSize: 24), _undoKey()]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => switch (widget.spec.kind) {
        InputKind.full => _full(),
        InputKind.numbers => _numbers(),
        InputKind.buttons => _buttons(),
      };
}
