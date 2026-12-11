/// Shared Persian copy for the player's in-game name, the only player name
/// the app shows.
abstract final class GameNameText {
  /// Field and row label.
  static const label = 'نام درون بازی';

  /// Example value for the input field.
  static const hint = 'SoloPlayer';

  /// Registration step title.
  static const stepTitle = 'اسم داخل بازی';

  /// Registration step explanation.
  static const stepSubtitle =
      'همان اسمی که در کالاف دیوتی موبایل داری؛ در لابی‌ها، رتبه‌بندی و تیم‌ها همین اسم دیده می‌شود.';

  /// Line shown when joining a room.
  static String joinAs(String name) => 'با نام درون بازی «$name» در روم دیده می‌شوید.';
}
