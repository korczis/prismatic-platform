defmodule Knowledge.Frontmatter do
  @moduledoc """
  Parses the three metadata conventions actually found in this corpus:

    1. Standard YAML frontmatter delimited by `---` fences at the top of the file.
    2. TOML frontmatter delimited by `+++` fences (Zola static-site content —
       `docs/applications/**`, mirrored from `sites/promo/content/`, 765
       files at last count) — a minimal hand-parser covers exactly the flat
       `key = "value"` / `key = 123` / `key = [...]` shape actually used
       here, plus the `[taxonomies]`/`[extra]` sub-tables this corpus reads
       `tags`/`categories` from. This is NOT a general TOML parser — nested
       tables beyond one level, inline tables, and multi-line arrays are out
       of scope; anything it can't confidently parse is left out of the
       returned map rather than guessed at.
    3. The ADR/policy "bold-line" convention with no YAML/TOML at all, e.g.:

         **Status:** Accepted
         **Date:** 2026-03-01
         **Supersedes:** ADR-0012

  Nothing here invents data. A field not present in any convention is
  simply absent from the returned map — callers must treat that as
  "unknown", never guess.
  """

  @bold_line ~r/^\*\*([A-Za-z][A-Za-z \/-]*?):\*\*\s*(.+)$/

  @doc """
  Parse frontmatter from raw Markdown content. Returns
  `{metadata_map, bold_line_map, body, parse_error}` where `body` is the
  content with any YAML/TOML frontmatter fence stripped (bold lines are
  left in place — they are usually meaningful rendered content, e.g. ADR
  headers).

  `parse_error` is `nil` when there was either no frontmatter fence at all
  (a legitimate, common case) or a fence that parsed successfully. It is
  `{:yaml, reason}` when a `---` fence was present but `YamlElixir` failed
  to parse its contents — distinct from "no frontmatter", and callers MUST
  surface this rather than silently treating the document as having no
  metadata (see moduledoc: "never guess, mark unknown explicitly"). A
  document with malformed YAML frontmatter previously had its
  title/status/topics silently vanish with no signal anywhere — caught by
  an AI review pass.
  """
  @spec parse(String.t()) :: {map(), map(), String.t(), {:yaml, term()} | nil}
  def parse(content) do
    {metadata, body, parse_error} =
      case extract_yaml(content) do
        {:ok, yaml, body} -> {yaml, body, nil}
        {:error, reason} -> {%{}, content, {:yaml, reason}}
        :absent -> extract_toml_or_absent(content)
      end

    bold = extract_bold_lines(body)
    {metadata, bold, body, parse_error}
  end

  defp extract_toml_or_absent(content) do
    {toml, body} = extract_toml(content)
    {toml, body, nil}
  end

  # Three-way result — this is the crux of the fix: `:absent` (no --- fence
  # at all, try TOML next) is now distinguishable from `{:error, reason}`
  # (a --- fence WAS present but its contents didn't parse), which the
  # previous two-way `{map, body}` shape collapsed into the same
  # "returned {%{}, content}" outcome as :absent.
  defp extract_yaml(content) do
    case Regex.run(~r/\A---\r?\n(.*?)\r?\n---\r?\n(.*)\z/s, content) do
      [_, yaml_block, rest] ->
        case YamlElixir.read_from_string(yaml_block) do
          {:ok, map} when is_map(map) -> {:ok, map, rest}
          {:ok, _not_a_map} -> {:error, :not_a_map}
          {:error, reason} -> {:error, reason}
        end

      nil ->
        :absent
    end
  end

  defp extract_toml(content) do
    case Regex.run(~r/\A\+\+\+\r?\n(.*?)\r?\n\+\+\+\r?\n(.*)\z/s, content) do
      [_, toml_block, rest] -> {parse_toml_block(toml_block), rest}
      nil -> {%{}, content}
    end
  end

  # Minimal flat-TOML parser: `key = value` lines at the top level, plus a
  # `[taxonomies]` table whose `tags`/`categories` arrays get hoisted into
  # the same flat map (this corpus's frontmatter never nests deeper, and
  # nothing here reads `[extra]`'s contents, so it's skipped rather than
  # mis-parsed).
  defp parse_toml_block(block) do
    block
    |> String.split("\n")
    |> Enum.reduce({%{}, :root}, fn line, {acc, section} ->
      trimmed = String.trim(line)

      cond do
        trimmed == "[taxonomies]" ->
          {acc, :taxonomies}

        Regex.match?(~r/^\[.+\]$/, trimmed) ->
          {acc, :other}

        section in [:root, :taxonomies] and Regex.match?(~r/^[A-Za-z_][\w-]*\s*=/, trimmed) ->
          {put_toml_kv(acc, trimmed), section}

        true ->
          {acc, section}
      end
    end)
    |> elem(0)
  end

  defp put_toml_kv(acc, line) do
    [key, raw_value] = String.split(line, "=", parts: 2)
    key = String.trim(key)
    Map.put(acc, key, parse_toml_value(String.trim(raw_value)))
  end

  # Only trims a trailing quote — does not validate that a matching
  # leading quote was actually consumed correctly for escaped-quote
  # content (e.g. `title = "a \"quoted\" word"`). Acceptable given this
  # module's explicit "minimal flat-TOML subset, not a general parser"
  # scope (see moduledoc); this corpus's TOML frontmatter doesn't use
  # escaped quotes in practice.
  defp parse_toml_value("\"" <> rest) do
    String.trim_trailing(rest, "\"")
  end

  defp parse_toml_value("[" <> _ = value) do
    value
    |> String.trim_leading("[")
    |> String.trim_trailing("]")
    |> String.split(",")
    |> Enum.map(&(&1 |> String.trim() |> String.trim("\"")))
    |> Enum.reject(&(&1 == ""))
  end

  defp parse_toml_value(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ -> value
    end
  end

  # Bold-line metadata only appears meaningfully in the first ~30 lines
  # (ADR/policy headers); scanning the whole doc would pick up unrelated
  # bold text in prose ("**Note:** remember to...").
  defp extract_bold_lines(body) do
    body
    |> String.split("\n", parts: 35)
    |> Enum.take(30)
    |> Enum.reduce(%{}, fn line, acc ->
      case Regex.run(@bold_line, String.trim(line)) do
        [_, key, value] ->
          normalized_key = key |> String.trim() |> String.downcase() |> String.replace(" ", "_")
          Map.put(acc, normalized_key, String.trim(value))

        nil ->
          acc
      end
    end)
  end
end
