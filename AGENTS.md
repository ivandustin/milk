# Baby milk tracking app

## Platform and storage

- Build the app with Flutter, targeting the web first and supporting mobile-friendly layouts.
- Use GitHub Pages for the initial deployment.
- Store data locally in the browser initially; no account or server is required.

## Visual design

- Use a modern, flat design style.
- Prioritize a clear, intuitive user experience with simple interactions and accessible controls.
- Use a soft pastel palette with warm cream, pale blue, mint, and peach. Keep text readable.
- Support light and dark themes based on the system setting, with readable contrast in both.
- Make extensive use of Flutter graphics and gentle animations, while keeping essential labels and controls accessible.
- Design dedicated visuals and controls for each input, such as a bottle for volume and a clock for time.

## Bottom cards

- Use the shared bottom-card style for pickers and confirmations. Anchor the card to the bottom, center it on wide screens, cap its width at 480 logical pixels, and respect safe areas.
- Use an opaque, theme-aware surface with 24-pixel rounding on the top corners and square bottom corners. Keep the drag handle and controls inside the card so the whole surface moves together.
- Use one smooth, iOS-style vertical slide for opening and closing. Ease the motion in and out, keep dismissal quick, and keep the card opaque throughout the transition so background text cannot show through.
- Let users cancel by tapping the dimmed area outside the card, swiping down, or using an accessible Cancel control. Honor the system reduced-motion setting by skipping transitions.

## Feeding features

- Let users log milk feeding time and amount in millilitres.
- Let users set an intake goal in millilitres over a chosen number of hours, and show progress visually.
- Show how many millilitres remain to reach the goal, or how much intake exceeds it. Present the goal as a tracking aid, not a feeding limit; babies' needs vary.
