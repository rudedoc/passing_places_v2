# Passing Places mobile

The Flutter app for a journey with Passing Places: it sends where the phone is to the
Rails app at the repository root, which chooses a published story near the road and
words it, and plays a recording of those words, or says them in the phone's own voice. Carried over
from `../dark_drive/mobile` on 24 December 2026, and changed to work with this app:
nobody signs in, and the server keeps no record of where the phone has been.

## Opening

On a cold start the app opens for about two seconds: the compass rose over the
contours of Connemara, the name beneath, then the app. It begins on the frame the
iOS launch screen was showing, so there is no seam and no white flash; the first
Flutter frame is held until the emblem has decoded, for at most 400 ms. The app
builds underneath while it plays, a touch skips it, and with Reduce Motion it only
fades. `Opening` is in `lib/brand/`; its images are written by
`script/generate_compass.rb` in `../dark_drive`, from the website's `compass.svg`
and `contours.svg`. To see the launch screen
itself again, delete the app first: iOS caches it.

## Listening screen

The live map shares the screen with a scrollable story panel. The listening status
heads it, with the session clock and story count beside it (`03:50 · 2 stories`).
The journey's one button (Start, Pause, Resume) runs across the foot of the screen;
while paused, **End journey** opens above it, so the main button never moves under
the thumb. In landscape, the map and story sit side by side and the button takes
the foot of the story's column. The diagnostics icon at the end of the header opens a live diagnostics page
in every build: network and location status, fix age and accuracy, direction, speed,
delivery ID and selected voice. Opening or leaving it does not affect the session.

Start begins the existing listening/location session. Fresh fixes center the map
and update a position dot and accuracy circle. Pan or zoom to explore; use the
recenter button to follow your location again. Stop ends speech and location use,
leaving the last position visible as a hollow grey ring. Before the first fix,
the map shows Ireland without a location marker.

When the server places the story in the panel, the map marks it with the story's own
mark, as on the website: a dot where the book names the spot, and a circle as wide as
the doubt where it names only a street, townland, town or parish. The mark
is amber and pulses slowly while the story is spoken, and is brown and still once
heard. Nothing is written over the map: a position that is not live is drawn as a
hollow grey ring instead of a filled green dot. While it is spoken and the
map is following, the camera zooms out to keep you and the mark in view. The server
decides the mark from the story's location evidence; the app only draws it.

Each delivery also carries its **placing**: the `relation` of the place to the
traveller (here, ahead or nearby), and what the server measured at issue (distance, bearing
relative to the heading). That is a snapshot of the moment of issue, and does not move. It
is not spoken: the words are the same wherever you are, so that a story can be recorded
once. The app still reads a `lead_in` and a `side`, which the server sends empty; the spoken
direction they were for is written down in `../FINDINGS.md` (2 January 2027).

A delivery may carry a **recording** (`StoryRecording`): the address and length of a better
voice's reading of the very words sent. `RecordedSpeechEngine` fetches the whole file, then
plays it, so a weak signal cannot cut a story off. If there is none, or it has not come in 8
seconds, or will not play, the phone's own voice says the words (`SystemSpeechEngine`). One
that breaks off part way is not told over again. The file is deleted once heard.

A delivery also carries what is shown and never said (`StoryContext`): the book's author,
the place's Irish name, as on the road signs, and the website's pages of the story and of
its place, with how many more stories it has there. The card and the **Stories heard** list
show the author and the Irish name. The two links, “Read the full passage” and “17 more
stories here”, open over the app; they are on the list, and on the card only while the
journey is not running, so there is nothing more to tap while driving. All of it may be missing.

For a direction that does move, `StoryPointer` works out on every fix which way the
story's mark is from the direction of travel. A place can be pointed at only as
sharply as it is known: an exact site gives a narrow arrow, a street a wedge as wide
as its 150 m circle looks from where you are, and from inside a townland's circle
there is no direction, only “around here”. With no trustworthy course (stopped at
lights) it gives a distance alone. The story card draws it as a small dial beside
the title (`StoryDirection`): straight up is the direction of travel, and an amber
wedge as wide as that doubt points at the place, with the distance beneath. It sits
with the story, not on the map, which is north-up and kept clear. The diagnostics
page shows **Placed** and **At issue** from the server and **Pointer** live, so a
field test can check all three against the road. The boundaries are in
[`AGENTS.md`](AGENTS.md).

The map uses `flutter_map` with OpenStreetMap raster tiles, visible linked
attribution, an application User-Agent, and the package's built-in HTTP tile cache.
New map areas need connectivity. Camera following pauses while the app is
backgrounded so location updates do not fetch unseen tiles; listening continues
through the existing controller. Map widget tests use an in-memory tile provider.
See the [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/)
when changing the tile provider or distribution scope.

