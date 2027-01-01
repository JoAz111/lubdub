# Architecture

Draft 5, 26 December 2026. Checked against Blood v0.0.23 and Soloist v2.1.1.

**Built so far:** the window and its logic, a pretend player, everything around Soloist, covers,
sign-in, playlists, saved albums, liked songs, followed artists, starting a song in a list, search,
the first page, artist and album pages, the large cover, the queue, hearts, the menu of a song or a
list, the settings, the sound quality, and Spotify Connect.
**Tried with a real account:** pairing, playing, covers, sign-in, the library and search.
**Not yet tried with one:** Spotify Connect, the first page, saved albums, artist and album pages, followed artists,
and hearts.
**Not built:** the media keys on Linux and Windows, and an installer.

## Goals

- Replace the official Spotify app for everyday listening on Mac, Linux and Windows.
- Look excellent and respond instantly.
- Use almost no processor time when nothing is moving.
- Find out how good Blood is for a real app.

**Not in version one:** lyrics, podcasts and an equaliser.

Only the Mac has been tried so far. Every check compiles our code for Linux and Windows too, but
nobody has linked or opened it there. Blood calls its Windows support experimental, and eight of our
ten icons have no Linux or Windows version yet.

## Overview

```
                    ┌─────────── Lubdub (one process) ───────────┐
                    │                                            │
  input ───────────▶│  UI thread:  update(state, msg) ─▶ draw    │
                    │       ▲                  │                 │
                    │  messages            commands              │
                    │       │                  ▼                 │
                    │  ┌─────────┐  ┌─────────┐  ┌───────────┐   │
                    │  │ soloist │  │ spotify │  │    art    │   │
                    │  └────┬────┘  └────┬────┘  └─────┬─────┘   │
                    └───────┼────────────┼─────────────┼─────────┘
                       WebSocket       HTTPS         HTTPS
                            ▼            ▼             ▼
                     Soloist process   Web API     Artwork CDN
                            ▼
                     System audio
```

One rule holds it together: **only the UI thread changes state.** Everything else sends it
messages. It never waits for them either: what it cannot hand over, `Outside.ask` tells it at once.

The outside is one service, `app.Outside`. The state asks it with an `Effect` and hears back with
`News`. It has two layers, `Outside.Live` and `Outside.Demo`, and the window can't tell them apart.
Threads leave what they found through a second service, `app.Mail`.

## Modules

Three packages. `core` decides and can't touch the computer, `app` holds the window and everything
outside, and `tools/check` holds both to the rules in `CONTRIBUTING.md`.

| Module | Does | Must not | Status |
|---|---|---|---|
| `core.music` | Tracks, collections, the clock format | Do any I/O | Built |
| `core.player` | What plays, and working out the position | Ask for the time itself | Built |
| `core.state` | State, messages, update logic | Touch the network, disk or window | Built |
| `core.soloist` | Turns Soloist's JSON into events, and commands into JSON | Do any I/O | Built |
| `core.sound` | What stands between you and sound, and what a key looks like | Do any I/O | Built |
| `core.account` | Who is signed in, what can go wrong, and what a client ID looks like | Do any I/O | Built |
| `core.catalog` | Turns the Web API's JSON into our values | Do any I/O | Built |
| `app.look` | Colours, sizes, type, picking a cover's colour | Know about Spotify | Built |
| `app.view` | Draws the state | Change it | First version |
| `app.demo` | Pretends to be everything outside | Use the network | Built |
| `app.link` | Installs, starts and restarts Soloist, and passes messages both ways | Know about views | Built |
| `app.wire` | The bytes of one WebSocket | Know what they mean | Built |
| `app.covers` | Downloads and decodes covers | Touch the window | Built |
| `app.line` | Which thread loads which cover next | Read or fetch anything | Built |
| `app.prints` | The covers on disk | Know who wants them | Built |
| `app.bell` | Wakes the window from another thread | Carry anything | Built |
| `app/platform/` | What differs per system: folders, downloads, credentials, the media keys | Contain app logic | Started |
| `app.Web` | A service: requests to Spotify through `curl` | Know what they mean | Built |
| `app.Vault` | A service: the two refresh tokens, in the system's own store | Hold anything else | Built, not on Windows |
| `app.signin` | One sign-in, from Spotify's page back to us | Keep the token | Built |
| `app.session` | Tokens, their renewal, turns, and breaks that Spotify wants | Know about lists | Built |
| `app.library` | Playlists, albums, liked songs, search, artists, paging, starting a song | Decide what is playing | Built |
| `app.shelf` | The lists as files, for the next start | Hold secrets | Built |

