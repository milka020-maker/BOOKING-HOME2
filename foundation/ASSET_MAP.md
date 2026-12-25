# BOOKING HOME — Original asset map

All paths below refer to the existing repository on `foundation/booking-home-platform`. These are the user's original files; do not replace them with Unsplash or stock images.

## Confirmed source paths

### Main / welcome backgrounds
- `assets/backgrounds/booking-home-background.jpg` — permanent main app background.
- `assets/backgrounds/welcome-screen.JPG` — supplied welcome/start image.

### Apartment photography
- `assets/apartments/apartment-1-main.JPG`
- `assets/apartments/apartment-1-interior.JPG`
- `assets/apartments/apartment-2-main.JPG`
- `assets/apartments/apartment-2-interior.JPG`
- `assets/apartments/apartment-3-main.JPG`
- `assets/apartments/apartment-3-interior.JPG`
- `assets/apartments/apartment-4-main.JPG`
- `assets/apartments/apartment-4-interior.JPG`

The four main images are assigned in order to Registan, Ark, Lyabi House, and Mirzo Ulugbek in the current Flutter catalogue source. The interior images remain available for each apartment's gallery and must be connected when the detail-gallery implementation is assembled.

### Branding
- `assets/branding/IMG_1146.jpeg`
- `assets/branding/IMG_1190.PNG`

The user has explicitly deferred the separate logo placement until later. Do not add a guessed logo or the old missing `booking_home_icon.png`. Inspect the two branding files visually before assigning their purpose.

## Missing / not yet confirmed
- Separate transparent logo/wordmark: intentionally deferred by user.
- Car-in-Bukhara service hero photo.
- Guide portrait.
- Approved review avatars (or use actual user profile avatars after authentication).
- Weather background/illustration assets matching the reference; do not substitute unrelated stock photos.
- Amenity icon set.

## Asset handling rules
- Preserve filename case exactly.
- Keep the original source files in place.
- Use Image.asset for these bundled images; no remote Unsplash URLs for the four apartment covers or the home background.
- Welcome photo may already contain branding as part of the supplied image; do not overlay a second logo until the user approves the separate logo.
