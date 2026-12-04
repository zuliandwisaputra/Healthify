import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Token warna desain "Daun" (Opsi E, design-system/healthify/MASTER.md):
/// hijau hutan menenangkan, krem hangat, aksen lime, kartu putih ber-border.
///
/// Warna kategori: versi biasa untuk grafik (ikon, ring, bar), versi
/// `...Text` (kontras >= 4.5:1 di atas kartu & krem) untuk teks, dan
/// `tint(...)` untuk latar kotak ikon.
@immutable
class AppPalette {
  const AppPalette._({
    required this.brightness,
    required this.label,
    required this.label2,
    required this.label3,
    required this.separator,
    required this.fill,
    required this.track,
    required this.background,
    required this.card,
    required this.shadow,
    required this.forest,
    required this.header,
    required this.onHeader,
    required this.onHeader2,
    required this.lime,
    required this.onLime,
    required this.limeStrong,
    required this.selectedPill,
    required this.onSelectedPill,
    required this.steps,
    required this.stepsText,
    required this.water,
    required this.waterText,
    required this.sleep,
    required this.sleepText,
    required this.mood,
    required this.moodText,
    required this.med,
    required this.medText,
    required this.green,
    required this.greenText,
    required this.button,
    required this.onButton,
  });

  final Brightness brightness;

  /// Teks utama, sekunder (>= 4.5:1), dan elemen non-teks (chevron).
  final Color label;
  final Color label2;
  final Color label3;

  /// Garis tepi kartu & pemisah daftar.
  final Color separator;

  /// Isian netral (tombol mood, kotak jam, kolom isian) & jalur bar/ring.
  final Color fill;
  final Color track;

  /// Latar krem & kartu putih.
  final Color background;
  final Color card;
  final Color shadow;

  /// Hijau hutan (merek) & gradasi header melengkung beserta teksnya.
  final Color forest;
  final List<Color> header;
  final Color onHeader;
  final Color onHeader2;

  /// Aksen lime (ring skor, tanggal terpilih, mood terpilih).
  final Color lime;
  final Color onLime;
  final Color limeStrong;

  /// Pill tab aktif & isinya.
  final Color selectedPill;
  final Color onSelectedPill;

  final Color steps;
  final Color stepsText;
  final Color water;
  final Color waterText;
  final Color sleep;
  final Color sleepText;
  final Color mood;
  final Color moodText;
  final Color med;
  final Color medText;
  final Color green;
  final Color greenText;

  /// Tombol utama (hijau hutan; lime di tema gelap).
  final Color button;
  final Color onButton;

  bool get isDark => brightness == Brightness.dark;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  static const light = AppPalette._(
    brightness: Brightness.light,
    label: Color(0xFF17352A),
    label2: Color(0xFF5B6B63),
    label3: Color(0xFFA8A29E),
    separator: Color(0xFFECE8DC),
    fill: Color(0xFFF3F1EA),
    track: Color(0xFFEFECE3),
    background: Color(0xFFF7F5EE),
    card: Color(0xFFFFFFFF),
    shadow: Color(0x591F5C46),
    forest: Color(0xFF1F5C46),
    header: [Color(0xFF1F5C46), Color(0xFF17493A)],
    onHeader: Color(0xFFFFFFFF),
    onHeader2: Color(0xFFBFD8C8),
    lime: Color(0xFFD9F99D),
    onLime: Color(0xFF1A2E05),
    limeStrong: Color(0xFFA3E635),
    selectedPill: Color(0xFFDCEFD9),
    onSelectedPill: Color(0xFF1F5C46),
    steps: Color(0xFFEA580C),
    stepsText: Color(0xFFC2410C),
    water: Color(0xFF0284C7),
    waterText: Color(0xFF0369A1),
    sleep: Color(0xFF7C3AED),
    sleepText: Color(0xFF6D28D9),
    mood: Color(0xFFD97706),
    moodText: Color(0xFFB45309),
    med: Color(0xFFE11D48),
    medText: Color(0xFFBE123C),
    green: Color(0xFF2F7D5A),
    greenText: Color(0xFF2A7353),
    button: Color(0xFF1F5C46),
    onButton: Color(0xFFFFFFFF),
  );

