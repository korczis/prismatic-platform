# Prismatic MCP Cluster Docker Image
# Multi-stage build for minimal production image

# Build stage
FROM hexpm/elixir:1.17.3-erlang-27.2-alpine-3.20.3 AS builder

# Install build dependencies
RUN apk add --no-cache \
    git \
    build-base \
    curl

# Set build ENV
ENV MIX_ENV=prod

# Create app directory
WORKDIR /app

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy mix files
COPY mix.exs mix.lock ./

# Install dependencies
RUN mix deps.get --only prod

# Copy source code
COPY lib lib
COPY config config
COPY priv priv
COPY system/docker/config/releases.exs config/releases.exs

# Compile and build release
RUN mix deps.compile && \
    mix compile && \
    mix release

# Production stage
FROM alpine:3.20.3 AS app

# Install runtime dependencies
RUN apk add --no-cache \
    openssl \
    ncurses-libs \
    bash \
    dumb-init \
    ca-certificates \
    curl \
    jq

# Create app user
RUN addgroup -g 1000 -S prismatic && \
    adduser -u 1000 -S prismatic -G prismatic

# Create app directories
RUN mkdir -p /app && \
    mkdir -p /app/log && \
    mkdir -p /app/tmp && \
    chown -R prismatic:prismatic /app

# Set up app directory
WORKDIR /app
USER prismatic

# Copy release from builder stage
COPY --from=builder --chown=prismatic:prismatic /app/_build/prod/rel/prismatic_mcp_cluster ./

# Copy entrypoint script
COPY --chown=prismatic:prismatic system/docker/entrypoint.sh ./
RUN chmod +x entrypoint.sh

# Expose ports
EXPOSE 3000
EXPOSE 4369
EXPOSE 9100-9200

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -f http://localhost:3000/health || exit 1

# Set default environment variables
ENV RELEASE_DISTRIBUTION=name
ENV RELEASE_NODE=prismatic_mcp_cluster@localhost
ENV PRISMATIC_MCP_CLUSTER_HTTP_PORT=3000
ENV PRISMATIC_MCP_CLUSTER_LOG_LEVEL=info

# Use dumb-init to handle signals properly
ENTRYPOINT ["/usr/bin/dumb-init", "--"]
CMD ["./entrypoint.sh"]

# Labels
LABEL maintainer="Tomas Korcak <korczis@gmail.com>"
LABEL description="Standalone MCP Server with Cluster Coordination"
LABEL version="1.0.0"