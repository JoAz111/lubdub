# Lubdub

A fast, good-looking native Spotify player, written in
[Blood](https://github.com/anomalyco/blood). A heartbeat goes *lub-dub*.

[Spotify Soloist](https://developer.spotify.com/documentation/soloist) plays the audio. Lubdub is
the window and the controls.

**Status:** early. The window and its logic work with invented music. There is no real sound or
account yet. It is meant for Mac, Linux and Windows, and so far has only run on a Mac. See
[the architecture](docs/architecture.md) for the plan.

## Run it

[Install Blood](https://github.com/anomalyco/blood#get-started), then:

```sh
blood pkg fetch
blood run --release app.main
```

Space plays and pauses. Command with the arrow keys skips and changes the volume.
`-- --songs 10000` tries long lists, and `-- --help` shows the rest.

## Work on it

```sh
git config core.hooksPath .githooks
blood run check.main
```

The second command runs every check. The rules are in [CONTRIBUTING.md](CONTRIBUTING.md).

## Will need

- Spotify Premium
- Your own Soloist key and Spotify developer app

Soloist is downloaded from Spotify and must not be added to this repository.

## License

[MIT](LICENSE), with parts from [other projects](NOTICE.md). Not made or endorsed by Spotify.
