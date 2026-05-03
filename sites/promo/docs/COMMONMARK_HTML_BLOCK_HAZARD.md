# CommonMark HTML Block Blank-Line Hazard

**Status**: GUARDED — `mix promo.fix_links --passes=raw_html_blank_line` runs in `mix promo.fix_links` default pass set
**Severity**: P1 (silent widget breakage on production glossary pages)
**Affected parser**: pulldown-cmark (Zola 0.20+) and any CommonMark 0.30 implementation
**First observed**: 2026-05-03 — 23 glossary pages (Alpine.js x-data widgets) shipped broken
**Auditor**: Claude (Opus 4.7)

---

## CZ — Manažerské shrnutí

Promo site používá raw HTML uvnitř markdown souborů pro vložení interaktivních widgetů (Alpine.js komponenty pro Window of Tolerance, fitness-score gauge, Window of Tolerance interaktivu, atd.). CommonMark má specifické pravidlo o tom, kdy raw HTML zůstává HTML a kdy se rozpadá zpátky do markdownu — a tohle pravidlo opakovaně produkuje produkční chyby, kdy uživatel vidí escapovaný `<pre><code>` blok místo živého widgetu.

**Konkrétní pravidlo**: HTML block typu 6 (block-level tag jako `<div>`, `<section>` na začátku řádku) zůstává otevřený **dokud parser nenarazí na první prázdný řádek**. Po prázdném řádku se obnoví standardní markdown pravidla. Pokud následující řádek má **odsazení ≥4 mezery**, CommonMark to interpretuje jako *indented code block* — a zbytek autorova "HTML" se vyrenderuje jako escapovaný kód.

**Reálný incident (2026-05-03)**: 23 glossary widgetů (window-of-tolerance, hyperarousal, hypoarousal, trauma-spectrum, …) renderovalo svoje tlačítka, SVG diagramy a panely výsledků jako escapovaný kód místo živého HTML. Příčina: prázdné řádky oddělující sub-bloky uvnitř `<div x-data="…()">…</div>` plus konvenční 4-mezerové odsazení každého potomka. Detekce zabrala dva měsíce (widgety byly latentně rozbité od původního commitu).

**Prevence**: nový `mix promo.fix_links` pass `raw_html_blank_line` detekuje všechny instance vzoru, automaticky odstraňuje problematické prázdné řádky, a je součástí defaultního pass setu. Pre-commit hook + CI gate vidí porušení a zablokují merge. Detekce + autofix běží na všech 4848 markdown souborech v `priv/content/` v <1s.

---

## EN — Technical Body

### 1. Problem Statement

