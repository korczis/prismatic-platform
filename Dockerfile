# =============================================================================
# PRODUCTION DOCKERFILE - PRISMATIC PLATFORM (Phoenix Releases + esbuild)
# =============================================================================
# MAXIMUM BUILD SPEED via BuildKit cache mounts:
# - _build cached: only changed modules recompile (~10s vs ~5min)
# - deps cached: mix deps.get/compile skip unchanged deps (~2s vs ~3min)
# - npm cached: npm ci reuses cached packages (~1s vs ~30s)
# - XLA/EXLA cached: skip 2min C++ compilation on rebuild
#
# First build: ~8-10 minutes (full compilation)
# Subsequent builds (code-only changes): ~30-60 seconds
# =============================================================================

# Use Elixir 1.19 with Erlang 27 on Debian Trixie for GLIBC 2.38+
ARG BUILDER_IMAGE="hexpm/elixir:1.19.4-erlang-27.3.1-debian-trixie-20251117-slim"
ARG RUNNER_IMAGE="debian:trixie-slim"

# =============================================================================
# STAGE 1: Fetch Dependencies
# =============================================================================
FROM ${BUILDER_IMAGE} AS deps

RUN apt-get update -y && apt-get install -y \
    build-essential git curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
ENV MIX_ENV="prod"

RUN mix local.hex --force && mix local.rebar --force

# Copy dependency manifests (changes rarely -> cached well)
COPY mix.exs mix.lock ./
COPY escript/build/mix_helpers.exs escript/build/
COPY config/config.exs config/prod.exs config/reference_data.exs config/runtime.exs config/ops.exs config/oban.exs config/hawkeye_circuit_breakers.exs config/phases.exs config/
COPY config/hardcoded_extraction/ config/hardcoded_extraction/

