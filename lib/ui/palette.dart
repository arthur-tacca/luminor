import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/game.dart';

// The look of things until the game is given its theme: each resource is a
// plain colour, with a shape of its own (shapes.dart). They are a little dark, so that white
// figures can be read on them.

const Map<Resource, Color> _resourceColours = {
  Resource.white: Color(0xFFF3F1EA),
  Resource.blue: Color(0xFF1F5FC4),
  Resource.green: Color(0xFF1F7D3A),
  Resource.red: Color(0xFFBE272B),
  Resource.black: Color(0xFF0C0D0F),
};

Color colourOf(Resource resource) => _resourceColours[resource]!;

/// Wild tokens are gold.
const Color wildColour = Color(0xFFDDAA1C);

const Color backgroundColour = Color(0xFF1B1D22);

/// The cloth the game is laid out on, lighter in the middle than at its
/// edges; the table beyond the cloth; and the faint marks on the cloth that
/// show where things go.
const Color tableColour = Color(0xFF2A2D35);
const Color tableEdgeColour = Color(0xFF1F2127);
const Color tableShadeColour = Color(0xFF111215);
const Color markColour = Color(0x1FFFFFFF);

/// Laid over what cannot be used while something else is in front of it.
const Color dimmingColour = Color(0xC0000000);

/// The sides of things: card, the cards of a deck, and a patron tile.
const Color cardSideColour = Color(0xFFA4A9B5);
const Color deckLineColour = Color(0xFF6F7480);
const Color tileSideColour = Color(0xFF7B808C);
const Color panelColour = Color(0xFF25282F);
const Color panelLineColour = Color(0xFF4A4E59);
const Color cardColour = Color(0xFF2D3038);
const Color cardLineColour = Color(0xFF6A6F7C);

/// The back of a card of each tier: a green a little towards yellow, a yellow
/// a little towards orange and a blue a little towards green. They have
/// nothing to do with the resources, and are duller than the colours of those.
const List<Color> _cardBackColours = [
  Color(0xFF3A592D),
  Color(0xFF7F6023),
  Color(0xFF275268),
];

Color cardBackOf(int tier) => _cardBackColours[tier - 1];

/// The line round the back of a card, and the dots on it.
Color cardBackLineOf(int tier) =>
    Color.lerp(cardBackOf(tier), const Color(0xFFFFFFFF), 0.35)!;
const Color cardBackDotColour = Color(0xFFFFFFFF);

/// The line round a reserved card in a hand. It is so small there that it has
/// to stand out more than a card on the table.
const Color heldCardLineColour = Color(0xFFB9BEC9);
const Color textColour = Color(0xFFE8E8EE);
const Color dimTextColour = Color(0xFFA9ADB8);

/// Text and pictures drawn on top of white.
const Color inkColour = Color(0xFF14161A);

/// The figures on the symbols for tokens and bonuses, whatever their colour, and
/// the number of tokens in a pile.
const Color figureColour = Color(0xFFFFFFFF);

/// The line round each of those on a token or bonus of that colour, or null
/// where they can be read without: only white and gold are too light for that.
Color? figureLineOn(Color colour) =>
    colour.computeLuminance() > 0.3 ? const Color(0xFF000000) : null;

/// Whether a colour is so dark that it needs a line round it to stand out
/// from what is behind it: the table, the cards and the hands are all dark.
/// Of the resources, only black is.
bool _isDark(Color colour) => colour.computeLuminance() < 0.05;

/// The line round a symbol [size] large of that colour, or null for a colour
/// that needs none.
Border? rimOf(Color colour, double size) => _isDark(colour)
    ? Border.all(color: _darkRimColour, width: max(1, size * 0.05))
    : null;

const Color _darkRimColour = Color(0xFF8A8F9C);

/// The side of a token of that colour: darker than the token, or lighter
/// where it could be no darker.
Color tokenSideOf(Color colour) => _isDark(colour)
    ? const Color(0xFF50545F)
    : Color.lerp(colour, const Color(0xFF000000), 0.42)!;

/// What the shape on a token lies on, the same for every kind, and the line
/// round the shape and round that.
const Color tokenFaceColour = Color(0xFFADB1BA);
const Color shapeLineColour = Color(0xB3000000);

/// The line round the shape of a resource on a card, which is dark: a lighter
/// shade of its colour.
Color shapeLineOnCardOf(Resource resource) => _isDark(colourOf(resource))
    ? _darkRimColour
    : Color.lerp(colourOf(resource), const Color(0xFFFFFFFF), 0.4)!;

/// The face of a card that gives a bonus of a resource, which has a little of
/// its colour, and the strip along the top, which is lighter.
/// It is stronger than the backs of the cards, which are not to be seen first.
Color cardFaceOf(Resource resource) =>
    Color.lerp(cardColour, colourOf(resource), switch (resource) {
      Resource.white => 0.42,
      Resource.black => 0.3,
      _ => 0.55,
    })!;
Color cardStripOf(Resource resource) =>
    Color.lerp(cardFaceOf(resource), const Color(0xFFFFFFFF), 0.16)!;

/// The points on a card, and the line round them.
const Color cardPointsColour = Color(0xFFFFF0A0);
const Color cardPointsLineColour = Color(0xFF000000);

/// Marks the player whose turn it is and the button to press.
/// It is plain white: every strong colour already stands for a resource. The
/// white resource is only ever a token, a chip, a shape or a tinge of a card, never a frame or a button.
const Color accentColour = Color(0xFFFFFFFF);

/// The panel of the player whose turn it is.
const Color turnPanelColour = Color(0xFF383C47);
