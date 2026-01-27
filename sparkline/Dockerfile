# Multi-stage build for optimized production image
# Build stage
FROM elixir:1.15-alpine AS build

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    npm \
    git \
    python3 \
    vips-dev

# Set environment variables
ENV MIX_ENV=prod

# Capture build metadata (these will be available as build args from fly deploy)
ARG BUILD_SHA
ARG BUILD_TIME
ENV BUILD_SHA=${BUILD_SHA}
ENV BUILD_TIME=${BUILD_TIME}

# Create app directory
WORKDIR /app

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy mix files
COPY mix.exs mix.lock ./
COPY config config

# Install dependencies
RUN mix deps.get --only $MIX_ENV && \
    mix deps.compile

# Copy assets
COPY assets assets

# Build assets (skip if package.json doesn't exist - for Phoenix without npm)
RUN if [ -f assets/package.json ]; then \
      cd assets && npm install && npm run deploy; \
    else \
      echo "No package.json found - skipping npm (API-only mode)"; \
      mkdir -p /app/priv/static; \
    fi

# Cache busting argument (invalidates cache when changed)
ARG CACHEBUST=1
RUN echo "Cache bust: $CACHEBUST"

# Copy source code
COPY lib lib
COPY priv priv

# Copy Mix Release configuration (if exists)
COPY rel rel

# Compile application
RUN mix compile

# Build release using Mix Release (built-in to Elixir 1.15+)
RUN mix phx.digest
RUN MIX_ENV=prod mix release

# Runtime stage
FROM alpine:3.18 AS runtime

# Pass build metadata to runtime
ARG BUILD_SHA
ARG BUILD_TIME
ENV BUILD_SHA=${BUILD_SHA}
ENV BUILD_TIME=${BUILD_TIME}

# Install runtime dependencies
RUN apk add --no-cache \
    openssl \
    ncurses-libs \
    libstdc++ \
    libgcc \
    vips \
    ca-certificates \
    ca-certificates-bundle

# Create app user
RUN addgroup -g 1000 sparkline && \
    adduser -u 1000 -G sparkline -s /bin/sh -D sparkline

WORKDIR /app

# Copy release from build stage
COPY --from=build --chown=sparkline:sparkline /app/_build/prod/rel/sparkline ./

# Create necessary directories
RUN mkdir -p /app/tmp /app/logs && \
    chown -R sparkline:sparkline /app

# Switch to non-root user
USER sparkline

# Set environment variables
ENV HOME=/app \
    PORT=8080 \
    MIX_ENV=prod \
    REPLACE_OS_VARS=true

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD /app/bin/sparkline eval "Sparkline.HealthCheck.healthy?()" || exit 1

# Expose port
EXPOSE 8080

# Start command
CMD ["bin/sparkline", "start"]