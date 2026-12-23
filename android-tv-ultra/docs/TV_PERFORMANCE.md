# BOOKING HOME — Android TV performance notes

These are source-level hotspots and mitigations. They are not device benchmark results; FPS/JANK must still be measured on the target Android TV Box.

| Hotspot | Cost risk | Current mitigation | Verification still required |
|---|---|---|---|
| Full-screen welcome/home image decode | Large image allocation and repeated decoding | Home background request is created once at 1920×1080 RGB_565; welcome image disables Coil memory/disk caching so it can be released after leaving Welcome; home background is isolated on its own graphics layer | Confirm memory and frame pacing on the 2GB TV Box |
| Static glass panels | Sampling and scaling a full-screen backdrop during every draw | Root dimensions come from onSizeChanged in physical pixels; sharp and blurred fragments are cropped once at actual pixel bounds and cached; the repeated grain ShaderBrush is shared app-wide | Confirm no visible seams and no repeated fragment allocation during navigation |
| Moving apartment cards | Sampling a pre-blurred backdrop while scrolling can add GPU cost | Cards now use the one shared ARGB_8888 pre-blurred backdrop bitmap (selected blur enabled per user spec); card image requests are downsampled to 448×196 RGB_565; details gallery to 800×600 RGB_565; Coil memory/disk cache and crossfade policy are set in each request | Profile held RIGHT on TV Box with Perfetto/gfxinfo; verify FPS≥50 and JANK<10 |
| LazyRow focus and scrolling | Repeated DPAD input can queue animated scroll work | Repeats faster than 120ms use immediate scroll; normal movement uses a 200ms FastOutSlowIn tween; focus restoration waits for the selected item to become visible | Verify first/last card focus and smooth movement with the physical remote |
| Focus and diagnostic state | Frequent root recomposition and continuous animation can add frame work | Focus state stays local to individual items; the debug Choreographer samples FPS once per second and rolling jank over five seconds; no continuous Compose animation loop is used for telemetry | Confirm FPS≥50 and JANK<10 under held RIGHT; capture actual current/average/min FPS |

Selected-card backdrop blur is enabled in source per the current user specification. Source-level optimizations are not device benchmark evidence. Perfetto/gfxinfo profiling, memory pressure, and FPS/JANK targets remain unverified until measured on the Android TV Box.


## Target-device capture procedure (Android 12 TV Box)

This procedure is a measurement plan only; no trace or device measurement has been captured in this repository yet. Package ID: `com.bookinghome.ultra`.

1. Install and launch the Debug APK on the TV Box. Open Home, focus the first apartment card, and reset the frame counters:
   `adb shell dumpsys gfxinfo com.bookinghome.ultra reset`
2. With the physical remote, hold RIGHT through the apartment carousel for 30 seconds, then release. Capture Android frame stats:
   `adb shell dumpsys gfxinfo com.bookinghome.ultra framestats > booking-home-gfxinfo.txt`
3. Capture a 30-second Perfetto trace while reproducing the same carousel movement:
   `adb shell perfetto -o /data/misc/perfetto-traces/booking-home-tv.perfetto-trace -t 30s sched freq idle am wm gfx view binder_driver`
4. Pull the trace for inspection:
   `adb pull /data/misc/perfetto-traces/booking-home-tv.perfetto-trace .`
5. Repeat once on Services focus changes to check the prior noise/grain flash, and once on Details with D-pad scrolling. Record mean/min FPS, frames >32ms, frame timeline GPU/CPU bottlenecks, peak memory and any visible focus artifacts.

Acceptance targets from the current TЗ: sustained FPS ≥50 and JANK <10% while navigating; debug HUD updates no more than once per second. Perfetto/gfxinfo evidence and visual TV Box review are required before marking performance and glass items complete.
