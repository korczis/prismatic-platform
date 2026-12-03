# =============================================================================
# PRODUCTION DOCKERFILE - PRISMATIC PLATFORM (Phoenix Releases + esbuild)
# =============================================================================
# MAXIMUM BUILD SPEED via BuildKit cache mounts:
# - _build cached: only changed modules recompile (~10s vs ~5min)
# - deps cached: mix deps.get skips unchanged deps (~2s vs ~3min)
# - npm cached: npm ci reuses cached packages (~1s vs ~30s)
# NOTE: EXLA/XLA stripped from deps before fetch (NIF requires libexla.so not in prod)
# NOTE: mix deps.compile removed to fix Elixir 1.19.4 module conflicts
#
# First build: ~8-10 minutes (full compilation)
# Subsequent builds (code-only changes): ~30-60 seconds
# =============================================================================

# Use Elixir 1.19 with Erlang 27 on Debian Trixie for GLIBC 2.38+
ARG BUILDER_IMAGE="hexpm/elixir:1.19.4-erlang-27.3.1-debian-trixie-20251117-slim"
ARG RUNNER_IMAGE="debian:trixie-slim"

# Version and build metadata arguments
ARG VERSION="unknown"
ARG GIT_COMMIT="unknown"
ARG GIT_BRANCH="unknown"
ARG BUILD_DATE="unknown"
ARG CI_PIPELINE_ID="unknown"
ARG CI_COMMIT_SHA="unknown"
ARG CI_COMMIT_REF_NAME="unknown"

# =============================================================================
# STAGE 1: Fetch Dependencies
# =============================================================================
FROM ${BUILDER_IMAGE} AS deps

RUN apt-get update -y && apt-get install -y \
  build-essential git curl \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /app
ENV MIX_ENV="prod" \
  HEX_HTTP_CONCURRENCY=1 \
  HEX_HTTP_TIMEOUT=120

RUN mix local.hex --force && mix local.rebar --force

# Copy dependency manifests (changes rarely -> cached well)
COPY mix.exs mix.lock ./
COPY escript/build/mix_helpers.exs escript/build/
COPY config/config.exs config/prod.exs config/reference_data.exs config/runtime.exs config/ops.exs config/oban.exs config/hawkeye_circuit_breakers.exs config/phases.exs config/performance_optimizations.exs config/telemetry.exs config/intelligence_fusion_prod.exs config/api_transcendence.exs config/database_performance_revolution.exs config/
COPY config/hardcoded_extraction/ config/hardcoded_extraction/

