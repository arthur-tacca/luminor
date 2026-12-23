/// The five resources of the game.
///
/// Their order here is the one they are always shown in, and that of the
/// columns in the data tables.
enum Resource {
  white('W'),
  blue('B'),
  green('G'),
  red('R'),
  black('K');

  const Resource(this.initial);

  /// The letter that stands for it. Black is K, since B is blue.
  final String initial;
}

/// An amount of each of the five resources.
///
/// Used for card costs, patron requirements, a player's bonuses and piles of
/// coloured tokens. A value never changes once created.
class Counts {
  Counts(List<int> values)
    : assert(values.length == Resource.values.length),
      _values = List.unmodifiable(values);

  const Counts._(this._values);

  /// The same amount of every resource.
  factory Counts.all(int amount) =>
      Counts(List.filled(Resource.values.length, amount));

  /// [amount] of one resource and none of the others.
  factory Counts.of(Resource resource, [int amount = 1]) =>
      zero.plus(resource, amount);

  factory Counts.fromJson(Object? json) =>
      Counts([for (final value in json as List) (value as num).toInt()]);

  static const Counts zero = Counts._([0, 0, 0, 0, 0]);

  final List<int> _values;

  int operator [](Resource resource) => _values[resource.index];

  int get total => _values.fold(0, (sum, value) => sum + value);

  bool get isZero => _values.every((value) => value == 0);

  /// The resources with an amount above zero.
  List<Resource> get present => [
    for (final resource in Resource.values)
      if (this[resource] > 0) resource,
  ];

  Counts operator +(Counts other) =>
      Counts([for (final r in Resource.values) this[r] + other[r]]);

  Counts operator -(Counts other) =>
      Counts([for (final r in Resource.values) this[r] - other[r]]);

  /// This amount with [amount] more of [resource] (fewer, if negative).
  Counts plus(Resource resource, int amount) => Counts([
    for (final r in Resource.values) r == resource ? this[r] + amount : this[r],
  ]);

  /// Whether this has at least as much of every resource as [other].
  bool covers(Counts other) =>
      Resource.values.every((r) => this[r] >= other[r]);

  List<int> toJson() => _values;

  @override
  bool operator ==(Object other) {
    if (other is! Counts) return false;
    for (var i = 0; i < _values.length; i++) {
      if (_values[i] != other._values[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_values);

  @override
  String toString() => 'Counts(${_values.join(', ')})';
}

/// A pile of tokens: coloured ones for each resource, plus wild ones that can
/// stand in for any resource.
class Tokens {
  const Tokens(this.colours, [this.wild = 0]);

  factory Tokens.fromJson(Object? json) {
    final map = json as Map<String, dynamic>;
    return Tokens(
      Counts.fromJson(map['colours']),
      (map['wild'] as num).toInt(),
    );
  }

  static const Tokens none = Tokens(Counts.zero);

  final Counts colours;
  final int wild;

  int get total => colours.total + wild;

  Tokens operator +(Tokens other) =>
      Tokens(colours + other.colours, wild + other.wild);

  Tokens operator -(Tokens other) =>
      Tokens(colours - other.colours, wild - other.wild);

  /// Whether this pile holds at least everything in [other].
  bool covers(Tokens other) =>
      colours.covers(other.colours) && wild >= other.wild;

  Map<String, Object> toJson() => {'colours': colours.toJson(), 'wild': wild};

  @override
  bool operator ==(Object other) =>
      other is Tokens && other.colours == colours && other.wild == wild;

  @override
  int get hashCode => Object.hash(colours, wild);

  @override
  String toString() => 'Tokens($colours, wild: $wild)';
}
