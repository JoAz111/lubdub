# Architecture

Draft 3, 26 December 2026. Checked against Blood v0.0.23 and Soloist v2.1.0.

**Built so far:** the state and its logic, Soloist's message format, a pretend player and the
first window.
**Not built:** anything that touches the network, your account or real sound.

## Goals

- Replace the official Spotify app for everyday listening on Mac, Linux and Windows.
- Look excellent and respond instantly.
- Use almost no processor time when nothing is moving.
- Find out how good Blood is for a real app.

**Not in version one:** lyrics, podcasts, equaliser and Spotify's Home recommendations.

Only the Mac has been tried so far. Blood calls its Windows support experimental, and eight of our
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
messages.

The outside sits behind two types. The state asks with an `Effect` and hears back with `News`.
The demo and the real services answer the same ones, so the window can't tell them apart.

## Modules

Three packages. `core` decides and can't touch the computer, `app` holds the window and everything
outside, and `tools/check` holds both to the rules in `CONTRIBUTING.md`.

| Module | Does | Must not | Status |
|---|---|---|---|
| `core.music` | Tracks, collections, the clock format | Do any I/O | Built |
| `core.player` | What plays, and working out the position | Ask for the time itself | Built |
| `core.state` | State, messages, update logic | Touch the network, disk or window | Built |
| `core.soloist` | Turns Soloist's JSON into events, and commands into JSON | Do any I/O | Built, not connected |
| `app.look` | Colours, sizes, type, picking a cover's colour | Know about Spotify | Built |
| `app.view` | Draws the state | Change it | First version |
| `app.demo` | Pretends to be everything outside | Use the network | Built |
| `app.link` | Starts and watches Soloist, holds the WebSocket | Know about views | Next |
| `app/platform/` | All code for one system: media keys, Now Playing, HTTPS, credentials | Contain app logic | Next |
| `app.spotify` | Sign-in, Web API requests, paging, rate limits | Decide what is playing | Later |
| `app.store` | Local cache of library data and artwork | Hold secrets | Later |

`core` doesn't depend on Blood's `ui`, so its logic can be tested without a window.

## Who owns the truth

| Fact | Owner |
|---|---|
| Song, position, volume, shuffle, repeat, queue, quality | Soloist |
| Playlists, Liked Songs, albums, search | Web API, shown from cache first |
| Current page, selection, scroll position | `core.state` |

Clicks update the screen immediately, then Soloist's next event confirms or corrects it.
Soloist's `command_result` usually means "sent", not "done", so it never counts as
confirmation. If nothing confirms the change within 1.5 seconds, ask for `get_state` once and
show the answer. An error leads to that question only after a press. Otherwise a signed-out
Soloist, which answers `get_state` with an error, would be asked forever.

**Playback position:** Soloist sends a position, a timestamp and a speed. Work out the
current position from those. Don't poll for it.

## Background work

Workers put messages on a `std.sync.Channel`, then write one byte to a pipe. The window
watches the pipe with `Shell.fd`, wakes, and drains the channel. This needs
`ui.app.Runner`, because the simpler `ui.app.run` doesn't expose `Shell.fd`.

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
go through the Web API. That call needs Soloist's Connect device ID, found by matching a
unique device name in the account's device list. Send `activate` first.

## Soloist

- Downloaded from Spotify by the user. Never commit or redistribute it.
- Run as a child process with a private data folder and `--ws 127.0.0.1:0`. Read the chosen
  port from `ws.port`.
- The user saves their key with `soloist setup-api-key`. Lubdub never sees it.
- Restart after a crash with increasing delays. Exit code 10 means the build has expired,
  so show an update screen instead of restarting.
- Builds last 90 days. Warn at 14 days left.

**Known risk:** the WebSocket has no password and doesn't check where connections come from.
Other programs on the computer, and possibly web pages, could control playback if they find the
port. A random port reduces this but doesn't remove it.

## Sign-in and secrets

- Authorization Code with PKCE, in the default browser, returning to a temporary listener on
  `127.0.0.1`. Check `state`, accept one request, then close it.
