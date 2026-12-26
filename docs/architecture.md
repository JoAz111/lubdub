# Architecture

Draft 1, 26 December 2026. Based on documentation and source code. Nothing here has been
built or run yet. Checked against Blood v0.0.23 and Soloist v2.1.0.

## Goals

- Replace the official Spotify app for everyday listening on one Apple Silicon Mac.
- Look excellent and respond instantly.
- Use almost no processor time when nothing is moving.
- Find out how good Blood is for a real app.

**Not in version one:** lyrics, podcasts, equaliser, Spotify's Home recommendations,
Windows and Linux.

## Overview

```
                    ┌──────────── Vein (one process) ────────────┐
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
                       Mac audio
```

One rule holds it together: **only the UI thread changes state.** Everything else sends it
messages.

## Modules

| Module | Does | Must not |
|---|---|---|
| `core` | State, messages, update logic, playback clock | Touch the network, disk or window |
| `soloist` | Starts and watches Soloist, speaks its WebSocket protocol | Know about views |
| `spotify` | Sign-in, Web API requests, paging, rate limits | Decide what is playing |
| `store` | Local cache of library data and artwork | Hold secrets |
| `art` | Downloads and decodes covers, picks their colours | Upload to the GPU |
| `mac` | Small native bridge: URLSession, media keys, Now Playing | Contain app logic |
| `design` | Colours, type, spacing, motion, shared controls | Know about Spotify |
| `app` | Window, views, wiring | Contain protocol details |

`core` has no dependency on Blood's `ui`, so its logic can be tested without a window.

## Who owns the truth

| Fact | Owner |
|---|---|
| Song, position, volume, shuffle, repeat, queue, quality | Soloist |
| Playlists, Liked Songs, albums, search | Web API, shown from cache first |
| Current page, selection, scroll position | `core` |

Clicks update the screen immediately, then Soloist's next event confirms or corrects it.
Soloist's `command_result` usually means "sent", not "done", so it never counts as
confirmation. If nothing confirms the change, ask for `get_state` and show the answer.

**Playback position:** Soloist sends a position, a timestamp and a speed. Work out the
current position from those. Don't poll for it.

## Background work

Workers put messages on a `std.sync.Channel`, then write one byte to a pipe. The window
watches the pipe with `Shell.fd`, wakes, and drains the channel. This needs
`ui.app.Runner`, because the simpler `ui.app.run` doesn't expose `Shell.fd`.

- Wake once per batch of messages, not once per message.
- No repeating timers when idle. The seek bar only ticks while music plays and it's visible.
- Every page load carries a number, so late answers for a page you left are dropped.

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
- The user saves their key with `soloist setup-api-key`. Vein never sees it.
- Restart after a crash with increasing delays. Exit code 10 means the build has expired,
  so show an update screen instead of restarting.
- Builds last 90 days. Warn at 14 days left.

**Known risk:** the WebSocket has no password and doesn't check where connections come from.
Other programs on this Mac, and possibly web pages, could control playback if they find the
port. A random port reduces this but doesn't remove it.

## Sign-in and secrets

- Authorization Code with PKCE, in the default browser, returning to a temporary listener on
  `127.0.0.1`. Check `state`, accept one request, then close it.
- Refresh token in Keychain through `ui.desktop`'s `CredentialHost`. Access token in memory.
- All HTTPS goes through macOS `URLSession`. Blood's TLS and cryptography are unaudited.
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
4. Pick a background and accent colour, darkened until text is readable.

Spotify's design rules forbid cropping, blurring, animating or covering artwork. The glow
uses the picked colours only. Corners are 4 or 8 points.

## Targets

These are goals to measure against, not results.

| | Target |
|---|---|
| Processor, paused and idle | Under 1% of one core |
| Memory with a large library open | Under 200 MB |
| Scrolling | 120 frames a second (8.3 ms each) |
| Click to visible response | Next frame |
| Open to usable window, with cache | Under half a second |

## Testing

Blood lets tests swap out services, which suits this app:

- Replay recorded Soloist events through `core` and check the state.
- A fake Web API covers paging, 401, 429 and out-of-order answers.
- Views run without a window using `ui.Scene` and `ui.FakeShell`.
- Recorded data must have account details removed before it is committed.

## Decisions

| # | Decision | Status |
|---|---|---|
| 1 | Soloist plays the audio | Agreed |
| 2 | Pin Blood v0.0.23 | Proposed |
| 3 | HTTPS through macOS, not Blood | Proposed |
| 4 | Interface in Blood's `ui`, with Rune as the fallback | **Open** |
| 5 | `bsqlite` for the cache | Proposed |
| 6 | Name | **Open** |

### Decision 4: Blood `ui` or Rune

[Rune](https://github.com/anomalyco/rune) is Anomaly's native interface framework. It is
written in Rust, is also pre-release, and has no Blood bindings that we found.

| | Blood `ui` | Rust and Rune | Blood core with Rune interface |
|---|---|---|---|
| Tests Blood properly | Yes | No | Partly |
| Languages | One, plus a native bridge | One | Two, joined through C |
| Right-click menus | No | Yes | Yes |
| Media keys | We write it | Built in | Built in |
| Mac glass sidebar | Limited `frost` effect | Built in | Built in |
| Reuse from the Spotifast fork | Ideas only | Soloist and Web API code | Little |

**Proposal:** Blood `ui`. Trying Blood is half the point, and the first milestone is cheap to
throw away. Switch to Rust and Rune if that milestone fails. Avoid the mix: two pre-release
projects joined by hand-written C bindings is the most work and the hardest to debug.

## Milestone 1: prove it

A plain window that shows the current song. It passes when:

1. Soloist starts, pairs and plays.
2. The window shows song changes and can pause.
3. A background message wakes an idle window.
4. One signed-in Web API request works through `URLSession`.
5. A media key works.
6. It plays for an hour without crashing or steadily growing in memory.

If 1 fails, the whole plan stops. If any of 2 to 6 needs changes to Blood itself, move to Rune.
