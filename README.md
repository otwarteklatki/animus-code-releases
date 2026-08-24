# Animus Code releases

Public binaries for **Animus Code**, Anima International's terminal client for Animus.

The source repository is private. This repository holds only GitHub Release
assets — per-platform tarballs and checksums — so staff can download and
install without GitHub authentication.

## Install

A one-command installer is not published yet. Until it is, ask in Slack `#it-team`.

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