- Refresh token in the system's credential store. On the Mac that is Keychain, through `ui.desktop`'s `CredentialHost`. Access token in memory.
- All HTTPS goes through the system's own library, such as macOS `URLSession`. Blood's TLS and cryptography are unaudited.
- Never log tokens, keys or full authorisation URLs.

## Cache

- SQLite through Blood's `bsqlite`. Everything in it can be downloaded again, so if it breaks,
  delete it and start over.
- Show cached data at once, then refresh. Keep whole Liked Songs lists, not just one page.
- Artwork is kept on disk up to a fixed size, oldest removed first.
- On HTTP 429, wait as long as `Retry-After` says. Merge identical requests.

## Artwork

1. Look in GPU images, then disk, then download.
2. Decode and resize to the size on screen, off the UI thread.
3. Upload a few per frame on the UI thread, and release those long out of view.
4. Pick a background colour and darken it until white text has a contrast of at least 4.5.

Spotify's design rules forbid cropping, blurring, animating or covering artwork. The glow
uses the picked colours only. Corners are 4 or 8 points.

## Targets

The demo numbers come from one 20-second run on the 13-inch M1 MacBook Pro, with a small invented
library and without Soloist. They are a starting point, not a result.

| | Target | Demo |
|---|---|---|
| Processor, paused and idle | Under 1% of one core | Not measured |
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
- Recorded data must have account details removed before it is committed.

## Decisions

| # | Decision | Status |
|---|---|---|
| 1 | Soloist plays the audio | Agreed |
| 2 | Pin Blood v0.0.23 | Done |
| 3 | HTTPS through each system's own library, not Blood's | Proposed |
| 4 | Interface in Blood's `ui`, not Rune | Chosen, works in the demo |
| 5 | `bsqlite` for the cache | Proposed |
| 6 | The name is Lubdub, the sound of a heartbeat | Agreed |
| 7 | Our own app, not a fork | Chosen |
| 8 | The outside becomes Blood services with `Demo` and `Live` layers | Proposed |

### Decision 4: Blood `ui`, not Rune

Blood `ui` draws the window we want, and [Systol](https://github.com/AzaWoodyy/systol) shows
that it can carry a full Spotify player. Rune would mean Rust, or two pre-release projects
joined by hand-written C.

What it costs: `ui` has no right-click menus, so song actions need a visible button. Media keys
need our own native code.

### Decision 8: the outside as services

`work` in `app/main.blood` hands each `Effect` to the demo by name. Blood has a better fit: a
`service` for Soloist and one for the library, each with a `Demo` and a `Live` layer. `main` picks
the layers once, tests bring their own, and the compiler lists what every function can reach.
`core` stays as it is, since it only describes effects.

### Decision 7: our own app, not a fork

| | Systole | Systol |
|---|---|---|
| Interface | Apple's AppKit, through untyped calls | Blood's `ui`, properly typed |
| Checked here | About two thirds read, not built | 147 tests pass, builds, demo runs |
| Knows what plays by | Soloist's WebSocket | Asking the Web API every 5 to 60 seconds |
| Use to us | How it handles Soloist's odd cases | Structure, sign-in, media keys, small parts |

Systol is the better base, but we want a different look and live updates from Soloist. Both are
MIT, so code can be reused with its notice in `NOTICE.md`.

## Milestones

**0. The shell.** Done. A window with invented music that can be clicked, tested and restyled
without an account.

**1. Real sound.** The window shows and controls what Soloist plays. It passes when:

1. Soloist starts, pairs and plays.
2. The window shows song changes and can pause.
3. A background message wakes an idle window.
4. A media key works.
5. It plays for an hour without crashing or steadily growing in memory.

**2. Your library.** Sign-in, playlists, Liked Songs, real covers, and starting a song inside a
playlist. Before this is done, long lists must describe only the rows on screen. Today every row
is drawn.

**3. Everyday use.** Search, the queue, the cache, an app icon and an installer.
