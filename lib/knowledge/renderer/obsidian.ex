defmodule Knowledge.Renderer.Obsidian do
  @moduledoc """
  Renders a `Knowledge.Node` (plus its resolved outgoing edges) into an
  Obsidian-flavoured Markdown note with YAML frontmatter.

  ## Content preservation contract (spec §7)

  The renderer NEVER re-derives or rewrites the document body beyond:

    * prepending a YAML frontmatter block,
    * rewriting the specific link occurrences that `Knowledge.Resolver`
      proved resolve to an in-scope note, converting them from
      `[text](path)` to `[[Note Title|text]]` — every other character of
      the body is passed through untouched, including code fences, Mermaid
      blocks, and tables.

  Link rewriting operates by exact substring replacement of the original
  `(path)` / `[[path]]` occurrence, guarded to never touch text inside a
  fenced code block, so a code sample that happens to contain a path-like
  string is never mistaken for a real link.
  """

  alias Knowledge.Node

  @doc """
  Render a note for `node`. `title_by_id` is the whole-graph id->title map
  (for wikilink display text); `resolved_targets` is the subset of this
  node's outgoing links that resolved to an in-scope id, as
  `%{original_target_string => target_node_id}`.
  """
  @spec render(Node.t(), %{String.t() => String.t()}, %{String.t() => String.t()}, String.t()) ::
          String.t()
  def render(%Node{} = node, title_by_id, resolved_targets, raw_body) do
    frontmatter = build_frontmatter(node)
    body = rewrite_links(raw_body, resolved_targets, title_by_id)

    frontmatter <> "\n" <> body
  end

  @doc "Build only the YAML frontmatter block (used by tests and canonical-note authoring)."
  @spec build_frontmatter(Node.t()) :: String.t()
  def build_frontmatter(%Node{} = node) do
    fields =
      [
        {"title", node.title},
        {"type", to_string(node.document_type)},
        {"status", to_string(node.status)},
        {"topics", node.topics},
        {"aliases", node.aliases},
        {"tags", node.tags},
        {"source_path", node.source.path},
        {"generated_from_source", true},
        {"generated", node.generated}
      ]
      |> Enum.reject(fn {_k, v} -> v in [nil, [], ""] end)

    yaml_body =
      fields
      |> Enum.map(&format_field/1)
      |> Enum.join("\n")

    "---\n" <> yaml_body <> "\n---\n"
  end

  defp format_field({key, value}) when is_list(value) do
    items = Enum.map_join(value, "\n", fn v -> "  - #{yaml_scalar(v)}" end)
    "#{key}:\n#{items}"
  end

  defp format_field({key, value}) when is_boolean(value), do: "#{key}: #{value}"
  defp format_field({key, value}), do: "#{key}: #{yaml_scalar(value)}"

  # YAML indicator characters that are unsafe when they open a scalar (they
  # get parsed as an alias `*foo`, anchor `&foo`, tag `!foo`, directive
  # `%foo`, flow collection `[`/`{`, or block indicator) — observed live on
  # source titles like "**Prismatic for Journalism & Media**", whose
  # leading `*` made YamlElixir fail with `no_matching_anchor` on every
  # generated note.
  @yaml_leading_indicators ~w(* & ! % @ ` | > [ { - ? : # " ')

  defp yaml_scalar(value) when is_binary(value) do
    starts_unsafe? = Enum.any?(@yaml_leading_indicators, &String.starts_with?(value, &1))
    contains_unsafe? = String.contains?(value, [":", "#", "\"", "'"])

    if starts_unsafe? or contains_unsafe? do
      ~s("#{String.replace(value, "\"", "\\\"")}")
    else
      value
    end
  end

  defp yaml_scalar(value), do: to_string(value)

  # ---------------------------------------------------------------------
  # Link rewriting: exact-occurrence substitution, code-fence-safe.
  # ---------------------------------------------------------------------

  @doc false
  @spec rewrite_links(String.t(), %{String.t() => String.t()}, %{String.t() => String.t()}) ::
          String.t()
  def rewrite_links(body, resolved_targets, _title_by_id) when map_size(resolved_targets) == 0,
    do: body

  def rewrite_links(body, resolved_targets, title_by_id) do
    segments = split_preserving_code_fences(body)

    segments
    |> Enum.map(fn
      {:code, text} -> text
      {:prose, text} -> rewrite_prose_links(text, resolved_targets, title_by_id)
    end)
    |> Enum.join("")
  end

  defp split_preserving_code_fences(body) do
    # Splits on fenced code blocks (```...```), alternating :prose/:code
    # segments while keeping the fence delimiters themselves inside the
    # :code segment so nothing about the fence is altered.
    parts = Regex.split(~r/(```.*?```)/s, body, include_captures: true)

    Enum.map(parts, fn part ->
      if String.starts_with?(part, "```"), do: {:code, part}, else: {:prose, part}
    end)
  end

  defp rewrite_prose_links(text, resolved_targets, title_by_id) do
    Enum.reduce(resolved_targets, text, fn {original_target, node_id}, acc ->
      case Map.get(title_by_id, node_id) do
        nil ->
          acc

        title ->
          md_pattern = build_md_link_regex(original_target)
          replace_md_link(acc, md_pattern, title)
      end
    end)
  end

  defp build_md_link_regex(target) do
    escaped = Regex.escape(target)
    Regex.compile!("\\[([^\\]]*)\\]\\(#{escaped}(#[^)]*)?\\)")
  end

  defp replace_md_link(text, pattern, title) do
    Regex.replace(pattern, text, fn _whole, link_text, _anchor ->
      if String.downcase(link_text) == String.downcase(title) do
        "[[#{title}]]"
      else
        "[[#{title}|#{link_text}]]"
      end
    end)
  end
end
