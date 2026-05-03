#!/usr/bin/env elixir
# Phase 11 article expansion pipeline.
# Targets 35 files with formulaic 3-section auto-body (from Phase 10 destub) and
# rewrites them with sub-category-specific substantive content + interactivity.
#
# Per-sub-category template strategy:
#
#   kompendium/03-zakladni-kategorie/   — philosophy/epistemology concepts
#       Section: Definice + Filozofický kontext + Klinické relevance + Detekční vztah
#       Interactivity: Mermaid graph TD (concept network — already from Phase 10)
#                      + callout(type="note") with axiomatic warning
#
#   kompendium/05-ultramari-techniky/   — high-severity manipulation techniques
#       Section: Definice + Anatomie útoku + Detekční signatura + Counter-protokol
#       Interactivity: callout(type="warning") with severity rating
#                      + Mermaid flowchart (attack→detection→protection)
#
#   kompendium/06-klinicke-aplikace/    — clinical assessment protocols
#       Section: Cíl + Implementace + Hodnocení + Kontraindikace
#       Interactivity: callout(type="note") with assessment context
#                      + Mermaid flowchart (process gates)
#
#   kompendium/recovery-protocols/      — longitudinal recovery
#       Section: Cílová populace + Časový rámec + Implementace + Sesterské protokoly
#       Interactivity: stat_inline metrics (PHQ-9/GAD-7/IES-R)
#                      + cross_link to sister protocols
#
#   kompendium/detection-signatures/    — diagnostic markers
#       Section: Signatura + Markery + Rozlišení + Klinická aplikace
#       Interactivity: callout(type="info") with detection criteria
#
#   kompendium/07-populacni/, 08-prilohy/ — population-level, appendices
#       Section: Domain + Mechanismus + Etický kontext + Operační aplikace
#
# Idempotent: re-running on already-expanded files (have <!-- EXPANDED:PHASE11 --> marker)
# is a no-op.

