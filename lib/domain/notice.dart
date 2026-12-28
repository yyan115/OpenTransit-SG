/// What a notice is about.
enum NoticeKind {
  /// A disrupted train line.
  train,

  /// A flooded road.
  flood,
}

/// A disruption that LTA reports.
class ServiceNotice {
  /// Creates a [ServiceNotice].
  const new(this.kind, this.title, this.message)
    : assert(title.length > 0, 'title is given');

  /// What it is about.
  final NoticeKind kind;

  /// Short description.
  final String title;

  /// Details.
  final String message;
}