  static const dark = AppPalette._(
    brightness: Brightness.dark,
    label: Color(0xFFEEF3EF),
    label2: Color(0xFFA3B5AB),
    label3: Color(0xFF5F6E66),
    separator: Color(0xFF24302A),
    fill: Color(0xFF1F2A25),
    track: Color(0xFF26332D),
    background: Color(0xFF0D1411),
    card: Color(0xFF16201B),
    shadow: Color(0x80000000),
    forest: Color(0xFF1F5C46),
    header: [Color(0xFF1C4D3B), Color(0xFF12352A)],
    onHeader: Color(0xFFFFFFFF),
    onHeader2: Color(0xFFBFD8C8),
    lime: Color(0xFFD9F99D),
    onLime: Color(0xFF1A2E05),
    limeStrong: Color(0xFFA3E635),
    selectedPill: Color(0xFF29473A),
    onSelectedPill: Color(0xFFD9F99D),
    steps: Color(0xFFFB923C),
    stepsText: Color(0xFFFDBA74),
    water: Color(0xFF38BDF8),
    waterText: Color(0xFF7DD3FC),
    sleep: Color(0xFFA78BFA),
    sleepText: Color(0xFFC4B5FD),
    mood: Color(0xFFFBBF24),
    moodText: Color(0xFFFCD34D),
    med: Color(0xFFFB7185),
    medText: Color(0xFFFDA4AF),
    green: Color(0xFF6EE7A8),
    greenText: Color(0xFF86EFAC),
    button: Color(0xFFD9F99D),
    onButton: Color(0xFF1A2E05),
  );

  /// Latar lembut untuk kotak ikon berwarna (mis. oranye → krem oranye).
  Color tint(Color color) =>
      Color.alphaBlend(color.withValues(alpha: isDark ? 0.18 : 0.13), card);

  /// Warna ring Skor Sehat per tingkat skor (selalu disertai angka & label).
  List<Color> scoreGradient(int score) => switch (score) {
    >= 70 => [green],
    >= 40 => [mood],
    _ => [med],
  };
}

/// Tema Material 3 Healthify gaya "Daun".
abstract final class AppTheme {
  static const fontFamily = 'PlusJakartaSans';

  /// Target sentuh minimal 48 dp (PRD bagian 9, ramah orang tua).
  static const minTouchTarget = 48.0;

  /// Sudut kartu (24 px, seperti mockup Opsi E).
  static const radius = 24.0;

  static ThemeData get light => _build(_lightScheme, AppPalette.light);

  static ThemeData get dark => _build(_darkScheme, AppPalette.dark);

