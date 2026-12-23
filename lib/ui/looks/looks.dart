import 'look.dart';
import 'prototype.dart';
import 'starlight.dart';

/// Every look there is, in the order they are offered in.
final List<Look> looks = [Starlight(), Prototype()];

/// The look of a first visit.
final Look defaultLook = looks.first;

/// The look that was kept as [id]. One that there is no longer, or none, is
/// the default.
Look lookNamed(String? id) =>
    looks.firstWhere((look) => look.id == id, orElse: () => defaultLook);
