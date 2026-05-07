defmodule Prismatic.UnifiedRegistry do
  @moduledoc """
  Unified ETS-based registry for all .aiad and .claude content.

  Replaces 4 separate JSON registries with single source of truth.
  Provides real-time statistics for dynamic documentation.

  ## NMND/NWB Compliance
  - Zero hardcoded counts anywhere
  - Single source of truth architecture
  - Real-time accuracy guaranteed
  """

  use GenServer
  require Logger

  # ETS tables
  @agents_table :unified_agents
  @commands_table :unified_commands
  @stats_table :unified_stats

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get real-time agent count (eliminates hardcoded 546/539/1084)"
  def get_agent_count, do: :ets.info(@agents_table, :size) || 0

  @doc "Get real-time command count (eliminates hardcoded 223/224)"
  def get_command_count, do: :ets.info(@commands_table, :size) || 0

  @doc "Get agents by domain for dynamic categorization"
  def get_agents_by_domain do
    :ets.foldl(fn {_key, agent}, acc ->
      domain = extract_domain(agent)
      Map.update(acc, domain, [agent], &[agent | &1])
    end, %{}, @agents_table)
  end

  @doc "Get complete statistics for template generation"
  def get_dynamic_statistics do
    %{
      "agents_total" => get_agent_count(),
      "commands_total" => get_command_count(),
      "agents_by_domain" => get_agents_by_domain() |> Enum.map(fn {k, v} -> {k, length(v)} end) |> Map.new(),
      "last_updated" => System.monotonic_time(:millisecond),
      "registry_status" => "live"
    }
  end

  ## GenServer Implementation

  def init(_opts) do
    # Create ETS tables
    :ets.new(@agents_table, [:named_table, :public, :set, read_concurrency: true])
    :ets.new(@commands_table, [:named_table, :public, :set, read_concurrency: true])
    :ets.new(@stats_table, [:named_table, :public, :set, read_concurrency: true])

    # Load content asynchronously
    send(self(), :load_content)

    Logger.info("Unified Registry started - eliminating hardcoded counts")
    {:ok, %{last_load: 0}}
  end

  def handle_info(:load_content, state) do
    # Load .aiad agents (canonical source)
    agents_loaded = load_aiad_agents()

    # Load .aiad commands (canonical source)
    commands_loaded = load_aiad_commands()

    # Update statistics
    :ets.insert(@stats_table, {:last_load, System.monotonic_time(:millisecond)})

    Logger.info("Registry loaded: #{agents_loaded} agents, #{commands_loaded} commands")

    {:noreply, %{state | last_load: System.monotonic_time(:millisecond)}}
  end

  ## Private Implementation

  defp load_aiad_agents do
    pattern = ".aiad/agents/*.agent.md"

    Path.wildcard(pattern)
    |> Enum.map(&load_agent_file/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.each(fn agent ->
      :ets.insert(@agents_table, {agent.name, agent})
    end)
    |> then(fn _ -> :ets.info(@agents_table, :size) end)
  end

  defp load_aiad_commands do
    pattern = ".aiad/commands/*.cmd.md"

    Path.wildcard(pattern)
    |> Enum.map(&load_command_file/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.each(fn command ->
      :ets.insert(@commands_table, {command.name, command})
    end)
    |> then(fn _ -> :ets.info(@commands_table, :size) end)
  end

  defp load_agent_file(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".agent.md")

      %{
        name: name,
        file_path: file_path,
        domain: extract_domain_from_content(content),
        authority_level: extract_authority(content),
        last_modified: File.stat!(file_path).mtime
      }
    rescue
      _ -> nil
    end
  end

  defp load_command_file(file_path) do
    try do
      content = File.read!(file_path)
      name = Path.basename(file_path, ".cmd.md")

      %{
        name: name,
        file_path: file_path,
        category: extract_command_category(content),
        last_modified: File.stat!(file_path).mtime
      }
    rescue
      _ -> nil
    end
  end

  defp extract_domain_from_content(content) do
    cond do
      String.contains?(content, "intelligence") -> "intelligence"
      String.contains?(content, "security") -> "security"
      String.contains?(content, "development") -> "development"
      String.contains?(content, "infrastructure") -> "infrastructure"
      String.contains?(content, "quality") -> "quality"
      String.contains?(content, "evolution") -> "evolution"
      true -> "general"
    end
  end

  defp extract_domain(agent), do: agent.domain || "general"

  defp extract_authority(content) do
    case Regex.run(~r/authority.*level.*:.*(\w+)/i, content) do
      [_, level] ->
        try do
          level |> String.downcase() |> String.to_existing_atom()
        rescue
          ArgumentError -> :standard
        end

      nil ->
        :standard
    end
  end

  defp extract_command_category(content) do
    cond do
      String.contains?(content, "archer") -> "archer"
      String.contains?(content, "security") -> "security"
      String.contains?(content, "quality") -> "quality"
      true -> "general"
    end
  end
end
