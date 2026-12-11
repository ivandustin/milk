# Melk

## Platform and storage

- Build with Flutter, targeting the web first and supporting mobile layouts.
- Deploy to GitHub Pages through GitHub Actions on pushes to `main`.
- Keep feeding history and settings on the user's device. The app requires no account or application server.

## Design and interaction

- For secondary full-screen pages, use the themed background and a centered, responsive content column with a shared maximum width. Place a fixed header inside the safe area with an accessible X dismiss button on the left and a bold, left-aligned title beside it. Reserve visible drag handles for bottom cards.
- Open every full-screen page from another page with a shared bottom-to-top transition. Show the destination immediately when reduced motion is enabled.
- Scroll the content beneath the header with responsive horizontal padding and space above the bottom gesture area. Use rounded cards with soft pastel fills, consistent internal padding, and readable text in both themes.
- Let users dismiss secondary full-screen pages by swiping down or swiping from left to right. Move the page with the drag in the swipe direction, continue in that direction on dismissal, and return the page to its starting position if the gesture is canceled or falls short. Keep the X button available and avoid intercepting normal scrolling or system gestures.
- Use a simple, modern design with a soft pastel palette and readable contrast in system light and dark themes.
- For dashboard cards, use a rounded outer shape, a bold left-aligned title, and consistent padding. Give the primary value the most visual emphasis. Group supporting information in full-width rows with distinct themed backgrounds, placing labels on the left and comparable values on the right. Let rows stack when space is tight or text is enlarged. Add a right chevron to the header when tapping the card opens another page.
- Use clear labels, accessible controls, and dedicated visuals for inputs such as feed volume and time.
- Keep drag and scroll interactions responsive. Honor reduced-motion preferences and leave room for system gestures.
- Use a consistent bottom-card style for pickers and confirmations, with clear actions and easy dismissal.

## Feeding

- Let users log and edit feeding time and volume in millilitres. Confirm deletions.
- Preserve the first recorded use when a bottle is reused. Describe bottle age as elapsed time since first recorded use. Avoid presenting it as an expiry or safety indicator.
- Let users set a usual feed amount and expected duration. Show the logged total separately from the feed estimate, and explain how the estimate compares with one usual feed.
- Present the estimate as a tracking aid and acknowledge that babies' needs vary.
