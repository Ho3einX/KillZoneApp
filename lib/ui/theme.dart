import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

abstract final class KzColors {
  static const background = Color(0xFF0A0A0A);
  static const backgroundDeep = Color(0xFF050505);
  static const text = Color(0xFFF5F5F5);
  static const textMuted = Color(0xFFAEAEAE);
  static const textFaint = Color(0x80F5F5F5);
  static const blue = Color(0xFF0E58FA);
  static const blueDeep = Color(0xFF0049D6);
  static const blueLight = Color(0xFF4A86FF);
  static const blueSky = Color(0xFF3D8BFF);
  static const link = Color(0xFF6F9BFF);
  static const gold = Color(0xFFFFC53D);
  static const goldDeep = Color(0xFFE09B00);
  static const amber = Color(0xFFFFB020);
  static const green = Color(0xFF16B46B);
  static const greenLight = Color(0xFF34D08A);
  static const mint = Color(0xFF00E0A4);
  static const red = Color(0xFFE5484D);
  static const redLight = Color(0xFFFF6B70);
  static const badge = Color(0xFFFF3B5C);
  static const teamA = Color(0xFF1B4E7A);
  static const teamB = Color(0xFF8E2A3A);
  static const glassTop = Color(0x1AFFFFFF);
  static const glassBottom = Color(0x0FFFFFFF);
  static const glassStrongTop = Color(0x21FFFFFF);
  static const glassStrongBottom = Color(0x14FFFFFF);
  static const edge = Color(0x24FFFFFF);
  static const edgeSoft = Color(0x14FFFFFF);
  static const silverTop = Color(0xFFE8EAF0);
  static const silverBottom = Color(0xFF8A8F9C);
  static const bronzeTop = Color(0xFFF0A86A);
  static const bronzeBottom = Color(0xFF9A5A2A);

  static const blueGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [blueLight, blue, blueDeep],
  );
  static const greenGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [greenLight, green, Color(0xFF0B8F4E)],
  );
  static const redGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x4DFF6B70), Color(0x33E5484D), Color(0x24E5484D)],
  );
  static const glassButtonGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x29FFFFFF), Color(0x14FFFFFF), Color(0x0DFFFFFF)],
  );
  static const glassGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [glassTop, glassBottom],
  );
  static const goldGradient = LinearGradient(colors: [Color(0xFFFFD54A), goldDeep]);
  static const silverGradient = LinearGradient(colors: [silverTop, silverBottom]);
  static const bronzeGradient = LinearGradient(colors: [bronzeTop, bronzeBottom]);
  static const progressGradient = LinearGradient(colors: [blueSky, blueDeep]);
  static const shadeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.35, 1],
    colors: [Color(0x00000000), Color(0xD9000000)],
  );
}

abstract final class KzRadius {
  static const card = 18.0;
  static const hero = 24.0;
  static const field = 18.0;
  static const chip = 20.0;
  static const pill = 100.0;
}

const kzFont = 'Vazirmatn';

abstract final class KzText {
  static const _base = TextStyle(fontFamily: kzFont, color: KzColors.text, height: 1.5);

  static final display = _base.copyWith(fontSize: 38, fontWeight: FontWeight.w800, height: 1.2);
  static final brand = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: 2.5);
  static final title = _base.copyWith(fontSize: 21, fontWeight: FontWeight.w700);
  static final headline = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700);
  static final section = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);
  static final bodyStrong = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);
  static final body = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w500);
  static final bodyRegular = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: KzColors.textMuted);
  static final label = _base.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500, color: KzColors.textMuted);
  static final small = _base.copyWith(fontSize: 11.5, fontWeight: FontWeight.w500, color: KzColors.textMuted);
  static final caption = _base.copyWith(fontSize: 10.5, fontWeight: FontWeight.w400, color: KzColors.textMuted);
  static final button = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white);
  static final buttonSmall = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white);
  static final latinMono = _base.copyWith(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6);
}

abstract final class KzTheme {
  static FThemeData forui() {
    final colors = FColors(
      brightness: Brightness.dark,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      barrier: const Color(0x99000000),
      background: KzColors.background,
      foreground: KzColors.text,
      primary: KzColors.blue,
      primaryForeground: Colors.white,
      secondary: const Color(0xFF1E1E21),
      secondaryForeground: KzColors.text,
      muted: const Color(0xFF1A1A1C),
      mutedForeground: KzColors.textMuted,
      destructive: KzColors.red,
      destructiveForeground: Colors.white,
      error: KzColors.redLight,
      errorForeground: Colors.white,
      card: const Color(0x14FFFFFF),
      border: KzColors.edge,
    );
    final typeface = FTypeface.inherit(colors: colors, touch: true, fontFamily: kzFont);
    final typography = FTypography(display: typeface, body: typeface);
    final base = FStyle.inherit(colors: colors, typography: typography, touch: true);
    final style = FStyle(
      formFieldStyle: base.formFieldStyle,
      focusedOutlineStyle: base.focusedOutlineStyle,
      iconStyle: base.iconStyle,
      sizes: base.sizes,
      tappableStyle: base.tappableStyle,
      borderRadius: const FBorderRadius(
        md: BorderRadius.all(Radius.circular(KzRadius.field)),
        lg: BorderRadius.all(Radius.circular(KzRadius.card)),
        xl: BorderRadius.all(Radius.circular(KzRadius.hero)),
      ),
      borderWidth: 0.75,
    );
    return FThemeData(colors: colors, touch: true, typography: typography, style: style, debugLabel: 'KILLZONE');
  }

  static ThemeData material() => ThemeData(
    brightness: Brightness.dark,
    fontFamily: kzFont,
    scaffoldBackgroundColor: KzColors.background,
    canvasColor: KzColors.background,
    colorScheme: const ColorScheme.dark(
      primary: KzColors.blue,
      secondary: KzColors.blueLight,
      surface: Color(0xFF151516),
      error: KzColors.redLight,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: KzColors.blueLight,
      selectionColor: Color(0x553D8BFF),
      selectionHandleColor: KzColors.blueLight,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
