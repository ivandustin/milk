# Melk

[Open Melk](https://ivandustin.github.io/milk/index.html)

Melk is a milk feeding tracker that works in your browser without an account. Log and edit feeds in millilitres, see how long it’s been since a reused bottle was first recorded, and track feeds against a volume and time window you set.

Feeding history and settings stay in the browser you use. Clearing site data removes them.

## How tracking works

- **Logged total** shows how much milk you recorded within the selected time window.
- **Feed estimate** counts down over time using your configured feed amount and duration. The dashboard uses this estimate to show how far above or below one feed you are. Use it as a tracking aid. Babies’ needs vary.
- **Bottle timer** shows elapsed time since the bottle’s first recorded use. It cannot determine whether the milk is safe to use.

## Install Melk

Open the deployed site and use your browser’s install option where available. On iPhone or iPad, open Melk in Safari and choose **Share → Add to Home Screen**.

## Local development

With the stable Flutter SDK and Chrome installed, run:

```sh
flutter pub get
flutter run -d chrome
```

To run the tests:

```sh
flutter test
```

You can also run `./run.sh` and open [http://localhost:8081](http://localhost:8081) in your browser. With Python 3 on Linux, macOS, or WSL, the script watches Dart files under `lib/` and hot reloads when they change. Run `./run.sh --no-watch` and press `r` in the terminal to reload manually.

## Deploy to GitHub Pages

In the repository’s **Settings → Pages**, select **GitHub Actions** as the source. Pushing to `main` builds and deploys the Flutter web app. The workflow uses the repository name as the base path. If the site is served at the domain root, set the workflow’s base href to `/`.
