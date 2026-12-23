# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.1] - 2026-12-23

### Changed

- Base image updated to `bfren/alpine-s6` [7.1.3](https://github.com/bfren/docker-alpine-s6/blob/v7.1.3/CHANGELOG.md),
  which includes `tzdata`, so setting `BF_TZ` no longer needs network access when the container starts.
  BIND stays on 9.20.30.

## [1.1.0] - 2026-12-23

### Changed

- BIND now follows a `logging` section in `named.conf`, so you can choose what is logged and write it to a file.
  Without one, the whole log still goes to the container's log. If your `named.conf` already has a `logging` section,
  which had no effect before, check it before updating: BIND doesn't start if the folder of a log file is missing. See
  [Logging](README.md#logging).

## [1.0.1] - 2026-12-21

### Changed

- Base image updated to `bfren/alpine-s6` [7.1.2](https://github.com/bfren/docker-alpine-s6/blob/v7.1.2/CHANGELOG.md),
  which moves to Nushell 0.118.0 - your own Nushell scripts may need changes. BIND stays on 9.20.30.

## [1.0.0] - 2026-12-20

### Added

- First release: BIND 9.20.30 as an authoritative DNS server, on `bfren/alpine-s6`
  [7.1.1](https://github.com/bfren/docker-alpine-s6/blob/v7.1.1/CHANGELOG.md) (Alpine 3.25.1).

[1.1.1]: https://github.com/bfren/docker-bind/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/bfren/docker-bind/compare/v1.0.1...v1.1.0
[1.0.1]: https://github.com/bfren/docker-bind/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/bfren/docker-bind/releases/tag/v1.0.0
