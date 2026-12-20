# wnwd/google-ip

Docker image for [alexliyu7352/google_ip](https://github.com/alexliyu7352/google_ip)
(ip-reanchor): feed a VPS IP local-resident traffic signals (Google Search /
News / Maps with local language, coordinates and trending keywords, over
browser-impersonated curl) to pull its Google region judgement back from a
wrong country (e.g. a US IP judged to be in China, “送中”).

Upstream is pinned at commit `afd275b`. The image adds a `loop` mode so the
container replaces the upstream cron setup; every other upstream command
passes through unchanged.

## Usage

Run it **on the VPS whose IP you want to re-anchor** — the traffic must
egress from that IP. Pick the region closest to the datacenter
(`regions` lists all 67), or pass `--lat/--lon` directly.

```bash
# 1. Check the current judgement first
docker run --rm wnwd/google-ip probe --region US-Dallas --ip-version 4

# 2. Long-running loop (one round every 20 minutes, state in ./data)
docker run -d --name google-ip --restart unless-stopped \
  -v "$PWD/data:/data" \
  wnwd/google-ip loop --region US-Dallas --ip-version 4
```

Docker Compose:

```yaml
services:
  google-ip:
    image: wnwd/google-ip:latest
    container_name: google-ip
    restart: unless-stopped
    command: ["loop", "--region", "US-Dallas", "--ip-version", "4"]
    environment:
      TZ: Asia/Shanghai
      # REANCHOR_INTERVAL: "1200"     # seconds between rounds (default 1200)
      # REANCHOR_START_DELAY: "0"     # stagger multiple hosts
    volumes:
      - ./data:/data
    security_opt:
      - no-new-privileges:true
    cpus: 0.5
    mem_limit: 128m
```

Notes:

- Dual-stack hosts: `--ip-version 4` or `6` selects which address is fed.
  With a plain bridge network the container only has IPv4, so feeding an
  IPv6 address requires `network_mode: host` (or an IPv6-enabled network).
- State (cookies, `probe_history.jsonl`, logs) lives in `/data`; keep the
  volume across restarts or the persona/cookie continuity is lost.
- After the probe stays OK for 3 days the tool auto-downgrades to a light
  maintenance cadence. Add `--no-maintain` to stay at full cadence.
- One-shot commands: `regions`, `probe`, `fingerprint`, `run --dry-run`.
- The container runs as uid/gid 10001 and listens on no ports.

## Build

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  -t wnwd/google-ip:latest -t wnwd/google-ip:0.1.0 --push .
```

## Credits / license

Packaging of alexliyu7352/google_ip, itself a rewrite of the Google module
of hotyue/IP-Sentinel; region/keyword data derived from IP-Sentinel
(AGPL-3.0). See `NOTICE`.
