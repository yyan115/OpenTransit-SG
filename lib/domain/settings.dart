/// Which colours the app uses.
enum ThemeChoice {
  /// The same as the phone.
  system,

  /// Light colours.
  light,

  /// Dark colours.
  dark,
}

/// Shortest lead time.
const int minLeadMinutes = 1;

/// Longest lead time.
const int maxLeadMinutes = 30;

/// Lead time unless chosen.
const int defaultLeadMinutes = 3;

/// What the user chose.
class AppSettings {
  /// Creates an [AppSettings].
  const new({
    this.theme = ThemeChoice.system,
    this.leadMinutes = defaultLeadMinutes,
    this.wheelchairOnly = false,
  }) : assert(leadMinutes >= minLeadMinutes, 'leadMinutes is in range'),
       assert(leadMinutes <= maxLeadMinutes, 'leadMinutes is in range');

  /// Colour choice.
  final ThemeChoice theme;

  /// How long before a bus arrives the alert comes.
  final int leadMinutes;

  /// Show only wheelchair accessible buses.
  final bool wheelchairOnly;

  /// A changed copy.
  AppSettings copyWith({
    ThemeChoice? theme,
    int? leadMinutes,
    bool? wheelchairOnly,
  }) => AppSettings(
    theme: theme ?? this.theme,
    leadMinutes: leadMinutes ?? this.leadMinutes,
    wheelchairOnly: wheelchairOnly ?? this.wheelchairOnly,
  );
}
