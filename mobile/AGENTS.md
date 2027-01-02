# Passing Places mobile guide

This directory is one Flutter application with iOS and Android targets, carried over
from `../dark_drive/mobile` (24 December 2026). The Rails application at the repository
root is the server and owns encounter decisions (`Encounter`, `Api::V1::JourneysController`).

Read the root `README.md` and `CLAUDE.md`, and this directory's `README.md`. dark_drive's
`DESIGN.md` and its mobile plans (`docs/flutter_mvp.md`, `docs/mobile_iterations.md`)
stay in `../dark_drive` for reference.

The guide has two parts. **Hold these** are rules that follow from the product's
non-negotiables, the traveller's safety on the road, or their credentials; change
one only on purpose, and say so. **How it is built now** describes the app's current
shape. It is the default, not a limit: a new feature may change it, and when it does,
update this file and the owning document in the same change.

## Hold these

- **The server decides and words.** It selects eligible stories and sends immutable
  final speech text. Do not duplicate ranking, cooldown, publication, or narration
  rules in Dart, and do not speak text the server did not send.
- **Never claim a place more precisely than the server did.** A story mark is the
  server's location claim: draw the radius it sends and never sharpen it; only an
  exact claim with a zero radius is a dot. A missing or malformed location or placing
  means no mark or cue, and never blocks speech. The **placing** (`StoryPlacing`) is
  what the server said when it issued the story; show its words as sent, a null side
  means no side, and its measured bearing is for diagnostics, not drawing. The
  **pointer** (`StoryPointer`) is the app's own live geometry; it must not point more
  firmly than the evidence (no direction inside the mark's radius plus the fix's
  accuracy, an arrow no narrower than `spreadDegrees`, a distance alone without a
  trustworthy course, nothing from a stale fix or an unmarked story).
- **Nobody signs in, so nothing secret is sent or kept.** The journey's random id is
  all that names it to the server; never compile a credential into a build. If accounts
  come back, the phone keeps its own credential in the platform's secure store, never
  the password (dark_drive's `DeviceAuthService`).
- **Silence is immediate.** Pause and End silence the phone at once and invalidate
  late callbacks and HTTP responses. Treat this as a tested invariant in every
  increment. Never carry on through the phone's speaker after headphones disconnect,
  and only an interruption's own end may resume a journey unasked, when the system
  says speech may continue.
- **Pause and End never wait for the network.** The server keeps which stories a
  journey told and when it may speak again, and nothing of where the phone has been.
  Pauses, resumes and playback are not sent yet; if they come back, send them through a
  durable outbox, as dark_drive did, so a pause is never held up.
- **Tiles.** Tests inject the in-memory tile provider and must not reach a tile
  server. Do not prefetch or bulk-download tiles. Check the source's usage terms
  before changing the tile source or the app's distribution scope. The tile
  attribution stays visible.
- **Background behaviour** must be verified on physical release builds. Simulator and
  foreground tests do not establish locked-screen support.

## How it is built now

- **Listening screen.** One main control starts, pauses and resumes a journey; **End
  journey** is offered while paused, so a stray tap on the road cannot lose what the
  journey has told. The control runs across the foot of the screen and End journey
  opens above it: the main button must not move when the journey pauses, or a second
  tap would end it. A journey is one server session from Start to End, and pausing
  keeps its no-repeat memory, counters and clock. Controls a driver would reach
  for mid-journey should stay few and large; anything else belongs off the listening
  screen or behind the pause, as the story's links do (`StoryLinks`).
- **Map.** It renders the controller's fixes rather than starting its own location
  subscription or owning session state. It is kept clear: only the recentre button
  and the attribution sit over it, and live state goes in the header, the story card,
  or the form of a mark. `StoryDirection` draws the pointer as a dial in the story
  card.
- **Voice.** `RecordedSpeechEngine` plays the server's recording of a story and falls back on
  `SystemSpeechEngine`, the phone's voice, which also sets up the audio session both use. The
  player answers no interruption itself: the controller alone stops and resumes. A recording
  comes from the journey's own server only, and a late one is never heard.
- **Pauses.** A pause the traveller chose, and a headphone disconnection, release
  location. A pause the system imposed (a call, Siri) holds location, which keeps iOS
  from suspending the app before the interruption ends; held location draws the map
  and records the route and never asks for a story. A duck is not a pause. The story a
  pause cut off is not spoken again: Resume asks for a fresh decision. Closing the app
  ends nothing: the journey is saved (`JourneyStore`) and comes back paused.
- **Brand.** The rose, emblem, contours, home-screen icon and launch image are written
  by `script/generate_compass.rb` from the website's drawings; change them there and
  regenerate. The opening starts on the launch screen's frame, never holds the app
  up, and does not move under Reduce Motion.
- **Structure.** The listening controller owns the session lifecycle; widgets render
  its state and send intent. Location, transport, speech and other platform services
  sit behind small interfaces so controller tests need no plugins or live server.
- **Packages** are added in the increment that first needs them, with resolved
  versions pinned in `pubspec.lock`.

## Checks

Run from this directory:

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Use focused unit and widget tests for controller transitions and race behavior. Add
native integration tests only where a plugin or operating-system lifecycle is the
behavior under test.
