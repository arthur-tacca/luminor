import 'afterglow.dart';
import 'bazaar.dart';
import 'bramble.dart';
import 'homespun.dart';
import 'look.dart';
import 'plunder.dart';
import 'prototype.dart';
import 'starlight.dart';
import 'ultraviolet.dart';

final Starlight _starlight = Starlight();

/// Every look there is, in the order they are offered in.
final List<Look> looks = [
  Plunder(),
  Ultraviolet(_starlight),
  _starlight,
  Homespun(),
  Afterglow(),
  Bramble(),
  Bazaar(),
  Prototype(),
];

/// The look of a first visit.
final Look defaultLook = looks.first;

/// The look that was kept as [id]. One that there is no longer, or none, is
/// the default.
Look lookNamed(String? id) =>
    looks.firstWhere((look) => look.id == id, orElse: () => defaultLook);
