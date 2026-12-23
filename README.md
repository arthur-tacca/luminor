# Luminor

A pass-and-play digital board game for two to four players, built with
[Flutter](https://flutter.dev). Everything runs locally on one device: there
are no accounts and no network play.

**Current build:** https://arthur-tacca.github.io/luminor/

Players collect tokens of five resources, spend them on cards that make later
cards cheaper, attract patrons, and race to 15 points. The resources are lights
of the future, the cards show what is built with them, and the players are
robots. The table is drawn in perspective, with pieces that have some thickness
and travel when they change place.

## Development

Needs the Flutter version given in `pubspec.yaml` (`environment: flutter:`).

```sh
flutter pub get
flutter run -d chrome          # run locally with hot reload
flutter analyze                # static checks
flutter test                   # tests
dart run tool/simulate.dart    # thousands of games between simple computer players
```

## Where things are

- `lib/game/` is the game itself: its state, the moves and the rules. It is
  plain Dart with no Flutter in it.
- `lib/ui/` is the screens: the full-screen invitation, setting up a game, and
  the table. Each move is put together beside the hand of the player making
  it, and made with a button under the table; the pieces travel to wherever
  the move takes them.
- `lib/ui/looks/` is the themes, which say how everything looks but not where
  it is. There are four: Ultraviolet, which is what a first visit gets,
  Starlight, the same with a black light instead of the purple one, Homespun,
  in which everything is sewn, and Prototype, the plain style from before there
  was a design. Holding the cog in the game down brings up the choice between
  them.
  Another theme is one more subclass of `Look`, put into the list in
  `looks.dart`.
- `lib/platform/` is what differs between browsers and devices: full screen,
  and what is kept between visits.
- `assets/data/` holds the cards, the patrons and the set-up for each number
  of players, as small tables that can be edited by hand.
- `assets/looks/` holds the pictures and the letters of the themes. The
  pictures are made by the scripts in `tool/art/`, which are only needed to
  change one: `make.py` and `homespun.py` there say at their tops how to run
  them.
- `tool/simulate.dart` plays the game against itself to show how a change to
  those tables affects the length and shape of a game.

## Deployment

Every push to `main` runs `.github/workflows/deploy-pages.yml`, which analyzes,
tests and builds the web app and publishes it to GitHub Pages. The set-up
screen shows the id of the commit it was built from.