`app` is one package in five folders: `view` for what is drawn, `soloist` for the player process,
`spotify` for the account and the library, `outside` for the live and the pretended outside with
covers and wake-ups, and `platform`. Tests sit beside what they test. The folders only sort the
files. A module keeps its short name, as Blood's style guide has it.
In `core`, only the state is large enough for a folder: `state` for what there is, `update` for
presses, `pages` for going from page to page and the search, `keep` for hearts and menus, `news` for
answers, `covers` for which covers are here, and `ahead` for which are wanted.

`core` doesn't depend on Blood's `ui`, so its logic can be tested without a window.

## Who owns the truth

| Fact | Owner |
|---|---|
| Song, position, volume, shuffle, repeat, queue, quality | Soloist, while this computer plays |
| The same, while another device plays | Web API |
| Playlists, Liked Songs, albums, artists, search, what was played | Web API, shown from cache first |
| Current page, selection, scroll position | `core.state` |

Clicks update the screen immediately, then Soloist's next event confirms or corrects it.
Soloist's `command_result` usually means "sent", not "done", so it never counts as
confirmation. If nothing confirms the change within 1.5 seconds, ask for `get_state` once and
show the answer. An error leads to that question only after a press. Otherwise a signed-out
Soloist, which answers `get_state` with an error, would be asked forever.

**Playback position:** Soloist sends a position, a timestamp and a speed. Work out the
current position from those. Don't poll for it.

## Background work

Workers put messages on a `std.sync.Channel` and ring `app.bell`, which calls Blood's thread-safe
`post_event`. The window wakes and drains the channel, on every system. The other way,
a `std.sys.Waker` wakes the thread that waits for Soloist. Nobody looks at a clock to find out
whether something happened.

The library has three threads: account, lists, and presses. A press never waits for a long list, and
opening another list ends the loading of the last one.

- Wake once per batch of messages, not once per message.
- No repeating timers when idle. The seek bar only ticks while music plays and it's visible.
- Every page load carries a number, so late answers for a page you left are dropped.
- Dragging the seek bar sends one seek, on release. Dragging the volume keeps only the newest
  value that hasn't been sent.

## Starting a song

| Action | Route |
|---|---|
| Pause, skip, seek, volume, shuffle, repeat, add to queue | Soloist |
| Play a whole album or playlist | Soloist `play` with its URI |
| Play one song **within** an album or playlist | Web API, with `context_uri` and `offset` |
| Play from Liked Songs | Web API, with a list of song URIs |

Soloist's `play` takes one URI and no starting point, so clicking a row in a playlist has to
go through the Web API. That call needs Soloist's Connect device ID, found once by its name in the
account's device list, and looked up again when Spotify no longer knows it. Two computers that both
run Lubdub have the same name, and the first one listed gets the song.

The Web API can start the liked songs only from the top, never at a certain song. So it gets up to
100 songs from the pressed one on, and `core/state/run.blood` remembers the whole list. Once those
songs are used up, the next ones go into Soloist's queue, five at a time, until the list ends. Three
things follow from that:

- **Shuffle:** Lubdub picks the songs from the whole list, and Spotify only orders the first 100.
- **Repeat:** the list starts again after its last song, which Spotify alone would do after 100.
- **The queue:** what the listener adds late in the list waits for up to five liked songs.

It works only while Lubdub runs, and stops as soon as an album, a playlist or an artist plays.

## Playing on another device

