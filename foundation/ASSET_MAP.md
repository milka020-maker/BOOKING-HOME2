# BOOKING HOME PREMIUM — verified original asset map

All paths below are confirmed present on branch `foundation/booking-home-platform` as of the asset review. Filenames are case-sensitive and must be used exactly. These are the owner's photos; do not substitute stock, generated or unrelated images.

## Welcome and backgrounds

- `assets/backgrounds/welcome-screen.JPG` — supplied Welcome/start photo, currently used in the home welcome banner.
- `assets/backgrounds/main-background.JPG` — supplied main-screen background, currently used as the full-screen background behind the app shell.
- `assets/backgrounds/weather-background.jpg` — supplied weather screen background, used behind live weather data with a dark readability gradient.
- `assets/backgrounds/booking-home-background.jpg` — earlier original Booking Home background, retained and bundled; don't silently swap it for the newly supplied main background.

## Apartments — 16 originals, 4 per listing

| Listing | Cover / catalogue | Gallery image 2 | Gallery image 3 | Gallery image 4 |
|---|---|---|---|---|
| Registan | `apartment-1-main.JPG` | `apartment-1-2.JPG` | `apartment-1-3.JPG` | `apartment-1-interior.JPG` |
| Ark | `apartment-2-main.JPG` | `apartment-2-2.JPG` | `apartment-2-3.JPG` | `apartment-2-interior.JPG` |
| Lyabi House | `apartment-3-main.JPG` | `apartment-3-2.JPG` | `apartment-3-3.JPG` | `apartment-3-interior.JPG` |
| Mirzo Ulugbek | `apartment-4-main.JPG` | `apartment-4-2.JPG` | `apartment-4-3.JPG` | `apartment-4-interior.JPG` |

Full paths are under `assets/apartments/`. The Flutter detail gallery builds all four exact-case paths by listing number. Covers are assigned in the same listing order.

## Services — 3 originals

- `assets/services/transfer-car.jpg` — car / transfer image used in Service Details.
- `assets/services/guide-man.JPG` — selectable male guide portrait.
- `assets/services/guide-woman.JPG` — selectable female guide portrait.

## Branding — placement intentionally deferred

- `assets/branding/IMG_1146.jpeg`
- `assets/branding/IMG_1190.PNG`

The user has asked to pause logo selection and in-screen placement. Do not add, imitate or reposition a logo inside the UI until separate approval. Welcome image may have embedded branding; don't overlay another logo.

## Current image usage verified in Flutter source

- Main background: `main-background.JPG`
- Welcome banner: `welcome-screen.JPG`
- Weather hero/background: `weather-background.jpg`
- Apartment covers: the four `*-main.JPG` images
- Apartment details gallery: main + numbered 2/3 + interior image for each listing
- Service hero: `transfer-car.jpg`
- Guide choice cards: both guide portraits

## Verification

- Repository directory listing confirms all 16 apartment photos, 3 service photos, and 3 named screen photos exist.
- Flutter asset declarations include the backgrounds, apartment directory, and services directory; exact-case load test added at `test/approved_photo_assets_test.dart`.
- Source references were inspected for main, welcome, weather, apartment detail gallery, transport, and guide selectors.
- This is source and repository verification only. No build was run, and visual pixel comparison / running-iPhone screenshot acceptance remains open until actual app screenshots are available.
