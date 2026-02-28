defmodule Prismatic.MCP.Capability do
  @moduledoc """
  Capability Registry for MCP Gateway - Phase 5.

  Provides dynamic capability discovery and version compatibility:
  - Feature registration and discovery
  - Semantic versioning support
  - Compatibility checking between instances
  - Feature negotiation for cross-instance operations

  ## Capability Structure

      %{
        name: string(),
        version: string(),  # Semantic version (e.g., "1.2.3")
        features: [string()],
        requirements: %{capability_name => version_constraint},
        metadata: map()
      }

  ## Version Constraints

  - `"~> 1.2"` - Compatible with 1.2.x (>= 1.2.0 and < 1.3.0)
  - `">= 1.0.0"` - Greater than or equal to 1.0.0
  - `"~> 1.2.3"` - Compatible with 1.2.x where x >= 3
  - `"1.2.3"` - Exact version match
  """

  use GenServer
  require Logger

  @table_name :mcp_capabilities

  # Client API

  @doc """
  Starts the Capability Registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a capability for an instance.

  ## Examples

      iex> Prismatic.MCP.Capability.register("instance-1", %{
      ...>   name: "tools",
      ...>   version: "1.0.0",
      ...>   features: ["execute", "list", "describe"],
      ...>   requirements: %{"mcp-core" => "~> 1.0"}
      ...> })
      :ok
  """
  @spec register(term(), term()) :: term()
  def register(instance_id, capability) do
    GenServer.call(__MODULE__, {:register, instance_id, capability}, 30_000)
  end

  @doc """
  Get all capabilities for an instance.

  ## Examples

      iex> Prismatic.MCP.Capability.get_instance_capabilities("instance-1")
      {:ok, [%{name: "tools", version: "1.0.0", ...}]}
  """
  @spec get_instance_capabilities(term()) :: {:ok, term()} | {:error, term()}
  def get_instance_capabilities(instance_id) do
    case :ets.lookup(@table_name, instance_id) do
      [{^instance_id, capabilities}] -> {:ok, capabilities}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Find instances that support a specific capability.

  ## Options

  - `:version` - Version constraint (e.g., "~> 1.0")
  - `:features` - Required features (list)

  ## Examples

      iex> Prismatic.MCP.Capability.find_instances("tools", version: "~> 1.0")
      ["instance-1", "instance-2"]

      iex> Prismatic.MCP.Capability.find_instances("tools", features: ["execute", "list"])
      ["instance-1"]
  """
  @spec find_instances(term(), term()) :: term() | nil
  def find_instances(capability_name, opts \\ []) do
    version_constraint = Keyword.get(opts, :version)
    required_features = Keyword.get(opts, :features, [])

    :ets.tab2list(@table_name)
    |> Enum.filter(fn {_instance_id, capabilities} ->
      Enum.any?(capabilities, fn cap ->
        cap.name == capability_name and
          version_matches?(cap.version, version_constraint) and
          features_match?(cap.features, required_features)
      end)
    end)
    |> Enum.map(fn {instance_id, _capabilities} -> instance_id end)
  end

  @doc """
  Check if two instances are compatible based on their capabilities.

  Returns `{:ok, compatible_capabilities}` or `{:error, incompatible_capabilities}`.

  ## Examples

      iex> Prismatic.MCP.Capability.check_compatibility("instance-1", "instance-2")
      {:ok, ["tools", "resources"]}

      iex> Prismatic.MCP.Capability.check_compatibility("instance-1", "instance-3")
      {:error, ["tools:version_mismatch"]}
  """
  @spec check_compatibility(term(), term()) :: term()
  def check_compatibility(instance_id1, instance_id2) do
    GenServer.call(__MODULE__, {:check_compatibility, instance_id1, instance_id2}, 30_000)
  end

  @doc """
  Get all registered capabilities across all instances.

  ## Examples

      iex> Prismatic.MCP.Capability.list_all()
      %{
        "instance-1" => [%{name: "tools", version: "1.0.0", ...}],
        "instance-2" => [%{name: "resources", version: "2.0.0", ...}]
      }
  """
  @spec list_all() :: list()
  def list_all do
    :ets.tab2list(@table_name)
    |> Enum.into(%{})
  end

  @doc """
  Unregister all capabilities for an instance.
  """
  @spec unregister(term()) :: term()
  def unregister(instance_id) do
    GenServer.call(__MODULE__, {:unregister, instance_id}, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [:named_table, :public, :set, {:read_concurrency, true}])

        existing ->
          existing
      end

    state = %{
      table: table
    }

    Logger.info("MCP Capability Registry started")

    {:ok, state}
  end

  @impl true
  def terminate(_reason, _state) do
    safe_delete_table(@table_name)
    :ok
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call({:register, instance_id, capability}, _from, state) do
    # Validate capability structure
    case validate_capability(capability) do
      :ok ->
        # Get existing capabilities or empty list
        existing =
          case :ets.lookup(@table_name, instance_id) do
            [{^instance_id, caps}] -> caps
            [] -> []
          end

        # Add or update capability
        updated = update_capability_list(existing, capability)
        :ets.insert(@table_name, {instance_id, updated})

        Logger.debug(
          "Capability registered: #{instance_id}/#{capability.name}@#{capability.version}"
        )

        :telemetry.execute(
          [:mcp, :capability, :registered],
          %{},
          %{
            instance_id: instance_id,
            capability_name: capability.name,
            version: capability.version
          }
        )

        {:reply, :ok, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:check_compatibility, instance_id1, instance_id2}, _from, state) do
    result =
      case {get_instance_capabilities(instance_id1), get_instance_capabilities(instance_id2)} do
        {{:ok, caps1}, {:ok, caps2}} ->
          check_capabilities_compatible(caps1, caps2)

        {{:error, :not_found}, _} ->
          {:error, "Instance #{instance_id1} not found"}

        {_, {:error, :not_found}} ->
          {:error, "Instance #{instance_id2} not found"}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:unregister, instance_id}, _from, state) do
    :ets.delete(@table_name, instance_id)

    Logger.debug("Capabilities unregistered: #{instance_id}")

    :telemetry.execute(
      [:mcp, :capability, :unregistered],
      %{},
      %{instance_id: instance_id}
    )

    {:reply, :ok, state}
  end

  # Private Helpers

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  defp validate_capability(capability) do
    cond do
      not is_map(capability) ->
        {:error, :invalid_structure}

      not Map.has_key?(capability, :name) or not is_binary(capability.name) ->
        {:error, :missing_name}

      not Map.has_key?(capability, :version) or not is_binary(capability.version) ->
        {:error, :missing_version}

      not valid_semver?(capability.version) ->
        {:error, :invalid_version}

      true ->
        :ok
    end
  end

  defp valid_semver?(version) do
    # Simple semver validation (major.minor.patch)
    case String.split(version, ".") do
      [major, minor, patch] ->
        Enum.all?([major, minor, patch], fn part ->
          case Integer.parse(part) do
            {_num, ""} -> true
            _ -> false
          end
        end)

      _ ->
        false
    end
  end

  defp update_capability_list(capabilities, new_capability) do
    # Replace if capability with same name exists, otherwise add
    case Enum.find_index(capabilities, fn cap -> cap.name == new_capability.name end) do
      nil ->
        capabilities ++ [new_capability]

      index ->
        List.replace_at(capabilities, index, new_capability)
    end
  end

  defp version_matches?(_version, nil), do: true

  defp version_matches?(version, constraint) do
    cond do
      String.starts_with?(constraint, "~> ") ->
        # Compatible with version (same major.minor, any patch)
        required = String.trim_leading(constraint, "~> ")
        compatible_version?(version, required)

      String.starts_with?(constraint, ">= ") ->
        # Greater than or equal
        required = String.trim_leading(constraint, ">= ")
        compare_versions(version, required) in [:gt, :eq]

      String.starts_with?(constraint, "> ") ->
        # Greater than
        required = String.trim_leading(constraint, "> ")
        compare_versions(version, required) == :gt

      true ->
        # Exact match
        version == constraint
    end
  end

  defp compatible_version?(version, required) do
    [v_major, v_minor, _v_patch] = parse_version(version)
    [r_major, r_minor, _r_patch] = parse_version(required)

    v_major == r_major and v_minor == r_minor and
      compare_versions(version, required) in [:gt, :eq]
  end

  defp compare_versions(version1, version2) do
    [v1_major, v1_minor, v1_patch] = parse_version(version1)
    [v2_major, v2_minor, v2_patch] = parse_version(version2)

    cond do
      v1_major > v2_major -> :gt
      v1_major < v2_major -> :lt
      v1_minor > v2_minor -> :gt
      v1_minor < v2_minor -> :lt
      v1_patch > v2_patch -> :gt
      v1_patch < v2_patch -> :lt
      true -> :eq
    end
  end

  defp parse_version(version) do
    parts =
      version
      |> String.split(".")
      |> Enum.map(&String.to_integer/1)

    # Pad with zeros if less than 3 parts
    case length(parts) do
      3 -> parts
      2 -> parts ++ [0]
      1 -> parts ++ [0, 0]
      _ -> [0, 0, 0]
    end
  end

  defp features_match?(_available, []), do: true

  defp features_match?(available, required) do
    Enum.all?(required, fn req -> req in available end)
  end

  defp check_capabilities_compatible(caps1, caps2) do
    # Check if capabilities have compatible versions
    # Find common capability names
    cap1_names = Enum.map(caps1, & &1.name) |> MapSet.new()
    cap2_names = Enum.map(caps2, & &1.name) |> MapSet.new()
    common_names = MapSet.intersection(cap1_names, cap2_names) |> MapSet.to_list()

    results =
      Enum.map(common_names, fn name ->
        cap1 = Enum.find(caps1, fn c -> c.name == name end)
        cap2 = Enum.find(caps2, fn c -> c.name == name end)

        # Check version compatibility
        if versions_compatible?(cap1.version, cap2.version) do
          {:compatible, name}
        else
          {:incompatible, "#{name}:version_mismatch(#{cap1.version} vs #{cap2.version})"}
        end
      end)

    compatible =
      results |> Enum.filter(&match?({:compatible, _}, &1)) |> Enum.map(fn {_, name} -> name end)

    incompatible =
      results
      |> Enum.filter(&match?({:incompatible, _}, &1))
      |> Enum.map(fn {_, reason} -> reason end)

    if incompatible == [] do
      {:ok, compatible}
    else
      {:error, incompatible}
    end
  end

  defp versions_compatible?(v1, v2) do
    # Two versions are compatible if they have the same major version
    [major1, _, _] = parse_version(v1)
    [major2, _, _] = parse_version(v2)

    major1 == major2
  end
end
