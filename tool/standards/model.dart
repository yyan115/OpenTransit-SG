/// The entries of standards.json.
library;

import 'dart:convert';

/// The states an entry can have.
const Set<String> states = {
  'enforced',
  'waiting',
  'not applicable',
  'not checkable',
};

/// One rule of one standard.
class Entry {
  /// Reads one entry. A missing field is empty.
  factory from(Map<String, Object?> json) {
    String text(String key) => json[key] is String ? json[key]! as String : '';
    List<String> list(String key) => [
      if (json[key] case final List<Object?> items) ...items.cast<String>(),
    ];
    return Entry._(
      {
        for (final String key in const [
          'standard',
          'version',
          'rule',
          'text',
          'link',
          'state',
          'reason',
        ])
          key: text(key),
      },
      list('check'),
      list('fault'),
    );
  }

  const new _(this.fields, this.checks, this.faults);

  /// The text fields by name.
  final Map<String, String> fields;

  /// The checks that hold the rule.
  final List<String> checks;

  /// The planted fault of each check.
  final List<String> faults;

  /// The standard and the number of the rule.
  String get name => '${fields['standard']} ${fields['rule']}';

  /// Enforced, waiting, not applicable or not checkable.
  String get state => fields['state']!;
}

/// The listed standards with their rules, and the entries.
class Standards {
  /// Reads the whole file.
  factory parse(String json) {
    final root = jsonDecode(json) as Map<String, Object?>;
    return Standards._(
      [
        for (final Object? item in root['standards']! as List<Object?>)
          if (item case {
            'id': final String id,
            'rules': final List<Object?> rules,
          })
            for (final Object? rule in rules) '$id $rule',
      ],
      [
        for (final Object? item in root['entries']! as List<Object?>)
          Entry.from(item! as Map<String, Object?>),
      ],
    );
  }

  const new _(this.rules, this.entries);

  /// Standard and number of every rule of every listed standard.
  final List<String> rules;

  /// What is recorded.
  final List<Entry> entries;

  /// Every check and fault pair of the enforced rules, once each.
  Set<(String, String)> get planted => {
    for (final Entry e in entries)
      if (e.state == 'enforced')
        for (var i = 0; i < e.checks.length && i < e.faults.length; i++)
          (e.checks[i], e.faults[i]),
  };
}