  /// Skema terang. Rasio kontras dicek di test/app/theme_test.dart.
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1F5C46),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDCEFD9),
    onPrimaryContainer: Color(0xFF17352A),
    secondary: Color(0xFF0369A1),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE0F2FE),
    onSecondaryContainer: Color(0xFF0C4A6E),
    tertiary: Color(0xFF2A7353),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFD9F99D),
    onTertiaryContainer: Color(0xFF1A2E05),
    error: Color(0xFFBE123C),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFE4E9),
    onErrorContainer: Color(0xFF881337),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF17352A),
    onSurfaceVariant: Color(0xFF5B6B63),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFBFAF6),
    surfaceContainer: Color(0xFFF7F5EE),
    surfaceContainerHigh: Color(0xFFF3F1EA),
    surfaceContainerHighest: Color(0xFFECE8DC),
    outline: Color(0xFF8A968F),
    outlineVariant: Color(0xFFECE8DC),
  );

  /// Skema gelap: hijau sangat tua, aksen lime.
  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFD9F99D),
    onPrimary: Color(0xFF1A2E05),
    primaryContainer: Color(0xFF29473A),
    onPrimaryContainer: Color(0xFFDCEFD9),
    secondary: Color(0xFF7DD3FC),
    onSecondary: Color(0xFF082F49),
    secondaryContainer: Color(0xFF0E2F40),
    onSecondaryContainer: Color(0xFFE0F2FE),
    tertiary: Color(0xFF86EFAC),
    onTertiary: Color(0xFF052E16),
    tertiaryContainer: Color(0xFF29473A),
    onTertiaryContainer: Color(0xFFD9F99D),
    error: Color(0xFFFDA4AF),
    onError: Color(0xFF4C0519),
    errorContainer: Color(0xFF4C1020),
    onErrorContainer: Color(0xFFFFE4E9),
    surface: Color(0xFF16201B),
    onSurface: Color(0xFFEEF3EF),
    onSurfaceVariant: Color(0xFFA3B5AB),
    surfaceContainerLowest: Color(0xFF0D1411),
    surfaceContainerLow: Color(0xFF121A16),
    surfaceContainer: Color(0xFF16201B),
    surfaceContainerHigh: Color(0xFF1F2A25),
    surfaceContainerHighest: Color(0xFF26332D),
    outline: Color(0xFF6B7A72),
    outlineVariant: Color(0xFF24302A),
  );

  /// Skala teks: judul tebal (800) & rapat seperti mockup, isi 15–16 px.
  static TextTheme _textTheme(AppPalette p) => TextTheme(
    displayLarge: TextStyle(
      fontSize: 42,
      height: 1.05,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.6,
      color: p.label,
    ),
    displaySmall: TextStyle(
      fontSize: 32,
      height: 1.15,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.9,
      color: p.label,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      height: 1.2,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      color: p.label,
    ),
    headlineSmall: TextStyle(
      fontSize: 21,
      height: 1.25,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: p.label,
    ),
    titleLarge: TextStyle(
      fontSize: 19,
      height: 1.25,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: p.label,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.3,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.1,
      color: p.label,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      color: p.label,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      height: 1.4,
      letterSpacing: 0,
      color: p.label,
    ),
    bodyMedium: TextStyle(
      fontSize: 15,
      height: 1.4,
      letterSpacing: 0,
      color: p.label,
    ),
    // Tracking eksplisit: tanpa ini Material 3 memakai 0.4–0.5 (terlalu renggang).
    bodySmall: TextStyle(
      fontSize: 13,
      height: 1.4,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
      color: p.label2,
    ),
    labelLarge: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    labelMedium: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
      color: p.label2,
    ),
    labelSmall: const TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
  );

  static ThemeData _build(ColorScheme scheme, AppPalette p) {
    final rounded = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(18),
    );
    const buttonSize = Size(64, 54);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 22, vertical: 12);
    const buttonText = TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    );
    // apply(fontFamily): gaya yang dipakai ulang di tema komponen (AppBar,
    // dialog, dll.) juga harus memakai Plus Jakarta Sans.
    final textTheme = _textTheme(p).apply(fontFamily: fontFamily);
    final fieldRadius = BorderRadius.circular(16);

    return ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.background,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(color: p.separator, thickness: 1),
      iconTheme: IconThemeData(color: p.label),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.label,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        // Ikon status bar gelap di atas krem (terang di tema gelap).
        systemOverlayStyle: p.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: p.separator),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          textStyle: buttonText,
          shape: rounded,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          textStyle: buttonText,
          shape: rounded,
          foregroundColor: p.isDark ? p.lime : p.forest,
          backgroundColor: p.card,
          side: BorderSide(color: p.separator, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, minTouchTarget),
          foregroundColor: p.isDark ? p.lime : p.forest,
          textStyle: buttonText,
          shape: rounded,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(minTouchTarget),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.fill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(color: p.label2),
        hintStyle: TextStyle(color: p.label2),
        border: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        // Pilihan terpilih berwarna lime (seperti tanggal & mood di mockup).
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, minTouchTarget)),
          shape: WidgetStatePropertyAll(rounded),
          side: WidgetStatePropertyAll(BorderSide(color: p.separator)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? p.lime : p.card,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? p.onLime : p.label2,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.forest : p.track,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.isDark ? p.lime : p.forest,
        linearTrackColor: p.track,
        circularTrackColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.label2,
        textColor: p.label,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(color: p.label2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyLarge?.copyWith(color: p.label2),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.separator),
        ),
        textStyle: textTheme.bodyLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.button,
        foregroundColor: p.onButton,
        shape: rounded,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.fill,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: textTheme.bodyMedium,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: const Color(0xFF17352A),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 13),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF17352A),
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        actionTextColor: p.lime,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
    );
  }
}
