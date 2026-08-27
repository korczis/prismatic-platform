---
description: Phoenix, LiveView a HEEx — mount, assigns, live_session a hygiena CSS podle FLLM.
paths:
  - "apps/prismatic_web/**/*.ex"
  - "apps/prismatic_web/**/*.heex"
  - "apps/**/lib/**/*_live.ex"
  - "apps/**/lib/**/*_live/**/*.ex"
---

# Phoenix / LiveView

## Mount a assigns

- Dvoufázový mount: `if connected?(socket), do: load_data(), else: skeleton()`. První mount běží
  bez WebSocketu — drahá práce v něm zdvojnásobí zátěž a zpozdí první vykreslení.
- **Past `attr default: nil` + `assign_new`**: když komponenta deklaruje `attr :x, default: nil`,
  assign se vytvoří s hodnotou `nil`, a `assign_new/3` ho proto **přeskočí**. Výsledek je tiše mrtvá
  hodnota. Buď vynech `default:`, nebo nepoužívej `assign_new` pro týž klíč.
- V HEEx používej pro obyčejné mapy `Map.get/2`, ne přístup přes tečku — u mapy bez klíče
  vyhodí tečková notace `KeyError` až za běhu v šabloně.

## Routing

- Odkazy v jedné navigaci musí zůstat ve stejném `live_session`. Přechod mezi `live_session` shodí
  WebSocket a udělá plný reload — z `live_patch` se stane skok.
- `live_session` bloky jsou v `apps/prismatic_web/lib/prismatic_web/router.ex`.

## CSS (FLLM)

Vynucuje `apps/prismatic/lib/mix/tasks/check/doctrines/fllm.ex`:

- Žádné `style="..."` s `background`/`color`/`font`/`margin`/`padding`/`width`/`height`.
- Žádné `<style>` bloky v šablonách a žádné vlastní CSS třídy — používej Flowbite a Tailwind utility.

## Vizualizace

Grafový stack je fixovaný na **Chart.js**, **Cytoscape.js** a **p5.js**. Nové vizualizace stav
pomocí nich; nepřidávej další knihovnu. (`d3` je v `package.json` jako legacy závislost — nestav na ní.)