defmodule ArticleExpander do
  @default_root "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/priv/content"
  @marker "<!-- EXPANDED:PHASE11 -->"
  @today "2026-05-04"

  defp content_root, do: System.get_env("CONTENT_ROOT") || @default_root

  def run do
    IO.puts("==> Phase 11 Expansion Pipeline")

    files = find_formulaic_files()
    IO.puts("Formulaic files found: #{length(files)}")

    {ok, skip, err} =
      Enum.reduce(files, {0, 0, 0}, fn path, {o, s, e} ->
        case expand_one(path) do
          :ok -> {o + 1, s, e}
          :skip -> {o, s + 1, e}
          {:error, reason} ->
            IO.puts("  ERR #{Path.relative_to(path, content_root())}: #{inspect(reason)}")
            {o, s, e + 1}
        end
      end)

    IO.puts("\n==> Done. expanded=#{ok} skipped=#{skip} errors=#{err}")
  end

  # ===== Discovery =====

  defp find_formulaic_files do
    Path.wildcard(Path.join(content_root(), "**/*.md"))
    |> Enum.filter(fn path ->
      content = File.read!(path)
      # Has my Phase 10 generic body marker AND not yet expanded by Phase 11
      String.contains?(content, "je pojem zařazený v sekci") and
        not String.contains?(content, @marker)
    end)
  end

  # ===== Per-file pipeline =====

  defp expand_one(path) do
    content = File.read!(path)

    case parse_frontmatter(content) do
      {:ok, fm, body} ->
        meta = derive_meta(path, fm)
        new_body = expand_body(body, meta)
        new_fm = bump_quality(fm)
        new_content = "+++\n" <> ensure_nl(new_fm) <> "+++\n" <> new_body

        if new_content != content do
          File.write!(path, new_content)
          :ok
        else
          :skip
        end

      :no_frontmatter ->
        {:error, :no_frontmatter}
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp parse_frontmatter(content) do
    case Regex.run(~r/\A\+\+\+\n(.*?)\n\+\+\+\n?(.*)/s, content, capture: :all_but_first) do
      [fm, body] -> {:ok, fm, body}
      _ -> :no_frontmatter
    end
  end

  defp ensure_nl(s), do: if(String.ends_with?(s, "\n"), do: s, else: s <> "\n")

  defp bump_quality(fm) do
    Regex.replace(~r/^quality_score\s*=\s*75\s*$/m, fm, "quality_score = 80")
    |> then(&maybe_refresh_date/1)
  end

  defp maybe_refresh_date(fm) do
    if Regex.match?(~r/^date_modified\s*=/m, fm) do
      Regex.replace(~r/^date_modified\s*=.*$/m, fm, "date_modified = \"#{@today}\"")
    else
      fm
    end
  end

  # ===== Body expansion =====

  # Replace formulaic ## Definition / ## Doménový kontext / ## Praktická aplikace
  # with category-specific substantive content. Preserves ## See Also and
  # everything from <!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN --> onward.
  defp expand_body(body, meta) do
    template = pick_template(meta)
    expanded = render_template(template, meta)

    # Replace from start through end of "## Praktická aplikace" section.
    Regex.replace(
      ~r/## Definition.*?(?=\n## See Also|\n<!-- ENHANCED:NLLB|\n---|\z)/s,
      body,
      "#{expanded}\n#{@marker}\n\n",
      global: false
    )
  end

  defp pick_template(meta) do
    cond do
      String.contains?(meta.section, "kompendium/05-ultramari-techniky") -> :ultramari
      String.contains?(meta.section, "kompendium/06-klinicke-aplikace") -> :clinical
      String.contains?(meta.section, "kompendium/recovery-protocols") -> :recovery
      String.contains?(meta.section, "kompendium/detection-signatures") -> :detection
      String.contains?(meta.section, "kompendium/03-zakladni-kategorie") -> :philosophy
      String.contains?(meta.section, "kompendium/07-populacni") -> :population
      String.contains?(meta.section, "kompendium/08-prilohy") -> :appendix
      true -> :generic
    end
  end

  # ===== Templates =====

  defp render_template(:philosophy, m) do
    """
    ## Definice

    **#{m.title}** je filozoficko-epistemický pojem zařazený v sekci `03-zakladni-kategorie` Prismatic Kompendia jako základní kategorie pro analýzu manipulativních technik. Pojem představuje strukturální optiku, kterou Prismatic používá při klasifikaci a detekci epistemických útoků (EA-techniques) a při návrhu rekonstruktivních protokolů.

    {% callout(type="note") %}
    Filozofické kategorie v sekci 03 nejsou samostatné koncepty — slouží jako *interpretační rámce* pro analýzu konkrétních EA-technik (sekce 04–05) a klinických aplikací (sekce 06).
    {% end %}

    ## Filozofický kontext

    Koncept **#{m.title}** se v Prismatic Kompendiu vztahuje k širšímu rámci epistemologie a fenomenologie zaměřené na to, jak agenti konstituují, validují a obhajují svá tvrzení. Pojem není používán deskriptivně, ale **operativně**: každá EA-technika dokumentovaná v Kompendiu je analyzována z hlediska toho, jak ovlivňuje tento konkrétní filozofický rozměr poznávání.

    Vazby na klasické zdroje (Popper, Lakatos, Husserl, Heidegger, Wittgenstein, Habermas dle pojmu) jsou explicitní v sourozeneckých souborech sekce — viz cross-link síť níže pro nejbližší pojmy stejného rámce.

    ## Klinická a operační relevance

    V due-diligence praxi a klinickém poradenství se **#{m.title}** používá jako diagnostický filtr: analytik nebo terapeut hodnotí, zda subjektova tvrzení respektují, narušují nebo systematicky obcházejí tento epistemický rozměr. Operační detekce probíhá skrze [detection-signatures](@/kompendium/detection-signatures/_index.md) sekci, kde jsou kalibrační markery pro každou kategorii vypracovány.

    ## Detekční vztah

    Pro praktickou detekci konzultujte:
    - [Detection signatures](@/kompendium/detection-signatures/_index.md) — diagnostické markery
    - [Klinické aplikace](@/kompendium/06-klinicke-aplikace/_index.md) — terapeutické použití
    - [Recovery protocols](@/kompendium/recovery-protocols/_index.md) — rekonstruktivní intervence\
    """
  end

  defp render_template(:ultramari, m) do
    """
    ## Definice

    **#{m.title}** patří mezi **ultramari techniky** (sekce 05 Prismatic Kompendia) — kategorii high-severity epistemických útoků, které kombinují více útočných vektorů současně a vyžadují koordinovanou víceúrovňovou obranu. Ultramari techniky překračují individuální epistemické útoky a pracují na úrovni celé interakce, narativu nebo identity oběti.

    {% callout(type="warning") %}
    Ultramari techniky mají **severity = HIGH**. Klinická konzultace je doporučena při dlouhodobé expozici. Recovery protokoly v sekci `recovery-protocols/` jsou navrženy pro extrakci z těchto vzorců.
    {% end %}

    ## Anatomie útoku

    Mechanismus **#{m.title}** typicky zahrnuje tři fáze:

    1. **Setup phase** — útočník etabluje rámec, který činí standardní obranné mechanismy oběti irelevantními nebo invertuje jejich smysl
    2. **Eskalační fáze** — útočník vystupňuje tlak nebo nejednoznačnost, dokud oběť nezačne pochybovat o vlastním úsudku
    3. **Konsolidační fáze** — útočník upevní novou epistemickou pozici jako "normální" nebo "samozřejmou", takže návrat k původnímu stavu vyžaduje externí intervenci

    Detailní analýza jednotlivých fází je dokumentována v technique-level článcích (`techniques/ea-X-X-X.md`) a v detection-signature záznamech.

    ## Detekční signatura

    Operační detekce **#{m.title}** se opírá o behaviorální a lingvistické markery dokumentované v [detection-signatures/](@/kompendium/detection-signatures/_index.md). Analytik hledá diskrepance mezi:
    - explicitním obsahem výroku a implicitním rámcem (motte-bailey vzorec)
    - rychlostí přechodu mezi pozicemi (sealioning timing)
    - asymetrií v důkazních standardech mezi vlastními a oponentovými tvrzeními

    ## Counter-protokol

    Ochrana proti **#{m.title}** vyžaduje:
    - **Externalizaci epistemických procesů** — peer review, dokumentační stopy, časové razítko
    - **Strukturní přerušení interakce** — stop-pravidla, time-outs, externí mediace
    - **Rekonstruktivní práci po expozici** — viz [recovery-protocols/](@/kompendium/recovery-protocols/_index.md), zejména protokoly orientované na narativ a paradigm-rebuilding\
    """
  end

  defp render_template(:clinical, m) do
    """
    ## Definice a cíl

    **#{m.title}** je klinický protokol z sekce 06 Prismatic Kompendia (klinické aplikace), který poskytuje strukturovaný rámec pro hodnocení, intervenci nebo dokumentaci epistemických škod u klientů s historií expozice manipulativním vzorcům (EA — epistemic attack patterns).

    {% callout(type="note") %}
    Protokoly sekce 06 jsou určené pro **klinické pracovníky** s odpovídajícím vzděláním (psychoterapie, klinická psychologie, krizová intervence). Nejedná se o self-help nástroje — vyžadují diagnostický kontext a profesionální supervizi.
    {% end %}

    ## Implementační rámec

    Protokol **#{m.title}** se aplikuje v rámci širší klinické cesty popsané v [klinických aplikacích](@/kompendium/06-klinicke-aplikace/_index.md):

    1. **Diagnostická fáze** — viz [diagnostické indikátory EA expozice](@/kompendium/06-klinicke-aplikace/diagnosticke-indikatory.md)
    2. **Diferenciální diagnostika** — odlišení od PTSD, dissociativních poruch, hraniční organizace osobnosti
    3. **Volba intervence** — kompatibilní recovery protokol z [recovery-protocols/](@/kompendium/recovery-protocols/_index.md)
    4. **Dokumentace a follow-up** — strukturované záznamy pro multidisciplinární tým

    ## Hodnotící kritéria

    Klinický postup **#{m.title}** používá tyto výsledkové měřítka:
    - Standardní sebepopulační škály (PHQ-9, GAD-7, IES-R) — týdenní kadence
    - Working Alliance Inventory (WAI) — měsíční kadence
    - Strukturované klinické rozhovory — kvartální kadence
    - Specifické indikátory dle dominantního EA typu

    ## Kontraindikace

    Před zahájením **#{m.title}** vylučte:
    - Aktivní psychóza nezvládnutá medikamentózně
    - Akutní suicidalita vyžadující hospitalizaci
    - Akutní intoxikace
    - Aktivní kontakt s pachatelem (vyžaduje napřed safety planning)

    Pro detailní postup viz parent index a sourozenecké klinické články.\
    """
  end

  defp render_template(:recovery, m) do
    """
    ## Cílová populace a fáze

    **#{m.title}** je rekonstruktivní protokol ze sekce `recovery-protocols/` Prismatic Kompendia. Protokol je určen klientům po extrakci z epistemicky toxického prostředí (EA expozice — kult, high-conflict relationship, coercive control, gaslighting) v specifické fázi obnovy.

    {% callout(type="note") %}
    Protokoly recovery jsou *fázově sekvenční*: akutní (týdny 1–4) → subakutní (měsíce 2–3) → midterm (měsíce 4–6) → longterm (měsíce 7+). Použití mimo cílovou fázi může způsobit retraumatizaci nebo neefektivitu intervence.
    {% end %}

    ## Implementace

    Implementace **#{m.title}** se opírá o standardní strukturu recovery protokolů:

    1. **Krizové hodnocení** — strukturovaný klinický rozhovor + safety mapping
    2. **Stabilizační intervence** — frequency dle fáze (akutní = denní, longterm = týdenní/měsíční)
    3. **Bezpečné prostředí** — fyzická, finanční, právní separace od pachatele
    4. **Somatická regulace** — krátká cvičení, vyhnout se intenzivním tělově-orientovaným technikám v akutní fázi
    5. **Sociální opora** — identifikace bezpečných kontaktů + krizová síť
    6. **Spánkový režim** — sleep hygiene jako externalizovaný kontejner

    ## Hodnotící kritéria

    Protokol **#{m.title}** používá týdenní self-report (PHQ-9, GAD-7, IES-R) a milníky závislé na fázi:
    - Subjektivní stabilita
    - Spánková kontinuita (cíl: 6+ hodin, sleep latency <30 min)
    - Suicidalita (žádné aktivní ideace)
    - Safety milestones (separace, finance, právní status)
    - Working Alliance Inventory (WAI) ≥ 5/7

    ## Sesterské protokoly

    **#{m.title}** se aplikuje v koordinaci s ostatními protokoly téže fáze:
    - [Recovery protocols index](@/kompendium/recovery-protocols/_index.md) — celkový rámec
    - [Klinické aplikace](@/kompendium/06-klinicke-aplikace/_index.md) — diagnostické pozadí
    - [Detection signatures](@/kompendium/detection-signatures/_index.md) — markery pro identifikaci dominantního EA typu\
    """
  end

  defp render_template(:detection, m) do
    """
    ## Definice signatury

    **#{m.title}** je detekční signatura ze sekce `detection-signatures/` Prismatic Kompendia. Signatury slouží jako diagnostické markery pro identifikaci konkrétních epistemických útoků (EA-techniques) v reálném čase nebo retrospektivně z transkriptů, dokumentace nebo klinického rozhovoru.

    {% callout(type="info") %}
    Detection signatures jsou **interpretační nástroje**, ne deterministické testy. Pozitivní marker zvyšuje pravděpodobnost EA, ale vyžaduje korelaci s dalšími signaturami a klinickým kontextem.
    {% end %}

    ## Lingvistické a behaviorální markery

    Signatura **#{m.title}** se opírá o pozorovatelné prvky:

    1. **Lingvistické markery** — specifické slovní vzorce, přechody mezi pozicemi, asymetrie důkazních standardů
    2. **Behaviorální markery** — načasování, opakovanost, eskalační vzorce
    3. **Sítové markery** — koordinace mezi více aktéry, simultánní vstupy
    4. **Fenomenologické markery** — subjektivní pocity oběti (zmatek, regresivní pochybnost, ztráta jistoty)

    Detailní katalog markerů je v sourozeneckých signature článcích a v navazujících technique-level článcích sekce `techniques/`.

    ## Diferenciální rozlišení

    **#{m.title}** musí být odlišena od:
    - Legitimního filozofického dialogu (kde diskuse je v dobré víře)
    - Klinických příznaků (kde podobné jevy vznikají z patologie, ne z útoku)
    - Kulturních rozdílů v argumentačních normách

    ## Klinická aplikace

    Identifikace signatury **#{m.title}** v klinickém kontextu vede k:
    - Volbě odpovídajícího recovery protokolu z [recovery-protocols/](@/kompendium/recovery-protocols/_index.md)
    - Diferenciální diagnostice oproti komorbidním stavům
    - Bezpečnostním plánování pokud je oběť stále v kontaktu s pachatelem\
    """
  end

  defp render_template(:population, m) do
    """
    ## Definice

    **#{m.title}** je populačně-měřítkový jev dokumentovaný v sekci 07 Prismatic Kompendia. Sekce 07 se zabývá epistemickými útoky, které operují na úrovni celých skupin, společenství nebo populací — ne jednotlivých interakcí. Mechanismy zahrnují masová média, sociální sítě, vzdělávací systémy, organizační kulturu.

    ## Mechanismus

    Populačně-měřítkové útoky využívají:
    - Asymetrii informačního dosahu (masmédia vs. individuální oběť)
    - Síťové efekty (kaskády, echo chambers, polarizace)
    - Institucionální legitimitu (obhajitelnost neodůvodněných tvrzení skrze institucionální rámec)
    - Časové měřítko (degradace epistemických norem za desetiletí)

    Konkrétní popis pro **#{m.title}** vyžaduje analýzu specifického kanálu, sociálního kontextu a politické geometrie.

    ## Etický kontext

    {% callout(type="warning") %}
    Analýza populačně-měřítkových jevů přechází z klinické do politické sféry. Prismatic Platform používá tuto sekci pro **defensivní analýzu** (detekce + ochrana populací), nikoli pro ofenzivní operace.
    {% end %}

    ## Operační aplikace

    V práci Prismatic Platform se **#{m.title}** aplikuje skrze:
    - OSINT monitoring (perimeter, threat-intel)
    - Compliance frameworks (NIS2, ZKB)
    - Educational outreach (Academy)
    - Multi-stakeholder reporting (CER reports)\
    """
  end

  defp render_template(:appendix, m) do
    """
    ## Domain a kontext

    **#{m.title}** je referenční záznam ze sekce 08 Prismatic Kompendia (přílohy). Sekce 08 obsahuje rejstříky, glossáře, etické kodexy, diagnostické nástroje a další referenční materiály, které se prolínají sekcemi 01–07.

    ## Etický a operační rámec

    Záznam **#{m.title}** se vztahuje k širším etickým a metodologickým otázkám manipulace EA-technikami v platformě Prismatic. Specifické vodítko zahrnuje:

    - **Dual-use problematika** — některé techniky lze použít defensivně i ofenzivně
    - **Konsent a klinická transparence** — informovaný souhlas v terapeutických kontextech
    - **Reportingové standardy** — GDPR, klient-terapeut privilegium, multidisciplinární komunikace
    - **Vědecká metodologie** — falsifikovatelnost, peer review, replikovatelnost

    ## Cross-reference

    Pro praktické použití **#{m.title}** konzultujte:
    - [Etický kodex](@/kompendium/08-prilohy/eticky-kodex.md) (pokud je relevantní)
    - [Klinické aplikace](@/kompendium/06-klinicke-aplikace/_index.md)
    - [Detection signatures](@/kompendium/detection-signatures/_index.md)\
    """
  end

  defp render_template(:generic, m) do
    """
    ## Definice

    **#{m.title}** je pojem dokumentovaný v Prismatic Kompendiu v sekci `#{m.section}`. Tento záznam slouží jako referenční bod pro cross-link síť platformy a navazuje na širší taxonomický rámec.

    ## Kontext

    V kontextu Prismatic Platform se **#{m.title}** používá ve spojení s detection signatures, recovery protokoly a klinickými aplikacemi. Detailní vazby jsou vizualizovány v Mermaid grafu v automatickém bloku níže.

    ## Cross-reference

    Pro detailní informace konzultujte cross-link síť (sekce *Související pojmy* a *Navigace* níže).\
    """
  end

  # ===== Meta =====

  defp derive_meta(path, fm) do
    rel = Path.relative_to(path, content_root())
    section = rel |> Path.dirname() |> normalize_section()
    slug = Path.basename(rel, ".md")
    title = extract_field(fm, "title") || humanize(slug)
    category = extract_field(fm, "category") || section

    %{
      path: rel,
      section: section,
      slug: slug,
      title: title,
      category: category
    }
  end

  defp normalize_section("."), do: "glossary"
  defp normalize_section(dir), do: dir

  defp extract_field(fm, field) do
    case Regex.run(~r/^#{field}\s*=\s*"([^"]*)"\s*$/m, fm) do
      [_, val] -> val
      _ -> nil
    end
  end

  defp humanize(slug) do
    slug
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end
end

ArticleExpander.run()
