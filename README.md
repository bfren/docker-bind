# BIND

![GitHub release (latest by date)](https://img.shields.io/github/v/release/bfren/docker-bind) ![Docker Pulls](https://img.shields.io/endpoint?url=https%3A%2F%2Fbfren.dev%2Fdocker%2Fpulls%2Fbind) ![Docker Image Size](https://img.shields.io/endpoint?url=https%3A%2F%2Fbfren.dev%2Fdocker%2Fsize%2Fbind) ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/bfren/docker-bind/build.yml?branch=main)

[Docker Hub](https://hub.docker.com/r/bfren/bind) - [Quay.io](https://quay.io/repository/bfren/bind) - [bfren ecosystem](https://github.com/bfren/docker)

## Introduction

[BIND 9](https://www.isc.org/bind/) is a DNS server. This image is for running it as an authoritative server: one that answers for your own domains, and can sign them with DNSSEC.

It is built on [Alpine + S6](https://github.com/bfren/docker-alpine-s6), with BIND from Alpine's packages. You write `named.conf` yourself - there are no settings in environment variables. It was made to be the hidden primary for [Rivendell](https://github.com/bfren/rivendell), but doesn't depend on it.

To look up other people's domains (e.g. as the resolver for your network) use [Unbound](https://github.com/bfren/docker-unbound) instead.

## Quickstart

Create `named.conf`:

```plain
options {
    directory "/var/lib/bind";
    recursion no;
    dnssec-validation no;
    allow-transfer { none; };
};

zone "example.com" {
    type primary;
    file "/etc/bind/zones/example.com.db";
};
```

Create `zones/example.com.db`:

```plain
$TTL 3600
@   IN SOA ns1.example.com. hostmaster.example.com. ( 2026122001 3600 900 1209600 300 )
    IN NS  ns1.example.com.
ns1 IN A   192.0.2.1
www IN A   192.0.2.2
```

Then run `docker compose up -d` with this [`docker-compose.yml`](docker-compose.yml):

```yaml
services:
  bind:
    image: quay.io/bfren/bind:1.1
    restart: unless-stopped
    ports:
      - "53:53/tcp"
      - "53:53/udp"
    volumes:
      - ./named.conf:/etc/bind/named.conf:ro
      - ./zones:/etc/bind/zones:ro
      - ./v/bind:/var/lib/bind
```

Test it from the host:

```sh
dig www.example.com @127.0.0.1
```

## Features

* 📖 Authoritative DNS server, with recursion off in the default configuration
* 🔐 DNSSEC signing, with the keys kept in a volume
* 👤 BIND never runs as root
* 🤝 Can share zone files and keys with an app that runs as user 1000
* 📝 Logs to the container's log, or wherever `named.conf` says
* 🧰 Includes `dig`, `rndc`, `tsig-keygen`, `named-checkconf` and `named-checkzone`
* 🧪 Built-in tests

## Tags

Images are published to Docker Hub (`bfren/bind`) and Quay.io (`quay.io/bfren/bind`) for `linux/amd64`, `linux/arm/v7` and `linux/arm64`, with BIND 9.20.30 on Alpine 3.25.

| Tag                                | Example          | Use when                                   |
| ---------------------------------- | ---------------- | ------------------------------------------ |
| `latest`                           |                  | You always want the newest image           |
| `MAJOR`                            | `1`              | You want updates, but not breaking changes |
| `MINOR`                            | `1.1`            | You want fixes only - **recommended**      |
| `VERSION`                          | `1.1.0`          | You want to pin this image exactly         |
| `bindX`, `bindX.Y`                 | `bind9.20`       | You want a BIND version                    |
| `bindX.Y.Z`                        | `bind9.20.30`    | You want an exact BIND release             |
| `bindX-VERSION`, `bindX.Y-VERSION` | `bind9.20-1.1.0` | You want to pin both                       |

A new `MAJOR` version means a breaking change. Before moving to one, read the [changelog](CHANGELOG.md), where each breaking change is marked **Breaking**.

## Configuration

### Files

| Path                   | Purpose                                                                                                                |
| ---------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| `/etc/bind/named.conf` | BIND's configuration - mount your own. See the [BIND 9 manual](https://bind9.readthedocs.io/en/stable/reference.html). |
| `/var/lib/bind`        | What BIND writes - a volume. Its contents are given to the `named` user each time the container starts.                |
| `/var/lib/bind/keys`   | Created for DNSSEC keys. Set `key-directory` to use it, and back it up: the keys can't be made again.                  |

Your `named.conf` replaces the default one completely, so **it must include `recursion no;`** - BIND's own default is `yes`.

### Ports

`named.conf` decides which addresses and ports BIND listens on. Without `listen-on` it uses port 53 (UDP and TCP) on every address.

### Environment Variables

This image has none of its own. See [Alpine + S6](https://github.com/bfren/docker-alpine-s6#environment-variables) for `BF_DEBUG`, `BF_TZ` and the other base image variables.

## How It Works

BIND runs under S6 as the `named` user. The container stops if BIND fails, including when `named.conf` is invalid - the reason is in the log.

The health check (every 30 seconds) only checks that BIND is running. It doesn't send a query, because only `named.conf` knows where BIND listens and who may ask.

### Logging

Without a `logging` section in `named.conf`, BIND writes its whole log to the container's log. With one, BIND follows it, so you choose what is logged and where. This keeps everything in the container's log, and also writes transfers and refusals to a file:

```plain
logging {
    channel container {
        stderr;
        print-time yes;
        print-category yes;
        print-severity yes;
    };
    channel transfers {
        file "/var/lib/bind/log/transfers.log" versions 3 size 1m;
        print-time yes;
        print-category yes;
    };
    category default { container; };
    category security { container; transfers; };
    category xfer-out { container; transfers; };
};
```

* **Create the folder of each log file first** (here `./v/bind/log` on the host) - BIND doesn't start if it is missing. `named` must be able to write to it.
* **Send `category default` to a `stderr` channel**, as above. Otherwise BIND sends whatever you don't mention to syslog, which the image doesn't have, so it is lost.
* BIND's first start-up messages, from before it applies the `logging` section, are not shown.

For an app in another container to read the file, put it in a shared folder (see below) instead of `/var/lib/bind`, which only `named` can open.

### Sharing files with another container

`named` is not user 1000, but is a member of group 1000. An app that runs as user and group 1000 can share files with BIND like this:

* files that BIND only reads (zone files, TSIG keys) - owned by the app, or by `root`, with group 1000 and mode `640`
* folders that BIND must write to - group 1000 and mode `775`

Apart from `/var/lib/bind`, the image never changes the owner or mode of anything you mount.

### Signing a zone

BIND saves the signed copy of a zone beside the zone file, so that folder must be writable by `named` or group 1000. In the Quickstart it is read-only, so put the zone file in `/var/lib/bind` instead:

```plain
zone "example.com" {
    type primary;
    file "/var/lib/bind/example.com.db";
    key-directory "/var/lib/bind/keys";
    inline-signing yes;
    dnssec-policy default;
};
```

### Using rndc

The image has no `rndc` key, because it would be the same for everyone. To use `rndc`, make a key and keep it beside `named.conf`:

```sh
docker run --rm --entrypoint tsig-keygen quay.io/bfren/bind:1.1 rndc-key > rndc.key
chown root:1000 rndc.key
chmod 640 rndc.key
```

Mount it as `/etc/bind/rndc.key` (read-only). BIND and `rndc` both look for it there, so this works without changing `named.conf`:

```sh
docker compose exec bind rndc status
```

## Testing

```sh
./test.nu   # builds the image, runs /test and then smoke.sh
./run.sh    # builds the image and opens a shell, with BIND on 127.0.0.1:5353/udp
```

`/test` runs this image's tests alongside the base images' tests. `smoke.sh` starts the image normally and checks that the default configuration refuses recursion, that a zone belonging to another user is signed without changing its files, that transfers need their key and are logged to the file set in `named.conf`, that DNSSEC keys are kept, and that an invalid configuration stops the container.

## Troubleshooting

### The container keeps restarting

`named.conf` is invalid, or BIND can't read it or a file it includes. Check `docker logs <container>`.

If `named.conf` has a `logging` section, the reason may be missing from the log. The likeliest one is that the folder of a log file doesn't exist, or `named` can't write to it. To see the reason, start BIND with its whole log in the terminal (press Ctrl+C to stop it):

```sh
docker compose run --rm --entrypoint s6-setuidgid bind named named -g
```

### `permission denied`

BIND runs as `named`, so the files you mount must be readable by everyone or by group 1000.

### The answer is `REFUSED`

BIND has no zone for that name, or `allow-query` doesn't include your address.

### Port 53 is already in use on the host

On many Linux systems `systemd-resolved` uses port 53. Publish BIND on a specific address, e.g. `"192.168.1.10:53:53/udp"`.

## Licence

> [MIT](https://mit.bfren.dev/2026)

## Copyright

> BIND 9 is (c) Internet Systems Consortium, Inc. and licensed under [MPL-2.0](https://gitlab.isc.org/isc-projects/bind9/-/blob/main/LICENSE).
>
> Copyright (c) 2026 [bfren](https://bfren.dev) (unless otherwise stated)
