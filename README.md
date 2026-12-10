# Little Sips

[Open Little Sips](https://ivandustin.github.io/milk/index.html)

A local-first Flutter feeding tracker. Run `flutter pub get` and `flutter run -d chrome` with a recent Flutter SDK. Data stays in the browser or device's local storage; clearing site data removes it.

Run `./run.sh` to serve the app at `http://localhost:8081`. On Linux, macOS, or WSL with Python 3, it automatically hot reloads when Dart files under `lib/` change. Open the app in your browser and leave the terminal running. Use `./run.sh --no-watch` to reload manually.

For GitHub Pages, enable Pages with **GitHub Actions** as the source and push to `main`. The workflow builds with the repository name as its base path. For a user or organization site served at the domain root, change the workflow's base href to `/`.

To install Little Sips, open the deployed HTTPS site and use your browser's install option. On iPhone or iPad, open it in Safari and choose **Share → Add to Home Screen**.
