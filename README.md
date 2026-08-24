# Animus Code releases

Public binaries for **Animus Code**, Anima International's terminal client for Animus.

The source repository is private. This repository holds the installer, published
binaries, and checksums, so staff can download without GitHub authentication.

## Install

Linux x86_64. Open a terminal, paste this, and press Enter:

```sh
curl -fsSL https://raw.githubusercontent.com/otwarteklatki/animus-code-releases/main/install.sh | sh
```

Then:

```sh
animus
```

That signs you in with Anima International Slack. `animus version` confirms
the install. Later, `animus update` moves you to the latest release.

If `animus` is not found, the installer printed a line to add to your shell
config and which file to add it to. Add that line, close the terminal, and
open a new one.

Problems: ask in Slack `#it-team`. Include the line that `animus version`
prints.

## Verify

Each tarball has a sibling `.sha256` file. After download:

```sh
sha256sum -c animus-code-VERSION-linux-x64.tar.gz.sha256
```

On macOS, `shasum -a 256 -c` is the same check.

## Which build is this?

Release notes name the source commit (`otwarteklatki/animus-code@<sha>`).
`animus version` on an installed binary prints the version and short commit.

## Security

Please report problems in Slack `#it-team`, not a public issue tracker.
Binaries here are the compiled product; they do not include source or secrets.
