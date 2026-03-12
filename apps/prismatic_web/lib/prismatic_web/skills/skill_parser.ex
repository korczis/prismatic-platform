defmodule PrismaticWeb.Skills.SkillParser do
  @moduledoc """
  Parser for skill markdown files in the .claude/skills/ directory.

  Extracts metadata, patterns, commands, and content from skill markdown files
  and converts them to structured skill data for the registry.
  """

  require Logger

  @skills_dir Path.join([__DIR__, "../../../../../.claude/skills"])

  @doc """
  Parses all skill files from the skills directory.
  """
  def parse_all_skills do
    if File.exists?(@skills_dir) do
      @skills_dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".md"))
      |> Enum.map(&parse_skill_file/1)
      |> Enum.reject(&is_nil/1)
    else
      Logger.warning("Skills directory not found: #{@skills_dir}")
      []
    end
  end

  @doc """
  Parses a single skill file and returns structured skill data.
  """
  def parse_skill_file(filename) do
    file_path = Path.join(@skills_dir, filename)
    slug = Path.basename(filename, ".md")

    try do
      content = File.read!(file_path)

      %{
        slug: slug,
        name: extract_title(content),
        description: extract_description(content),
        category: infer_category(slug, content),
        authority_level: infer_authority_level(content),
        usage_frequency: infer_usage_frequency(slug),
        dependencies: extract_dependencies(content),
        patterns: extract_patterns(content),
        commands: extract_commands(content),
        content: content,
        file_path: file_path,
        created_at: get_file_created_at(file_path),
        updated_at: get_file_updated_at(file_path)
      }
    rescue
      error ->
        Logger.error("Failed to parse skill file #{filename}: #{inspect(error)}")
        nil
    end
  end

  @doc """
  Extracts the title from markdown content (first # heading).
  """
  def extract_title(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] -> String.trim(title)
      nil -> "Unknown Skill"
    end
  end

  @doc """
  Extracts description from markdown content.
  Looks for the first paragraph after the title.
  """
  def extract_description(content) do
    # Remove title and find first substantial paragraph
    content_without_title = Regex.replace(~r/^#\s+.+\n/, content, "")

    case Regex.run(~r/^(.+?)(?:\n\n|\n#)/s, String.trim(content_without_title)) do
      [_, description] ->
        description
        |> String.trim()
        |> String.replace(~r/\n+/, " ")
        |> String.slice(0, 200)

      nil ->
        "Platform operational skill"
    end
  end

  @doc """
  Extracts command patterns from markdown code blocks.
  """
  def extract_commands(content) do
    # Look for bash/shell code blocks
    bash_blocks = Regex.scan(~r/```(?:bash|shell)\n(.*?)```/s, content)

    bash_blocks
    |> Enum.flat_map(fn [_, block] ->
      block
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == "" || String.starts_with?(&1, "#")))
      |> Enum.map(fn command ->
        %{
          command: command,
          description: extract_command_description(command, content)
        }
      end)
    end)
    # Limit to first 10 commands
    |> Enum.take(10)
  end

  @doc """
  Extracts code patterns from markdown.
  """
  def extract_patterns(content) do
    # Look for various code blocks and patterns
    code_blocks = Regex.scan(~r/```(\w+)?\n(.*?)```/s, content)

    code_blocks
    |> Enum.map(fn
      [_, lang, code] when lang != "" ->
        %{
          language: lang,
          code: String.trim(code),
          description: extract_pattern_description(code, content)
        }

      [_, "", code] ->
        %{
          language: "text",
          code: String.trim(code),
          description: extract_pattern_description(code, content)
        }
    end)
    # Limit to first 5 patterns
    |> Enum.take(5)
  end

  @doc """
  Extracts skill dependencies from "Related Skills" section.
  """
  def extract_dependencies(content) do
    case Regex.run(~r/## Related Skills.*?\n(.*?)(?:\n##|\z)/s, content) do
      [_, related_section] ->
        related_section
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "- "))
        |> Enum.map(fn line ->
          # Extract skill names from markdown links or plain text
          case Regex.run(~r/\[([^\]]+)\.md\]/, line) do
            [_, skill_name] ->
              skill_name

            nil ->
              case Regex.run(~r/`([^`]+)\.md`/, line) do
                [_, skill_name] -> skill_name
                nil -> nil
              end
          end
        end)
        |> Enum.reject(&is_nil/1)

      nil ->
        []
    end
  end

  ## Private Functions

  defp infer_category(slug, content) do
    cond do
      slug in [
        "archer-supreme-operations",
        "platform-evolution-operations",
        "intelligence-infrastructure",
        "session-context-management",
        "advanced-quality-enforcement",
        "plat-project-management",
        "master-operations-index"
      ] ->
        :core

      String.contains?(content, ["COSMIC CLEARANCE", "transcendence", "emergency"]) ->
        :specialized

      slug in ["platform-navigation", "quality-gates", "elixir-umbrella-patterns", "git-workflow"] ->
        :foundation

      String.contains?(slug, ["operations", "deployment", "gitlab", "cer-", "performance"]) ->
        :specialized

      true ->
        :foundation
    end
  end

  defp infer_authority_level(content) do
    cond do
      String.contains?(content, ["COSMIC CLEARANCE", "POST-COSMIC", "TRANSCENDENCE"]) ->
        :cosmic

      String.contains?(content, ["ENTERPRISE", "PLAT-", "compliance"]) ->
        :enterprise

      String.contains?(content, ["technical", "deployment", "performance"]) ->
        :technical

      true ->
        :foundation
    end
  end

  defp infer_usage_frequency(slug) do
    # Based on 1000-session analysis results
    case slug do
      "archer-supreme-operations" -> 0.591
      "platform-evolution-operations" -> 0.058
      # Used universally but lower direct frequency
      "session-context-management" -> 0.02
      "intelligence-infrastructure" -> 0.012
      "advanced-quality-enforcement" -> 0.008
      "gitlab-operations" -> 0.009
      "deployment-operations" -> 0.009
      "performance-optimization" -> 0.004
      "transcendence-operations" -> 0.004
      "emergency-operations" -> 0.003
      "cer-compliance-operations" -> 0.019
      # Project-based usage
      "plat-project-management" -> 0.08
      # Foundation tools
      slug when slug in ["platform-navigation", "quality-gates"] -> 0.15
      # Default for foundation skills
      _ -> 0.05
    end
  end

  defp extract_command_description(command, content) do
    # Try to find comments before or after the command
    case Regex.run(~r/#\s*(.+)\n.*#{Regex.escape(command)}/s, content) do
      [_, description] ->
        String.trim(description)

      nil ->
        case Regex.run(~r/#{Regex.escape(command)}\s*#\s*(.+)/, content) do
          [_, description] -> String.trim(description)
          nil -> "Execute #{command}"
        end
    end
  end

  defp extract_pattern_description(code, content) do
    # Try to find description near the code block
    code_snippet = String.slice(code, 0, 50)

    case Regex.run(~r/(.+?)\n```[^`]*#{Regex.escape(code_snippet)}/s, content) do
      [_, description] ->
        description
        |> String.split("\n")
        |> List.last()
        |> String.trim()
        |> String.replace(~r/^[#*-]\s*/, "")

      nil ->
        "Code pattern"
    end
  end

  defp get_file_created_at(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{ctime: ctime}} ->
        DateTime.from_unix!(ctime, :native)

      _ ->
        DateTime.utc_now()
    end
  end

  defp get_file_updated_at(file_path) do
    case File.stat(file_path) do
      {:ok, %File.Stat{mtime: mtime}} ->
        DateTime.from_unix!(mtime, :native)

      _ ->
        DateTime.utc_now()
    end
  end
end
