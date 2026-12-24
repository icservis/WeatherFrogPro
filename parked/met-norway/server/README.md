# Forecast caching proxy

> Set aside on 24 December 2026: the app will use Apple's WeatherKit and will not need this server. The server still works and is kept as reference.

A small proxy in front of [MET Norway's weather API](https://api.met.no/). It checks what the app asks for, builds the MET address itself, and keeps answers in memory so that nearby users share them. No dependencies, Node 22 or newer.

Data from MET Norway, under [their licence](https://api.met.no/license_data.html).

## Run

In this folder:

```sh
npm start
```

Tests (offline, against a stub service that serves the saved responses in `../Fixtures`):

```sh
npm test
```

## Environment

| Variable | Default | Meaning |
|---|---|---|
| `PORT` | `8787` | Port to listen on |
| `HOST` | `127.0.0.1` | Address to listen on. The default is reachable from this machine only |
| `UPSTREAM_URL` | `https://api.met.no/weatherapi` | Base address of the weather service |
| `MET_USER_AGENT` | `forecast-client-test/0.1` | Sent to MET. MET requires an identifying value with contact details; the default is for trying things out only and prints a warning |

## Endpoints

GET and HEAD only.

- `/v1/forecast?lat=50.09&lon=14.42`
- `/v1/sun?lat=50.09&lon=14.42&date=2026-12-24&offset=%2B01:00` (all four are required; send `+` as `%2B`)
- `/health`

Coordinates are rounded to 2 decimals. The JSON is MET's, unchanged. `X-Forecast-Stale: 1` marks an old answer (at most 48 hours since MET last confirmed it) sent because MET could not be asked. Errors are `{"error":"..."}`.

Each log line holds method, path, status, duration and `hit`, `miss`, `renewed` or `stale`. Coordinates, queries and client addresses are not logged.

## Still missing before this may be reachable from outside a home network

- HTTPS. It speaks plain HTTP only.
- Per-client limits or access keys. Anyone who can reach it can use up the shared limit on calls to MET (10 a second) and push other places out of the cache.
- A real user agent with contact details in `MET_USER_AGENT`.
- Keeping the cache across restarts. After a restart everything is fetched again, and there is no old answer to fall back on.
- Monitoring. Nothing alerts when MET refuses the user agent, errors pile up or the process stops.
