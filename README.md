# tvheadend-dvr

Web-based program guide and DVR scheduler for Tvheadend. Tvheadend's built-in ExtJS interface works fine on a desktop monitor, but it's awkward on phones/tablets and takes extra glue scripts if you want 14-day guide data or Comskip chapters.

This container wraps Tvheadend's HTTP API in a fast, mobile-friendly guide (installable as a PWA) using only the Python standard library, with optional XMLTV guide sync from Plex, Jellyfin, or Emby.

Full setup details are in [docs/INSTALL.md](docs/INSTALL.md).

## Screenshots

| Program Guide | Program Detail & Series Rule |
| :---: | :---: |
| ![Program Guide](docs/screenshots/program-guide.png) | ![Program Modal](docs/screenshots/program-modal.png) |

| Display & DVR Settings | Post-Processing & Comskip Status |
| :---: | :---: |
| ![Display & DVR Settings](docs/screenshots/settings-modal.png) | ![Post-Processing Status](docs/screenshots/post-processing-status.png) |

## What's Included

- Multi-day horizontal EPG grid with channel logos, favorites, Tvheadend channel tag filters, day jump (up to 14 days), compact/comfortable row height, 12h/24h time, and quick filters for New, Movies, Sports, and News
- In-browser live TV playback and signed `.m3u` playlist downloads for VLC/IINA, plus byte-range playback and downloads for finished recordings
- Single-event timers, manual timers, and series autorec rules ("New episodes only" or "All episodes") with configurable start/stop padding
- Active tuner status, target drive free space, and overlap conflict warnings on scheduled recordings
- Optional `export_epg.py` sync job that pulls guide data from a Plex Gracenote SQLite DB, Jellyfin (`/LiveTv/Programs`), or Emby (`/emby/LiveTv/Programs`), pushes XMLTV to Tvheadend's `xmltv.sock`, and auto-maps matching channel numbers
- Cookie login (`DVR_PASS`), `DISABLE_AUTH` for trusted LANs, reverse-proxy SSO header support (`AUTH_HEADER`), `BASE_PATH` subpath routing, and `PUID`/`PGID` support

## Quick Start

### Docker Compose

Grab `compose.yaml` and `.env.example`, edit `.env` with your Tvheadend URL and credentials, and bring the container up:

```bash
mkdir tvheadend-dvr && cd tvheadend-dvr
curl -fsSLO https://raw.githubusercontent.com/RufusXMachina/tvheadend-dvr/main/compose.yaml
curl -fsSL https://raw.githubusercontent.com/RufusXMachina/tvheadend-dvr/main/.env.example -o .env
nano .env
docker compose up -d
```

### Docker CLI

```bash
docker run -d --name tvheadend-dvr \
  -p 9985:9985 \
  -e TZ=America/Los_Angeles \
  -e PUID=1000 -e PGID=1000 \
  -e TVH_URL=http://192.168.1.50:9981 \
  -e TVH_USER=admin -e TVH_PASS=your_tvheadend_password \
  -e DVR_USER=admin -e DVR_PASS=change_this_password \
  -v ./data:/app/data \
  --restart unless-stopped \
  ghcr.io/rufusxmachina/tvheadend-dvr:latest
```

The web UI listens on `http://<host>:9985` (`GET /health` is exposed for container healthchecks).

## Configuration

