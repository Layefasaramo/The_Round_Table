# A Round Table deployment

## Architecture

The cloud process runs Nginx on the provider's public `PORT` and a headless
Godot WebSocket server behind it on `GAME_PORT` (8081 by default). Nginx
answers HTTP health checks at `/healthz` and forwards WebSocket upgrades to
Godot. Godot is peer 1 and owns game state. The first connected human becomes
room_leader_id; that player gets the lobby and round-control buttons. The
server does not count as one of the eight human seats.

The itch.io WebGL client must connect to the provider's secure WebSocket URL:

    wss://your-service.example.com

The client automatically adds wss:// when the scheme is omitted.

## Build and test the server locally

From the project root:

    docker build -t a-round-table-server .
    docker run --rm -p 8080:8080 -e PORT=8080 a-round-table-server

The container prints `SERVER_READY listening on 0.0.0.0:8081` when Godot is
ready. Nginx serves HTTP on port 8080, including `http://127.0.0.1:8080/healthz`;
the local WebSocket URL is `ws://127.0.0.1:8080`. A deployed HTTPS itch.io
client must use `wss://`, not `ws://`.

## Railway

1. Create a Railway project from this repository.
2. Deploy the repository as a Docker service; Railway detects the root
   Dockerfile.
3. Do not hard-code a port. Railway supplies PORT, which the server reads.
4. Generate a public domain for the service.
5. Put that domain in the game's Join field, for example
   wss://a-round-table-production.up.railway.app.
6. Confirm the deploy logs contain SERVER_READY.

## Render

1. Create a Web Service from this repository.
2. Choose Docker and keep the Dockerfile path as /Dockerfile.
3. Set the service region and deploy. Render supplies PORT to the container.
4. Set the health check path to `/healthz` (if configuring a health check).
5. Copy the generated onrender.com hostname into the client as a `wss://` URL.
6. Keep the service running; the WebSocket game server is not a static site.

### Cloudflare Sketch generation

The Docker build intentionally excludes `key.cfg`. For Render/headless image
generation, add these service environment variables in Render instead:

    CF_ACCOUNT_ID=<Cloudflare account id>
    CF_AI_TOKEN=<Cloudflare Workers AI token>

`CF_API_TOKEN` is also accepted as a compatibility name for the token. The
server logs a diagnostic when either value is missing, when Cloudflare returns
an error, when the request times out, or when the response cannot be decoded.
Never commit `key.cfg` or put a Cloudflare token in the Web export.

## Export the Web client

The checked-in Web preset disables thread support and excludes key.cfg:

    mkdir -p build/web
    godot --headless --path . --export-release Web build/web/index.html

On Windows, use godot.exe instead of godot. Upload the complete build/web
directory to itch.io as an HTML game. The exported client must connect to the
deployed wss:// server.

Do not include key.cfg in a public export. Anything shipped in a WebGL bundle
is visible to players. Direct Cloudflare calls from a WebGL client can also be
blocked by browser CORS policy; production image generation should run from
the headless server or through a server-side proxy rather than exposing a
Cloudflare token to itch.io players.
