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

/// The cloth the game is laid out on, lighter in the middle than at its
/// edges; the table beyond the cloth; and the faint marks on the cloth that
/// show where things go.
const Color tableColour = Color(0xFF2A2D35);
const Color tableEdgeColour = Color(0xFF1F2127);
const Color tableShadeColour = Color(0xFF111215);
const Color markColour = Color(0x1FFFFFFF);

/// The tray that the staging area is, and its stitching.
const Color trayColour = Color(0xFF30343D);
const Color trayLineColour = Color(0xFF545A66);

/// The sides of things: card, the cards of a deck, and a patron tile.
const Color cardSideColour = Color(0xFFA4A9B5);
const Color deckLineColour = Color(0xFF6F7480);
const Color tileSideColour = Color(0xFF7B808C);
const Color panelColour = Color(0xFF25282F);
const Color panelLineColour = Color(0xFF4A4E59);
const Color cardColour = Color(0xFF2D3038);
const Color cardBandColour = Color(0xFF3A3E48);
const Color cardLineColour = Color(0xFF6A6F7C);
const Color textColour = Color(0xFFE8E8EE);
const Color dimTextColour = Color(0xFFA9ADB8);

/// Text drawn on top of a resource colour.
const Color inkColour = Color(0xFF14161A);

/// Marks the player whose turn it is and the button to press.
/// It is plain white: every strong colour already stands for a resource.
const Color accentColour = Color(0xFFFFFFFF);

/// The panel of the player whose turn it is.
const Color turnPanelColour = Color(0xFF383C47);
