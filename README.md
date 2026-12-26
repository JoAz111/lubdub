# Vein

A fast, good-looking native Spotify player for Mac, written in
[Blood](https://github.com/anomalyco/blood). Vein is a placeholder name.

[Spotify Soloist](https://developer.spotify.com/documentation/soloist) plays the
audio. Vein is the window and the controls.

**Status:** the window and its logic work with invented music. There is no real sound or
account yet. See [the architecture](docs/architecture.md) for the plan.

## Run it

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood pkg fetch
blood run --release
```

Space plays and pauses. Command with the arrow keys skips and changes the volume.
`blood test` runs the tests. `blood run --release -- --shot FILE` saves a picture and quits.

## Will need

- An Apple Silicon Mac
- Spotify Premium
- Your own Soloist key and Spotify developer app

Soloist is downloaded from Spotify and must not be added to this repository.
Personal, non-commercial project.
