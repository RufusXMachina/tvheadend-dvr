# Installation & Setup

Notes on deploying `tvheadend-dvr` alongside Tvheadend, setting up optional XMLTV guide sync from Plex/Jellyfin/Emby, and wiring up the Comskip post-processing script.

## Prerequisites

- Docker and Docker Compose (or Portainer, Dockhand, Unraid, Synology Container Manager, etc.)
- A running Tvheadend instance (`linuxserver/tvheadend` or Tvheadend 4.3) reachable from the `tvheadend-dvr` container on port `9981`

## 1. Tvheadend Setup

1. Create or verify an admin user in Tvheadend:
   - Open `http://<tvh-ip>:9981`.
   - Check `Configuration > Users > Passwords` and `Configuration > Users > Access Entries` to make sure the account has Admin access enabled.
   - Pass those credentials to `tvheadend-dvr` as `TVH_USER` and `TVH_PASS`. Without admin privileges, tuner status, series rule updates, padding changes, and XMLTV channel auto-mapping won't work.
2. Optional XMLTV socket setup (only needed if syncing guide data from Plex, Jellyfin, or Emby):
   - Under `Configuration > General > Base`, set the default view level to `Expert` so EPG grabber module settings are visible.
   - Under `Configuration > Channel / EPG > EPG Grabber Modules`, enable `External: XMLTV` and set its priority higher than OTA grabbers (for example `10`, since Tvheadend gives precedence to higher numbers and `PSIP: ATSC Grabber` defaults to `2`). You can leave `PSIP: ATSC Grabber` or `EIT` enabled at lower priority for OTA fallback on unmapped subchannels.
   - Under `Configuration > Channel / EPG > EPG Grabber`, uncheck `Update channel name`, `Update channel number`, and `Update channel icon` if you prefer keeping your existing channel numbering/names untouched.
   - Save changes. Tvheadend will create `epggrab/xmltv.sock` inside its `/config` folder.

## 2. Running the Container

### Docker Compose

Create a directory (e.g. `/opt/stacks/tvheadend-dvr`) with `compose.yaml`:

```yaml
services:
  tvheadend-dvr:
    image: ghcr.io/rufusxmachina/tvheadend-dvr:latest
    container_name: tvheadend-dvr
    ports:
      - "9985:9985"
    environment:
      - TZ=America/Los_Angeles
      - PUID=1000
      - PGID=1000
      - PORT=9985
      - TVH_URL=http://192.168.1.50:9981
      - TVH_USER=admin
      - TVH_PASS=your_tvheadend_password
      # Leave DVR_PASS empty to skip login on a trusted home LAN
      - DVR_USER=admin
      - DVR_PASS=choose_a_strong_password
      # Optional: comma-separated channel numbers to favorite on first startup
      # - DEFAULT_FAVORITES=2.1,4.1,5.1,7.1
    volumes:
      - ./data:/app/data
    restart: unless-stopped
```

Start it with:
```bash
docker compose up -d
```

If `DVR_SECRET` is unset, a random 256-bit secret is generated on first boot and saved to `/app/data/.secret` so login cookies survive container restarts.

### Updating

```bash
docker compose pull && docker compose up -d
```

## 3. Multi-Day Guide Sync (Plex, Jellyfin, or Emby)

Mount Tvheadend's `XMLTV` and `config/epggrab` directories into `tvheadend-dvr` (mount the `epggrab` directory itself rather than `xmltv.sock` directly so restarting Tvheadend doesn't break the bind mount):

```yaml
    volumes:
      - ./data:/app/data
      - /path/to/tvheadend/XMLTV:/tvh-xmltv
      - /path/to/tvheadend/config/epggrab:/tvh-epggrab
```

Then configure whichever source you run:

- **Jellyfin:** Generate a key under `Dashboard > Advanced > API Keys` and set `JELLYFIN_URL` + `JELLYFIN_API_KEY`.
- **Emby:** Generate a key under `Server > Api Keys` and set `EMBY_URL` + `EMBY_API_KEY`.
- **Plex:** Mount Plex's `Plug-in Support/Databases` directory read-only at `/plex-db:ro` (`tv.plex.providers.epg.cloud-*.db`).

Set `EPG_SYNC_INTERVAL_HOURS=6` for periodic background updates, or click `Sync Guide` in the web UI.

## 4. Recording Post-Processing (MKV + Comskip)

[`scripts/postproc-skip.sh`](../scripts/postproc-skip.sh) remuxes finished `.ts` recordings to `.mkv`, runs Comskip to embed commercial chapters (`.scf` via `mkvpropedit`), moves episodes into `/data/tv/<Show>/Season XX/`, and refreshes your media server.

1. Place `scripts/postproc-skip.sh` in Tvheadend's `/scripts` mount and mark it executable (`chmod +x postproc-skip.sh`).
2. In Tvheadend (`Configuration > Recording > Digital Video Recorder Profiles`), set `Post-processor command` to:
   ```text
   /scripts/postproc-skip.sh "%f" "%t" "%s"
   ```
   *(If you pass `"%e"` as a 4th argument from older Tvheadend examples, the script ignores Tvheadend's `"OK"` status string and parses `SxxExx` from the filename or falls back to `YYYY-MM-DD`.)*
3. Optional media server variables on the Tvheadend container (`PLEX_URL`/`PLEX_TOKEN`/`PLEX_SECTION_ID`, `JELLYFIN_URL`/`JELLYFIN_API_KEY`, `EMBY_URL`/`EMBY_API_KEY`) trigger a library scan after moving the file and auto-match newly created unmatched series (`AUTO_MATCH_MEDIA=true`).
4. To display recent post-processing jobs in the Recordings tab, mount Tvheadend's log read-only into `tvheadend-dvr`:
   ```yaml
   volumes:
     - /path/to/tvheadend/config/postproc.log:/tvh-config/postproc.log:ro
     - /path/to/tv/library:/tv-library:ro
   ```

## 5. Reverse Proxy & PWA Install

When exposing `tvheadend-dvr` externally through Cloudflare Tunnel, Caddy, Nginx Proxy Manager, or Traefik:

- Set a strong `DVR_PASS` (or configure `AUTH_HEADER` only if your proxy strips client-supplied auth headers).
- Make sure the proxy forwards `X-Forwarded-Proto: https` so session cookies receive the `Secure` attribute.
- For subpath hosting (e.g. `https://example.com/dvr/`), set `BASE_PATH=/dvr`.
- To install on mobile: use `Add to Home screen` / `Install app` in Chrome on Android, or `Share > Add to Home Screen` in Safari on iOS.

## Troubleshooting

- **Sync button or Post-Processing panel hidden:** Both stay hidden unless their corresponding mounts/env vars (`XMLTV_SOCK` + guide source, or `POSTPROC_LOG`) exist inside the container.
- **Tuner count, rule edits, or padding updates fail:** Confirm `TVH_USER` and `TVH_PASS` belong to a Tvheadend user with Admin checked in Access Entries.
- **Permission errors on `/app/data` or `xmltv.sock`:** Set `PUID` and `PGID` to match the host owner of `./data` and Tvheadend's `config/epggrab` directory.