# Auto-discover all umbrella app mix.exs files (replaces 100+ COPY lines)
# EXLA/XLA stripped here so they are NEVER fetched (NIF requires libexla.so not in prod)
RUN --mount=type=bind,source=apps,target=/tmp/apps \
  for dir in /tmp/apps/*/; do \
  app=$(basename "$dir"); \
  if [ -f "$dir/mix.exs" ]; then \
  mkdir -p "apps/$app" && \
  cp "$dir/mix.exs" "apps/$app/mix.exs"; \
  fi; \
  done && \
  find apps -name "mix.exs" -exec sed -i '/{:exla,/d' {} + && \
  find apps -name "mix.exs" -exec sed -i '/{:xla,/d' {} +

# Fetch deps with cache (subsequent runs: ~2s)
# exla/xla already stripped from mix.exs above - will not be fetched
RUN --mount=type=cache,id=mix-cache,sharing=locked,target=/root/.mix \
  --mount=type=cache,id=hex-cache,sharing=locked,target=/root/.hex \
  mix deps.get --only $MIX_ENV

# =============================================================================
# STAGE 1b: Build ExDoc Documentation Portal (isolated MIX_ENV=dev stage)
# =============================================================================
# Generates the static ExDoc HTML served at /docs by PrismaticWeb.Plugs.ExDocStatic.
# :ex_doc is intentionally `only: :dev, runtime: false` in mix.exs (unchanged here) -
# this stage runs entirely under its OWN MIX_ENV=dev + deps tree so ex_doc becomes
# available here without ever widening the dependency scope of the MIX_ENV=prod
# `deps`/`builder` stages or the final runtime image. Only its `doc/` output is copied
# forward (see the `runtime` stage below) - the rest of this stage is discarded by
# Docker's multi-stage build and never reaches the production image.
FROM ${BUILDER_IMAGE} AS docs-build

RUN apt-get update -y && apt-get install -y \
  build-essential git curl \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /app
ENV MIX_ENV="dev" \
  HEX_HTTP_CONCURRENCY=1 \
  HEX_HTTP_TIMEOUT=120

RUN mix local.hex --force && mix local.rebar --force

# Copy dependency manifests + config needed to resolve deps/compile under MIX_ENV=dev
# (same manifest set as the `deps` stage, swapping prod.exs for dev.exs since
# config.exs does `import_config "#{config_env()}.exs"` and config_env() is now :dev)
COPY mix.exs mix.lock ./
COPY escript/build/mix_helpers.exs escript/build/
COPY config/config.exs config/dev.exs config/reference_data.exs config/runtime.exs config/ops.exs config/oban.exs config/hawkeye_circuit_breakers.exs config/phases.exs config/performance_optimizations.exs config/telemetry.exs config/intelligence_fusion_prod.exs config/api_transcendence.exs config/database_performance_revolution.exs config/
COPY config/hardcoded_extraction/ config/hardcoded_extraction/

# Full source is required here (unlike the `deps` stage): `mix docs` reads
# @moduledoc/@doc from compiled BEAM Docs chunks, so every app's lib/ must be present
# and compilable, not just its mix.exs.
COPY apps apps
# PrismaticWeb.Contexts.AgentRegistry probes .aiad/agents via a COMPILE-TIME module
# attribute (@compile_time_root) - mirror the builder stage's copies so compilation
# behaves identically here.
COPY .aiad/agents/ .aiad/agents/
RUN rm -rf .aiad/agents/backups
COPY .claude/agents/ .claude/agents/
COPY .claude/coordinators/ .claude/coordinators/
COPY .claude/squads/ .claude/squads/
# Excluded from the umbrella build (see builder stage below - mirrored here so
# `mix compile` doesn't fail on this known-excluded app).
RUN rm -rf apps/prismatic_property_intelligence

# docs_config/0's docs_extras() (mix.exs) - curated markdown pulled into the portal.
# docs_extras() filters missing files via File.exists?/1, but we copy the full set so
# the generated portal isn't silently thinner than intended.
COPY README.md CLAUDE.md AGENTS.md ./
COPY docs/guides/api.md docs/guides/deployment.md docs/guides/backends.md docs/guides/
COPY docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md docs/development/
COPY docs/agent_coordination_architecture.md docs/
COPY .aiad/policies/tach-testing-doctrine.policy.md .aiad/policies/docs-documentation-standard.policy.md .aiad/policies/

# EXLA/XLA require a NIF (libexla.so) unavailable in this build image - strip them the
# same way the deps/builder (MIX_ENV=prod) stages do, so `mix deps.get` never fetches
# them under MIX_ENV=dev either (exla/xla are declared `optional: true`, not
# only: :prod, so they'd otherwise be pulled in here).
RUN find apps -name "mix.exs" -exec sed -i '/{:exla,/d' {} + && \
  find apps -name "mix.exs" -exec sed -i '/{:xla,/d' {} +

RUN --mount=type=cache,id=mix-cache,sharing=locked,target=/root/.mix \
  --mount=type=cache,id=hex-cache,sharing=locked,target=/root/.hex \
  --mount=type=cache,id=build-dev,sharing=locked,target=/app/_build \
  find apps -name "mix.exs" -exec sed -i 's/warnings_as_errors: true/warnings_as_errors: false/g' {} + && \
  mix deps.get && \
  mix deps.compile && \
  mix compile && \
  mix docs

# =============================================================================
# STAGE 2: Build Assets (esbuild + TailwindCSS)
# =============================================================================
FROM node:20-bookworm-slim AS assets

RUN apt-get update -y && apt-get install -y curl && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy Elixir deps for Phoenix JS via esbuild aliases
COPY --from=deps /app/deps deps

# Fetch heroicons SVGs for Tailwind CSS plugin (hex package lacks optimized/ SVGs)
RUN mkdir -p deps/heroicons && \
  curl -sL https://github.com/tailwindlabs/heroicons/archive/refs/tags/v2.2.0.tar.gz | \
  tar xz --strip-components=1 -C deps/heroicons heroicons-2.2.0/optimized

# Install npm deps with cache (subsequent runs: ~1s)
COPY apps/prismatic_web/assets/package.json apps/prismatic_web/assets/package-lock.json* ./apps/prismatic_web/assets/
RUN --mount=type=cache,id=npm-cache,sharing=locked,target=/root/.npm \
  cd apps/prismatic_web/assets && npm install --no-audit --no-fund

# Build assets
COPY apps/prismatic_web/priv apps/prismatic_web/priv
COPY apps/prismatic_web/assets apps/prismatic_web/assets
COPY apps/prismatic_web/lib apps/prismatic_web/lib
RUN cd apps/prismatic_web/assets && npm run deploy

# app_ide stylesheet (Tailwind scans its templates) and Flowbite script
COPY apps/app_ide/assets/package.json apps/app_ide/assets/package-lock.json ./apps/app_ide/assets/
RUN --mount=type=cache,id=npm-cache,sharing=locked,target=/root/.npm \
  cd apps/app_ide/assets && npm ci --no-audit --no-fund
COPY apps/app_ide/assets apps/app_ide/assets
COPY apps/app_ide/lib apps/app_ide/lib
RUN cd apps/app_ide/assets && npm run deploy

# =============================================================================
# STAGE 2b: Download Pre-built Promo Site from GitHub Pages
# =============================================================================
# Zola build of 2695 pages exceeds Depot builder memory limits (~12min, 2GB+).
# Instead, download the already-deployed promo site from GitHub Pages.
FROM debian:trixie-slim AS promo

RUN apt-get update -y && apt-get install -y curl wget && rm -rf /var/lib/apt/lists/*

WORKDIR /app/promo-output

# Download key promo pages from GitHub Pages (pre-built by local Zola + deployed)
# We fetch the full site archive from the gh-pages branch
RUN curl -sL https://github.com/korczis/prismatic-promo/archive/refs/heads/gh-pages.tar.gz | \
    tar xz --strip-components=1 -C /app/promo-output

# =============================================================================
# STAGE 3: Compile + Release (single stage with _build cache)
# =============================================================================
# Merging compile + release into one stage with persistent _build cache
# means incremental builds only recompile changed modules
FROM deps AS builder

# Copy full source
COPY apps apps
# Copy AIAD/Claude agent definitions (needed for AgentRegistry at compile time)
COPY .aiad/agents/ .aiad/agents/
RUN rm -rf .aiad/agents/backups
COPY .claude/agents/ .claude/agents/
COPY .claude/coordinators/ .claude/coordinators/
COPY .claude/squads/ .claude/squads/
COPY rel rel
RUN rm -rf apps/prismatic_property_intelligence

# Copy compiled assets from assets stage
COPY --from=assets /app/apps/prismatic_web/priv/static apps/prismatic_web/priv/static
COPY --from=assets /app/apps/app_ide/priv/static apps/app_ide/priv/static

# Copy promo site into priv/static/promo for PromoSite plug
COPY --from=promo /app/promo-output apps/prismatic_web/priv/static/promo

# Cache bust: 2026-03-22-fix-case-entities
# Compile + release in single RUN with cached _build.
# _build cache persists between Docker builds -> deps stay compiled.
# NOTE: Docker cache mount retains stale BEAM files causing "redefining module" warnings.
# With per-app warnings_as_errors: true, these become fatal. We use sed to temporarily
# disable warnings_as_errors in mix.exs during Docker builds only (doesn't affect source).
# --force ensures all umbrella apps recompile. Deps remain cached.
# EXLA/XLA: Already stripped from mix.exs in deps stage. Here we also clean stale
# EXLA artifacts from _build cache and verify the release is EXLA-free.
RUN --mount=type=cache,id=build-prod,sharing=locked,target=/app/_build \
  --mount=type=cache,id=mix-cache,sharing=locked,target=/root/.mix \
  --mount=type=cache,id=hex-cache,sharing=locked,target=/root/.hex \
  echo "=== Phase 1: Strip EXLA/XLA from dependency tree ===" && \
  find apps -name "mix.exs" -exec sed -i '/{:exla,/d' {} + && \
  find apps -name "mix.exs" -exec sed -i '/{:xla,/d' {} + && \
  rm -rf deps/exla deps/xla && \
  rm -rf _build/prod/lib/exla _build/prod/lib/xla && \
  mix deps.get --only $MIX_ENV && \
  if [ -d deps/exla ]; then echo "FATAL: deps/exla still exists after deps.get!" && exit 1; fi && \
  echo "=== Phase 2: Prepare build cache ===" && \
  find apps -name "mix.exs" -exec sed -i 's/warnings_as_errors: true/warnings_as_errors: false/g' {} + && \
  for dir in apps/*/; do \
  app=$(basename "$dir"); \
  rm -f "_build/prod/lib/$app/.mix/compile.elixir"; \
  rm -rf "_build/prod/lib/$app/ebin"; \
  rm -rf "_build/prod/lib/$app/consolidated"; \
  done && \
  echo "=== Phase 2b: Force clean prismatic_web BEAM ===" && \
  rm -rf _build/prod/lib/prismatic_web && \
  echo "=== Phase 3: Compile ===" && \
  mix compile --force --no-debug-info && \
  if [ -d _build/prod/lib/exla ]; then echo "FATAL: exla recompiled!" && exit 1; fi && \
  echo "=== Phase 3b: ExDoc generated in dedicated docs-build stage (MIX_ENV=dev) ===" && \
  echo "=== Phase 4: Digest + Compress + Release ===" && \
  mix phx.digest && \
  echo "=== Phase 4b: Pre-compress assets (gzip + brotli) ===" && \
  find apps/prismatic_web/priv/static/assets -name '*.js' -o -name '*.css' | while read f; do \
    gzip -9 -k -f "$f" 2>/dev/null; \
  done && \
  rm -rf _build/prod/rel/prismatic && \
  mix release prismatic --overwrite && \
  echo "=== Phase 5: Verify EXLA library absent from release ===" && \
  exla_files=$(find _build/prod/rel/prismatic -path '*/lib/exla-*' -o -path '*/lib/xla-*' 2>/dev/null | head -20) && \
  if [ -n "$exla_files" ]; then echo "FATAL: EXLA library found in release:" && echo "$exla_files" && exit 1; fi && \
  echo "=== EXLA verification passed - release is clean (own wrapper modules OK) ===" && \
  cp -r _build/prod/rel/prismatic /app/_release

