# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.1] - 2026-12-21

### Changed

- Base image updated to `bfren/alpine-s6` [7.1.2](https://github.com/bfren/docker-alpine-s6/blob/v7.1.2/CHANGELOG.md),
  which moves to Nushell 0.118.0 - your own Nushell scripts may need changes. BIND stays on 9.20.30.

## [1.0.0] - 2026-12-20

### Added

- First release: BIND 9.20.30 as an authoritative DNS server, on `bfren/alpine-s6`
  [7.1.1](https://github.com/bfren/docker-alpine-s6/blob/v7.1.1/CHANGELOG.md) (Alpine 3.25.1).

[1.0.1]: https://github.com/bfren/docker-bind/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/bfren/docker-bind/releases/tag/v1.0.0
