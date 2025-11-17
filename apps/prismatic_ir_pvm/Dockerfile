# =============================================================================
# PRODUCTION DOCKERFILE - PRISMATIC IR/PVM SERVICE
# =============================================================================
# Optimized for:
# - Minimal image size (~100MB final image)
# - Fast builds with multi-stage caching
# - Security hardening (non-root user)
# - IR/PVM computation workloads
# =============================================================================

ARG ELIXIR_VERSION=1.19.0
ARG OTP_VERSION=28.0
ARG ALPINE_VERSION=3.21.0

ARG BUILDER_IMAGE="hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-alpine-${ALPINE_VERSION}"
ARG RUNNER_IMAGE="alpine:${ALPINE_VERSION}"

# =============================================================================
# STAGE 1: Build Dependencies
# =============================================================================
FROM ${BUILDER_IMAGE} AS deps

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    git \
    openssl-dev \
    && rm -rf /var/cache/apk/*

# Set build environment
WORKDIR /app
ENV MIX_ENV="prod"

# Install hex + rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy root mix files for umbrella project
COPY ../../mix.exs ../../mix.lock ./
COPY ../../escript/build/mix_helpers.exs ../../escript/build/mix_helpers.exs

# Copy app mix files
COPY mix.exs mix.lock ./apps/prismatic_ir_pvm/

# Install dependencies
RUN cd apps/prismatic_ir_pvm && mix deps.get --only $MIX_ENV

# =============================================================================
# STAGE 2: Compile Dependencies
# =============================================================================
FROM deps AS deps-compile

WORKDIR /app/apps/prismatic_ir_pvm

# Compile dependencies
RUN mix deps.compile

# =============================================================================
# STAGE 3: Compile Application
# =============================================================================
FROM deps-compile AS app-build

# Copy application source
COPY lib lib
COPY priv priv
COPY config config

# Compile application
RUN mix compile

# =============================================================================
# STAGE 4: Build Release
# =============================================================================
FROM app-build AS release-build

# Create release
RUN mix release prismatic_ir_pvm

# =============================================================================
# STAGE 5: Production Runtime (Minimal)
# =============================================================================
FROM ${RUNNER_IMAGE} AS runtime

# Install runtime dependencies only
RUN apk add --no-cache \
    libstdc++ \
    openssl \
    ncurses-libs \
    ca-certificates \
    postgresql-client \
    && rm -rf /var/cache/apk/*

# Create non-root user for security
RUN addgroup -g 1000 elixir && \
    adduser -u 1000 -G elixir -s /bin/sh -D elixir

WORKDIR /app

# Copy release from build stage
COPY --from=release-build --chown=elixir:elixir /app/apps/prismatic_ir_pvm/_build/prod/rel/prismatic_ir_pvm ./

# Create necessary directories with proper permissions
RUN mkdir -p /app/data /app/tmp /app/log && \
    chown -R elixir:elixir /app

# Switch to non-root user
USER elixir

# Set environment variables for production
ENV HOME=/app \
    MIX_ENV=prod \
    PORT=4000 \
    LANG=C.UTF-8 \
    RELEASE_DISTRIBUTION=name

# Expose application port (for IEx remote console)
EXPOSE 4000

# Health check script
COPY --chown=elixir:elixir scripts/healthcheck.sh /usr/local/bin/healthcheck
RUN chmod +x /usr/local/bin/healthcheck

HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD /usr/local/bin/healthcheck || exit 1

# Start command
CMD ["/app/bin/prismatic_ir_pvm", "start"]

# =============================================================================
# Build Metadata
# =============================================================================
LABEL maintainer="Prismatic Platform Team" \
      version="1.0.0" \
      description="Prismatic IR/PVM - Intermediate Representation & Process Virtual Machine" \
      org.opencontainers.image.source="https://github.com/prismatic/platform" \
      component="ir-pvm-service"
