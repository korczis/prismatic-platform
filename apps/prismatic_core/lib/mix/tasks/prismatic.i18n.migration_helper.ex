# I18N:EXEMPT_FILE Mix task documents anti-patterns in moduledoc as examples; the
# `defp my_label(:atom, "cs")` strings inside @moduledoc are illustrations, not real dispatch.
defmodule Mix.Tasks.Prismatic.I18n.MigrationHelper do
  @shortdoc "Generate Gettext refactor patch from manual locale dispatch / @translations map"

  @moduledoc """
  i18n migration helper task. Takes an Elixir source file containing manual
  locale-dispatch anti-patterns and emits a Gettext-driven refactor.

  Detects two anti-pattern shapes:

  1. **Module-scope `@translations` map**:

     ```elixir
     @translations %{
       "cs" => %{atom_key: "Czech text", ...},
       "en" => %{atom_key: "English text", ...}
     }
     ```

  2. **Function-head locale dispatch**:

     ```elixir
     defp my_label(:atom, "cs"), do: "Czech text"
     defp my_label(:atom, _), do: "English text"
     ```

  For both shapes, emits:

    - A list of `defp <helper>(:atom_key), do: gettext("English text")` clauses
    - A list of `msgid "English text" / msgstr "Czech text"` entries for cs.po

  ## Usage

      # Print the refactor patch to stdout (default)
      mix prismatic.i18n.migration_helper apps/prismatic_web/lib/.../cer_dashboard_live.ex

      # JSON output for tooling integration
      mix prismatic.i18n.migration_helper <path> --json

      # Dump only the .po entries
      mix prismatic.i18n.migration_helper <path> --po-only

      # Dump only the Elixir clauses
      mix prismatic.i18n.migration_helper <path> --clauses-only

      # Override the helper function name (default: gettext_for_key)
      mix prismatic.i18n.migration_helper <path> --helper=label_for

  ## What it does NOT do

  This task is **read-only and prints suggestions**. It does NOT modify the
  source file, does NOT touch `.po` files, and does NOT run `mix gettext.extract`.
  Apply the suggestions yourself via `Edit` tool or `mix gettext.merge` workflow.

  This is by design — the task is a generator, not a mutator. Mutation
  belongs in the developer's PR workflow.
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, paths, _} =
      OptionParser.parse(args,
        strict: [
          json: :boolean,
          po_only: :boolean,
          clauses_only: :boolean,
          helper: :string
        ],
        aliases: [j: :json]
      )

    case paths do
      [] ->
        Mix.shell().error("Usage: mix prismatic.i18n.migration_helper <path/to/file.ex>")
        System.halt(2)

      [path | _] ->
        helper_name = Keyword.get(opts, :helper, "gettext_for_key")

        case analyze(path, helper_name) do
          {:ok, analysis} -> render(analysis, opts)
          {:error, reason} -> Mix.raise("Analysis failed: #{inspect(reason)}")
        end
    end
  end

  @doc """
  Analyze a source file for locale-dispatch anti-patterns.

  Returns `{:ok, %{kind, entries, helper, source}}` on success or
  `{:error, reason}` on parse failure.

  Public for testing — exposed so tests can drive the analyzer
  without spawning a Mix task.

  Pattern kinds:
  - `:module_translations_map` — found `@translations %{...}`
  - `:locale_dispatch` — found `defp foo(_, "cs")` patterns
  - `:none` — no anti-patterns detected
  """
  @spec analyze(Path.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def analyze(path, helper_name \\ "gettext_for_key") do
    case File.read(path) do
      {:ok, content} ->
        cond do
          has_translations_map?(content) ->
            extract_translations_map(content, helper_name, path)

          has_locale_dispatch?(content) ->
            extract_locale_dispatch(content, helper_name, path)

          true ->
            {:ok,
             %{
               kind: :none,
               entries: [],
               helper: helper_name,
               source: path
             }}
        end

      {:error, reason} ->
        {:error, {:cannot_read, reason}}
    end
  end

  defp has_translations_map?(content), do: String.contains?(content, "@translations %{")

  defp has_locale_dispatch?(content) do
    Regex.match?(~r/^\s*defp?\s+\w+\s*\([^)]*,\s*"(cs|en|sk|de)"\s*\)/m, content)
  end

  defp extract_translations_map(content, helper_name, path) do
    # Find the @translations block and extract cs/en sections
    with {:ok, cs_section} <- find_locale_section(content, "cs"),
         {:ok, en_section} <- find_locale_section(content, "en") do
      cs_pairs = parse_locale_pairs(cs_section)
      en_pairs = parse_locale_pairs(en_section)

      entries =
        en_pairs
        |> Enum.map(fn {key, en_value} ->
          %{
            key: key,
            en: en_value,
            cs: Map.get(cs_pairs, key, en_value)
          }
        end)

      {:ok,
       %{
         kind: :module_translations_map,
         entries: entries,
         helper: helper_name,
         source: path,
         total: length(entries)
       }}
    end
  end

  defp find_locale_section(content, locale) do
    pattern = ~r/"#{locale}"\s*=>\s*%\{(.*?)\}/s

    case Regex.run(pattern, content) do
      [_, body] -> {:ok, body}
      _ -> {:error, {:locale_section_missing, locale}}
    end
  end

  defp parse_locale_pairs(section) do
    inline = ~r/^\s*([a-z_][a-z_0-9]*):\s*"((?:[^"\\]|\\.)*)"/m
    multiline = ~r/^\s*([a-z_][a-z_0-9]*):\s*\n\s+"((?:[^"\\]|\\.)*)"/m

    Regex.scan(inline, section)
    |> Enum.concat(Regex.scan(multiline, section))
    |> Enum.reduce(%{}, fn [_, key, value], acc -> Map.put(acc, key, value) end)
  end

  defp extract_locale_dispatch(content, helper_name, path) do
    # Capture: defp foo(:atom, "cs"), do: "value"
    pattern = ~r/^\s*defp?\s+(\w+)\s*\(\s*:?(\w+)\s*,\s*"(cs|en)"\s*\)\s*,\s*do:\s*"((?:[^"\\]|\\.)*)"/m

    matches = Regex.scan(pattern, content)

    grouped =
      matches
      |> Enum.reduce(%{}, fn [_, _fn_name, key, locale, value], acc ->
        Map.update(acc, key, %{locale => value}, &Map.put(&1, locale, value))
      end)

    entries =
      grouped
      |> Enum.map(fn {key, values} ->
        en = Map.get(values, "en", Map.get(values, "cs", to_string(key)))
        cs = Map.get(values, "cs", en)
        %{key: key, en: en, cs: cs}
      end)
      |> Enum.sort_by(& &1.key)

    {:ok,
     %{
       kind: :locale_dispatch,
       entries: entries,
       helper: helper_name,
       source: path,
       total: length(entries)
     }}
  end

  defp render(%{kind: :none} = analysis, opts) do
    if Keyword.get(opts, :json) do
      IO.puts(Jason.encode!(analysis, pretty: true))
    else
      IO.puts("# No locale-dispatch anti-patterns detected in #{analysis.source}")
      IO.puts("")
      IO.puts("Nothing to migrate.")
    end
  end

  defp render(analysis, opts) do
    cond do
      Keyword.get(opts, :json) ->
        IO.puts(Jason.encode!(analysis, pretty: true))

      Keyword.get(opts, :po_only) ->
        emit_po_entries(analysis.entries)

      Keyword.get(opts, :clauses_only) ->
        emit_elixir_clauses(analysis.entries, analysis.helper)

      true ->
        emit_full_report(analysis)
    end
  end

  defp emit_full_report(analysis) do
    IO.puts("# i18n Migration Helper")
    IO.puts("")
    IO.puts("**Source**: `#{analysis.source}`")
    IO.puts("**Detected**: `#{analysis.kind}` (#{analysis.total} entries)")
    IO.puts("**Helper name**: `#{analysis.helper}/1`")
    IO.puts("")
    IO.puts("## Suggested Elixir clauses")
    IO.puts("")
    IO.puts("```elixir")
    emit_elixir_clauses(analysis.entries, analysis.helper)
    IO.puts("```")
    IO.puts("")
    IO.puts("## Suggested cs.po entries")
    IO.puts("")
    IO.puts("```")
    emit_po_entries(analysis.entries)
    IO.puts("```")
    IO.puts("")
    IO.puts("## Migration steps")
    IO.puts("")
    IO.puts("1. Apply the Elixir clauses above to replace the existing dispatch.")
    IO.puts("2. Run `mix gettext.extract && mix gettext.merge priv/gettext --locale cs`.")
    IO.puts("3. Append the cs.po entries to `priv/gettext/cs/LC_MESSAGES/default.po`.")
    IO.puts("4. Verify with `mix compile --warnings-as-errors`.")
    IO.puts("5. Run `mix prismatic.i18n.audit --json` and confirm violation count dropped.")
  end

  defp emit_elixir_clauses(entries, helper) do
    Enum.each(entries, fn %{key: key, en: en} ->
      en_escaped = escape_elixir_string(en)
      IO.puts("  defp #{helper}(:#{key}), do: gettext(\"#{en_escaped}\")")
    end)

    IO.puts("  defp #{helper}(key), do: to_string(key)")
  end

  defp emit_po_entries(entries) do
    Enum.each(entries, fn %{en: en, cs: cs} ->
      en_escaped = escape_po_string(en)
      cs_escaped = escape_po_string(cs)
      IO.puts("msgid \"#{en_escaped}\"")
      IO.puts("msgstr \"#{cs_escaped}\"")
      IO.puts("")
    end)
  end

  defp escape_elixir_string(s) do
    s
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
  end

  defp escape_po_string(s) do
    s
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
  end
end
