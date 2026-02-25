defmodule Mix.Tasks.Promo.GlossaryData do
  @moduledoc """
  Generate glossary-data.js for the promo site hover card system.

  Scans all glossary markdown files in `sites/promo/content/glossary/`,
  extracts title and description from TOML frontmatter, and generates
  a static JavaScript file used by the Alpine.js hover card component.

  ## Usage

      mix promo.glossary_data                    # Generate glossary-data.js
      mix promo.glossary_data --dry-run          # Show stats without writing
      mix promo.glossary_data --verbose          # Show per-entry details
      mix promo.glossary_data --output path.js   # Custom output path

  ## Description Fallback

  If a glossary entry has no `description` in frontmatter, the first
  paragraph of the markdown body is used as a fallback (truncated to
  200 characters).
  """

  use Mix.Task

  @shortdoc "Generate glossary-data.js for promo site hover cards"

  @default_glossary_dir "sites/promo/content/glossary"
  @default_output "sites/promo/static/js/glossary-data.js"
  @max_description_length 200

  @impl Mix.Task
  @spec run(list(String.t())) :: :ok
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          dry_run: :boolean,
          verbose: :boolean,
          output: :string,
          glossary_dir: :string
        ],
        aliases: [d: :dry_run, v: :verbose, o: :output]
      )

    glossary_dir =
      opts[:glossary_dir] || Path.join(File.cwd!(), @default_glossary_dir)

    output_path =
      opts[:output] || Path.join(File.cwd!(), @default_output)

    dry_run? = Keyword.get(opts, :dry_run, false)
    verbose? = Keyword.get(opts, :verbose, false)

    entries = parse_glossary_dir(glossary_dir)

    with_desc = Enum.count(entries, fn {_slug, data} -> data.description != "" end)
    without_desc = length(entries) - with_desc

    Mix.shell().info("Glossary Data Generator")
    Mix.shell().info("=======================")
    Mix.shell().info("  Source: #{glossary_dir}")
    Mix.shell().info("  Entries: #{length(entries)}")
    Mix.shell().info("  With description: #{with_desc}")
    Mix.shell().info("  Without description: #{without_desc}")
    Mix.shell().info("  Output: #{output_path}")

    if verbose? do
      Mix.shell().info("")

      Enum.each(entries, fn {slug, data} ->
        status = if data.description == "", do: "MISSING", else: "OK"
        desc_preview = String.slice(data.description, 0, 60)
        Mix.shell().info("  #{status} #{slug}: #{data.title} - #{desc_preview}")
      end)
    end

    unless dry_run? do
      js_content = generate_js(entries)
      File.mkdir_p!(Path.dirname(output_path))
      File.write!(output_path, js_content)
      Mix.shell().info("\nGenerated #{output_path} (#{length(entries)} entries)")
    else
      Mix.shell().info("\nDry run - no file written")
    end

    :ok
  end

  @doc """
  Parse all glossary markdown files in the given directory.

  Returns a sorted list of `{slug, %{title: String.t(), description: String.t()}}` tuples.
  """
  @spec parse_glossary_dir(String.t()) :: [
          {String.t(), %{title: String.t(), description: String.t()}}
        ]
  def parse_glossary_dir(glossary_dir) do
    glossary_dir
    |> Path.join("*.md")
    |> Path.wildcard()
    |> Enum.reject(&String.ends_with?(&1, "_index.md"))
    |> Enum.map(&parse_glossary_file/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(fn {slug, _data} -> slug end)
  end

  @doc """
  Parse a single glossary markdown file, extracting slug, title, and description.

  Returns `{slug, %{title: title, description: description}}` or `nil` if parsing fails.
  """
  @spec parse_glossary_file(String.t()) ::
          {String.t(), %{title: String.t(), description: String.t()}} | nil
  def parse_glossary_file(file_path) do
    slug = file_path |> Path.basename(".md")
    content = File.read!(file_path)

    case extract_frontmatter(content) do
      {:ok, title, description, body} ->
        final_description =
          if description == "" do
            extract_first_paragraph(body)
          else
            description
          end

        {slug,
         %{
           title: title,
           description: truncate(final_description, @max_description_length)
         }}

      :error ->
        nil
    end
  end

  @doc """
  Extract title, description, and body from TOML frontmatter.

  Expects content delimited by `+++` markers (Zola TOML frontmatter).
  """
  @spec extract_frontmatter(String.t()) :: {:ok, String.t(), String.t(), String.t()} | :error
  def extract_frontmatter(content) do
    case String.split(content, "+++", parts: 3) do
      [_before, frontmatter, body] ->
        title = extract_toml_value(frontmatter, "title")
        description = extract_toml_value(frontmatter, "description")
        {:ok, title, description, body}

      _ ->
        :error
    end
  end

  @doc """
  Extract a string value from TOML frontmatter by key.

  Handles both `key = "value"` and multiline values.
  """
  @spec extract_toml_value(String.t(), String.t()) :: String.t()
  def extract_toml_value(frontmatter, key) do
    pattern = ~r/^#{Regex.escape(key)}\s*=\s*"([^"]*(?:"[^"]*)*?)"/m

    case Regex.run(pattern, frontmatter) do
      [_, value] -> value
      nil -> ""
    end
  end

  @doc """
  Extract the first non-empty paragraph from markdown body.

  Skips headings (`##`), empty lines, and code blocks.
  """
  @spec extract_first_paragraph(String.t()) :: String.t()
  def extract_first_paragraph(body) do
    body
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> skip_code_blocks()
    |> Enum.reject(fn line ->
      line == "" or
        String.starts_with?(line, "#") or
        String.starts_with?(line, "---")
    end)
    |> case do
      [first | _] ->
        first
        |> String.replace(~r/\[([^\]]+)\]\([^)]+\)/, "\\1")
        |> String.replace(~r/\*\*([^*]+)\*\*/, "\\1")
        |> String.replace(~r/\*([^*]+)\*/, "\\1")
        |> String.trim()

      [] ->
        ""
    end
  end

  @spec skip_code_blocks([String.t()]) :: [String.t()]
  defp skip_code_blocks(lines) do
    {result, _in_code} =
      Enum.reduce(lines, {[], false}, fn line, {acc, in_code} ->
        cond do
          String.starts_with?(line, "```") and not in_code ->
            {acc, true}

          String.starts_with?(line, "```") and in_code ->
            {acc, false}

          in_code ->
            {acc, true}

          true ->
            {acc ++ [line], false}
        end
      end)

    result
  end

  @doc """
  Generate the JavaScript content for glossary-data.js.
  """
  @spec generate_js([{String.t(), %{title: String.t(), description: String.t()}}]) :: String.t()
  def generate_js(entries) do
    inner =
      entries
      |> Enum.map(fn {slug, data} ->
        escaped_title = escape_js(data.title)
        escaped_desc = escape_js(data.description)
        "  '#{escape_js(slug)}': { title: '#{escaped_title}', description: '#{escaped_desc}' }"
      end)
      |> Enum.join(",\n")

    "window.__GLOSSARY_DATA__ = {\n#{inner}\n};\n"
  end

  @doc """
  Truncate a string to the given length, appending `...` if truncated.
  """
  @spec truncate(String.t(), non_neg_integer()) :: String.t()
  def truncate(string, max_length) when byte_size(string) <= max_length, do: string

  def truncate(string, max_length) do
    String.slice(string, 0, max_length) <> "..."
  end

  @doc """
  Escape a string for safe embedding in JavaScript single-quoted strings.
  """
  @spec escape_js(String.t()) :: String.t()
  def escape_js(string) do
    string
    |> String.replace("\\", "\\\\")
    |> String.replace("'", "\\'")
    |> String.replace("\n", " ")
    |> String.replace("\r", "")
  end
end
