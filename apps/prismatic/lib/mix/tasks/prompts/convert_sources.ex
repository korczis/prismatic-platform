defmodule Mix.Tasks.Prompts.ConvertSources do
  @moduledoc """
  Converts prompt files from GARDEN legacy + .claude sources to TOML-frontmatter markdown.

  Sources:
  - garden/prismatic-legacy/priv/prompts/ (233 files)
  - .claude/prompts/ (14 files)
  - .claude/fragments/ (44 files)

  Output: apps/prismatic/priv/prompts/{category}/{slug}.md

  ## Usage

      mix prompts.convert_sources
      mix prompts.convert_sources --dry-run
      mix prompts.convert_sources --force
  """

  use Mix.Task

  require Logger

  @shortdoc "Convert GARDEN + .claude prompt sources to TOML-frontmatter markdown"

  @output_dir "apps/prismatic/priv/prompts"

  @category_mapping %{
    "interpreter" => "system",
    "llm" => "system",
    "seeder" => "development",
    "util" => "development",
    "planner" => "coordination",
    "crawler" => "development",
    "stream" => "development",
    "runtime" => "system",
    "registry" => "system",
    "telemetry" => "system",
    "code" => "development",
    "scheduler" => "system",
    "simulation" => "pattern",
    "observer" => "system",
    "agent" => "persona",
    "reasoning" => "pattern",
    "live" => "development",
    "task" => "coordination"
  }

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    dry_run = "--dry-run" in args
    force = "--force" in args

    Mix.shell().info("Converting prompt sources to TOML-frontmatter markdown...")
    Mix.shell().info("Output: #{@output_dir}")
    Mix.shell().info("Mode: #{if dry_run, do: "DRY RUN", else: "WRITE"}")

    stats = %{converted: 0, skipped: 0, errors: 0}

    stats =
      stats
      |> convert_garden_legacy(dry_run, force)
      |> convert_claude_prompts(dry_run, force)
      |> convert_claude_fragments(dry_run, force)

    Mix.shell().info("")
    Mix.shell().info("Conversion complete:")
    Mix.shell().info("  Converted: #{stats.converted}")
    Mix.shell().info("  Skipped: #{stats.skipped}")
    Mix.shell().info("  Errors: #{stats.errors}")

    :ok
  end

  # ---------------------------------------------------------------------------
  # GARDEN Legacy Prompts
  # ---------------------------------------------------------------------------

  defp convert_garden_legacy(stats, dry_run, force) do
    garden_dir = "garden/prismatic-legacy/priv/prompts"

    if File.dir?(garden_dir) do
      Mix.shell().info("\n[1/3] Converting GARDEN legacy prompts from #{garden_dir}...")

      garden_dir
      |> list_files_recursive()
      |> Enum.filter(fn path ->
        ext = Path.extname(path)
        ext in [".txt", ".md"] and Path.basename(path) != "README.md"
      end)
      |> Enum.reduce(stats, fn file_path, acc ->
        convert_garden_file(file_path, garden_dir, dry_run, force, acc)
      end)
    else
      Mix.shell().info("\n[1/3] GARDEN directory not found: #{garden_dir} - skipping")
      stats
    end
  end

  defp convert_garden_file(file_path, base_dir, dry_run, force, stats) do
    relative = Path.relative_to(file_path, base_dir)
    parts = Path.split(relative)

    {category, slug} = infer_category_and_slug(parts)

    output_path = Path.join([@output_dir, category, "#{slug}.md"])

    if File.exists?(output_path) and not force do
      %{stats | skipped: stats.skipped + 1}
    else
      case File.read(file_path) do
        {:ok, content} ->
          toml_content =
            build_toml_prompt(
              title: humanize(slug),
              description: "Legacy prompt from GARDEN prismatic-legacy",
              weight: 50,
              category: category,
              prompt_type: infer_prompt_type(content, slug),
              tags: infer_tags(parts, content),
              source: "garden/prismatic-legacy",
              source_file: file_path,
              provider: "any",
              variables: extract_variables(content),
              complexity: "intermediate",
              stability: "stable",
              content: String.trim(content)
            )

          if dry_run do
            Mix.shell().info("  [DRY] #{output_path}")
          else
            output_path |> Path.dirname() |> File.mkdir_p!()
            File.write!(output_path, toml_content)
            Mix.shell().info("  [OK] #{output_path}")
          end

          %{stats | converted: stats.converted + 1}

        {:error, reason} ->
          Mix.shell().error("  [ERR] #{file_path}: #{inspect(reason)}")
          %{stats | errors: stats.errors + 1}
      end
    end
  end

  # ---------------------------------------------------------------------------
  # .claude/prompts/
  # ---------------------------------------------------------------------------

  defp convert_claude_prompts(stats, dry_run, force) do
    prompts_dir = ".claude/prompts"

    if File.dir?(prompts_dir) do
      Mix.shell().info("\n[2/3] Converting .claude/prompts/ ...")

      prompts_dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".md"))
      |> Enum.reject(&(&1 == "README.md"))
      |> Enum.reduce(stats, fn filename, acc ->
        convert_claude_prompt_file(Path.join(prompts_dir, filename), dry_run, force, acc)
      end)
    else
      Mix.shell().info("\n[2/3] .claude/prompts/ not found - skipping")
      stats
    end
  end

  defp convert_claude_prompt_file(file_path, dry_run, force, stats) do
    slug = file_path |> Path.basename() |> Path.rootname(".md") |> slugify()
    category = infer_category_from_content(file_path)
    output_path = Path.join([@output_dir, category, "#{slug}.md"])

    if File.exists?(output_path) and not force do
      %{stats | skipped: stats.skipped + 1}
    else
      case File.read(file_path) do
        {:ok, content} ->
          {title, body} = extract_title_and_body(content)

          toml_content =
            build_toml_prompt(
              title: title || humanize(slug),
              description: "Platform prompt from .claude/prompts",
              weight: 40,
              category: category,
              prompt_type: infer_prompt_type(body, slug),
              tags: infer_tags_from_content(body),
              source: ".claude/prompts",
              source_file: file_path,
              provider: "any",
              variables: extract_variables(body),
              complexity: "advanced",
              stability: "stable",
              content: String.trim(body)
            )

          if dry_run do
            Mix.shell().info("  [DRY] #{output_path}")
          else
            output_path |> Path.dirname() |> File.mkdir_p!()
            File.write!(output_path, toml_content)
            Mix.shell().info("  [OK] #{output_path}")
          end

          %{stats | converted: stats.converted + 1}

        {:error, reason} ->
          Mix.shell().error("  [ERR] #{file_path}: #{inspect(reason)}")
          %{stats | errors: stats.errors + 1}
      end
    end
  end

  # ---------------------------------------------------------------------------
  # .claude/fragments/
  # ---------------------------------------------------------------------------

  defp convert_claude_fragments(stats, dry_run, force) do
    fragments_dir = ".claude/fragments"

    if File.dir?(fragments_dir) do
      Mix.shell().info("\n[3/3] Converting .claude/fragments/ ...")

      fragments_dir
      |> list_files_recursive()
      |> Enum.filter(&String.ends_with?(&1, ".md"))
      |> Enum.reject(&(Path.basename(&1) == "README.md"))
      |> Enum.reduce(stats, fn file_path, acc ->
        convert_fragment_file(file_path, fragments_dir, dry_run, force, acc)
      end)
    else
      Mix.shell().info("\n[3/3] .claude/fragments/ not found - skipping")
      stats
    end
  end

  defp convert_fragment_file(file_path, base_dir, dry_run, force, stats) do
    relative = Path.relative_to(file_path, base_dir)
    slug = relative |> Path.rootname(".md") |> String.replace("/", "-") |> slugify()
    output_path = Path.join([@output_dir, "fragment", "#{slug}.md"])

    if File.exists?(output_path) and not force do
      %{stats | skipped: stats.skipped + 1}
    else
      case File.read(file_path) do
        {:ok, content} ->
          {title, body} = extract_title_and_body(content)

          toml_content =
            build_toml_prompt(
              title: title || humanize(slug),
              description: "Reusable fragment from .claude/fragments",
              weight: 30,
              category: "fragment",
              prompt_type: "fragment",
              tags: ["fragment" | infer_tags_from_content(body)],
              source: ".claude/fragments",
              source_file: file_path,
              provider: "any",
              variables: extract_variables(body),
              complexity: "intermediate",
              stability: "stable",
              content: String.trim(body)
            )

          if dry_run do
            Mix.shell().info("  [DRY] #{output_path}")
          else
            output_path |> Path.dirname() |> File.mkdir_p!()
            File.write!(output_path, toml_content)
            Mix.shell().info("  [OK] #{output_path}")
          end

          %{stats | converted: stats.converted + 1}

        {:error, reason} ->
          Mix.shell().error("  [ERR] #{file_path}: #{inspect(reason)}")
          %{stats | errors: stats.errors + 1}
      end
    end
  end

  # ---------------------------------------------------------------------------
  # TOML Builder
  # ---------------------------------------------------------------------------

  defp build_toml_prompt(opts) do
    title = Keyword.fetch!(opts, :title)
    description = Keyword.fetch!(opts, :description)
    weight = Keyword.fetch!(opts, :weight)
    category = Keyword.fetch!(opts, :category)
    prompt_type = Keyword.fetch!(opts, :prompt_type)
    tags = Keyword.fetch!(opts, :tags)
    source = Keyword.fetch!(opts, :source)
    source_file = Keyword.fetch!(opts, :source_file)
    provider = Keyword.fetch!(opts, :provider)
    variables = Keyword.fetch!(opts, :variables)
    complexity = Keyword.fetch!(opts, :complexity)
    stability = Keyword.fetch!(opts, :stability)
    content = Keyword.fetch!(opts, :content)

    today = Date.utc_today() |> Date.to_iso8601()
    tags_str = tags |> Enum.map(&~s("#{&1}")) |> Enum.join(", ")
    vars_str = variables |> Enum.map(&~s("#{&1}")) |> Enum.join(", ")
    use_cases_str = Keyword.get(opts, :use_cases, []) |> Enum.map(&~s("#{&1}")) |> Enum.join(", ")

    related_str =
      Keyword.get(opts, :related_prompts, []) |> Enum.map(&~s("#{&1}")) |> Enum.join(", ")

    """
    +++
    title = "#{escape_toml(title)}"
    description = "#{escape_toml(description)}"
    weight = #{weight}

    [extra]
    category = "#{category}"
    prompt_type = "#{prompt_type}"
    tags = [#{tags_str}]
    source = "#{source}"
    source_file = "#{escape_toml(source_file)}"
    provider = "#{provider}"
    variables = [#{vars_str}]
    complexity = "#{complexity}"
    stability = "#{stability}"
    token_estimate = #{estimate_tokens(content)}
    use_cases = [#{use_cases_str}]
    related_prompts = [#{related_str}]
    date_created = "#{today}"
    date_updated = "#{today}"
    +++

    #{content}
    """
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp list_files_recursive(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          full_path = Path.join(dir, entry)

          if File.dir?(full_path) do
            list_files_recursive(full_path)
          else
            [full_path]
          end
        end)

      {:error, _} ->
        []
    end
  end

  defp infer_category_and_slug(parts) do
    case parts do
      ["prismatic", subcategory | rest] ->
        category = Map.get(@category_mapping, subcategory, "development")
        slug = rest |> List.last() |> Path.rootname() |> slugify()
        slug = "#{subcategory}-#{slug}"
        {category, slug}

      [filename] ->
        slug = filename |> Path.rootname() |> slugify()
        {"general", slug}

      other ->
        slug = other |> List.last() |> Path.rootname() |> slugify()
        category = List.first(other) |> then(&Map.get(@category_mapping, &1, "general"))
        {category, slug}
    end
  end

  defp infer_prompt_type(content, slug) do
    content_lower = String.downcase(content)
    slug_lower = String.downcase(slug)

    cond do
      String.contains?(slug_lower, "system") -> "system"
      String.contains?(slug_lower, "persona") -> "persona"
      String.contains?(content_lower, "you are") and String.length(content) > 500 -> "system"
      String.contains?(content_lower, "{{") -> "template"
      String.contains?(slug_lower, "workflow") -> "workflow"
      String.contains?(slug_lower, "scenario") -> "scenario"
      true -> "template"
    end
  end

  defp infer_tags(parts, content) do
    path_tags =
      parts
      |> Enum.reject(&(&1 in ["prismatic", "PROMPT.txt", "README.md"]))
      |> Enum.map(&Path.rootname/1)
      |> Enum.map(&String.downcase/1)
      |> Enum.take(3)

    content_tags = infer_tags_from_content(content)

    (path_tags ++ content_tags) |> Enum.uniq() |> Enum.take(5)
  end

  defp infer_tags_from_content(content) do
    content_lower = String.downcase(content)

    tags = []
    tags = if String.contains?(content_lower, "osint"), do: ["osint" | tags], else: tags
    tags = if String.contains?(content_lower, "security"), do: ["security" | tags], else: tags
    tags = if String.contains?(content_lower, "elixir"), do: ["elixir" | tags], else: tags
    tags = if String.contains?(content_lower, "agent"), do: ["agent" | tags], else: tags

    tags =
      if String.contains?(content_lower, "investigation"),
        do: ["investigation" | tags],
        else: tags

    tags = if String.contains?(content_lower, "czech"), do: ["czech" | tags], else: tags

    Enum.take(tags, 4)
  end

  defp infer_category_from_content(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        content_lower = String.downcase(content)
        slug_lower = file_path |> Path.basename() |> String.downcase()

        cond do
          String.contains?(slug_lower, "osint") -> "osint"
          String.contains?(slug_lower, "investigation") -> "investigation"
          String.contains?(slug_lower, "development") -> "development"
          String.contains?(slug_lower, "storage") -> "development"
          String.contains?(slug_lower, "dashboard") -> "development"
          String.contains?(content_lower, "osint") -> "osint"
          String.contains?(content_lower, "investigation") -> "investigation"
          String.contains?(content_lower, "you are") -> "persona"
          true -> "development"
        end

      _ ->
        "development"
    end
  end

  defp extract_title_and_body(content) do
    case String.split(content, "\n", parts: 2) do
      [first_line, rest] ->
        if String.starts_with?(first_line, "# ") do
          title = String.trim_leading(first_line, "# ") |> String.trim()
          {title, String.trim(rest)}
        else
          {nil, content}
        end

      _ ->
        {nil, content}
    end
  end

  defp extract_variables(content) do
    ~r/\{\{(\w+)\}\}/
    |> Regex.scan(content)
    |> Enum.map(fn [_, var] -> var end)
    |> Enum.uniq()
  end

  defp estimate_tokens(content), do: div(String.length(content), 4)

  defp slugify(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  defp humanize(slug) do
    slug
    |> String.replace(~r/[_-]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp escape_toml(str) do
    str
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
  end
end