Soloist is a Spotify Connect device itself, but it knows only what it plays. So everything about the
others goes through the Web API (`app/spotify/connect.blood`), with the first sign-in.
`core/state/connect.blood` holds the rules:

- While another device plays, `State.player` is about that one, and what Soloist says about itself
  is ignored, until it says that it is the active device again.
- Every button goes to that device as one request. A drag of the volume is one too, sent once the
  hand rests for 0.25 seconds. A device without a volume for others has no slider.
- The Web API tells nothing by itself. We ask 1.5 seconds after a press, at the end of a song, and
  every 60 seconds between them, which makes about 70 questions in an hour. While nothing plays, we
  ask ten times at most, and then wait for a press.
- Answers may be from before a move. For 8 seconds after one, they do not move the song back.
- When Soloist is no longer the active device, we ask once who is. One that is silent leaves the
  buttons to this computer.
- There is no fade on another device: each step would be a request.

## New music, and Spotify's own playlists

The Web API no longer has a list of new albums, and never lists Discover Weekly or the like. So
`app/spotify/fresh.blood` finds them another way.

- **New from your artists:** the last albums and singles of up to 24 artists, those played most and
  those followed, as far as they are from the last 90 days. **Just released** is a search with
  `tag:new`, which finds albums of the last two weeks by anyone.
- Spotify counts requests and stops us for hours after too many. Asking for all artists at once did
  that. So a round asks for 4 artists, there is one round an hour, and each artist has a turn every
  three days. A test counts the requests of three days.
- **Spotify's own playlists:** Spotify gives their name and cover to whoever knows the address, but
  not their songs. The last songs played, on any device, say which list they came from. A list that
  is not in the library is looked up once, and remembered in `lists/met.json`. A link pasted into
  the search opens its list too. Soloist can play them all.
- **Made for you, and your top mixes** (`app/spotify/mixes.blood`) are the two rows of playlists on
  Spotify's own first page. Only the server of Spotify's own apps has them. It takes a sign-in in
  the name of Spotify's desktop app, and turns down any request that names another program. So this
  is unofficial, off until the listener turns it on, and nothing else depends on it: it has its own
  session, its own entry in the keychain and its own file, `lists/mixes.json`.
- The two rows are asked for together, at most once in two hours, and half an hour after an error.
  The file says when, so a restart changes nothing. Whatever comes back, the saved rows stay.
- The same server also has the songs of Spotify's own playlists, and of any other that the Web API
  refuses. They are asked for when such a list is opened, 100 at a time. The last 30 lists are saved
  in `lists/opened.json` for two hours. Without the second sign-in, the page says that Spotify did
  not send the songs, and the list can still be played.
- **Browse** (`app/spotify/browse.blood`) is Spotify's whole catalogue, from that server too. The
  Web API no longer has any of it. An empty search shows the topics, such as Jazz. A topic has a page
  of rows, and a row opens in full: playlists, albums, artists or more topics. Podcasts and books are
  left out.
- The topics cost one request in three days, and are saved in `lists/topics.json`. A page costs one,
  and a row one for each 100 things, when the listener asks for more. The last 20 pages are kept
  until Lubdub quits, and asked for again after two hours, since some have a part for each listener.
- A row may have a thousand covers, so only the lines near the eye are described.

## Settings

There are few on purpose (`core/settings.blood`), in one file beside the lists. `app.link` reads it
at the start, since Soloist takes most of them only when it starts. So a choice about its sound or
its space starts it again, which stops the music. The page says so.

**Fade** has no switch in Soloist. `core/state/fade.blood` moves its volume in small steps for 0.3
seconds, before a pause and after it. Meanwhile, Soloist tells of volumes that nobody chose, so they
are not shown. Lubdub gives the volume back before it quits. It would stay low only if Lubdub
crashed in just that moment. Between two songs nothing fades: Soloist plays one at a time.

## Media keys and the system's panel

A Mac shows what plays in the menu bar, and sends the media keys to the app that last said that it
plays. `core.state.tell` compares what the system was told with what is true, and sends
`Effect.Show` only when they differ: another song, a pause, or a jump of more than a second. The
system moves its clock by itself. `app.panel` carries it out.

