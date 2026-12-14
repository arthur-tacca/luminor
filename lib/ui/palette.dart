import 'package:flutter/widgets.dart';

import '../game/game.dart';

// The look of things until the game is given its theme: each resource is a
// plain colour, named by that colour's initial.

const Map<Resource, Color> _resourceColours = {
  Resource.red: Color(0xFFF0473F),
  Resource.orange: Color(0xFFFF9A1F),
  Resource.green: Color(0xFF4CB85A),
  Resource.blue: Color(0xFF3F8EF5),
  Resource.purple: Color(0xFFA55AD9),
};

Color colourOf(Resource resource) => _resourceColours[resource]!;

/// The letter that stands for a resource.
String initialOf(Resource resource) => resource.name[0].toUpperCase();

/// Wild tokens are yellow.
const Color wildColour = Color(0xFFFFD93B);
const String wildInitial = 'Y';

const Color backgroundColour = Color(0xFF1B1D22);
const Color panelColour = Color(0xFF25282F);
const Color panelLineColour = Color(0xFF4A4E59);
const Color cardColour = Color(0xFF2D3038);
const Color cardBandColour = Color(0xFF3A3E48);
const Color cardLineColour = Color(0xFF6A6F7C);
const Color textColour = Color(0xFFE8E8EE);
const Color dimTextColour = Color(0xFFA9ADB8);

/// Text drawn on top of a resource colour.
const Color inkColour = Color(0xFF14161A);

/// Marks the player whose turn it is and whatever is ready to be confirmed.
/// It is plain white: every strong colour already stands for a resource.
const Color accentColour = Color(0xFFFFFFFF);

/// The panel of the player whose turn it is.
const Color turnPanelColour = Color(0xFF383C47);
