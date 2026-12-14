# A Round Table deployment

## Architecture

The cloud process is a headless Godot WebSocket server. It is peer 1 and owns
game state. The first connected human becomes room_leader_id; that player gets
the lobby and round-control buttons. The server does not count as one of the
eight human seats.

The itch.io WebGL client must connect to the provider's secure WebSocket URL:

    wss://your-service.example.com

The client automatically adds wss:// when the scheme is omitted.

## Build and test the server locally

From the project root:

    docker build -t a-round-table-server .
    docker run --rm -p 8080:8080 -e PORT=8080 a-round-table-server

The container prints SERVER_READY listening on 0.0.0.0:8080 when it is ready.
A local WebSocket URL is ws://127.0.0.1:8080; a deployed HTTPS itch.io client
must use wss://, not ws://.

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
4. Copy the generated onrender.com hostname into the client as a wss:// URL.
5. Keep the service running; the WebSocket game server is not a static site.

## Export the Web client

The checked-in Web preset disables thread support and excludes key.cfg:

    mkdir -p build/web
    godot --headless --path . --export-release Web build/web/index.html

On Windows, use godot.exe instead of godot. Upload the complete build/web
directory to itch.io as an HTML game. The exported client must connect to the
deployed wss:// server.

Do not include key.cfg in a public export. Anything shipped in a WebGL bundle
is visible to players.
