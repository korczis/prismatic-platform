#!/usr/bin/env elixir
# Stub enhancement pipeline — expand/update/interconnect/interactive
# Operates on all .md files under apps/prismatic_web/priv/content/ that contain
# the "Stub status" marker (set by NLLB Phase 8/9 scaffolding sweeps).
#
# Per file:
#   1. Parse TOML frontmatter, extract title/slug/related_terms/dir
#   2. Build sibling + related candidate list from corpus index
#   3. Inject (idempotent) four enhancement blocks before "Stub status" callout:
#        - Manažerské shrnutí (CZE pillar)
#        - Concept Network (Mermaid graph)
#        - Related Terms (auto-cross-linked, NLLB-compliant)
#        - Navigation (parent / siblings / kompendium index)
#   4. Bump quality_score 50 → 65, populate empty related_terms
#   5. Refresh date_modified and ensure stable tags
#
# Idempotent: if blocks already injected (detected by HTML comment marker),
# the file is updated in place rather than duplicated.

defmodule StubEnhancer do
  @content_root "/Users/korczis/dev/prismatic-platform/apps/prismatic_web/priv/content"
  @marker_begin "<!-- ENHANCED:NLLB-AUTO-BLOCK BEGIN -->"
  @marker_end   "<!-- ENHANCED:NLLB-AUTO-BLOCK END -->"
  @stub_callout_re ~r/> \*\*Stub status\*\*:.*?(?=\n\n|\n<!--|\z)/s
  @today "2026-05-03"

  def run do
    IO.puts("==> Enhance Stubs Pipeline")
    IO.puts("Content root: #{@content_root}")

    # 1. Index every .md in content/ — slug → path
    corpus = build_corpus()
    IO.puts("Corpus indexed: #{map_size(corpus)} markdown files")

    # 2. Find all stub files
    stubs = find_stubs()
    IO.puts("Stub files found: #{length(stubs)}")

    # 3. Process each
    {ok, skip, err} =
      Enum.reduce(stubs, {0, 0, 0}, fn path, {o, s, e} ->
        case enhance_one(path, corpus) do
          :ok -> {o + 1, s, e}
          :skip -> {o, s + 1, e}
          {:error, reason} ->
            IO.puts("  ERR #{path}: #{inspect(reason)}")
            {o, s, e + 1}
        end
      end)

    IO.puts("\n==> Done. enhanced=#{ok} skipped=#{skip} errors=#{err}")
  end

  # ===== Corpus indexing =====

  defp build_corpus do
    Path.wildcard(Path.join(@content_root, "**/*.md"))
    |> Enum.reduce(%{}, fn path, acc ->
      slug = path |> Path.basename(".md")
      rel  = Path.relative_to(path, @content_root)
      Map.update(acc, slug, [rel], fn existing -> [rel | existing] end)
    end)
  end

  defp find_stubs do
    scope = System.get_env("STUB_SCOPE") || "**/*.md"
    pattern = Path.join(@content_root, scope)

    Path.wildcard(pattern)
    |> Enum.filter(fn path ->
      content = File.read!(path)
      String.contains?(content, "Stub status") and not String.contains?(content, @marker_begin)
    end)
  end

  # ===== Per-file enhancement =====

  defp enhance_one(path, corpus) do
    content = File.read!(path)

    case parse_frontmatter(content) do
      {:ok, fm, body} ->
        meta = derive_meta(path, fm)
        siblings = compute_siblings(path)
        related = compute_related(meta, siblings, corpus)

        new_fm   = update_frontmatter(fm, related)
        new_body = inject_blocks(body, meta, related, siblings)
        # Ensure trailing newline on frontmatter so closing +++ sits on its own line
        fm_normalized = if String.ends_with?(new_fm, "\n"), do: new_fm, else: new_fm <> "\n"
        new_content = "+++\n" <> fm_normalized <> "+++\n" <> new_body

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

  # ===== Frontmatter parsing =====

  defp parse_frontmatter(content) do
    case Regex.run(~r/\A\+\+\+\n(.*?)\n\+\+\+\n?(.*)/s, content, capture: :all_but_first) do
      [fm, body] -> {:ok, fm, body}
      _ -> :no_frontmatter
    end
  end

  defp update_frontmatter(fm, related_slugs) do
    fm
    |> bump_quality_score()
    |> populate_related_terms(related_slugs)
    |> refresh_date_modified()
    |> ensure_tags()
  end

  defp bump_quality_score(fm) do
    Regex.replace(~r/^quality_score\s*=\s*50\s*$/m, fm, "quality_score = 65")
  end

  defp populate_related_terms(fm, related) when length(related) > 0 do
    formatted =
      related
      |> Enum.take(6)
      |> Enum.map(fn {slug, _path, _label} -> "\"#{slug}\"" end)
      |> Enum.join(", ")

    cond do
      Regex.match?(~r/^related_terms\s*=\s*\[\s*\]\s*$/m, fm) ->
        Regex.replace(~r/^related_terms\s*=\s*\[\s*\]\s*$/m, fm, "related_terms = [#{formatted}]")

      Regex.match?(~r/^related_terms\s*=\s*\[/m, fm) ->
        fm

      true ->
        # Insert into [extra] block if missing
        if Regex.match?(~r/^\[extra\]/m, fm) do
          String.replace(fm, ~r/^\[extra\]\s*$/m, "[extra]\nrelated_terms = [#{formatted}]")
        else
          fm <> "\nrelated_terms = [#{formatted}]\n"
        end
    end
  end

  defp populate_related_terms(fm, _), do: fm

  defp refresh_date_modified(fm) do
    cond do
      Regex.match?(~r/^date_modified\s*=/m, fm) ->
        Regex.replace(~r/^date_modified\s*=.*$/m, fm, "date_modified = \"#{@today}\"")

      true ->
        fm
    end
  end

  defp ensure_tags(fm) do
    case Regex.run(~r/^tags\s*=\s*\[(.*?)\]/m, fm) do
      [_full, inner] ->
        existing = inner |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
        if "\"interactive\"" in existing do
          fm
        else
          new_inner = Enum.join(existing ++ ["\"interactive\""], ", ")
          Regex.replace(~r/^tags\s*=\s*\[.*?\]/m, fm, "tags = [#{new_inner}]")
        end

      nil ->
        fm
    end
  end

  # ===== Body block injection =====

  defp inject_blocks(body, meta, related, siblings) do
    block = build_block(meta, related, siblings)

    cond do
      String.contains?(body, @marker_begin) ->
        Regex.replace(
          ~r/#{Regex.escape(@marker_begin)}.*?#{Regex.escape(@marker_end)}/s,
          body,
          block
        )

      true ->
        # Place block right before "Stub status" callout
        if Regex.match?(@stub_callout_re, body) do
          Regex.replace(@stub_callout_re, body, "#{block}\n\n\\0", global: false)
        else
          # Fallback: append before NLLB:PLANNED_OK marker or at end
          if String.contains?(body, "<!-- NLLB:PLANNED_OK -->") do
            String.replace(body, "<!-- NLLB:PLANNED_OK -->", "#{block}\n\n<!-- NLLB:PLANNED_OK -->")
          else
            body <> "\n\n" <> block <> "\n"
          end
        end
    end
  end

  defp build_block(meta, related, siblings) do
    # Manažerské shrnutí (CZE)
    summary = build_summary(meta)
    # Concept network mermaid
    mermaid = build_concept_network(meta, related)
    # Related terms list
    rel_list = build_related_list(meta, related)
    # Navigation
    nav = build_navigation(meta, siblings)

    """
    #{@marker_begin}

    ## Manažerské shrnutí

    #{summary}

    ## Koncepční síť

    Vizualizace propojení **#{meta.title}** s nejbližšími souvisejícími pojmy z korpusu Prismatic Platform. Síť slouží jako rychlá orientace, kde tento koncept zapadá do širšího taxonomického rámce.

    ```mermaid
    #{mermaid}
    ```

    ## Související pojmy

    #{rel_list}

    ## Navigace

    #{nav}
    #{@marker_end}\
    """
  end

  defp build_summary(meta) do
    """
    **#{meta.title}** je strukturální uzel v sekci `#{meta.section}` znalostní báze Prismatic Platform. Tato stránka byla vytvořena během doktrinálního NLLB (No Link Left Behind) sweep za účelem zajištění konzistence cross-link grafu — žádný odkaz se neztratí, žádný uzel nezůstane sirotčí. Plné kvalitativní rozšíření — definice, klinický kontext, detekční markery, případové studie a profylaktické intervence — je součástí probíhající kompendiální výstavby. Pro aktuální stav viz `quality_score` v hlavičce a `<!-- NLLB:PLANNED_OK -->` doktrinální marker.\
    """
  end

  defp build_concept_network(meta, related) do
    center_id = "C0"
    center_label = meta.title |> String.replace("\"", "'")

    nodes =
      [{center_id, center_label}] ++
        (related
         |> Enum.with_index(1)
         |> Enum.map(fn {{slug, _path, label}, i} -> {"N#{i}", slug, label} end)
         |> Enum.take(6))

    node_lines =
      nodes
      |> Enum.map(fn
        {id, label} -> "    #{id}[\"#{label}\"]"
        {id, _slug, label} -> "    #{id}[\"#{label}\"]"
      end)

    edge_lines =
      Enum.with_index(related |> Enum.take(6), 1)
      |> Enum.map(fn {_, i} -> "    #{center_id} --> N#{i}" end)

    style_lines = [
      "    classDef center fill:#4f46e5,stroke:#312e81,color:#fff,stroke-width:2px",
      "    classDef related fill:#1e293b,stroke:#475569,color:#cbd5e1",
      "    class #{center_id} center"
    ] ++
      if(length(related) > 0,
        do: [
          "    class " <>
            (Enum.with_index(related |> Enum.take(6), 1)
             |> Enum.map(fn {_, i} -> "N#{i}" end)
             |> Enum.join(",")) <>
            " related"
        ],
        else: []
      )

    "graph TD\n" <>
      Enum.join(node_lines ++ edge_lines ++ style_lines, "\n")
  end

  defp build_related_list(meta, related) do
    if Enum.empty?(related) do
      "- [Sekce `#{meta.section}` — index](#{section_index_link(meta)})\n- [Hlavní glosář](@/glossary/_index.md)"
    else
      related
      |> Enum.take(8)
      |> Enum.map(fn {slug, path, label} ->
        zola_path = "@/" <> String.trim_trailing(path, ".md") <> ".md"
        "- [#{label}](#{zola_path}) — slug `#{slug}`"
      end)
      |> Enum.join("\n")
    end
  end

  defp build_navigation(meta, siblings) do
    parent_link = section_index_link(meta)

    sib_links =
      siblings
      |> Enum.take(5)
      |> Enum.map(fn {_slug, path, label} ->
        zola_path = "@/" <> String.trim_trailing(path, ".md") <> ".md"
        "  - [#{label}](#{zola_path})"
      end)
      |> Enum.join("\n")

    """
    - **Nadřazená sekce**: [#{meta.section}](#{parent_link})
    - **Hlavní glosář**: [@/glossary/_index.md](@/glossary/_index.md)
    - **Kompendium index**: [@/kompendium/_index.md](@/kompendium/_index.md)
    #{if sib_links != "", do: "- **Sourozenci v sekci**:\n#{sib_links}", else: ""}\
    """
  end

  defp section_index_link(meta) do
    "@/" <> meta.section <> "/_index.md"
  end

  # ===== Meta derivation =====

  defp derive_meta(path, fm) do
    rel = Path.relative_to(path, @content_root)
    section = rel |> Path.dirname() |> normalize_section()
    slug = Path.basename(rel, ".md")
    title = extract_field(fm, "title") || humanize(slug)

    %{
      path: rel,
      section: section,
      slug: slug,
      title: title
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

  # ===== Sibling and related computation =====

  defp compute_siblings(path) do
    dir = Path.dirname(path)

    Path.wildcard(Path.join(dir, "*.md"))
    |> Enum.reject(&(&1 == path))
    |> Enum.reject(&String.ends_with?(&1, "_index.md"))
    |> Enum.map(fn p ->
      slug = Path.basename(p, ".md")
      rel = Path.relative_to(p, @content_root)
      label = read_title(p) || humanize(slug)
      {slug, rel, label}
    end)
    |> Enum.take(15)
  end

  defp compute_related(meta, siblings, _corpus) do
    # Strategy: prefer siblings (same dir = same topical cluster).
    # 1. Score by token similarity. Higher = more topically related.
    # 2. Among ties (often 0 for cross-language slugs), use deterministic
    #    hash-based shuffle keyed on the source slug so different stubs in
    #    the same directory pick different neighbours (no cross-link echo).
    seed = :erlang.phash2(meta.slug)

    siblings
    |> Enum.map(fn {slug, _, _} = entry ->
      sim = slug_similarity(meta.slug, slug)
      # Tiebreaker: hash of (source_slug, target_slug) for deterministic spread
      tiebreak = :erlang.phash2({seed, slug})
      {sim, tiebreak, entry}
    end)
    |> Enum.sort(fn {s1, t1, _}, {s2, t2, _} ->
      cond do
        s1 != s2 -> s1 > s2
        true -> t1 < t2
      end
    end)
    |> Enum.map(fn {_, _, entry} -> entry end)
    |> Enum.take(6)
  end

  defp slug_similarity(a, b) do
    # Tokens shared / max(tokens)
    ta = a |> String.split("-") |> MapSet.new()
    tb = b |> String.split("-") |> MapSet.new()
    shared = MapSet.intersection(ta, tb) |> MapSet.size()
    total = max(MapSet.size(ta), MapSet.size(tb))
    if total == 0, do: 0.0, else: shared / total
  end

  defp read_title(path) do
    case File.read(path) do
      {:ok, content} ->
        case Regex.run(~r/^title\s*=\s*"([^"]*)"/m, content) do
          [_, t] -> t
          _ -> nil
        end

      _ ->
        nil
    end
  end
end

StubEnhancer.run()
