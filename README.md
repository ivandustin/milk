# Little Sips

A local-first Flutter feeding tracker. Run `flutter pub get` and `flutter run -d chrome` with a recent Flutter SDK. Data stays in the browser or device's local storage; clearing site data removes it.

Run `./run.sh` to serve the app at `http://localhost:8081`.

For GitHub Pages, enable Pages with **GitHub Actions** as the source and push to `main`. The workflow builds with the repository name as its base path. For a user or organization site served at the domain root, change the workflow's base href to `/`.

To install Little Sips, open the deployed HTTPS site and use your browser's install option. On iPhone or iPad, open it in Safari and choose **Share → Add to Home Screen**.
