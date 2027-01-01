<p align="center">
  <img src="assets/icon/linux/256.png" width="128" alt="Lubdub's icon: five green bars in the shape of a heart">
</p>

<h1 align="center">Lubdub</h1>

<p align="center">
  A small, fast, native Spotify player.<br>
  Named after the sound of a heartbeat.
</p>

<p align="center">
  <a href="#get-started">Get started</a> ·
  <a href="#keys">Keys</a> ·
  <a href="docs/architecture.md">How it works</a> ·
  <a href="CONTRIBUTING.md">Contribute</a>
</p>

![Lubdub's first page, with playlists on the left and favourites in the middle](docs/images/home.jpg)

<p align="center"><sub>The invented library of the demo.</sub></p>

Lubdub is a real desktop app and not a website in a window. It is written in
[Blood](https://github.com/anomalyco/blood), and
[Spotify Soloist](https://developer.spotify.com/documentation/soloist) plays the sound, up to
lossless.

> [!NOTE]
> Lubdub is young and changes every day. It has only run on a Mac so far. The code compiles for
> Linux and Windows, but nobody has tried it there yet.

## What it does

- **Your library:** playlists, albums, liked songs and the artists you follow
- **Home:** what you played last and play most, what is new, and the mixes that Spotify makes for you
- **Search:** songs, artists, albums and playlists, and with the mixes turned on, all of Spotify by genre
  and mood
- **Hearts:** like a song, save an album, follow an artist
- **Spotify Connect:** play on your phone, a speaker or a TV, and control it from here
- **On a Mac:** the media keys, and the player in the menu bar

Not there yet: editing playlists and the queue, lyrics, podcasts, and an installer.

## Get started

You need Spotify Premium and your own
[Soloist key](https://developer.spotify.com/dashboard/soloist).

1. [Install Blood](https://github.com/anomalyco/blood#get-started), version 0.0.23.
2. Get Lubdub and start it:

   ```sh
   git clone https://github.com/JoAz111/lubdub.git
   cd lubdub
   blood pkg fetch
   blood run --release app.main
   ```

   On a Mac, `blood run bundle.main -- --to /Applications` makes an app with an icon instead, which
   starts like any other. With Xcode installed, the icon is the one with the glass.

3. Paste your Soloist key when Lubdub asks for it. Then pick “Lubdub” once in the list of devices
   in Spotify's own app.
4. To see your library, make your own free
   [Spotify app](https://developer.spotify.com/dashboard). Lubdub shows you how.

**Want your daily mixes and Discover Weekly on Home?** Turn them on in the settings. Spotify offers
no official way to get these playlists, so Lubdub asks the server that Spotify's own apps use. For
that you sign in once more, on a page of Spotify's that names its desktop app. Spotify may end this
any day, and it is not what its terms have in mind. Everything else works without it.

**Only want to look?** This needs no account, and makes no sound:

```sh
blood run --release app.main -- --demo
```

## Keys

| Key | What it does |
| --- | --- |
| Space | Play or pause |
| ⌘ ← and ⌘ → | Previous or next song |
| ⌘ ↑ and ⌘ ↓ | Louder or quieter |
| ⌘ F or ⌘ K | Search |
| ⌘ [ | Back |
| ⌘ , | Settings |
| Escape | Close the large cover or a menu |
| ⌘ W, or the red button | Hide Lubdub on a Mac. The music goes on, unless the settings say otherwise |

## Your data

Lubdub has no server and collects nothing. It talks to Spotify, and to nobody else. Your sign-ins
stay in the Mac's keychain, and signing out deletes them together with the saved lists.

Soloist belongs to Spotify and is not part of this repository. Lubdub downloads it from Spotify to
your computer.

## Work on it

```sh
git config core.hooksPath .githooks
blood run check.main
```

The second command runs every check and test. Read [CONTRIBUTING.md](CONTRIBUTING.md) for the rules and
[the architecture](docs/architecture.md) for the reasons.

## License

[MIT](LICENSE), with parts from [other projects](NOTICE.md). Lubdub is not made or endorsed by
Spotify.
