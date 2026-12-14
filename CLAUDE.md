# Luminor

A pass-and-play digital board game in Flutter/Dart for two to four players. It
is fully local: no networking, only pointer input and a little non-critical
local storage. The web build is the development target for now; an Android
build comes once the game is substantially complete. Expansions to the base
game are planned for later.

The work goes in three steps: the design, then the whole game with its layout
and mechanics but no visual styling (done), then the visual styling.

## Working agreement

- Commit and push whenever a piece of work is ready. There is no need to ask first.
- Work directly on `main`, and push there. That holds even for a session that
  starts out on a branch of its own. Use another branch only when that was agreed
  beforehand.
- Keep the history tidy. Recent commits may be amended, squashed or dropped, and
  force-pushed, when something just made is redone differently: versions nobody
  wanted should leave no trace. Older history is not rewritten. A feature that
  was asked for and later removed stays in the log, and corrections to work from
  more than a couple of days ago, or many commits back, go in as new commits.
- Commit as `Arthur Tacca <20324099+arthur-tacca@users.noreply.github.com>`, as
  both author and committer. Check `git config user.name` and
  `git config user.email` in the clone before the first commit of a session and
  set them if they say anything else. End every commit message with the usual
  Claude co-author trailer.
- Keep personal details out of the repository: no names or email addresses of
  people in code, comments, documentation or commit messages, apart from the
  commit author above.

## The game

These were decided together. Ask before changing any of them.

- The rules are the ones in `lib/game/rules.dart`. Each is stated by a test in
  `test/game/rules_test.dart`.
- The cards and patrons are Luminor's own set, kept in `assets/data/` with the
  set-up for each number of players. The set treats all five resources alike
  (a test checks this) and was tuned with `tool/simulate.dart`.
- Every player's tokens, bonuses and points are on screen all the time, and
  the panels never move. The player to move is marked; nothing else about
  them changes.
- Reserved cards are the one secret. All of them lie face down, whether they
  came from the market or unseen from a deck. The player whose turn it is
  presses and holds their own panel to turn theirs face up where they lie,
  for as long as they hold. There is no popup for this.
- A move is put together in the staging area, the column between the market
  and the supply, and is made when it is confirmed there. Tapping tokens in
  the supply, a card in the market, a deck or one of the player's own reserved
  cards moves it to the staging area. There are no popups for making a move,
  and there is no undo once it is confirmed.
- A tapped card is bought if the player can afford it and reserved if they
  cannot; the confirm button says which. A card that can be afforded cannot
  be reserved instead.
- Nothing marks which cards a player can afford, and nothing records what a
  player did on their last turn.
- Paying for a card is automatic: coloured tokens first, wild tokens only for
  what is still missing.
- The game in progress is saved after every move and offered again on the
  set-up screen, so that a reload or a closed tab loses nothing.
- Nothing has a name yet. The resources are red, orange, green, blue and
  purple, each shown by its initial, and the wild token is yellow. Code and
  data use the colour names until the game is given its theme. Everything
  that is not a resource is drawn without colour, so that white is what marks
  the player to move and the button to press.
- On a phone or tablet the page first invites a tap to go full screen and lock
  to landscape. Held upright, it asks to be turned.

## Code

- `lib/game/` is plain Dart with no Flutter imports. A `GameState` never
  changes: `Rules.apply(state, move)` returns the next one, and `Rules.whyNot`
  is the one place that decides whether a move is allowed. New rules go there,
  each with a test.
- `lib/ui/` draws a `GameState`. `BoardLayout` works out where everything goes
  from the screen size alone, and each widget sizes itself from the space it is
  given. `GameController` holds the state and what belongs to the turn in
  progress: whatever is in the staging area, and whether the player is holding
  their reserved cards face up. It works out which move confirming would make,
  and clears all of it when a move is made.
- Everything that can be tapped is a `Tappable` with a spoken label. The widget
  tests and `tool/browser_check.js` find things by those labels, so keep them
  meaningful, and change the tests when a label changes.
- `lib/platform/` holds what depends on the browser or device: full screen, and
  what is kept between visits.
- An expansion should change the state and the rules directly. Nothing is
  abstracted in advance for one.

## Checking a change

- `flutter analyze` and `flutter test` must pass. The deploy runs both and
  stops if either fails.
- After a change to the rules or the data tables, run
  `dart run tool/simulate.dart`. It reports how long games last, where the
  points come from, and whether any game stalls.
- After a change to anything visible, build with the flags in the workflow and
  run `node tool/browser_check.js --shots <folder>`, then look at the
  screenshots. Add `--game` to play a whole game and `--js` for the build that
  browsers other than Chromium get. The tightest screen is 780x360 with four
  players.
- Full screen and the landscape lock cannot be tried on a real phone from the
  cloud environment. Say so when they are touched, so that they get tried by
  hand.

## Build and deploy

- Every push to `main` deploys to https://arthur-tacca.github.io/luminor/ through
  `.github/workflows/deploy-pages.yml`. After pushing, check that the run
  succeeded and that the set-up screen of the live page shows the new commit id.
- The build flags in the workflow matter (its comments say why). Use the same
  flags when checking a release build locally.
- Flutter is pinned to an exact version in `pubspec.yaml`, which the workflow
  reads. The `luminor` cloud environment's setup script installs the same
  version, so the two have to be changed together.

## Things to keep in mind

- The page fills the viewport and never scrolls. Lay each screen out to fit the
  space it is given rather than putting whole screens in scrolling containers.
- Never rely on text being narrow. Build rows from parts that shrink (`FitText`,
  `FittedBox`, `Expanded`). The widget tests use a font much wider than the real
  one and fail on any overflow, at every screen size and number of players.
- The web build runs as WebAssembly in Chromium browsers and as JavaScript
  everywhere else (Firefox, Safari, every browser on iOS). Integers are 64-bit
  in the first and JavaScript numbers in the second, so game logic must not
  rely on integer overflow, on values beyond 2^53, or on `is int` / `is double`
  checks.
- Use only Latin text and icons from the bundled Material icon font. Any other
  symbol makes Flutter fetch a font from another site at run time;
  `tool/browser_check.js` reports such requests.
- A `GestureDetector` that is only there to swallow taps needs
  `excludeFromSemantics: true`. Without it, everything inside becomes one
  spoken button.
- On a phone, Flutter takes a tap on the exact centre of the page for a screen
  reader switching on, and swallows it. Automated taps have to land off centre.
- Do not count on hearing the end of a press. A widget that stops listening
  during a press (a player's panel does, when the turn passes while it is held)
  is never told that the finger was lifted. Whatever a press switches on must
  also be switched off by the move that ends its purpose, as
  `GameController.play` does for reserved cards held face up.
