# Luminor

A pass-and-play digital board game for two to four players, built with
[Flutter](https://flutter.dev). Everything runs locally on one device: there
are no accounts and no network play.

**Current build:** https://arthur-tacca.github.io/luminor/

Players collect tokens of five resources, spend them on cards that make later
cards cheaper, attract patrons, and race to 15 points. The game is fully
playable. The table is drawn in perspective, with pieces that have some
thickness and travel when they change place, but nothing is printed on them
yet beyond the bare facts: the resources are plain colours named by their
initials.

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
  the table. Each move is put together in a staging area off the table, near
  the player making it, and made with a button there; the pieces travel to
  wherever the move takes them.
- `lib/platform/` is what differs between browsers and devices: full screen,
  and what is kept between visits.
- `assets/data/` holds the cards, the patrons and the set-up for each number
  of players, as small tables that can be edited by hand.
- `tool/simulate.dart` plays the game against itself to show how a change to
  those tables affects the length and shape of a game.

## Deployment

Every push to `main` runs `.github/workflows/deploy-pages.yml`, which analyzes,
tests and builds the web app and publishes it to GitHub Pages. The set-up
screen shows the id of the commit it was built from.