Presses come from a thread of the system, in a callback that may only hold plain numbers. It writes
the key to a pair of sockets and wakes the window, which reads it as `News.Key`. Nothing waits on
either side.

On a Mac, the red button and Cmd+W hide Lubdub, and the music goes on. A press on its icon in the Dock
brings it back, and Cmd+Q ends it. Blood can hide a window too, but it cannot tell the red button
from Cmd+Q yet, and does not show the window again. So `app.panel` gives the button the action of
Cmd+H, and macOS does the rest. In the settings, the button can end Lubdub instead. On Linux and Windows, closing the window ends Lubdub.

A double click at the top of the window makes it as large as the screen, or as it was. On a Mac our
picture reaches up to the window buttons, so the system's title bar does not hear that click. The
view tells it from a click on a button, and `app.panel` then does what the listener chose in the
System Settings: zoom, minimize or nothing. Each move of the pointer now asks the window too, which
takes under a hundredth of a frame.

Linux has MPRIS over D-Bus and Windows has System Media Transport Controls for the same purpose.
Both fit behind the same service, `app.panel.Panel`, and are not built.

## Search

- Search 250 ms after the last letter, or at once on Enter. Not every letter is a request.
- Every search has a number, like a page, so an answer to an older one is dropped.
- Spotify sends at most ten of each kind, and no longer says what an artist is best known for. An
  artist's songs come from a search for their name.
- Spotify keeps the songs of its own playlists to itself. The page says so, and can still play them.

## Pages and links

A song carries the names and addresses of its album and its artists (`core.music.Link`), so every
name on the screen opens. The page shows at once what the link knew, and `News.About` fills in the
rest. A name without an address is only text.

- **Home:** the last 50 songs played, as the lists or albums they came from, and the favourite
  artists and songs of 4 weeks, 6 months or a year. It is asked for again after two minutes.
- **Artist:** their songs, and up to 50 albums, 30 singles, 10 compilations and 10 albums that they
  appear on. Spotify sends ten at a time, so the first ten of each come first.
- **Album:** its year, its label, and ten others by the same artist.

The last 20 of these pages and searches stay in memory. Spotify has no recommendations, charts or
top songs of an artist for apps like this one.

A sign-in asks for everything that is planned, also for likes, follows and playlists, so that nobody
has to sign in again for those. Whoever signed in before that is asked once more, on Home.

## Hearts

A heart likes a song, saves an album or follows an artist. All three are one request to Spotify,
`/me/library`, with one address at a time.

- **Knowing what is kept:** nobody asks Spotify song by song. The addresses of all liked songs come
  with the library at the start, from the saved file first. When nothing changed, that costs one
  request. Albums and artists count as kept when they are in the library.
- **Not knowing:** then there is no heart, and not an empty one. That is so until the first answer,
  when we may not ask for the followed artists, and past 500 albums, 500 artists or 20 000 songs.
- **A press** shows at once and waits in `State.pledges` until Spotify agrees or refuses. A library
  that comes in meanwhile is older than the press, so the press is put on top of it. A refusal takes
  the heart back, unless it was pressed again since.
- **The saved lists** change only under the lock of `app.library.Changes`, which remembers what was
  kept or dropped. A list that was asked for before such a change gets it on top. Liked songs whose
  pages may have moved on the way are not saved, so the next start asks for all of them again.
- **Followed artists** come last. When they fail, the playlists, albums and songs still come, and
  the artists of the last time stay.

Spotify can hold the same recording under two addresses. The heart knows only the one that was liked.

## The menu of a song or a list

The button with three dots opens it, and so does a press on a song that comes next: Soloist can only
go on by one song, not jump to it. It can keep, add to the queue, open the album or an artist, and
copy the link.