| Variable | Default | Notes |
| :--- | :--- | :--- |
| `PORT` | `9985` | HTTP listening port |
| `PUID` / `PGID` | *(root)* | Optional UID/GID for container process and `/app/data` ownership |
| `APP_TITLE` | `Tvheadend DVR` | Custom title used in the header, page title, and PWA manifest |
| `BASE_PATH` | *(empty)* | URL subpath prefix (e.g. `/dvr`) when hosted behind a reverse proxy |
| `TIME_FORMAT` | `12h` | Default clock format (`12h` or `24h`; can also be changed in UI Settings) |
| `PRIME_TIME_HOUR` | `19` | Hour (`0`-`23`) used by the Tonight / Prime Time jump button |
| `TVH_URL` | `http://127.0.0.1:9981` | Tvheadend base URL |
| `TVH_USER` / `TVH_PASS` | *(empty)* | Tvheadend admin credentials (needed for tuner stats, rule edits, streams, and XMLTV channel mapping) |
| `DVR_USER` / `DVR_PASS` | `admin` / *(empty)* | Web UI login credentials (if `DVR_PASS` is left blank, login is disabled) |
| `DISABLE_AUTH` | `false` | Force-disable the login prompt (`true` or `1`) |
| `AUTH_HEADER` | *(empty)* | Trusted reverse-proxy SSO user header (e.g. `Remote-User`, `X-Authentik-Username`, `Cf-Access-Authenticated-User-Email`) |
| `DVR_SECRET` | *(auto)* | HMAC signing secret; generated automatically in `/app/data/.secret` if unset |
| `DEFAULT_FAVORITES` | *(empty)* | Comma-separated channel numbers to favorite on first boot |
| `MEDIA_DIR` | *(auto)* | Path checked for the free-space indicator |
| `EPG_SYNC_INTERVAL_HOURS` | `0` | Background guide sync interval in hours (`0` = manual/cron only) |
| `JELLYFIN_URL` / `JELLYFIN_API_KEY` | *(empty)* | Jellyfin Live TV EPG source |
| `EMBY_URL` / `EMBY_API_KEY` | *(empty)* | Emby Live TV EPG source |
| `PLEX_DB_GLOB` | `/plex-db/tv.plex.providers.epg.cloud-*.db` | Plex Gracenote EPG SQLite DB glob |
| `XMLTV_SOCK` | `/tvh-epggrab/xmltv.sock` | Tvheadend external XMLTV socket path |
| `XMLTV_OUT` | `/tvh-xmltv/guide.xml` | Output XMLTV file path (also served at `GET /xmltv.xml`) |
| `POSTPROC_LOG` | `/tvh-config/postproc.log` | Optional Tvheadend post-processor log file for UI job status |

## Plex, Jellyfin, or Emby Guide Sync

Over-the-air ATSC PSIP usually only broadcasts a few hours of guide data. If you already run Plex Pass, Jellyfin, or Emby with guide data configured, `tvheadend-dvr` can export that schedule to XMLTV and feed Tvheadend's socket:

1. In Tvheadend, enable `External: XMLTV` under `Configuration > Channel / EPG > EPG Grabber Modules` (requires Expert view level) so Tvheadend creates `epggrab/xmltv.sock`.
2. Mount Tvheadend's `XMLTV` and `epggrab` directories into `tvheadend-dvr`:
   ```yaml
   volumes:
     - ./data:/app/data
     - /path/to/tvheadend/XMLTV:/tvh-xmltv
     - /path/to/tvheadend/config/epggrab:/tvh-epggrab
     # For Plex only:
     # - /path/to/plex/Plug-in Support/Databases:/plex-db:ro
   ```
3. Set `JELLYFIN_URL` + `JELLYFIN_API_KEY` or `EMBY_URL` + `EMBY_API_KEY` (for Plex, mounting `/plex-db` is enough).
4. Set `EPG_SYNC_INTERVAL_HOURS=6` for automatic updates, or trigger sync manually from the header button. Unmapped XMLTV channels whose virtual channel numbers match Tvheadend channels are linked automatically via `/api/idnode/save`.

## Post-Processing Script (MKV + Comskip)

[`scripts/postproc-skip.sh`](scripts/postproc-skip.sh) runs inside the Tvheadend container after a recording finishes. It remuxes `.ts` to `.mkv` (`ffmpeg -c copy`), runs Comskip to generate `.scf` chapter markers and writes them with `mkvpropedit`, moves episodes into `/data/tv/<Show>/Season XX/`, and optionally triggers library scans (plus automatic metadata matching for newly created shows) in Plex, Jellyfin, or Emby.

In Tvheadend (`Configuration > Recording > Digital Video Recorder Profiles > Post-processor command`):
```text
/scripts/postproc-skip.sh "%f" "%t" "%s"
```

Supported environment variables on the Tvheadend container:
- `REMUX_MKV=true`, `RUN_COMSKIP=true`, `KEEP_ORIGINAL=false`, `ORGANIZE_SHOWS=true`
- `TV_DEST_DIR=/data/tv`, `COMSKIP_INI=/config/comskip/comskip.ini`
- `PLEX_URL` + `PLEX_TOKEN` (`PLEX_SECTION_ID=2`), `JELLYFIN_URL` + `JELLYFIN_API_KEY`, `EMBY_URL` + `EMBY_API_KEY`
- `AUTO_MATCH_MEDIA=true`

## License

[MIT](LICENSE)
