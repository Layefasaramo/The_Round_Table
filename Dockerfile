FROM ubuntu:22.04

ARG GODOT_VERSION=4.7.2-stable
ARG GODOT_ARCHIVE=Godot_v${GODOT_VERSION}_linux.x86_64.zip

ENV DEBIAN_FRONTEND=noninteractive
ENV PORT=8080
ENV GAME_PORT=8081

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1 nginx gettext-base \
    && rm -rf /var/lib/apt/lists/* \
    && wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${GODOT_ARCHIVE}" -O /tmp/godot.zip \
    && unzip -q /tmp/godot.zip -d /tmp/godot \
    && install -m 0755 /tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64 /usr/local/bin/godot \
    && rm -rf /tmp/godot /tmp/godot.zip

WORKDIR /app
COPY . /app

COPY deploy/nginx.conf.template /etc/nginx/templates/default.conf.template
COPY deploy/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

RUN /usr/local/bin/godot --headless --path /app --import --quit

EXPOSE 8080

CMD ["/entrypoint.sh"]