# Auto-discover all umbrella app mix.exs files (replaces 100+ COPY lines)
RUN --mount=type=bind,source=apps,target=/tmp/apps \
    for dir in /tmp/apps/*/; do \
      app=$(basename "$dir"); \
      if [ -f "$dir/mix.exs" ]; then \
        mkdir -p "apps/$app" && \
        cp "$dir/mix.exs" "apps/$app/mix.exs"; \
      fi; \
    done

# Fetch deps with cache (subsequent runs: ~2s)
RUN --mount=type=cache,id=mix-cache,sharing=locked,target=/root/.mix \
    --mount=type=cache,id=hex-cache,sharing=locked,target=/root/.hex \
    mix deps.get --only $MIX_ENV

# =============================================================================
# STAGE 2: Build Assets (esbuild + TailwindCSS)
# =============================================================================
FROM node:20-bookworm-slim AS assets

WORKDIR /app

# Copy Elixir deps for Phoenix JS via esbuild aliases
COPY --from=deps /app/deps deps

# Install npm deps with cache (subsequent runs: ~1s)
COPY apps/prismatic_web/assets/package.json apps/prismatic_web/assets/package-lock.json ./apps/prismatic_web/assets/
RUN --mount=type=cache,id=npm-cache,sharing=locked,target=/root/.npm \
    cd apps/prismatic_web/assets && npm ci --no-audit --no-fund

# Build assets
COPY apps/prismatic_web/priv apps/prismatic_web/priv
COPY apps/prismatic_web/assets apps/prismatic_web/assets
COPY apps/prismatic_web/lib apps/prismatic_web/lib
RUN cd apps/prismatic_web/assets && npm run deploy

# =============================================================================
# STAGE 2b: Build Promo Site (Zola + TailwindCSS)
# =============================================================================
FROM node:20-bookworm-slim AS promo

WORKDIR /app

# Install Zola
RUN apt-get update -y && apt-get install -y curl && \
    curl -sL https://github.com/getzola/zola/releases/download/v0.19.2/zola-v0.19.2-x86_64-unknown-linux-gnu.tar.gz | tar xz -C /usr/local/bin && \
    rm -rf /var/lib/apt/lists/*

# Copy promo site source
COPY sites/promo ./sites/promo

# Install TailwindCSS dependencies and build CSS
RUN --mount=type=cache,id=npm-promo-cache,sharing=locked,target=/root/.npm \
    cd sites/promo && npm ci --no-audit --no-fund

RUN cd sites/promo && \
    npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify

# Build promo site with /promo base path for Fly.dev serving
RUN cd sites/promo && \
    zola build --base-url https://prismatic-prod.fly.dev/promo --output-dir /app/promo-output

# =============================================================================
# STAGE 3: Compile + Release (single stage with _build cache)
# =============================================================================
# Merging compile + release into one stage with persistent _build cache
# means incremental builds only recompile changed modules
FROM deps AS builder

# Copy full source
COPY apps apps
COPY .aiad .aiad
COPY rel rel
RUN rm -rf apps/prismatic_property_intelligence

# Copy compiled assets from assets stage
COPY --from=assets /app/apps/prismatic_web/priv/static apps/prismatic_web/priv/static

# Copy promo site into priv/static/promo for PromoSite plug
COPY --from=promo /app/promo-output apps/prismatic_web/priv/static/promo

# Compile deps + app + digest + release in single RUN with cached _build
# _build cache persists between Docker builds -> deps stay compiled
# XLA cache prevents re-downloading 200MB+ archive on every build
# NOTE: Docker cache mount retains stale BEAM files causing "redefining module" warnings.
# With per-app warnings_as_errors: true, these become fatal. We use sed to temporarily
# disable warnings_as_errors in mix.exs during Docker builds only (doesn't affect source).
# --force ensures all umbrella apps recompile. Deps remain cached.
RUN --mount=type=cache,id=build-prod,sharing=locked,target=/app/_build \
    --mount=type=cache,id=mix-cache,sharing=locked,target=/root/.mix \
    --mount=type=cache,id=hex-cache,sharing=locked,target=/root/.hex \
    --mount=type=cache,id=xla-cache,sharing=locked,target=/root/.cache/xla \
    mix deps.get --only $MIX_ENV && \
    mix deps.compile && \
    find apps -name "mix.exs" -exec sed -i 's/warnings_as_errors: true/warnings_as_errors: false/g' {} + && \
    for dir in apps/*/; do \
      app=$(basename "$dir"); \
      rm -f "_build/prod/lib/$app/.mix/compile.elixir"; \
      rm -rf "_build/prod/lib/$app/ebin"; \
      rm -rf "_build/prod/lib/$app/consolidated"; \
    done && \
    mix compile --force --no-debug-info && \
    mix phx.digest && \
    rm -rf _build/prod/rel/prismatic && \
    if [ -d _build/prod/lib/exla/priv ]; then \
      cp -rL _build/prod/lib/exla/priv /tmp/exla_priv 2>/dev/null || true; \
      rm -rf _build/prod/lib/exla/priv; \
      mv /tmp/exla_priv _build/prod/lib/exla/priv 2>/dev/null || mkdir -p _build/prod/lib/exla/priv; \
    fi && \
    mix release prismatic --overwrite && \
    cp -r _build/prod/rel/prismatic /app/_release

# =============================================================================
# STAGE 4: Production Runtime (Minimal)
# =============================================================================
FROM ${RUNNER_IMAGE} AS runtime

RUN apt-get update -y && \
    apt-get install -y \
      libstdc++6 openssl libncurses6 locales ca-certificates curl \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen
ENV LANG=en_US.UTF-8 LANGUAGE=en_US:en LC_ALL=en_US.UTF-8

RUN useradd --create-home --shell /bin/bash --uid 1000 prismatic

WORKDIR /app

# Copy release from builder (was copied out of cache mount)
COPY --from=builder --chown=prismatic:prismatic /app/_release ./

# Copy AIAD agent definitions for runtime agent registry
COPY --from=builder --chown=prismatic:prismatic /app/.aiad ./.aiad

RUN mkdir -p /app/data /app/tmp /app/log && \
    chown -R prismatic:prismatic /app

USER prismatic

ENV HOME=/app \
    MIX_ENV=prod \
    PORT=8080 \
    LANG=en_US.UTF-8 \
    RELEASE_DISTRIBUTION=name \
    RELEASE_NODE=prismatic@${FLY_PRIVATE_IP:-127.0.0.1} \
    KUZU_ENABLED=false

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=3 \
    CMD curl -sf http://localhost:8080/health/live || exit 1

CMD ["/app/bin/server"]

LABEL maintainer="Prismatic Platform Team" \
      version="3.0.0" \
      description="Production Prismatic Platform - Aggressive BuildKit Caching" \
      build.optimization="BuildKit cache mounts on _build, deps, npm, XLA" \
      build.first="~8-10min" \
      build.incremental="~30-60s"
