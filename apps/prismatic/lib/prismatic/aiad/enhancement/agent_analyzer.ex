defmodule Prismatic.AIAD.Enhancement.AgentAnalyzer do
  @moduledoc """
  Analyzes agent files to determine their type, hierarchy, and enhancement requirements.

  Extracts metadata from YAML front matter and content to categorize agents
  for appropriate Wave 4 enhancements.
  """

  @doc """
  Analyze agent file content and extract metadata.

  Returns a map with:
  - agent_id: Agent identifier
  - agent_type: Type classification
  - hierarchy_level: L1-L4 hierarchy
  - version: Current version
  - domains: Primary domains
  - has_async_content: Whether agent deals with async operations
  - has_coordination: Whether agent coordinates multiple domains
  - has_strategic: Whether agent performs strategic planning
  """
  def analyze(content) do
    metadata = %{
      agent_id: extract_agent_id(content),
      agent_type: extract_agent_type(content),
      hierarchy_level: extract_hierarchy_level(content),
      version: extract_version(content),
      domains: extract_domains(content),
      has_async_content: has_async_content?(content),
      has_coordination: has_coordination?(content),
      has_strategic: has_strategic_content?(content)
    }

    {:ok, metadata}
  end

  # Extract agent ID from YAML front matter
  defp extract_agent_id(content) do
    case Regex.run(~r/agent_id:\s*([^\n]+)/, content) do
      [_, agent_id] ->
        String.trim(agent_id)

      nil ->
        # Try to extract from "name:" field
        case Regex.run(~r/^name:\s*([^\n]+)/m, content) do
          [_, name] -> String.trim(name)
          nil -> nil
        end
    end
  end

  # Extract agent type from YAML front matter
  # Memory Safety: Whitelisted agent types to prevent unbounded atom creation
  @valid_agent_types ~w(
    supreme_authority meta_coordinator squad_specialist quality_enforcement
    development_dx osint_intelligence standard_agent coordinator specialist
    commander tactical strategic operational executor analyzer validator
    researcher investigator crawler scraper parser transformer loader
  )a

  defp extract_agent_type(content) do
    case Regex.run(~r/agent_type:\s*([^\n]+)/, content) do
      [_, type_str] ->
        type_str
        |> String.trim()
        |> safe_agent_type_atom()

      nil ->
        # Infer from classification or description
        cond do
          String.contains?(content, ["supreme", "Supreme", "SUPREME"]) ->
            :supreme_authority

          String.contains?(content, ["meta_coordinator", "meta-coordinator"]) ->
            :meta_coordinator

          String.contains?(content, ["squad", "Squad"]) ->
            :squad_specialist

          String.contains?(content, ["quality", "Quality", "credo", "Credo"]) ->
            :quality_enforcement

          String.contains?(content, ["development", "Development", "DX", "dx"]) ->
            :development_dx

          String.contains?(content, ["OSINT", "osint", "intelligence"]) ->
            :osint_intelligence

          true ->
            :standard_agent
        end
    end
  end

  # Memory Safety: Safe agent type atom conversion with whitelist validation
  defp safe_agent_type_atom(type_str) when is_binary(type_str) do
    try do
      atom = String.to_existing_atom(type_str)
      if atom in @valid_agent_types, do: atom, else: :standard_agent
    rescue
      ArgumentError -> :standard_agent
    end
  end

  # Extract hierarchy level from YAML
  defp extract_hierarchy_level(content) do
    case Regex.run(~r/hierarchy_level:\s*([^\n]+)/, content) do
      [_, level] -> String.trim(level)
      # Default to L4 if not specified
      nil -> "L4"
    end
  end

  # Extract current version
  defp extract_version(content) do
    case Regex.run(~r/version:\s*([^\n]+)/, content) do
      [_, version] -> String.trim(version)
      # Default version
      nil -> "1.0.0"
    end
  end

  # Extract primary domains
  defp extract_domains(content) do
    case Regex.run(~r/primary_domains:\s*\n((?:\s+-[^\n]+\n?)+)/, content) do
      [_, domains_block] ->
        domains_block
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.filter(&String.starts_with?(&1, "-"))
        |> Enum.map(fn line -> String.trim_leading(line, "- ") end)

      nil ->
        []
    end
  end

  # Check if agent deals with async/timing operations
  defp has_async_content?(content) do
    patterns = [
      "async",
      "Process.sleep",
      "receive do",
      "after",
      "timing",
      "delay",
      "GenServer",
      "Task"
    ]

    Enum.any?(patterns, &String.contains?(content, &1))
  end

  # Check if agent coordinates multiple domains
  defp has_coordination?(content) do
    patterns = [
      "coordinator",
      "coordinates_with",
      "multi-agent",
      "squad",
      "coordination",
      "orchestrat"
    ]

    Enum.any?(patterns, &String.contains?(content, &1))
  end

  # Check if agent performs strategic planning
  defp has_strategic_content?(content) do
    patterns = [
      "strategic",
      "planning",
      "roadmap",
      "architecture",
      "intelligence",
      "analysis",
      "assessment"
    ]

    Enum.any?(patterns, &String.contains?(content, &1))
  end

  @doc """
  Determine priority level based on agent metadata.

  Priority levels:
  1. Ultimate Authority (Supreme, ARCHER, Strategic/Tactical Command)
  2. Squad Specialists
  3. Quality Enforcement
  4. Development DX
  5. Standard Agents
  """
  def determine_priority(metadata) do
    cond do
      # Priority 1: Ultimate Authority
      metadata.agent_type in [:supreme_authority, :meta_coordinator] and
          metadata.hierarchy_level == "L1" ->
        1

      # Priority 2: Squad Specialists
      metadata.agent_type == :squad_specialist or
          String.contains?(metadata.agent_id || "", [
            "alpha",
            "bravo",
            "charlie",
            "delta",
            "squad"
          ]) ->
        2

      # Priority 3: Quality Enforcement
      metadata.agent_type == :quality_enforcement or
          String.contains?(metadata.agent_id || "", ["quality", "credo", "enforcement"]) ->
        3

      # Priority 4: Development DX
      metadata.agent_type == :development_dx or
          String.contains?(metadata.agent_id || "", ["development", "dx", "code", "refactor"]) ->
        4

      # Priority 5: Standard Agents
      true ->
        5
    end
  end
end