Its lines and what it is about are fixed when it opens. The next song may start meanwhile, and no
line moves away under the pointer. The window looks up where the button is before every frame, and
the menu closes when the button is gone, was scrolled out of the page or belongs to another song. The
arrow keys and Tab go from line to line, Enter picks one, and Escape closes it. In a list, the button
and an empty heart show only under the pointer, and the keyboard cannot reach them there.

## The page of the song that plays

The cover is as large as the window allows, up to 640 points. Spotify has none with more than 640
pixels, so a screen with two pixels per point stretches it above 320 points. Beside it are the ten
songs that Soloist says come next, and the list they are from.

## Sound quality

Soloist says which quality it plays, and the bar shows it. It has no command to choose one, so there
is no setting for it.

## Soloist

- Lubdub downloads it from Spotify on the user's computer. Never commit or redistribute it.
  On a Mac it must carry Spotify's signature. Elsewhere we rely on the encrypted download.
- Run as a child process with a private data folder and `--ws 127.0.0.1:0`. Read the chosen
  port from `ws.port`.
- The user pastes their key once. Lubdub hands it to `soloist setup-api-key` through standard input,
  keeps no copy, and never prints it.
- Restart after a crash with increasing delays, and stop after five in a row.
- Builds last 90 days. Exit code 10 means that this one has expired, so download a new one, once.
- Soloist ends with Lubdub, even when Lubdub is killed: a small shell script on Mac and Linux, and
  the system itself on Windows.
- One Lubdub at a time holds a lock on the player.
- On a Mac, Soloist can be found only if the app that started Lubdub may use the local network. macOS
  gives no error, so the pairing page says it. A packaged Lubdub will ask for itself.

**Known risk:** the WebSocket has no password and doesn't check where connections come from.
Other programs on the computer, and possibly web pages, could control playback if they find the
port. A random port reduces this but doesn't remove it.

## Sign-in and secrets

- Authorization Code with PKCE, in the default browser, returning to a temporary listener on
  `127.0.0.1`. Check `state`, accept one request, then close it.
- Refresh token in the system's credential store. On the Mac that is
  Keychain, through Apple's `security`: an unsigned app would have to ask for the Mac's password
  after every new version. On Linux it is `secret-tool`. On Windows nothing is kept yet, so you sign
  in at every start. The access token stays in memory.
- All HTTPS goes through the system's own `curl`. Blood's TLS and cryptography are unaudited. A token
  must reach it through standard input, because other programs can read a command's arguments.
- Never log tokens, keys or full authorisation URLs.

## Cache

- One JSON file for each list, in the private data folder. All of it can be downloaded again, so a
  file that can't be read counts as missing. Signing out deletes them.
- Show the saved list at once, then ask Spotify. A playlist with the same `snapshot_id` is not asked
  for at all. Liked songs have none, so their length and the addresses on their first page are
  compared.
