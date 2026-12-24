/// OmniCalc design tokens: candy-coloured slabs lit from the top left.
///
/// Every coloured face carries dark ink rather than white text, which keeps
/// bright gradients readable. test/ui/contrast_test.dart enforces 4.5:1.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/registry/calculator_module.dart';

abstract final class Space {
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 36;
}

abstract final class Radii {
  static const double key = 18, card = 24, field = 14, panel = 28;
}

/// Thickness of the visible side wall, in logical pixels.
abstract final class Depth {
  static const double chip = 4, key = 6, card = 10;
}

abstract final class Motion {
  static const press = Duration(milliseconds: 70);
  static const release = Duration(milliseconds: 260);
  static const settle = Duration(milliseconds: 550);
  static const spring = SpringDescription(mass: 1, stiffness: 260, damping: 18);
  static const double maxTilt = 0.16; // radians, about 9°
}

abstract final class Breakpoints {
  /// Side navigation from here up; bottom dock below.
  static const double wide = 840;

  /// Inputs and results sit side by side from here up.
  static const double split = 900;
}

/// One material: a lit gradient face, its darker wall, and its ink.
@immutable
class Paintwork {
  const Paintwork(this.top, this.bottom, this.side, this.ink);
  final Color top;
  final Color bottom;
  final Color side;
  final Color ink;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [top, bottom],
  );
}

abstract final class Candy {
  static const tangerine = Paintwork(
    Color(0xFFFFB066),
    Color(0xFFFF7A33),
    Color(0xFFB9430A),
    Color(0xFF2E1000),
  );
  static const aqua = Paintwork(
    Color(0xFF6CF0DA),
    Color(0xFF14C2AA),
    Color(0xFF05796A),
    Color(0xFF002A25),
  );
  static const lime = Paintwork(
    Color(0xFFDDF56B),
    Color(0xFFA2DB2C),
    Color(0xFF5E8A06),
    Color(0xFF1A2700),
  );
  static const azure = Paintwork(
    Color(0xFF9CC7FF),
    Color(0xFF5B93FF),
    Color(0xFF2553BE),
    Color(0xFF030F33),
  );
  static const rose = Paintwork(
    Color(0xFFFF9DC6),
    Color(0xFFFF5C9B),
    Color(0xFFB01C58),
    Color(0xFF36001A),
  );
  static const sun = Paintwork(
    Color(0xFFFFE27A),
    Color(0xFFFFBE1A),
    Color(0xFFB07A00),
    Color(0xFF2F2000),
  );

  static const all = [tangerine, aqua, lime, azure, rose, sun];

  static Paintwork of(CalcCategory c) => switch (c) {
    CalcCategory.everyday => tangerine,
    CalcCategory.converters => aqua,
    CalcCategory.investments => lime,
    CalcCategory.loans => azure,
  };
}

/// Theme-dependent colours.
@immutable
class OmniColors extends ThemeExtension<OmniColors> {
  const OmniColors({
    required this.ground,
    required this.glowA,
    required this.glowB,
    required this.surface,
    required this.neutral,
    required this.well,
    required this.wellEdge,
    required this.ink,
    required this.inkMuted,
    required this.rim,
    required this.shadow,
    required this.glass,
    required this.danger,
    required this.focus,
    required this.accents,
    required this.series,
  });

  final Color ground;

  /// Large soft lights behind the content.
  final Color glowA;
  final Color glowB;
  final Color surface;

  /// Uncoloured keys and cards.
  final Paintwork neutral;

  /// Recessed input wells.
  final Color well;
  final Color wellEdge;
  final Color ink;
  final Color inkMuted;

  /// Lit upper edge of raised surfaces.
  final Color rim;
  final Color shadow;
  final Color glass;
  final Color danger;
  final Color focus;

  /// Category colour as text on [surface], in [CalcCategory] order.
  final List<Color> accents;

  /// Chart colours: blue/amber first, the pair safest for colour blindness.
  final List<Color> series;

  Color accent(CalcCategory c) => accents[c.index];

  static OmniColors of(BuildContext context) =>
      Theme.of(context).extension<OmniColors>()!;

