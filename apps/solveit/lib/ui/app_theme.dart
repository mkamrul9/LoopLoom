import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class StudyPalette extends ThemeExtension<StudyPalette> {
  const StudyPalette({
    required this.paper,
    required this.sheet,
    required this.ink,
    required this.muted,
    required this.line,
    required this.recess,
    required this.accent,
    required this.accentWash,
    required this.onAccent,
  });

  static const light = StudyPalette(
    paper: Color(0xFFF7F9FC),
    sheet: Color(0xFFFFFFFF),
    ink: Color(0xFF10192B),
    muted: Color(0xFF56627A),
    line: Color(0xFFDDE3EC),
    recess: Color(0xFFEDF1F7),
    accent: Color(0xFF1D5BD8),
    accentWash: Color(0xFFE3ECFD),
    onAccent: Color(0xFFFFFFFF),
  );

  static const dark = StudyPalette(
    paper: Color(0xFF0F141D),
    sheet: Color(0xFF171E2A),
    ink: Color(0xFFEEF2F8),
    muted: Color(0xFFA3AFC2),
    line: Color(0xFF2C3646),
    recess: Color(0xFF1F2836),
    accent: Color(0xFF8AB0FF),
    accentWash: Color(0xFF1E3157),
    onAccent: Color(0xFF0B1730),
  );

  final Color paper;
  final Color sheet;
  final Color ink;
  final Color muted;
  final Color line;
  final Color recess;
  final Color accent;
  final Color accentWash;
  final Color onAccent;

  @override
  StudyPalette copyWith({
    Color? paper,
    Color? sheet,
    Color? ink,
    Color? muted,
    Color? line,
    Color? recess,
    Color? accent,
    Color? accentWash,
    Color? onAccent,
  }) => StudyPalette(
    paper: paper ?? this.paper,
    sheet: sheet ?? this.sheet,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    line: line ?? this.line,
    recess: recess ?? this.recess,
    accent: accent ?? this.accent,
    accentWash: accentWash ?? this.accentWash,
    onAccent: onAccent ?? this.onAccent,
  );

  @override
  StudyPalette lerp(ThemeExtension<StudyPalette>? other, double t) {
    if (other is! StudyPalette) return this;
    return StudyPalette(
      paper: Color.lerp(paper, other.paper, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      recess: Color.lerp(recess, other.recess, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentWash: Color.lerp(accentWash, other.accentWash, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}

extension StudyPaletteContext on BuildContext {
  StudyPalette get palette {
    final theme = Theme.of(this);
    return theme.extension<StudyPalette>() ??
        (theme.brightness == Brightness.dark
            ? StudyPalette.dark
            : StudyPalette.light);
  }
}

/// Small sentence-case label above a group of content.
const noteLabel = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

ThemeData studyTheme([Brightness brightness = Brightness.light]) {
  final colors = brightness == Brightness.light
      ? StudyPalette.light
      : StudyPalette.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: colors.accent,
        brightness: brightness,
      ).copyWith(
        primary: colors.accent,
        onPrimary: colors.onAccent,
        primaryContainer: colors.accentWash,
        onPrimaryContainer: colors.ink,
        secondary: colors.accent,
        onSecondary: colors.onAccent,
        secondaryContainer: colors.recess,
        onSecondaryContainer: colors.ink,
        surface: colors.paper,
        onSurface: colors.ink,
        surfaceContainerLowest: colors.paper,
        surfaceContainerLow: colors.sheet,
        surfaceContainer: colors.sheet,
        surfaceContainerHigh: colors.recess,
        surfaceContainerHighest: colors.recess,
        onSurfaceVariant: colors.muted,
        outline: colors.muted,
        outlineVariant: colors.line,
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final baseTextTheme = ThemeData(
    brightness: brightness,
    fontFamily: 'Roboto',
  ).textTheme;
  return ThemeData(
    useMaterial3: true,
    // Named so browsers use the bundled font instead of looking for one online.
    fontFamily: 'Roboto',
    brightness: brightness,
    colorScheme: scheme,
    extensions: [colors],
    scaffoldBackgroundColor: colors.paper,
    canvasColor: colors.paper,
    textTheme: baseTextTheme
        .copyWith(
          bodyLarge: const TextStyle(fontSize: 17, height: 1.55),
          bodyMedium: const TextStyle(fontSize: 16, height: 1.5),
          bodySmall: const TextStyle(fontSize: 14, height: 1.5),
          labelLarge: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          labelMedium: const TextStyle(fontSize: 14),
          labelSmall: const TextStyle(fontSize: 12),
        )
        .apply(bodyColor: colors.ink, displayColor: colors.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.paper,
      foregroundColor: colors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        color: colors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      iconTheme: WidgetStatePropertyAll(
        IconThemeData(color: colors.ink, size: 22),
      ),
      backgroundColor: colors.paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: colors.accentWash,
      height: 80,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 13, color: colors.ink),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colors.paper,
      indicatorColor: colors.accentWash,
      selectedIconTheme: IconThemeData(color: colors.accent),
      unselectedIconTheme: IconThemeData(color: colors.muted),
      selectedLabelTextStyle: TextStyle(color: colors.accent, fontSize: 12),
      unselectedLabelTextStyle: TextStyle(color: colors.muted, fontSize: 12),
    ),
    cardTheme: CardThemeData(
      color: colors.sheet,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.line),
      ),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: colors.onAccent,
        backgroundColor: colors.accent,
        shape: shape,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: colors.ink,
        shape: shape,
        side: BorderSide(color: colors.line),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: colors.accent,
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.line, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.accent,
      linearTrackColor: colors.recess,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.sheet,
      labelStyle: TextStyle(color: colors.muted, fontSize: 16),
      hintStyle: TextStyle(color: colors.muted),
      contentPadding: const EdgeInsets.all(18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.accent, width: 1.5),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: colors.sheet),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.sheet,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.recess,
      contentTextStyle: TextStyle(color: colors.ink, fontSize: 15),
      actionTextColor: colors.accent,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.accent,
      selectionColor: colors.accent.withValues(alpha: .25),
      selectionHandleColor: colors.accent,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.sheet,
      selectedColor: colors.accentWash,
      disabledColor: colors.recess,
      side: BorderSide(color: colors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      labelStyle: TextStyle(color: colors.ink, fontSize: 14),
      secondaryLabelStyle: TextStyle(color: colors.ink, fontSize: 14),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStatePropertyAll(colors.accent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? colors.accent : null,
      ),
      checkColor: WidgetStatePropertyAll(colors.onAccent),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.accent
            : colors.muted,
      ),
      trackColor: WidgetStatePropertyAll(colors.recess),
    ),
  );
}

class ReasonmintWordmark extends StatelessWidget {
  const ReasonmintWordmark({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Reasonmint',
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BrandMark(size: 28),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Reasonmint',
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                color: context.palette.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One step up: from a starting point to the next idea. The same geometry is
/// exported to launcher icons by scripts/generate-brand.py.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: BrandMarkPainter()),
  );
}

class BrandMarkPainter extends CustomPainter {
  const BrandMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * .227)),
      Paint()..color = const Color(0xFF1D5BD8),
    );
    final step = Path()
      ..moveTo(s * .24, s * .67)
      ..lineTo(s * .47, s * .67)
      ..lineTo(s * .47, s * .36)
      ..lineTo(s * .68, s * .36);
    canvas.drawPath(
      step,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .105
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      Offset(s * .73, s * .36),
      s * .105,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant BrandMarkPainter oldDelegate) => false;
}