- Spotify counts requests and does not say how many are too many. Every request goes through
  `app.session.call`, which holds the rules, so nobody can forget them:
  - **Saved answers** (`app/spotify/answers.blood`): what we know is not asked again, not even after
    a restart. An album lasts 30 days, an artist two, favourites and searches one, and what was
    played last five minutes. During a break, an older answer is shown.
  - **Turns** (Blood's `ratelimit`): 20 requests at once, and then one every two seconds. Long lists
    and new music leave ten of them for the listener.
  - **The strict Spotify** (`app.Web.Strict` in the tests) stands before the pretended one in every
    test of the library. It stops whoever asks too much, as the real one does, and has bad moods:
    offline, errors, answers that are cut off, breaks and used-up quotas. `ReachTracker` sees to it
    that each of them was met.
  - **The test** `busy days stay far below what Spotify allows` plays whole days of random use
    with the real state and library, and counts what they ask. Look there before adding a request.
- The library is asked for again at a start only when ten minutes have passed.
- On HTTP 429, wait up to 5 seconds, or stop asking until `Retry-After` is over and say so. A
  used-up quota (`QUOTA_EXCEEDED`) stops only requests of the same kind, such as `artists`. Breaks
  are saved in `breaks.json`, so that a restart does not ask too early.
- An album never changes, so the songs of a saved one are fetched once.
- Soloist keeps its own cache of the music, of at most 1 GB.
- Covers are on disk too, see [Artwork](#artwork).

## Artwork

Blood's window holds 256 images and refuses more, on every system. So a cover only has a place in it
while it is near, and `core.state.look` decides which those are, in three rings:

| Ring | Where | What it gets |
|---|---|---|
| In sight | On the screen, and the song that plays | A place, before all others |
| Near | Two screens ahead of the scroll, one behind it | A place, while there are any of the 240 |
| Ahead | Six screens ahead, at most 96 covers | Only the disk, once nothing else is left to do |

- **The window says what it sees.** It draws, and then looks up where each cover ended up. Whatever
  is wanted goes out as one `Order`, which takes the place of the last one. So a fast scroll leaves
  no long line, and while the page flies past, only covers from the disk come.
- **Two readers and two fetchers** take their work from `app.line`. A fetcher gets up to 16 covers
  with one `curl`, which share their connections.
- **On disk** (`app.prints`) covers stay for 30 days, up to 100 MB, and the least recently used go
  first. Signing out deletes them. Each file ends in a checksum, since a power cut can leave a torn
  one. That is cheaper than waiting for the disk each time.
- **A cover that did not come** is tried again after 2, 4, 8 and 16 seconds, and then when it comes
  back into sight. One that Spotify does not have is asked for once.
- **Sizes:** 108 pixels for a row, 300 for a card, 400 for the head of a page and 640 for the page
  of the song that plays. Of the largest, which take 1.6 MB each, 4 are kept. While one is on its
  way, a smaller one of the same picture stands in.
- **The background colour** is picked from the cover and darkened until white text has a contrast of
  at least 4.5.

Spotify's design rules forbid cropping, blurring, animating or covering artwork. The glow
uses the picked colours only. Corners are 4 or 8 points.

## Targets

The demo numbers come from one 20-second run on the 13-inch M1 MacBook Pro, with a small invented
library and without Soloist. They are a starting point, not a result.

| | Target | Demo |
|---|---|---|
| Processor, paused and idle | Under 1% of one core | 0.0% while waiting to be paired |
| Processor, playing | Under 1% of one core | About 0.45% |
| Memory with a large library open | Under 200 MB | 76 MB, small library |
| Scrolling | 120 frames a second (8.3 ms each) | Not measured |
| Click to visible response | Next frame | Not measured |
| Open to usable window, with cache | Under half a second | Not measured |

## Testing

Blood lets tests swap out services, which suits this app:

- Presses and answers drawn at random, 40 at a time, must always leave a sound state
  (`State.is_sound`). This has found three bugs so far.
- Replay recorded Soloist events through `core.state` and check the state.
- A fake Web API covers paging, 401, 429 and out-of-order answers.
- Views run without a window using `ui.Scene` and `ui.FakeShell`.
- `ui.lint_layout` and `ui.lint_contrast` look at every page in three sizes for parts that overlap or
  are cut off, targets too small to hit, and text too faint to read.
- `app/view/cost_tests.blood` is the alarm for slow frames. It counts steps, memory requests and
  copies with `@budget`, so it says the same on a busy machine, and holds a library of ten thousand
  to the limits of one of a hundred. It does not see the graphics processor, nor how long a step
  takes.
- `--shot FILE` saves a picture without a window. `--open`, `--find`, `--now` and `--menu` say of
  what, and `--width` and `--height` how large.
- Recorded data must have account details removed before it is committed.

## Decisions

| # | Decision | Status |
|---|---|---|
| 1 | Soloist plays the audio | Agreed |
| 2 | Pin Blood v0.0.23 | Done |
| 3 | HTTPS through the system's own `curl`, not Blood's TLS | Done for covers and Soloist |
| 4 | Interface in Blood's `ui`, not Rune | Chosen, works in the demo |
| 5 | One JSON file for each saved list, not `bsqlite` | Done |
| 6 | The name is Lubdub, the sound of a heartbeat | Agreed |
| 7 | Our own app, not a fork | Chosen |
| 8 | The outside is a Blood service with `Demo` and `Live` layers | Done |

### Decision 4: Blood `ui`, not Rune

Blood `ui` draws the window we want, and [Systol](https://github.com/AzaWoodyy/systol) shows
that it can carry a full Spotify player. Rune would mean Rust, or two pre-release projects
joined by hand-written C.

What it costs: `ui` has no right-click menus, so song actions have a visible button, see
[the menu](#the-menu-of-a-song-or-a-list). Media keys are ours too, see `app.panel`.

### Decision 3: `curl`

It is audited, kept up to date by the system, and the same on all three. The price is a new process
for each request. One for each cover was too slow, so one `curl` now fetches up to 16 of them.

### Decision 7: our own app, not a fork

| | Systole | Systol |
|---|---|---|
| Interface | Apple's AppKit, through untyped calls | Blood's `ui`, properly typed |
| Checked here | About two thirds read, not built | 147 tests pass, builds, demo runs |
| Knows what plays by | Soloist's WebSocket | Asking the Web API every 5 to 60 seconds |
| Use to us | How it handles Soloist's odd cases | Structure, sign-in, media keys, small parts |

Systol is the better base, but we want a different look and live updates from Soloist. Both are
MIT, so code can be reused with its notice in `NOTICE.md`.

## What Blood already has

Looked at on 26 December 2026, in v0.0.23.

| Part of Blood | For us |
|---|---|
| `ui.lint_layout`, `ui.lint_contrast` | Used in the tests |
| `image.resample` | Used for covers |
| `ui.tokens.meets_aa` | Used to darken a cover's color |
| `View.vp` | Used instead of `View.width`, which builds the whole window again on every resize |
| `ratelimit` | Used to spread what we ask Spotify |
| `cache` | No: it lives in memory, and our answers have to outlast a restart |
| `fuzzy` | Next: search your own library while you type, without asking Spotify |
| `objc` | Used for the media keys and the panel on the Mac, without any C |
| `ui.kit` tooltips | Next: names for the buttons |
| `ui.kit.menu_with` | No: it opens along an edge of what holds it, and ours stands beside a button that scrolls |
| `ui.web` | Later: the demo in a browser |
| `post_event` | Wakes the window from a thread, shared the way that Blood's own terminal does it |
| `cache` | No: a cover that is still loading must not be thrown out, and `Lru` cannot be told so |
| `ui.desktop` credentials | No: macOS would ask for the password after every new version of an unsigned app |
| `ui.kit.slider` | No: it cannot tell a drag that was let go from one that was called off |
| `http.tls` | No: Blood's TLS is not audited |

## Linux and Windows

The Mac comes first. The other two stay possible: code for one system lives in `app/platform/`, and
every check compiles the app for all three. Whoever wants to finish one of them needs:

| | Linux | Windows | Where |
|---|---|---|---|
| Link it and open it once | To do | To do | `blood build` on that system |
| Icons | 8 of 10 missing | 8 of 10 missing | `symbol` in `app/view/parts.blood` |
| Media keys and the system's panel | MPRIS, to do | System Media Transport Controls, to do | `app/platform/panel.blood` |
| Stay signed in | Written, never run | To do | `app/platform/vault.blood` |

## Milestones

**0. The shell.** Done. A window with invented music that can be clicked, tested and restyled
without an account.

**1. Real sound.** Points 1 to 3 are done. Point 4 moves to milestone 3, and nobody has timed the hour yet.
The window shows and controls what Soloist plays. It passes when:

1. Soloist starts, pairs and plays.
2. The window shows song changes and can pause.
3. A background message wakes an idle window.
4. A media key works.
5. It plays for an hour without crashing or steadily growing in memory.

**2. Your library.** Done. Sign-in, playlists, Liked Songs, real covers, and starting a song inside a
playlist.

**3. Everyday use.** Search, the media keys on the Mac, covers on disk and `Lubdub.app`, which
`tools/bundle` makes, are done. Then the queue, and an app to download: that one needs a signature
from Apple's developer program.
