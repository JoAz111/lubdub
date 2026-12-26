# Lubdub

A fast, good-looking native Spotify player, written in
[Blood](https://github.com/anomalyco/blood). A heartbeat goes *lub-dub*.

[Spotify Soloist](https://developer.spotify.com/documentation/soloist) plays the audio. Lubdub is
the window and the controls.

**Status:** early. Lubdub gets Soloist from Spotify, starts it, and shows and controls what it
plays. It opens with what you played last and most. Your playlists, albums, liked songs and the
artists you follow are in it, and so are search and pages for artists and albums. A heart likes a
song, saves an album or follows an artist, and the three dots beside it show what else you can do.
The song that plays has a page of its own, with a large cover and what comes next. On a Mac, the
media keys and the player in the menu bar work too. It is meant for Mac, Linux and Windows, and so
far has only run on a Mac. See [the architecture](docs/architecture.md) for the plan.

## Run it

[Install Blood](https://github.com/anomalyco/blood#get-started), then:

```sh
blood pkg fetch
blood run --release app.main
```

The first time, it asks for your Soloist key, and then for you to pick “Lubdub” once in Spotify's
own list of devices. `-- --demo` plays an invented library instead, without Spotify or sound.

Space plays and pauses. Command with the arrow keys skips and changes the volume.
Command-F or Command-K searches, and Command-[ goes back. In a menu, the arrow keys, Enter and
Escape work.
`-- --demo --songs 10000` tries long lists, `-- --demo --shot FILE` saves a picture without opening a
window, and `-- --help` shows the rest.

## Work on it

```sh
git config core.hooksPath .githooks
blood run check.main
```

The second command runs every check. The rules are in [CONTRIBUTING.md](CONTRIBUTING.md).

## You need

- Spotify Premium
- Your own [Soloist key](https://developer.spotify.com/dashboard/soloist)
- For your playlists, your own free [Spotify app](https://developer.spotify.com/dashboard).
  Lubdub shows how to make one.
- `curl` and `tar`, which macOS, Windows and most Linux systems have

Lubdub downloads Soloist from Spotify on your computer. It must not be added to this repository.

## License

[MIT](LICENSE), with parts from [other projects](NOTICE.md). Not made or endorsed by Spotify.
