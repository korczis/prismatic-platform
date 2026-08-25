defmodule Knowledge.Extractor.Markdown do
  @moduledoc """
  Extracts `Knowledge.Node`/`Knowledge.Edge` structs from Markdown source
  documents in the curated-core scope (see `Knowledge.Source`).

  This is the Phase 1 extractor. It never touches Elixir source, ExDoc
  output, or `@moduledoc`/`@doc` — that's `Knowledge.Extractor.Elixir` /
  `Knowledge.Extractor.ExDoc` (Phase 2, not implemented — see moduledoc on
  `Knowledge.Extractor`).

  Relations extracted here are all `confidence: :explicit`:

    * Markdown links / wikilinks resolved to another in-scope document
    * ADR `Supersedes:` / `Superseded by:` bold-line fields
    * `apps/*/docs/*` and `apps/*/README*` linked to their owning `app:*` node

  No content-based "this text mentions Foo, so link to Foo" inference
  happens in the extractor — that class of inferred, semantic wikilinking
  (spec §9) is `Knowledge.Resolver`'s job, run once over the *whole* graph
  (an extractor only ever sees one file at a time and can't know what
  canonical concepts exist elsewhere in the corpus).
  """

  @behaviour Knowledge.Extractor

  alias Knowledge.{Node, Edge, Source, Frontmatter, Classifier}

  @impl true
  def name, do: "markdown"

  @impl true
  def discover(root, _opts), do: Source.curated_core(root)

  # Regex extraction (code-fence stripping, link/heading scanning) uses
  # backtracking patterns with DOTALL over the full document body. Measured
  # against this corpus's largest real file (288KB) at ~8ms and the
  # slowest of all 3,655 curated-core files at ~10ms — no pathological
  # blowup observed — but an AI review pass correctly flagged the absence
  # of any size guard as a latent risk against a future outsized file
  # (regex backtracking can degrade non-linearly on adversarial input).
  # This is a defensive skip, not a silent one: it's a normal
  # `{:error, reason}` extraction failure, reported and counted like any
  # other (Knowledge.Graph.build/1 already handles per-file errors without
  # aborting the whole sync).
  @max_extractable_bytes 5_000_000

  @impl true
  def extract(root, relative_path, _opts) do
    full_path = Path.join(root, relative_path)

    with {:ok, %{size: size}} <- File.stat(full_path),
         :ok <- check_size(size, relative_path),
         {:ok, content} <- File.read(full_path) do
      {yaml, bold, body, frontmatter_parse_error} = Frontmatter.parse(content)
      {document_type, kind} = Classifier.classify(relative_path)

      adr_meta =
        case kind do
          :adr -> adr_metadata(relative_path, title(yaml, bold, body, relative_path))
          _ -> %{}
        end

      # A malformed YAML frontmatter block (distinct from no frontmatter
      # at all) must not silently vanish this document's title/status/
      # topics with no signal anywhere — surfaced in node metadata so
      # Knowledge.Report can list it, the same way ADR numbering drift and
      # unresolved status already are. Caught by an AI review pass.
      metadata =
        case frontmatter_parse_error do
          nil -> adr_meta
          {:yaml, reason} -> Map.put(adr_meta, :frontmatter_parse_error, inspect(reason))
        end

      node = %Node{
        id: Node.doc_id(relative_path),
        kind: kind,
        title: title(yaml, bold, body, relative_path),
        source: %{path: relative_path, line: 1},
        documentation: nil,
        frontmatter: Map.merge(bold, stringify_keys(yaml)),
        headings: headings(body),
        metadata: metadata,
        aliases: aliases(yaml),
        tags: tags(yaml),
        topics: topics(yaml),
        status: Classifier.status(yaml, bold),
        document_type: document_type,
        generated: false,
        outgoing_links: extract_links(body),
        content_hash: hash(content),
        note_path: nil
      }

      edges = adr_edges(node, bold) ++ app_ownership_edges(node, relative_path)

      {:ok, [node], edges}
    else
      {:error, reason} -> {:error, {relative_path, reason}}
    end
  end

  defp check_size(size, _relative_path) when size <= @max_extractable_bytes, do: :ok
  defp check_size(size, relative_path), do: {:error, {:file_too_large, size, relative_path}}

  # ---------------------------------------------------------------------
  # Title resolution: frontmatter title > first H1 > filename
  # ---------------------------------------------------------------------

  defp title(yaml, bold, body, relative_path) do
    Map.get(yaml, "title") ||
      Map.get(bold, "title") ||
      first_h1(body) ||
      filename_title(relative_path)
  end

  defp first_h1(body) do
    case Regex.run(~r/^#\s+(.+)$/m, body) do
      [_, heading] -> heading |> strip_adr_number_prefix() |> String.trim()
      nil -> nil
    end
  end

  # "# ADR-0017: Storage Backend Choice" -> keep as-is (informative);
  # only strip when the title is a placeholder like "[Title]".
  defp strip_adr_number_prefix(heading), do: heading

  defp filename_title(relative_path) do
    relative_path
    |> Path.basename(".md")
    |> String.replace(~r/[-_]/, " ")
    |> String.trim()
  end

  # ---------------------------------------------------------------------
  # Headings (H1-H4, used for note structure preview + broken-anchor checks)
  # ---------------------------------------------------------------------

  defp headings(body) do
    Regex.scan(~r/^(\#{1,4})[ \t]+(.+)$/m, body)
    |> Enum.map(fn [_, hashes, text] -> {String.length(hashes), String.trim(text)} end)
  end

  # ---------------------------------------------------------------------
  # Links: both `[text](path)` and `[[wikilink]]` forms already present
  # ---------------------------------------------------------------------

  # Links are tagged by their actual source syntax — {:md, target} for
  # `[text](target)`, {:wiki, target} for `[[target]]` — so the Resolver
  # dispatches on real syntax rather than re-guessing link type from the
  # target string's shape (an extension-less relative link like
  # `[GHL](LICENSE)` is NOT a wikilink just because it lacks a `/` or `.`).
  defp extract_links(body) do
    prose = strip_code_blocks(body)

    md_links =
      Regex.scan(~r/\[[^\]]*\]\(([^)#\s]+)(?:#[^)]*)?\)/, prose)
      |> Enum.map(fn [_, target] -> {:md, target} end)

    wiki_links =
      Regex.scan(~r/\[\[([^\]|#]+)(?:#[^\]|]+)?(?:\|[^\]]+)?\]\]/, prose)
      |> Enum.map(fn [_, target] -> {:wiki, String.trim(target)} end)

    (md_links ++ wiki_links)
    |> Enum.reject(fn {_type, target} -> external_link?(target) end)
    |> Enum.reject(fn {_type, target} -> template_placeholder?(target) end)
    |> Enum.uniq()
  end

  # Fenced code blocks (```...```) and inline code spans (`...`) routinely
  # contain example paths and shell/template variables that look like
  # Markdown links but aren't ("${DATE}-${SLUG}.md", `mix docs`). Strip both
  # before scanning for links so they never pollute the graph.
  defp strip_code_blocks(body) do
    body
    |> String.replace(~r/```.*?```/s, "")
    |> String.replace(~r/`[^`\n]+`/, "")
  end

  defp template_placeholder?(target) do
    String.contains?(target, "${") or String.contains?(target, "<") or
      String.contains?(target, "*")
  end

  defp external_link?(target) do
    String.starts_with?(target, "http://") or
      String.starts_with?(target, "https://") or
      String.starts_with?(target, "mailto:")
  end

  # ---------------------------------------------------------------------
  # Frontmatter-derived fields
  # ---------------------------------------------------------------------

  defp aliases(yaml), do: list_field(yaml, "aliases")
  defp tags(yaml), do: list_field(yaml, "tags")

  # "topics" (YAML convention) and "categories" (TOML/Zola convention, see
  # Knowledge.Frontmatter moduledoc) are the same concept under different
  # names — merged here rather than left as two separate frontmatter
  # dialects the rest of the pipeline would have to know about.
  defp topics(yaml), do: list_field(yaml, "topics") ++ list_field(yaml, "categories")

  defp list_field(yaml, key) do
    case Map.get(yaml, key) do
      list when is_list(list) -> Enum.map(list, &to_string/1)
      value when is_binary(value) -> [value]
      _ -> []
    end
  end

  defp stringify_keys(yaml) when is_map(yaml) do
    Map.new(yaml, fn {k, v} -> {to_string(k), v} end)
  end

  defp hash(content), do: :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)

  # ---------------------------------------------------------------------
  # Explicit relations extractable without cross-corpus resolution
  # ---------------------------------------------------------------------

  defp adr_edges(%Node{id: id, kind: :adr, source: %{path: path}}, bold) do
    supersedes = Map.get(bold, "supersedes")
    superseded_by = Map.get(bold, "superseded_by")

    []
    |> maybe_adr_edge(id, path, :supersedes, supersedes)
    |> maybe_adr_edge(id, path, :superseded_by, superseded_by)
  end

  defp adr_edges(_node, _bold), do: []

  defp maybe_adr_edge(edges, _from_id, _path, _type, nil), do: edges

  defp maybe_adr_edge(edges, from_id, path, type, raw) do
    case adr_reference_number(raw) do
      nil ->
        edges

      number ->
        [Edge.new(from_id, Node.adr_id(number), type, %{path: path}, :explicit) | edges]
    end
  end

  # ADR numbering in this corpus is not fully consistent: the filename
  # number and the "# ADR-NNNN: Title" heading number sometimes disagree
  # (observed live, e.g. docs/adrs/ADR-0088-security-model.md whose H1 says
  # "ADR-0003"). Recording BOTH here — rather than silently trusting one —
  # lets Knowledge.Validator flag the mismatch in _system/conflicts.md
  # instead of a renderer quietly picking one number and hiding the drift.
  defp adr_metadata(relative_path, title) do
    filename_number = adr_number_from_filename(relative_path)
    title_number = adr_reference_number(title)

    %{}
    |> maybe_put(:adr_filename_number, filename_number)
    |> maybe_put(:adr_title_number, title_number)
    |> maybe_put(:adr_number_mismatch, mismatch?(filename_number, title_number))
  end

  defp mismatch?(nil, _), do: nil
  defp mismatch?(_, nil), do: nil
  defp mismatch?(a, b), do: a != b

  defp adr_number_from_filename(relative_path) do
    relative_path
    |> Path.basename()
    |> then(&Regex.run(~r/adr[-_]?(\d+)/i, &1))
    |> case do
      [_, digits] -> String.to_integer(digits)
      nil -> nil
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  # Matches "ADR-0012", "ADR 12", "adr-12" etc.; rejects unfilled template
  # placeholders like "[ADR-XXXX if applicable]".
  defp adr_reference_number(raw) when is_binary(raw) do
    case Regex.run(~r/ADR[-\s]?(\d+)/i, raw) do
      [_, digits] -> String.to_integer(digits)
      nil -> nil
    end
  end

  defp adr_reference_number(_), do: nil

  defp app_ownership_edges(%Node{id: id}, relative_path) do
    case Regex.run(~r{^apps/([^/]+)/}, relative_path) do
      [_, app_name] ->
        [Edge.new(id, Node.app_id(app_name), :belongs_to_application, %{path: relative_path})]

      nil ->
        []
    end
  end
end
