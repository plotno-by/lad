# The build context is the root of the repository, because the agreement is shared with the app.
# @see https://bun.sh/guides/ecosystem/docker
# @see https://hub.docker.com/_/caddy
FROM oven/bun:1.5.0-slim AS build
WORKDIR /app/web
COPY web/package.json web/bun.lock ./
RUN bun install --frozen-lockfile
COPY Resources/agreement.json /app/Resources/agreement.json
COPY web .
RUN bun run build

FROM caddy:2-alpine
COPY web/Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/web/dist /srv
EXPOSE 3000
