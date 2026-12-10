# Little Sips

## Platform and storage

- Build the app with Flutter, targeting the web first and supporting mobile-friendly layouts.
- Deploy the Flutter web build to GitHub Pages through GitHub Actions on pushes to `main`.
- Store feeding history and goal settings locally with `SharedPreferences`. The web app uses browser storage and requires no account or application server.

## Visual design

- Use a modern, flat design style.
- Prioritize a clear, intuitive user experience with simple interactions and accessible controls.
- Use a soft pastel palette with warm cream, pale blue, mint, and peach. Keep text readable.
- Support light and dark themes based on the system setting, with readable contrast in both.
- Make extensive use of Flutter graphics and gentle animations, while keeping essential labels and controls accessible.
- Design dedicated visuals and controls for each input, such as a bottle for volume and a clock for time.
- For draggable surfaces that return to a resting position, make the pull feel resistant and use a damped spring on release. Scale the rebound with drag distance and release speed, allowing a smaller follow-up bounce before settling. Keep anchored surfaces visually continuous while they move, and return them immediately when reduced motion is enabled.
- Use the shared page scroll physics for full-page scroll views so their edges bounce even when content fits on screen. Scope this setting to the page scroll view itself.
- Keep the bottom system gesture area outside the dashboard scroll view so a swipe from the home indicator can open the iOS app switcher without scrolling the page. Use the larger of the reported bottom safe-area and system gesture insets, with a minimum of 34 logical pixels on iOS web because the browser may report zero. Keep normal scrolling and bounce above that area.

## Bottom cards

- Use the shared bottom-card style for pickers and confirmations. Anchor the card to the bottom, center it on wide screens, cap its width at 480 logical pixels, and respect safe areas.
- Use an opaque, theme-aware surface with 24-pixel rounding on the top corners and square bottom corners. Keep the drag handle and controls inside the card so the whole surface moves together.
- During an upward pull and rebound, stretch a single background to the bottom edge. Move the handle, content, and controls together at their original size.
- Place all card action buttons in a shared footer below the content. Use large, clearly labeled buttons with a minimum height of 56 logical pixels.
- Use Flutter's Cupertino full-screen dialog transition and default Cupertino page timing for opening and closing cards. Keep the card opaque throughout the transition so background text cannot show through.
- Let users cancel by tapping the dimmed area outside the card, swiping down, or using an accessible Cancel control. Honor the system reduced-motion setting by skipping transitions.

## Feeding features

- Let users log and edit milk feeding time and amount in millilitres. Confirm deletions from feeding history.
- Keep the original feeding timestamp for reused bottles. Show bottle age in history with a timer icon and compact elapsed time, with a descriptive screen reader label.
- Label the timer as elapsed time since first recorded use. The app does not calculate bottle expiry or determine whether milk is safe to use.
- Let users set an intake goal in millilitres over a chosen number of hours, and show progress visually.
- Show the actual volume logged within the selected window separately from the time-adjusted estimate. Use the estimate for goal progress and for millilitres remaining or above goal. Present the goal as a tracking aid and acknowledge that babies' needs vary.