CommonMark spec, [section 4.6 "HTML blocks"](https://spec.commonmark.org/0.30/#html-blocks), defines seven types of HTML block. Type 6 is the loose interpretation:

> A line beginning with the string `<` followed by a complete tag from this set: `address`, `article`, `aside`, `base`, `basefont`, `blockquote`, `body`, `caption`, `center`, `col`, `colgroup`, `dd`, `details`, `dialog`, `dir`, `div`, `dl`, `dt`, `fieldset`, `figcaption`, `figure`, `footer`, `form`, `frame`, `frameset`, `h1`–`h6`, `head`, `header`, `hr`, `html`, `iframe`, `legend`, `li`, `link`, `main`, `menu`, `menuitem`, `nav`, `noframes`, `ol`, `optgroup`, `option`, `p`, `param`, `section`, `source`, `summary`, `table`, `tbody`, `td`, `tfoot`, `th`, `thead`, `title`, `tr`, `track`, `ul`...
>
> **End condition: line is followed by a blank line.**

So a `<div class="…" x-data="…()">…</div>` block in markdown stays an HTML block ONLY UNTIL a blank line appears. After that blank, regular markdown parsing resumes. If the next non-blank line is indented ≥4 spaces, CommonMark calls it an indented code block (spec section 4.4) — escapes the HTML and wraps it in `<pre><code>`.

### 2. Real-World Incident (2026-05-03)

The deployed `https://prismatic-reality-com.github.io/prismatic-promo/glossary/window-of-tolerance/` page rendered the interactive widget as a code block:

```
<pre><code data-lang="plain">
&lt;div class="flex flex-wrap gap-2 mb-6"&gt;
    &lt;button @click="arousal = 50" …&gt;Optimal&lt;/button&gt;
    &lt;button @click="arousal = 70" …&gt;Edge of Hyper&lt;/button&gt;
    …
</code></pre>
```

The Alpine.js library was loaded correctly, but there was no real `<button>` to bind `@click` to.

**Source markdown** (excerpt — the buggy structure):

```markdown
<div class="bg-gray-800 rounded-xl …" x-data="windowOfTolerance()">
    <div class="mb-6">
        <input type="range" …/>
    </div>

    <div class="flex flex-wrap gap-2 mb-6">          ← 4-space indent + preceded by blank line
        <button @click="arousal = 50">Optimal</button>
```

The blank line between the two inner `<div>`s closed the outer HTML block. The next 4-space-indented line then started an indented code block that swallowed all the buttons, the SVG diagram, the result panel, and the zone messages — everything to the closing `</div>`.

**Scope**: 23 glossary pages had the same exact pattern. They had been latently broken for two months before being noticed.

### 3. Detection

Pass module: `Mix.Tasks.Promo.Passes.RawHtmlBlankLine` (in `apps/prismatic_web/lib/mix/tasks/promo/passes/raw_html_blank_line.ex`)

For every recognized HTML block in the prose stream of each markdown file:

1. Identify the first line as opening (e.g. `<div…>` at column 0).
2. Track depth of `<div>` opens minus closes to find the matching `</div>` at column 0.
3. Within that block, flag every blank line that is immediately followed by a non-blank line indented ≥4 spaces (or by tab).

Recognized block-level tags: `div`, `section`, `article`, `aside`, `nav`, `form`, `header`, `footer`, `details`, `dialog`, `table`.

Per-file exemption marker: `<!-- NLLB:HTML_BLANK_OK -->` (use only when blank lines are intentional, e.g. a doc page demonstrating the bug itself).

### 4. Auto-fix

In write mode the pass deletes the offending blank lines. The lines between the deleted blanks were already pure HTML and continue rendering as HTML — the whole block becomes one continuous CommonMark type-6 HTML block again.

Run manually:

```bash
mix promo.fix_links --check --passes=raw_html_blank_line   # detect-only
mix promo.fix_links         --passes=raw_html_blank_line   # autofix
mix promo.fix_links --check                                  # full default pass set (incl. this one)
```

### 5. Prevention Layers

| Layer                      | Mechanism                                                                          |
|----------------------------|------------------------------------------------------------------------------------|
| Pre-commit (advisory)      | `mix promo.fix_links --check` runs in `mix check.precommit` chain (NLLB enforcement) |
| CI (blocking)              | `mix promo.fix_links --check` in `mix check.doctrines` (NLLB pillar)               |
| Author awareness            | This document + `RawHtmlBlankLine.@moduledoc`                                      |
| Test (regression)          | `apps/prismatic_web/test/mix/tasks/promo/passes/raw_html_blank_line_test.exs` (11 tests, including the exact window-of-tolerance regression) |

### 6. Author Guidance

When embedding raw HTML widgets in a markdown content file:

**DO**: Keep the block continuous (no internal blank lines).

```markdown
<div class="widget" x-data="component()">
    <div class="row">
        <button>A</button>
    </div>
    <div class="row">
        <button>B</button>
    </div>
</div>
```

**DON'T**: Use blank lines for visual grouping inside a wrapper div.

```markdown
<div class="widget" x-data="component()">
    <div class="row">
        <button>A</button>
    </div>

    <div class="row">                                ← bug-pattern
        <button>B</button>
    </div>
</div>
```

**Alternative**: If you really want vertical breathing room, use HTML comments:

```markdown
<div class="widget" x-data="component()">
    <div class="row">
        <button>A</button>
    </div>
    <!-- next row -->
    <div class="row">
        <button>B</button>
    </div>
</div>
```

HTML comments are part of the HTML block content — they do not terminate it.

### 7. Why Not Just Disable Indented Code Blocks?

CommonMark allows turning off indented code blocks (`disable_indented_code_blocks` extension), and Zola exposes that knob. Disabling it would mask this bug class but break legitimate indented-code-block authoring elsewhere in the site (kompendium technique pages use them). Keeping the bug visible and auto-fixing the source is the correct trade-off.

### 8. Related

- [`ALPINE_MINIFY_HAZARD.md`](./ALPINE_MINIFY_HAZARD.md) — sibling hazard around Zola's `minify_html` and Alpine.js `:attr` shorthand
- `.aiad/policies/nllb-no-link-left-behind.policy.md` — NLLB doctrine (this pass is now part of NLLB enforcement)
- `apps/prismatic_web/lib/mix/tasks/promo/passes/raw_html_blank_line.ex` — implementation
- `apps/prismatic_web/test/mix/tasks/promo/passes/raw_html_blank_line_test.exs` — regression tests
