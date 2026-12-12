# Luminor

A pass-and-play digital board game in Flutter/Dart. It is fully local: no
networking, only pointer input and a little non-critical local storage (cached
player names and settings). The web build is the development target for now; an
Android build comes once the game is substantially complete.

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

## Build and deploy

- Every push to `main` deploys to https://arthur-tacca.github.io/luminor/ through
  `.github/workflows/deploy-pages.yml`. After pushing, check that the run
  succeeded and that the live page shows the new commit id.
- `flutter analyze` and `flutter test` must pass. The workflow runs both before
  it builds, and a failure blocks the deploy.
- The build flags in the workflow matter (its comments say why). Use the same
  flags when checking a release build locally.
- Flutter is pinned to an exact version in `pubspec.yaml`, which the workflow
  reads. The `luminor` cloud environment's setup script installs the same
  version, so the two have to be changed together.

## Things to keep in mind when writing the game

- The page fills the viewport and never scrolls. Lay each screen out to fit the
  space it is given (`LayoutBuilder`, `FittedBox` and the like) rather than
  putting whole screens in scrolling containers.
- The web build runs as WebAssembly in Chromium browsers and as JavaScript
  everywhere else (Firefox, Safari, every browser on iOS). Integers are 64-bit
  in the first and JavaScript numbers in the second, so game logic must not
  rely on integer overflow, on values beyond 2^53, or on `is int` / `is double`
  checks.