  static const light = OmniColors(
    ground: Color(0xFFD9EFFA),
    glowA: Color(0xFFFFD9B8),
    glowB: Color(0xFFBDF3E4),
    surface: Color(0xFFFCFEFF),
    neutral: Paintwork(
      Color(0xFFFFFFFF),
      Color(0xFFEAF4FA),
      Color(0xFFA9C6D6),
      Color(0xFF10242E),
    ),
    well: Color(0xFFE6F1F7),
    wellEdge: Color(0xFFB4CEDB),
    ink: Color(0xFF10242E),
    inkMuted: Color(0xFF45606D),
    rim: Color(0xFFFFFFFF),
    shadow: Color(0x33305868),
    glass: Color(0xB8FFFFFF),
    danger: Color(0xFFB3123F),
    focus: Color(0xFF0B4FD6),
    accents: [
      Color(0xFFA83A00),
      Color(0xFF00695C),
      Color(0xFF466900),
      Color(0xFF1D4BC4),
    ],
    series: [
      Color(0xFF3F7BF5),
      Color(0xFFFFB000),
      Color(0xFFF0478A),
      Color(0xFF0FA892),
    ],
  );

  static const dark = OmniColors(
    ground: Color(0xFF07141A),
    glowA: Color(0xFF0B4A52),
    glowB: Color(0xFF4A1238),
    surface: Color(0xFF11232B),
    neutral: Paintwork(
      Color(0xFF27424E),
      Color(0xFF18303A),
      Color(0xFF050D11),
      Color(0xFFEAF7FB),
    ),
    well: Color(0xFF0A1920),
    wellEdge: Color(0xFF2C4C59),
    ink: Color(0xFFEAF7FB),
    inkMuted: Color(0xFF9DBAC6),
    rim: Color(0x55C9F4FF),
    shadow: Color(0x99000000),
    glass: Color(0xB3142A33),
    danger: Color(0xFFFF8AAB),
    focus: Color(0xFFFFE27A),
    accents: [
      Color(0xFFFFA65C),
      Color(0xFF3FF0D4),
      Color(0xFFC9F04A),
      Color(0xFF8DBBFF),
    ],
    series: [
      Color(0xFF6BA0FF),
      Color(0xFFFFC933),
      Color(0xFFFF6BA6),
      Color(0xFF2FE0C4),
    ],
  );

  @override
  OmniColors copyWith() => this;

  @override
  OmniColors lerp(OmniColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

ThemeData omniTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? OmniColors.light : OmniColors.dark;
  final base = ThemeData(
    brightness: brightness,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: Candy.aqua.bottom,
          brightness: brightness,
        ).copyWith(
          surface: c.surface,
          onSurface: c.ink,
          onSurfaceVariant: c.inkMuted,
          primary: c.accents[1],
          error: c.danger,
        ),
    scaffoldBackgroundColor: c.ground,
    extensions: [c],
  );
  const tabular = [FontFeature.tabularFigures()];
  TextStyle style(double size, FontWeight w, {double? height, Color? color}) =>
      TextStyle(
        // Keep the platform's own typeface (Segoe UI, Roboto).
        fontFamily: kIsWeb ? 'Roboto' : base.textTheme.bodyMedium!.fontFamily,
        fontFamilyFallback: base.textTheme.bodyMedium!.fontFamilyFallback,
        fontSize: size,
        fontWeight: w,
        height: height,
        color: color ?? c.ink,
        letterSpacing: size >= 26 ? -0.6 : 0,
        fontFeatures: tabular,
      );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayMedium: style(42, FontWeight.w800, height: 1.05),
      headlineMedium: style(30, FontWeight.w800, height: 1.1),
      titleLarge: style(21, FontWeight.w700, height: 1.2),
      titleMedium: style(17, FontWeight.w700, height: 1.25),
      bodyLarge: style(16, FontWeight.w500, height: 1.4),
      bodyMedium: style(15, FontWeight.w400, height: 1.45),
      bodySmall: style(13.5, FontWeight.w400, height: 1.4, color: c.inkMuted),
      labelLarge: style(15, FontWeight.w700),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: TextStyle(color: c.ground, fontSize: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.field),
      ),
    ),
  );
}
