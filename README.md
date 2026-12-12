# Luminor

A pass-and-play digital board game, built with [Flutter](https://flutter.dev).
Everything runs locally on one device: there are no accounts and no network play.

**Current build:** https://arthur-tacca.github.io/luminor/

For now this is only a placeholder screen while the project is being set up.

## Development

Needs the Flutter version given in `pubspec.yaml` (`environment: flutter:`).

```sh
flutter pub get
flutter run -d chrome   # run locally with hot reload
flutter analyze         # static checks
flutter test            # tests
```

## Deployment

Every push to `main` runs `.github/workflows/deploy-pages.yml`, which analyzes,
tests and builds the web app and publishes it to GitHub Pages. The placeholder
screen shows the id of the commit it was built from.
