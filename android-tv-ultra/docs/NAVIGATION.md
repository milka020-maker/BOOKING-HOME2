# BOOKING HOME — Android TV navigation map

Input model: Android TV D-pad. Arrows use Compose focus traversal; moving focus onto a menu item switches to that section after 150ms if focus remains there. OK short/long activates the focused action. BACK behavior is handled by the screen-level back policy.

| Screen | Element | ← | → | ↑ | ↓ | OK short | OK long | BACK |
|---|---|---|---|---|---|---|---|---|
| Welcome | RU language | Focus stays | EN language | Focus stays | Focus stays | Select Russian | Select Russian | Double BACK exits |
| Welcome | EN language | RU language | Focus stays | Focus stays | Focus stays | Select English | Select English | Double BACK exits |
| Welcome | Continue | RU language | Focus stays | Focus stays | Focus stays | Open Home | Open Home | Double BACK exits |
| Home | Home menu | Focus stays | Extra services | Focus stays | First apartment card | Focus first card | Focus first card | Double BACK exits |
| Home | Extra services menu | Home menu | Weather menu | Focus stays | First service card | Open Extra services | Open Extra services | Return Home, focus first apartment card |
| Home | Weather menu | Extra services menu | Guest account menu | Focus stays | First city tab | Open Weather | Open Weather | Return Home, focus first apartment card |
| Home | Guest account menu | Weather menu | Focus stays | Focus stays | Russian language control | Open Guest account | Open Guest account | Return Home, focus first apartment card |
| Home | Apartment card 1 (initial focus) | Focus stays | Apartment card 2 | Home menu | Focus stays | Open apartment details | Open apartment details | Focus Home menu |
| Home | Apartment cards 2–9 | Previous card | Next card | Home menu | Focus stays | Open apartment details | Open apartment details | Focus Home menu |
| Home | Apartment card 10 | Previous card | Focus stays | Home menu | Focus stays | Open apartment details | Open apartment details | Focus Home menu |
| Apartment details | Photo | Previous photo | Next photo | Return to same apartment card | Information panel | Next photo | Previous photo | Return to same apartment card |
| Apartment details | Information panel | Photo | Focus stays | Photo | Scroll description down | No-op | No-op | Return to same apartment card |
| Extra services | Service cards 1–6 | Previous card or edge stays | Next card or edge stays | Menu item | Next row or edge stays | Toggle Ordered | Toggle Ordered | Return to Extra services menu |
| Weather | City tabs 1–4 | Previous city or edge stays | Next city or edge stays | Weather menu | Focus stays (forecast is read-only) | Select city | Retry forecast | Return to Weather menu |
| Weather | Retry | Focus stays | Focus stays | City tabs | Focus stays | Retry forecast | Retry forecast | Return to Weather menu |
| Guest account | Russian language | Focus stays | English language | Guest account menu | Sign in / Sign out | Set Russian | Set Russian | Return to Guest account menu |
| Guest account | English language | Russian language | Focus stays | Guest account menu | Sign in / Sign out | Set English | Set English | Return to Guest account menu |
| Guest account | Sign in / Sign out | English language | Focus stays | Language controls | Focus stays | Open login / logout dialog | Open login / logout dialog | Return to Guest account menu |
| Login | Debug test guest preset (single item) | Focus stays | Focus stays | Focus stays | Focus stays | Sign in as test guest | Sign in as test guest | Return to account sign-in (or Welcome when REQUIRE_LOGIN=true) |
| Logout dialog | Yes | No | No | Focus stays | Focus stays | Confirm sign out | Confirm sign out | Treat as No |
| Logout dialog | No | Yes | Yes | Focus stays | Focus stays | Cancel sign out | Cancel sign out | Cancel sign out |
| Crash report | Report screen | Scroll report left (no-op) | Scroll report right (no-op) | Scroll report up | Scroll report down | Dismiss report | Dismiss report | Dismiss report |

Apartment details uses a full-width photo above the glass information panel. The photo receives LEFT/RIGHT for gallery navigation, DOWN enters the information panel, UP returns to the same selected apartment card, and UP from the information panel returns to the photo.\n\n## Login scaffold
- Debug builds expose one preset: “Sign in as test guest”. It persists a local DataStore session; it is not server authentication.
- `REQUIRE_LOGIN=false` keeps Welcome → Home as the default flow; enabling it routes Welcome → Login → Home.

## Focus restoration
- Home remembers the selected apartment index and scroll position when opening details. Focus requests wait for layout, retry up to three times with 50ms spacing, then fall back to the current section menu item. Lazy-list targets are scrolled into view before requesting focus.
- Returning from details restores that same apartment card.
- The menu restores focus to the currently selected section item; ↑ and BACK from section content return to that same item. Menu movement settles for 150ms before changing sections, and selecting the already-open section does not recreate its content.
- Weather city data is cached for 30 minutes; changing focus between sections does not force a network request when the cache is valid.
- Account guest and booking information is plain text and is not focusable. Initial account focus is the Russian language control.
- The logout dialog initially focuses **No**; BACK cancels the dialog.


## Debug performance indicators
- The Debug overlay reports current FPS, rolling five-sample average and minimum FPS, rolling jank count (frames longer than 32ms in the previous 5 seconds), and key-down-to-focus-change latency in milliseconds. Frame pacing is sampled with a Choreographer callback, not a perpetual Compose animation loop.
- Apartment, service, guest-preset and booking JSON assets load on `Dispatchers.IO` at startup and stay in Compose memory; focus is restored when a list finishes loading.
- Rapid D-pad repeats faster than 120ms use immediate list scrolling; normal card movement uses a 200ms tween.
- Focus/key telemetry is isolated from the app root; apartment selection is stored outside Compose state so moving focus only invalidates the old/new cards and the small Debug indicator. Reused gradients and rounded shapes are remembered.
- Android TV focus-flow instrumentation tests cover rapid menu movement, details restoration, language changes, and debug metrics; their sources are compiled by Debug CI. Runtime verification remains for the physical TV Box.
- Hero defaults to the matte-glass PANEL variant (500dp wide); SCRIM remains available as an explicit alternate style. Hero title uses 36sp/42sp and subtitle 16sp. The apartment rail begins at y≈432dp with cards at y≈464dp.
- Static menu and hero glass panels cache both sharp and blurred background fragments once at their actual pixel bounds; the Welcome strip uses its own 1920×1080 source and 960×540 blur fragment; moving apartment cards do not sample the backdrop or attach position callbacks. The background preparation script exports before/after crops of the baked-in logo region to `docs/logo_cleanup` and the CI diagnostics artifact, creates the 960×540 backdrop at the centralized 14px blur / 0.85 brightness settings, generates the 128×128 repeated grain tile, and exports sharp/blur 400×200 review crops to `docs/glass_check` and the diagnostics artifact. The selected-card blur remains disabled until real-device FPS≥50 and JANK<10 are measured.
