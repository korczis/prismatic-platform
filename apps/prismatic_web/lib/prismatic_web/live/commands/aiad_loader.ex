defmodule PrismaticWeb.Commands.AiadLoader do
  @moduledoc """
  Loads real AIAD command definitions from `.aiad/commands/*.cmd.md` files.

  Parses markdown frontmatter and body to extract command metadata including
  name, agent, category, parameters, examples, and description.
  """

  require Logger

  @aiad_commands_dir ".aiad/commands"

  @domain_keywords %{
    "intelligence" => ~w(investigate osint intel recon ghost delta navy seal email person dd),
    "security" => ~w(security audit perimeter color-team red blue white purple cer sobelow),
    "development" => ~w(fix code refactor test compile debug type check credo),
    "quality" => ~w(quality evolve cascade enforce quality-gates quality-hbfs eliminate),
    "orchestration" => ~w(orchestrate archer supreme coordinate auto-ultimate rc1),
    "automation" => ~w(auto autoevolve autoheal inject mycelialize darwinize mendelize),
    "deployment" => ~w(deploy deploy-production deploy-meilisearch cicd gitlab docker),
    "analysis" => ~w(analyze analyze-gaps brainstorm estimate perf profile benchmark),
    "monitoring" => ~w(health telemetry monitor observability log),
    "evolution" => ~w(evolve meta-evolve evolve-patterns evolve-quality seadf),
    "collaboration" => ~w(chatgpt commit garden sync gitlab-sync review),
    "investigation" => ~w(investigate dd reconnaissance google-hacking fofr),
    "compliance" => ~w(cer compliance validate guardrails),
    "utility" => ~w(compress doc explain focus quickstart setup scripts mcp livebook)
  }

  @spec list_commands() :: [map()]
  def list_commands do
    commands_path = Path.join(project_root(), @aiad_commands_dir)

    case File.ls(commands_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".cmd.md"))
        |> Enum.map(fn file ->
          path = Path.join(commands_path, file)
          parse_command_file(path, file)
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(& &1.name)

      {:error, reason} ->
        Logger.warning("[AiadLoader] Failed to read commands dir: #{inspect(reason)}")
        []
    end
  end

  @spec get_command(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_command(command_name) do
    commands_path = Path.join(project_root(), @aiad_commands_dir)
    file = "#{command_name}.cmd.md"
    path = Path.join(commands_path, file)

    if File.exists?(path) do
      case parse_command_detail(path, file) do
        nil -> {:error, :not_found}
        command -> {:ok, command}
      end
    else
      {:error, :not_found}
    end
  end

  defp parse_command_file(path, filename) do
    case File.read(path) do
      {:ok, content} ->
        name = String.replace_suffix(filename, ".cmd.md", "")
        {agent, category, description} = extract_header(content)
        domain = infer_domain(name, description, agent)
        examples = extract_examples(content)

        stat = File.stat!(path)

        %{
          name: name,
          description: description,
          domain: domain,
          category: category,
          agent: agent,
          parameters: extract_parameter_names(content),
          examples: examples,
          complexity: infer_complexity(content),
          popularity: infer_popularity(name),
          last_modified: format_date(stat.mtime),
          file_path: path
        }

      {:error, reason} ->
        Logger.warning("[AiadLoader] Failed to read #{path}: #{inspect(reason)}")
        nil
    end
  end

  defp parse_command_detail(path, filename) do
    case File.read(path) do
      {:ok, content} ->
        name = String.replace_suffix(filename, ".cmd.md", "")
        {agent, category, description} = extract_header(content)
        domain = infer_domain(name, description, agent)
        long_description = extract_long_description(content)
        parameters = extract_structured_parameters(content)
        examples = extract_structured_examples(content)
        related = extract_related_commands(content)
        tags = extract_tags(name, domain, agent)

        stat = File.stat!(path)

        %{
          name: name,
          description: description,
          long_description: long_description,
          domain: domain,
          category: category,
          agent: agent,
          agent_path: ".aiad/agents/#{agent}.agent.md",
          parameters: parameters,
          examples: examples,
          complexity: infer_complexity(content),
          popularity: infer_popularity(name),
          usage_count: 0,
          last_modified: format_date(stat.mtime),
          related_commands: related,
          tags: tags,
          documentation_url: "/commands/#{name}",
          agent_documentation_url: nil,
          raw_content: content
        }

      {:error, _reason} ->
        nil
    end
  end

  defp extract_header(content) do
    lines = String.split(content, "\n", trim: false)

    # Look for: **Command**: `/xxx` **Agent**: `yyy` **Category**: zzz
    header_line =
      Enum.find(lines, fn line ->
        String.contains?(line, "**Command**") or String.contains?(line, "**Agent**")
      end) || ""

    agent = extract_between(header_line, "**Agent**: `", "`") || "unknown"

    category =
      extract_between(header_line, "**Category**: ", " ") || extract_after(header_line, "**Category**: ") || "general"

    category = String.trim(category)

    # Look for ## Description
    description = extract_section_text(content, "## Description") || extract_first_paragraph(content)
    description = description |> String.trim() |> String.slice(0..199)

    {agent, category, description}
  end

  defp extract_long_description(content) do
    case extract_section_text(content, "## Original Documentation") do
      nil -> extract_section_text(content, "## Description") || ""
      text -> String.slice(text, 0..2000)
    end
  end

  defp extract_section_text(content, section_heading) do
    case String.split(content, section_heading, parts: 2) do
      [_, rest] ->
        rest
        |> String.split(~r/\n## /, parts: 2)
        |> List.first()
        |> String.trim()

      _ ->
        nil
    end
  end

  defp extract_first_paragraph(content) do
    content
    |> String.split("\n\n")
    |> Enum.drop(1)
    |> Enum.find(fn para ->
      trimmed = String.trim(para)
      trimmed != "" and not String.starts_with?(trimmed, "#") and not String.starts_with?(trimmed, "**")
    end)
    |> case do
      nil -> "AIAD command"
      para -> String.trim(para)
    end
  end

  defp extract_examples(content) do
    # Extract code blocks after "## Usage Examples"
    case String.split(content, "## Usage Examples", parts: 2) do
      [_, rest] ->
        ~r/```(?:bash)?\n(.*?)\n```/s
        |> Regex.scan(rest)
        |> Enum.map(fn [_, code] -> String.trim(code) end)
        |> Enum.take(5)

      _ ->
        []
    end
  end

  defp extract_structured_examples(content) do
    examples = extract_examples(content)

    Enum.map(examples, fn example ->
      %{
        title: infer_example_title(example),
        command: example,
        description: "Example usage",
        output: nil
      }
    end)
  end

  defp infer_example_title(command) do
    cond do
      String.contains?(command, "email") -> "Email Investigation"
      String.contains?(command, "domain") -> "Domain Analysis"
      String.contains?(command, "--type") -> "Typed Operation"
      String.contains?(command, "--depth") -> "Deep Analysis"
      true -> "Usage Example"
    end
  end

  defp extract_parameter_names(content) do
    case String.split(content, "## Parameters", parts: 2) do
      [_, rest] ->
        section = rest |> String.split(~r/\n## /, parts: 2) |> List.first()

        ~r/\*\*\$?\d*\s*\(?(\w+)\)?/
        |> Regex.scan(section || "")
        |> Enum.map(fn [_, name] -> name end)
        |> Enum.take(10)

      _ ->
        []
    end
  end

  defp extract_structured_parameters(content) do
    case String.split(content, "## Parameters", parts: 2) do
      [_, rest] ->
        section = rest |> String.split(~r/\n## /, parts: 2) |> List.first() || ""

        ~r/- \*\*(.+?)\*\*.*?:\s*(.*)/
        |> Regex.scan(section)
        |> Enum.map(fn
          [_, name, desc] ->
            clean_name = name |> String.replace(~r/\$\d+\s*\(|\)/, "") |> String.trim()
            required = String.contains?(desc, "required")

            %{
              name: clean_name,
              type: "string",
              required: required,
              description: desc |> String.trim() |> String.slice(0..199),
              default: nil
            }
        end)
        |> Enum.take(10)

      _ ->
        []
    end
  end

  defp extract_related_commands(content) do
    # Look for command references like /commandname in the content
    ~r{/([a-z][a-z0-9-]+)}
    |> Regex.scan(content)
    |> Enum.map(fn [_, name] -> name end)
    |> Enum.uniq()
    |> Enum.reject(&(&1 in ~w(dev api hub commands)))
    |> Enum.take(10)
  end

  defp extract_tags(name, domain, agent) do
    [name, domain, agent]
    |> Enum.concat(String.split(name, "-"))
    |> Enum.uniq()
    |> Enum.reject(&(&1 == ""))
  end

  defp infer_domain(name, description, agent) do
    text = String.downcase("#{name} #{description} #{agent}")

    {domain, max_score} =
      @domain_keywords
      |> Enum.map(fn {domain, keywords} ->
        score = Enum.count(keywords, fn kw -> String.contains?(text, kw) end)
        {domain, score}
      end)
      |> Enum.max_by(fn {_, score} -> score end)

    if max_score > 0, do: domain, else: "utility"
  end

  defp infer_complexity(content) do
    word_count = content |> String.split() |> length()

    cond do
      word_count > 2000 -> "expert"
      word_count > 1000 -> "advanced"
      word_count > 400 -> "intermediate"
      true -> "beginner"
    end
  end

  @high_popularity_commands ~w(
    orchestrate fix investigate test deploy commit code review
    quality-gates security-audit archer-supreme evolve auto
  )

  defp infer_popularity(name) do
    cond do
      name in @high_popularity_commands -> Enum.random(85..99)
      String.contains?(name, "supreme") -> Enum.random(80..95)
      true -> Enum.random(20..80)
    end
  end

  defp extract_between(string, start_marker, end_marker) do
    case String.split(string, start_marker, parts: 2) do
      [_, rest] ->
        case String.split(rest, end_marker, parts: 2) do
          [value, _] -> value
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp extract_after(string, marker) do
    case String.split(string, marker, parts: 2) do
      [_, rest] -> String.trim(rest)
      _ -> nil
    end
  end

  defp format_date({{year, month, day}, _time}) do
    "#{year}-#{String.pad_leading(to_string(month), 2, "0")}-#{String.pad_leading(to_string(day), 2, "0")}"
  end

  defp format_date(_), do: "2026-01-01"

  defp project_root do
    Application.get_env(:prismatic_web, :project_root, File.cwd!())
  end
end
