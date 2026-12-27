# Plunder

A pass-and-play digital board game for two to four players, built with
[Flutter](https://flutter.dev). Everything runs locally on one device: there
are no accounts and no network play.

It was called Luminor at first. That is why the addresses have that name in
them, and the themes other than the pirates still show it.

**Current build:** https://arthur-tacca.github.io/luminor/

**Android app:** https://github.com/arthur-tacca/luminor/releases/latest/download/luminor.apk

Players collect tokens of five resources, spend them on cards that make later
cards cheaper, attract patrons, and race to 15 points. The resources are the
loot of pirates, in barrels on the deck of a ship, and the players are captains.
There are other themes to choose from as well. The table is drawn in
perspective, with pieces that have some thickness and travel when they change
place.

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
- `lib/ui/looks/` holds the eight themes. Hold down the cog during a game to
  choose between Plunder (the default: pirates, with barrels for tokens),
  Ultraviolet (lights of the future), Starlight (with a black light in place
  of purple), Homespun (sewn pieces), Afterglow (arcade robots), Bramble
  (woodland prints), Bazaar (spice merchants, with baskets for tokens) and
  Prototype (the original plain pieces).
  Each theme is a subclass of `Look` listed in `looks.dart`. The list beside
  them says how the lights in the tokens of Ultraviolet and Starlight go up
  and down, if at all, "Cards too" whether those on the cards do as well, and
  the slider how far. The ways there are for that are in `pulse.dart`.
- `lib/platform/` is what differs between browsers and devices: full screen,
  the offer of the Android app, and what is kept between visits.
- `android/` is what makes an Android app of it.
- `assets/data/` holds the cards, the patrons and the set-up for each number
  of players, as small tables that can be edited by hand.
- `assets/looks/` holds the pictures and fonts. Afterglow and Bramble use
  sheets of illustrations and portraits. To change the rendered artwork
  for Starlight, Ultraviolet, Homespun, Plunder or Bazaar, see the
  instructions at the top of `make.py`, `homespun.py`, `plunder.py` and
  `bazaar.py` in `tool/art/`.
- `tool/simulate.dart` plays the game against itself to show how a change to
  those tables affects the length and shape of a game.

## Deployment

Every push to `main` runs `.github/workflows/deploy-pages.yml`, which analyzes,
tests and builds the web app and publishes it to GitHub Pages. The set-up
screen shows the id of the commit it was built from.

The Android app is only released when that is asked for: on the Actions tab,
"Release the Android app", then "Run workflow". This tests, builds and signs it
and publishes `luminor.apk` as a [release](https://github.com/arthur-tacca/luminor/releases).
The web app offers the newest one to phones and tablets with Android as it opens.
To install it or go on to a newer one, open that file on the phone. It is
registered with Google for a few phones only, and others may refuse it: Android
is beginning to do that with apps that are not registered for everybody.