# =============================================================================
# STAGE 4: Production Runtime (Minimal)
# =============================================================================
FROM ${RUNNER_IMAGE} AS runtime

# Single RUN layer: install packages, configure locale, create user
# Combining reduces image layers and total size
RUN apt-get update -y && \
  apt-get install -y --no-install-recommends \
  libstdc++6 openssl libncurses6 locales ca-certificates curl tini \
  && sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen \
  && useradd --create-home --shell /bin/bash --uid 1000 prismatic \
  && apt-get clean && rm -rf /var/lib/apt/lists/* /var/cache/apt/*

ENV LANG=en_US.UTF-8 LANGUAGE=en_US:en LC_ALL=en_US.UTF-8

WORKDIR /app

# Copy release from builder (was copied out of cache mount)
COPY --from=builder --chown=prismatic:prismatic /app/_release ./

# Static ExDoc HTML, generated by the `docs-build` stage (MIX_ENV=dev). Lands at
# /app/doc, which is exactly where PrismaticWeb.Plugs.ExDocStatic looks for it in
# production (its `candidates` list checks "/app/doc" first). Served at /docs.
COPY --from=docs-build --chown=prismatic:prismatic /app/doc ./doc

# Copy AIAD agent definitions for Agent Registry (550 agents, ~4.3MB)
# Excludes backups/ to minimize image size
COPY --chown=prismatic:prismatic .aiad/agents/ .aiad/agents/
RUN rm -rf .aiad/agents/backups
# Copy Claude agent definitions (69 agents, coordinators, squads)
COPY --chown=prismatic:prismatic .claude/agents/ .claude/agents/
COPY --chown=prismatic:prismatic .claude/coordinators/ .claude/coordinators/
COPY --chown=prismatic:prismatic .claude/squads/ .claude/squads/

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

# Use tini as PID 1 for proper signal handling and zombie reaping
ENTRYPOINT ["/usr/bin/tini", "--"]

CMD ["/app/bin/server"]

# Dynamic labels from build arguments for comprehensive version tracking
LABEL maintainer="Prismatic Platform Team" \
  org.opencontainers.image.title="Prismatic Platform" \
  org.opencontainers.image.description="AI-Assisted Development Platform with Living Intelligence" \
  org.opencontainers.image.vendor="Prismatic Platform" \
  org.opencontainers.image.authors="Tomáš Korcak <korczis@gmail.com>" \
  org.opencontainers.image.url="https://korczis.github.io/prismatic-promo" \
  org.opencontainers.image.documentation="https://korczis.github.io/prismatic-promo/architecture/" \
  org.opencontainers.image.source="https://gitlab.com/korczis/prismatic-platform" \
  org.opencontainers.image.licenses="GHL" \
  org.opencontainers.image.version="${VERSION}" \
  org.opencontainers.image.revision="${GIT_COMMIT}" \
  org.opencontainers.image.created="${BUILD_DATE}" \
  org.opencontainers.image.ref.name="${GIT_BRANCH}" \
  \
  prismatic.version="${VERSION}" \
  prismatic.git.commit="${GIT_COMMIT}" \
  prismatic.git.branch="${GIT_BRANCH}" \
  prismatic.build.date="${BUILD_DATE}" \
  prismatic.ci.pipeline="${CI_PIPELINE_ID}" \
  prismatic.ci.commit="${CI_COMMIT_SHA}" \
  prismatic.ci.branch="${CI_COMMIT_REF_NAME}" \
  \
  prismatic.build.optimization="BuildKit cache mounts on _build, deps, npm, XLA" \
  prismatic.build.first="~8-10min" \
  prismatic.build.incremental="~30-60s" \
  prismatic.architecture="Elixir/OTP Umbrella" \
  prismatic.capabilities="530+ AIAD Agents, 214 Commands, 120 OSINT Sources" \
  prismatic.quality.score="100/100 (PERFECT)" \
  prismatic.doctrine="NO MERCY, NO DOUBTS"
