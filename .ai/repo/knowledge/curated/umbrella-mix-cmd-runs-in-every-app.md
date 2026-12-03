---
schema: knowledge/v1
id: umbrella-mix-cmd-runs-in-every-app
kind: knowledge
class: lesson
title: In the umbrella, mix cmd runs in every child app; call one app's npm step from a function alias
description: How the umbrella asset aliases build app_ide's compiled Tailwind without running npm in all apps.
status: verified
epistemics: observed
date: 2026-12-03
tags:
  - mix
  - umbrella
  - assets
  - tailwind
provenance:
  origin: authored
  derived_from:
    - file:mix.exs
    - file:apps/app_ide/mix.exs
    - file:apps/app_ide/assets/package.json
relations:
  - type: documents
    target: file:mix.exs
---

# mix cmd in the umbrella runs in every child app

From the umbrella root, `mix cmd <command>` runs the command once in every child app. It has
no `--app` option (that belongs to `mix do --app`), and `--cd` is accepted only outside
umbrella projects. An alias such as `"cmd --cd apps/app_ide/assets npm run build"` in the root
`mix.exs` is therefore wrong in both ways.

The root `assets.setup`, `assets.build` and `assets.deploy` aliases call app_ide's npm steps
through a private function alias, `app_ide_assets/2`. It runs `Mix.shell().cmd/2` with
`cd: apps/app_ide/assets` and raises on a non-zero exit. Inside `apps/app_ide/mix.exs` itself,
`cmd --cd assets ...` is correct, because the app is not an umbrella.

Related facts from the same change (#2232, !208):

- app_ide's stylesheet is built by npm (`tailwindcss` 3.4.13 and `flowbite` 2.5.2, pinned in
  `apps/app_ide/assets/package.json`), not by `mix tailwind`. `mix tailwind` first runs
  `loadpaths`, which compiles every dependency; in a fresh worktree under load that took more
  than 15 minutes.
- The dev watcher (`npm run watch`) is configured only when
  `apps/app_ide/assets/node_modules/.bin` exists, so a checkout without `mix assets.setup`
  still boots.
- The Playwright project `app-ide` exists only when `APP_IDE_URL` names a running app_ide
  endpoint. `APP_IDE_CHANNEL=chrome` uses the installed Chrome when the bundled browser
  revision is missing.

## Verified

2026-12-03: `mix help cmd` (Elixir 1.19) documents `mix do --app` and the umbrella `--cd`
limit; app_ide ExUnit 30/30 and Playwright `--project=app-ide` 2/2 against the running
endpoint, failing with `app.css` or `flowbite.min.js` removed.
