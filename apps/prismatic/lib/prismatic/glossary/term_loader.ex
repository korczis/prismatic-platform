defmodule Prismatic.Glossary.TermLoader do
  @moduledoc """
  Loads glossary terms from markdown files and registers them in the TermRegistry.

  Parses 890+ TOML-frontmatter markdown files from `sites/promo/content/glossary/`
  and batch-registers them into `Prismatic.Glossary.TermRegistry` at application
  boot time, providing sub-millisecond ETS-based access to all glossary metadata.

  ## Architecture

  ```
  sites/promo/content/glossary/*.md (TOML frontmatter)
      |
  TermLoader.load_all/1 (parse + batch register)
      |
  TermRegistry (3 ETS tables: terms, search, categories)
      |
  Prismatic.Glossary (unified API) + LiveView + REST API
  ```

  ## Usage

      # Load all terms from default directory
      {:ok, stats} = TermLoader.load_all()

      # Load from custom directory
      {:ok, stats} = TermLoader.load_all(glossary_dir: "/path/to/glossary")

      # Load with progress callback
      {:ok, stats} = TermLoader.load_all(on_progress: fn count -> IO.puts("Loaded \#{count}") end)
  """

  require Logger

  alias Prismatic.Glossary.TermRegistry

  @glossary_dir Path.join([File.cwd!(), "sites", "promo", "content", "glossary"])

  @doc """
  Loads all glossary terms from markdown files into the TermRegistry.

  ## Options

  - `:glossary_dir` - Directory containing markdown files (default: sites/promo/content/glossary/)
  - `:batch_size` - Number of terms per batch registration (default: 100)
  - `:on_progress` - Callback function receiving count of loaded terms

  ## Returns

  `{:ok, %{total_parsed: n, registered: n, failed: n, duration_ms: n}}`
  """
  @spec load_all(keyword()) :: {:ok, map()} | {:error, term()}
  def load_all(opts \\ []) do
    glossary_dir = Keyword.get(opts, :glossary_dir, @glossary_dir)
    batch_size = Keyword.get(opts, :batch_size, 100)
    on_progress = Keyword.get(opts, :on_progress)
    start_time = System.monotonic_time()

    :telemetry.execute([:glossary, :term_loader, :start], %{}, %{glossary_dir: glossary_dir})

    case parse_all_terms(glossary_dir) do
      {:ok, terms} when is_list(terms) ->
        {registered, failed} = register_in_batches(terms, batch_size, on_progress)

        duration_ms =
          System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

        stats = %{
          total_parsed: length(terms),
          registered: registered,
          failed: failed,
          duration_ms: duration_ms,
          source: glossary_dir
        }

        :telemetry.execute(
          [:glossary, :term_loader, :stop],
          %{
            duration: System.monotonic_time() - start_time,
            total_parsed: length(terms),
            registered: registered,
            failed: failed
          },
          %{glossary_dir: glossary_dir}
        )

        Logger.info(
          "[TermLoader] Loaded #{registered}/#{length(terms)} terms in #{duration_ms}ms"
        )

        {:ok, stats}

      {:error, reason} = error ->
        :telemetry.execute([:glossary, :term_loader, :error], %{}, %{
          glossary_dir: glossary_dir,
          error: reason
        })

        Logger.error("[TermLoader] Failed to load terms: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Parses a single markdown file and returns a term config map.
  """
  @spec parse_file(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, {frontmatter_str, markdown}} <- split_toml_frontmatter(content),
         {:ok, frontmatter} <- parse_toml(frontmatter_str) do
      slug = file_path |> Path.basename() |> Path.rootname(".md")
      extra = Map.get(frontmatter, "extra", %{})

      config = %{
        "slug" => slug,
        "title" => Map.get(frontmatter, "title", slug),
        "description" => Map.get(extra, "description", ""),
        "content" => String.trim(markdown),
        "category" => Map.get(extra, "category", "general"),
        "domain" => Map.get(extra, "domain", Map.get(extra, "category", "general")),
        "complexity" =>
          normalize_complexity(
            Map.get(extra, "complexity", Map.get(extra, "difficulty", "intermediate"))
          ),
        "stability" => Map.get(extra, "stability", "stable"),
        "tags" => Map.get(extra, "tags", []),
        "related_terms" => Map.get(extra, "related_terms", []),
        "weight" => Map.get(frontmatter, "weight", 50),
        "beam_related" => Map.get(extra, "beam_related", false),
        "security_relevant" => Map.get(extra, "security_relevant", false),
        "content_length" => String.length(String.trim(markdown))
      }

      {:ok, config}
    else
      {:error, reason} ->
        Logger.debug("[TermLoader] Failed to parse #{file_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # --- Internal ---

  @spec parse_all_terms(String.t()) :: {:ok, [map()]} | {:error, term()}
  defp parse_all_terms(dir) do
    case File.ls(dir) do
      {:ok, files} ->
        terms =
          files
          |> Enum.filter(fn f -> String.ends_with?(f, ".md") and f != "_index.md" end)
          |> Enum.map(fn f -> parse_file(Path.join(dir, f)) end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, term} -> term end)

        {:ok, terms}

      {:error, :enoent} ->
        Logger.warning("[TermLoader] Directory #{dir} not found")
        {:ok, []}

      {:error, reason} ->
        {:error, {:filesystem_error, reason}}
    end
  end

  @spec register_in_batches([map()], pos_integer(), (non_neg_integer() -> any()) | nil) ::
          {non_neg_integer(), non_neg_integer()}
  defp register_in_batches(terms, batch_size, on_progress) do
    terms
    |> Enum.chunk_every(batch_size)
    |> Enum.reduce({0, 0}, fn batch, {total_ok, total_fail} ->
      case TermRegistry.register_batch(batch) do
        {:ok, count} ->
          failed = length(batch) - count
          new_total = total_ok + count

          if on_progress, do: on_progress.(new_total)

          {new_total, total_fail + failed}

        {:error, _} ->
          {total_ok, total_fail + length(batch)}
      end
    end)
  end

  @spec split_toml_frontmatter(String.t()) :: {:ok, {String.t(), String.t()}} | {:error, term()}
  defp split_toml_frontmatter(content) do
    case String.split(content, ~r/^\+\+\+\s*$/m, parts: 3) do
      ["", frontmatter, markdown] ->
        {:ok, {String.trim(frontmatter), String.trim(markdown)}}

      [_no_frontmatter] ->
        {:ok, {"", String.trim(content)}}

      _ ->
        {:error, :invalid_toml_frontmatter}
    end
  end

  @spec parse_toml(String.t()) :: {:ok, map()} | {:error, term()}
  defp parse_toml(""), do: {:ok, %{}}

  defp parse_toml(toml_str) do
    try do
      result =
        toml_str
        |> String.split("\n")
        |> Enum.reduce({%{}, nil}, fn line, {acc, current_section} ->
          line = String.trim(line)
          parse_toml_line(line, acc, current_section)
        end)
        |> elem(0)

      {:ok, result}
    rescue
      e -> {:error, {:toml_parse_error, Exception.message(e)}}
    end
  end

  defp parse_toml_line("", acc, section), do: {acc, section}
  defp parse_toml_line("#" <> _rest, acc, section), do: {acc, section}

  defp parse_toml_line("[" <> rest, acc, _section) do
    section_name = String.trim_trailing(rest, "]") |> String.trim()

    acc =
      if not Map.has_key?(acc, section_name) do
        Map.put(acc, section_name, %{})
      else
        acc
      end

    {acc, section_name}
  end

  defp parse_toml_line(line, acc, section) do
    case String.split(line, "=", parts: 2) do
      [key, value] ->
        key = String.trim(key)
        value = String.trim(value) |> parse_toml_value()

        if section do
          section_map = Map.get(acc, section, %{})
          updated_section = Map.put(section_map, key, value)
          {Map.put(acc, section, updated_section), section}
        else
          {Map.put(acc, key, value), section}
        end

      _ ->
        {acc, section}
    end
  end

  defp parse_toml_value("true"), do: true
  defp parse_toml_value("false"), do: false

  defp parse_toml_value(value) do
    cond do
      String.starts_with?(value, "\"") and String.ends_with?(value, "\"") ->
        String.slice(value, 1..-2//1)

      String.starts_with?(value, "[") and String.ends_with?(value, "]") ->
        value
        |> String.slice(1..-2//1)
        |> String.split(",")
        |> Enum.map(fn item ->
          item |> String.trim() |> String.trim("\"")
        end)
        |> Enum.reject(&(&1 == ""))

      String.match?(value, ~r/^\d+$/) ->
        String.to_integer(value)

      String.match?(value, ~r/^\d+\.\d+$/) ->
        String.to_float(value)

      true ->
        value
    end
  end

  defp normalize_complexity(complexity) when is_binary(complexity) do
    case String.downcase(complexity) do
      "beginner" -> "beginner"
      "basic" -> "beginner"
      "intermediate" -> "intermediate"
      "advanced" -> "advanced"
      "expert" -> "expert"
      _ -> "intermediate"
    end
  end

  defp normalize_complexity(_), do: "intermediate"
end
