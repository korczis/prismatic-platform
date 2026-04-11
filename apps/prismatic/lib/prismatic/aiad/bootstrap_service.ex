defmodule Prismatic.AIAD.BootstrapService do
  @moduledoc """
  Non-blocking AIAD Bootstrap Service.

  Automatically loads AIAD agents, commands, and policies at application startup.
  Provides fast ETS-backed lookups for agent discovery and command routing.

  ## Startup Behavior

  Initialization is non-blocking: the GenServer starts immediately and loads
  AIAD entities asynchronously via `handle_continue/2`. This ensures the
  supervision tree starts within the <25ms performance target.

  ## ETS Tables

  - `:aiad_agents` - Agent definitions indexed by ID
  - `:aiad_commands` - Command definitions indexed by name
  - `:aiad_policies` - Policy definitions indexed by name

  ## Usage

      # Check if bootstrap is complete
      Prismatic.AIAD.BootstrapService.ready?()

      # Get an agent by ID
      Prismatic.AIAD.BootstrapService.get_agent("osint-commander")

      # List all agents
      Prismatic.AIAD.BootstrapService.list_agents()

      # Search agents by capability
      Prismatic.AIAD.BootstrapService.search_agents(capability: "osint")

      # Get bootstrap health
      Prismatic.AIAD.BootstrapService.health()
  """

  use GenServer
  require Logger

  @agents_dir ".aiad/agents"
  @commands_dir ".aiad/commands"
  @policies_dir ".aiad/policies"

  @agents_table :aiad_agents
  @commands_table :aiad_commands
  @policies_table :aiad_policies

  # Client API

  @doc "Starts the BootstrapService."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Returns true if AIAD bootstrap loading is complete."
  @spec ready?() :: boolean()
  def ready? do
    case Process.whereis(__MODULE__) do
      nil -> false
      _pid -> GenServer.call(__MODULE__, :ready?, 15_000)
    end
  end

  @doc "Gets an agent definition by ID."
  @spec get_agent(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent(agent_id) do
    case :ets.lookup(@agents_table, agent_id) do
      [{^agent_id, agent}] -> {:ok, agent}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @doc "Lists all loaded agents."
  @spec list_agents() :: [map()]
  def list_agents do
    :ets.tab2list(@agents_table)
    |> Enum.map(fn {_id, agent} -> agent end)
  rescue
    ArgumentError -> []
  end

  @doc "Searches agents by criteria."
  @spec search_agents(keyword()) :: [map()]
  def search_agents(criteria) do
    agents = list_agents()

    Enum.filter(agents, fn agent ->
      matches_criteria?(agent, criteria)
    end)
  end

  @doc "Gets a command definition by name."
  @spec get_command(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_command(command_name) do
    case :ets.lookup(@commands_table, command_name) do
      [{^command_name, command}] -> {:ok, command}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @doc "Lists all loaded commands."
  @spec list_commands() :: [map()]
  def list_commands do
    :ets.tab2list(@commands_table)
    |> Enum.map(fn {_id, cmd} -> cmd end)
  rescue
    ArgumentError -> []
  end

  @doc "Gets a policy definition by name."
  @spec get_policy(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_policy(policy_name) do
    case :ets.lookup(@policies_table, policy_name) do
      [{^policy_name, policy}] -> {:ok, policy}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @doc "Returns health status of the bootstrap service."
  @spec health() :: map()
  def health do
    GenServer.call(__MODULE__, :health, 15_000)
  rescue
    _ ->
      %{
        status: :down,
        agents: 0,
        commands: 0,
        policies: 0,
        ready: false,
        error: "Service not running"
      }
  end

  @doc "Forces a reload of all AIAD entities."
  @spec reload() :: :ok
  def reload do
    GenServer.cast(__MODULE__, :reload)
  end

  # Server Callbacks

  @impl GenServer
  def init(opts) do
    state = %{
      ready: false,
      load_start: System.monotonic_time(:millisecond),
      agents_count: 0,
      commands_count: 0,
      policies_count: 0,
      load_duration_ms: nil,
      errors: [],
      base_path: Keyword.get(opts, :base_path, File.cwd!())
    }

    # Create ETS tables
    create_tables()

    Logger.info("[AIAD.BootstrapService] Starting non-blocking initialization...")

    # Non-blocking: continue loading after init returns
    {:ok, state, {:continue, :load_entities}}
  end

  @impl GenServer
  def handle_continue(:load_entities, state) do
    new_state = load_all_entities(state)
    duration = System.monotonic_time(:millisecond) - state.load_start

    new_state = %{new_state | ready: true, load_duration_ms: duration}

    Logger.info(
      "[AIAD.BootstrapService] Loaded #{new_state.agents_count} agents, " <>
        "#{new_state.commands_count} commands, #{new_state.policies_count} policies " <>
        "in #{duration}ms"
    )

    emit_telemetry(:bootstrap_complete, new_state)

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_call(:ready?, _from, state) do
    {:reply, state.ready, state}
  end

  @impl GenServer
  def handle_call(:health, _from, state) do
    health = %{
      status: if(state.ready, do: :healthy, else: :loading),
      agents: state.agents_count,
      commands: state.commands_count,
      policies: state.policies_count,
      ready: state.ready,
      load_duration_ms: state.load_duration_ms,
      errors: length(state.errors)
    }

    {:reply, health, state}
  end

  @impl GenServer
  def handle_cast(:reload, state) do
    Logger.info("[AIAD.BootstrapService] Reloading AIAD entities...")
    clear_tables()

    new_state =
      state
      |> Map.put(:load_start, System.monotonic_time(:millisecond))
      |> Map.put(:ready, false)
      |> Map.put(:errors, [])
      |> load_all_entities()

    duration = System.monotonic_time(:millisecond) - new_state.load_start

    new_state = %{new_state | ready: true, load_duration_ms: duration}

    Logger.info(
      "[AIAD.BootstrapService] Reloaded #{new_state.agents_count} agents, " <>
        "#{new_state.commands_count} commands, #{new_state.policies_count} policies " <>
        "in #{duration}ms"
    )

    {:noreply, new_state}
  end

  # Private Functions

  defp create_tables do
    for table <- [@agents_table, @commands_table, @policies_table] do
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:set, :named_table, :public, read_concurrency: true])
      end
    end
  end

  defp clear_tables do
    for table <- [@agents_table, @commands_table, @policies_table] do
      if :ets.whereis(table) != :undefined do
        :ets.delete_all_objects(table)
      end
    end
  end

  defp load_all_entities(state) do
    base = state.base_path

    state
    |> load_entities(:agents, Path.join(base, @agents_dir), "*.agent.md", @agents_table)
    |> load_entities(:commands, Path.join(base, @commands_dir), "*.cmd.md", @commands_table)
    |> load_entities(:policies, Path.join(base, @policies_dir), "*.policy.md", @policies_table)
  end

  defp load_entities(state, type, dir, pattern, table) do
    count_key = :"#{type}_count"

    if File.dir?(dir) do
      files = Path.join(dir, pattern) |> Path.wildcard()

      {count, errors} =
        files
        |> Enum.reduce({0, []}, fn file, {count, errors} ->
          case parse_entity_file(file, type) do
            {:ok, id, entity} ->
              :ets.insert(table, {id, entity})
              {count + 1, errors}

            {:error, reason} ->
              {count, [{file, reason} | errors]}
          end
        end)

      state
      |> Map.put(count_key, count)
      |> Map.update(:errors, errors, &(errors ++ &1))
    else
      Map.put(state, count_key, 0)
    end
  end

  defp parse_entity_file(file_path, type) do
    case File.read(file_path) do
      {:ok, content} ->
        id = extract_id(file_path, type)

        entity = %{
          id: id,
          file: file_path,
          type: type,
          name: extract_name(content),
          description: extract_description(content),
          metadata: extract_frontmatter(content),
          loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, id, entity}

      {:error, reason} ->
        {:error, "Failed to read #{file_path}: #{reason}"}
    end
  end

  defp extract_id(file_path, :agents) do
    file_path |> Path.basename() |> String.replace(".agent.md", "")
  end

  defp extract_id(file_path, :commands) do
    file_path |> Path.basename() |> String.replace(".cmd.md", "")
  end

  defp extract_id(file_path, :policies) do
    file_path |> Path.basename() |> String.replace(".policy.md", "")
  end

  defp extract_name(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, name] -> String.trim(name)
      _ -> "Unknown"
    end
  end

  defp extract_description(content) do
    lines = String.split(content, "\n")

    lines
    |> Enum.drop_while(&(not String.starts_with?(&1, "# ")))
    |> Enum.drop(1)
    |> Enum.drop_while(&(String.trim(&1) == ""))
    |> Enum.take_while(&(not String.starts_with?(&1, "#")))
    |> Enum.take(3)
    |> Enum.join(" ")
    |> String.trim()
    |> case do
      "" -> nil
      desc -> desc
    end
  end

  defp extract_frontmatter(content) do
    case Regex.run(~r/^---\n(.*?)\n---/s, content) do
      [_, yaml_content] -> parse_simple_yaml(yaml_content)
      _ -> %{}
    end
  end

  defp parse_simple_yaml(content) do
    content
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          Map.put(acc, String.trim(key), String.trim(value))

        _ ->
          acc
      end
    end)
  end

  defp matches_criteria?(agent, criteria) do
    Enum.all?(criteria, fn
      {:capability, cap} ->
        desc = Map.get(agent, :description, "") || ""
        name = Map.get(agent, :name, "") || ""
        id = Map.get(agent, :id, "") || ""
        cap_lower = String.downcase(cap)

        String.contains?(String.downcase(desc), cap_lower) or
          String.contains?(String.downcase(name), cap_lower) or
          String.contains?(String.downcase(id), cap_lower)

      {:type, type} ->
        Map.get(agent, :type) == type

      {:id, id} ->
        Map.get(agent, :id) == id

      _ ->
        true
    end)
  end

  defp emit_telemetry(event, state) do
    :telemetry.execute(
      [:prismatic, :aiad, event],
      %{
        agents: state.agents_count,
        commands: state.commands_count,
        policies: state.policies_count,
        duration_ms: state.load_duration_ms || 0
      },
      %{errors: length(state.errors)}
    )
  rescue
    _ -> :ok
  end
end