Read [`AGENTS.md`](AGENTS.md), and the repository's [`README.md`](../README.md) and
[`CLAUDE.md`](../CLAUDE.md), before changing the app. dark_drive's plans for it
(`docs/flutter_mvp.md`, `docs/mobile_iterations.md`, `docs/mobile_live_map.md`) stay
in `../dark_drive`.

## Local commands

Run these from `mobile/`:

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

From the repository root, launch the app in the default iPhone simulator with:

```sh
./mobile/run_simulator.sh
```

Pass another installed simulator name when needed:

```sh
./mobile/run_simulator.sh "iPhone 17"
```

In a debug build, tap the voice icon in the top-right corner to open the speech
lab. It lists installed English voices and lets you edit text, change speech rate,
speak and stop without starting a listening session.

Tap the location icon beside it to open the location lab. Start the probe to inspect
permission and service state plus every position and movement value supplied by the
device. In the iOS simulator, choose a simulated route from **Features → Location**.

Debug runs also emit one-line JSON events prefixed with `PP_RUN`. The simulator
launcher automatically replaces `tmp/mobile-simulator.log` with the current run:

```sh
./mobile/run_simulator.sh
rg 'PP_RUN' tmp/mobile-simulator.log
```

Set `MOBILE_LOG_FILE` to save the trace elsewhere.

The trace records permission and location lifecycle, each measured fix, course
normalisation, story selection, native speech callbacks, and Stop. It omits narration
text and is compiled out of release builds; coordinates appear only in this private
debug trace.

The first device target is iOS. Flutter, Xcode, CocoaPods and the matching simulator
platform are installed locally. Configure signing for the first physical-device
build. Android Studio and the Android SDK are required for the later Android pass.

## The server

How a build reaches the server is fixed when it is compiled (`RuntimeConfig`):

| Build settings | What happens |
| --- | --- |
| no `PASSING_PLACES_API_BASE_URL` | the bundled Phoenix Park fixture |
| a base URL | the Rails app at the repository root; a release build needs https |

The server is three requests (`Api::V1::JourneysController`, `HttpListeningService`):

| Request | What it does |
| --- | --- |
| `POST /api/v1/journeys` | starts the journey, or picks it up again, by the phone's random id and start time |
| `POST /api/v1/journeys/:id/observations` | one fix; the answer is a story to speak now, or why the road is quiet |
| `POST /api/v1/journeys/:id/finish` | ends it; it cannot be picked up again |

The server chooses the story (`Encounter`) and words it: where it is, no closer than its
mark (“Somewhere in Trim.”), the story's summary, and then the book's own words
with who wrote them and when. It keeps which stories a journey has told, so none is told
twice, and when it may speak again. It keeps nothing of where the phone has been, and
nobody signs in: what it tells is what the public site shows. Pauses, resumes and
playback are not sent; dark_drive's server kept them, and this one has nowhere to yet.
What the phone is told at any point, and the journeys it has been on, are on the admin
page `/admin/encounter`.

### Simulator against the local server

The iOS simulator shares the Mac's network, so it reaches the development server on
`http://localhost:3000` with no tunnel; `run_simulator.sh` points the build there
(set `PASSING_PLACES_API_BASE_URL` empty for the fixture). Place the simulator in
Ireland before pressing Start, or drive it between waypoints:

```sh
xcrun simctl location booted set 53.5456,-6.7700
xcrun simctl location booted start --speed=15 53.5300,-6.7300 53.5543,-6.7887 53.5700,-6.8200
```

### A phone

A release build goes straight from the Mac to a paired iPhone, by cable or over the same
Wi-Fi, with no TestFlight. Unlock the phone first and keep it awake; `flutter devices` gives
its id.

```sh
cd mobile
flutter run --release -d <device id> \
  --dart-define=PASSING_PLACES_API_BASE_URL=https://passingplaces.app
```

To try it against the development server instead, give the https address of a tunnel to port
3000 (ngrok, as dark_drive used).

### TestFlight

`upload_testflight.sh` builds a release against https://passingplaces.app (or the server in
`PASSING_PLACES_API_BASE_URL`) and uploads it to App Store Connect for TestFlight:

```sh
./mobile/upload_testflight.sh
```

The app's bundle id is dark_drive's: an upload replaces dark_drive's build for its testers,
which has had no server since 1 January 2027. It signs and uploads as the Apple
account signed in to Xcode; with `ASC_KEY_ID` and `ASC_ISSUER_ID` set it uses an App
Store Connect API key instead, kept outside the repository at
`~/.appstoreconnect/private_keys/AuthKey_<key id>.p8`. Each upload needs a higher build
number; it defaults to the minute in UTC.
