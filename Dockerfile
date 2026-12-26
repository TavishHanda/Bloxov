# The online game server (multiplayer, docs/MULTIPLAYER_PLAN.md), built and deployed by .github/workflows/web.yml
# (Heroku via heroku.yml) after the tests pass.
# Since 0.30.9 it runs a stripped "dedicated server" pack (export preset "Server"): every model, texture and material is
# a placeholder (meshes keep their bounds), so the server starts at ~170 MB instead of ~200 and each raid costs far less
# (docs/HOSTING_CAPACITY.md). Nothing about the game changes: the server never drew anything.

# Since 0.41.82 the pack runs on Godot's release build (the "export template" players' games run on), not the editor:
# ~70 MB less with 4 raids and a little faster. It takes no --main-pack: it runs the .pck with its own name beside it.

# Stage 1: import the project and export the server pack, and fetch the release build the pack runs on.
FROM debian:bookworm-slim AS build

ARG GODOT_VERSION=4.7.2
# linux_release (Heroku) or linux_debug (our own host, tools/server_image.sh). In the release build two script mistakes end the
# whole server and every raid on it: calling an engine method on a null, and dividing a whole number by zero. The debug
# build logs them and goes on, for ~45 MB and 8-9% more processor per server: too much for Heroku's 512 MB.
ARG GODOT_TEMPLATE=linux_release
RUN apt-get update \
	&& apt-get install -y --no-install-recommends ca-certificates curl unzip libarchive-tools libfontconfig1 \
	&& curl -fsSL -o /tmp/godot.zip "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" \
	&& unzip -q /tmp/godot.zip -d /tmp \
	&& mv "/tmp/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot \
	&& rm /tmp/godot.zip
# The one file we need out of Godot's 1.3 GB of templates, read as it downloads (bsdtar stops once it has it, so curl
# may complain that nobody listens any more).
RUN mkdir -p /out \
	&& (curl -fsSL --retry 3 "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" \
		| bsdtar -xqOf - "templates/${GODOT_TEMPLATE}.x86_64" > /out/bloxov_server) \
	; chmod +x /out/bloxov_server \
	&& /out/bloxov_server --version | grep -F "${GODOT_VERSION}.stable"

COPY . /game
WORKDIR /game
RUN godot --headless --import \
	&& godot --headless --export-pack "Server" /out/bloxov_server.pck \
	&& test -s /out/bloxov_server.pck
# Start it once: an image whose server can't start must never be deployed.
RUN cd /out && ./bloxov_server --headless --max-fps 60 --quit-after 120 -- --server --port=9080 | tee /tmp/start.log \
	&& grep -q "maps ready" /tmp/start.log

# Stage 2: the Stash API (server/: PvP accounts and the online stash, Stash update 0.31) and its packages.
FROM node:22-bookworm-slim AS api
WORKDIR /api
COPY server/package.json server/package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund
COPY server/src ./src
COPY server/migrations ./migrations
COPY server/start.sh ./start.sh

# Stage 3: Godot and the pack, plus Node and the Stash API (started only when there's a database: server/start.sh).
FROM debian:bookworm-slim
RUN apt-get update \
	&& apt-get install -y --no-install-recommends libfontconfig1 libstdc++6 \
	&& rm -rf /var/lib/apt/lists/*
COPY --from=build /out/bloxov_server /out/bloxov_server.pck /game/
COPY --from=api /usr/local/bin/node /usr/local/bin/node
COPY --from=api /api /game/server
WORKDIR /game

EXPOSE 9080
CMD ["sh", "/game/server/start.sh", "--port=9080"]
