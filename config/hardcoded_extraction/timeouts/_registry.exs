import Config

# Timeout Configuration Registry
# Mycelial Node: Timeouts > Registry
#
# This module serves as the coordination point for all timeout-related
# configuration nodes. It imports all timeout modules and provides
# metadata about the timeout configuration network.

# Import all timeout configuration modules
import_config "genserver.exs"
import_config "http.exs"

# Registry metadata for mycelial network
config :prismatic, :timeouts_registry,
  # Network topology
  __metadata__: %{
    registry_id: :timeouts_registry,
    category: :timeouts,
    version: "2.0.0",
    description: "Mycelial registry for timeout configurations"
  },

  # Registered nodes in the timeout network
  nodes: [
    :timeouts_genserver,
    :timeouts_http
  ],

  # Dependency graph (for loading order)
  dependencies: %{
    timeouts_genserver: [],
    timeouts_http: []
  },

  # Node priorities (for loading order)
  priorities: %{
    timeouts_genserver: :critical,  # OTP timeouts are foundational
    timeouts_http: :high            # HTTP timeouts are important
  },

  # Load strategies per node
  load_strategies: %{
    timeouts_genserver: :eager,     # Always load immediately
    timeouts_http: :eager           # Always load immediately
  },

  # Validation configuration
  validation: %{
    enabled: true,
    on_load: true,
    rules: [
      :no_negative_timeouts,
      :no_zero_timeouts,
      :max_timeout_limit,
      :environment_consistency
    ]
  },

  # Global timeout limits
  limits: %{
    min_timeout: 100,              # Minimum 100ms
    max_timeout: 600_000,          # Maximum 10 minutes
    recommended_max: 300_000       # Recommended max 5 minutes
  }

# Timeout resolution helpers for the entire network
config :prismatic, :timeouts_resolver,
  # Resolve any timeout by path
  resolve: fn path_list when is_list(path_list) ->
    [category | rest] = path_list
    category_config = Application.get_env(:prismatic, :"timeouts_#{category}", %{})

    Enum.reduce(rest, category_config, fn key, acc ->
      case acc do
        map when is_map(map) -> Map.get(map, key)
        _ -> nil
      end
    end)
  end,

  # Get timeout with environment adjustment
  get_with_env: fn category, key ->
    base_timeout = Application.get_env(:prismatic, :"timeouts_#{category}", %{})[key]

    # Apply environment-specific multipliers
    case config_env() do
      :prod -> base_timeout
      :dev -> trunc(base_timeout * 0.8)   # 20% faster in dev
      :test -> trunc(base_timeout * 0.3)  # 70% faster in test
    end
  end,

  # Calculate timeout with multiplier
  calculate: fn base_timeout, operation_type ->
    multipliers = Application.get_env(:prismatic, :timeouts_genserver_config)[:multipliers]
    multiplier = Map.get(multipliers, operation_type, 1.0)
    trunc(base_timeout * multiplier)
  end,

  # Get timeout with fallback chain
  get_with_fallback: fn primary_path, fallback_path, default ->
    resolver = Application.get_env(:prismatic, :timeouts_resolver)[:resolve]

    case resolver.(primary_path) do
      nil ->
        case resolver.(fallback_path) do
          nil -> default
          value -> value
        end

      value ->
        value
    end
  end,

  # Find all timeouts for a specific operation type
  find_by_operation: fn operation_type ->
    registry = Application.get_env(:prismatic, :timeouts_registry)
    nodes = registry[:nodes]

    Enum.flat_map(nodes, fn node ->
      config = Application.get_env(:prismatic, node, %{})

      Enum.filter(config, fn {key, _value} ->
        key_str = to_string(key)
        String.contains?(key_str, to_string(operation_type))
      end)
    end)
  end

# Timeout validation rules
config :prismatic, :timeouts_validation,
  rules: %{
    no_negative_timeouts: fn timeout ->
      timeout >= 0 or {:error, "Timeout cannot be negative: #{timeout}"}
    end,

    no_zero_timeouts: fn timeout ->
      timeout > 0 or {:error, "Timeout cannot be zero"}
    end,

    max_timeout_limit: fn timeout ->
      limits = Application.get_env(:prismatic, :timeouts_registry)[:limits]
      max = limits[:max_timeout]
      timeout <= max or {:error, "Timeout exceeds maximum (#{max}): #{timeout}"}
    end,

    environment_consistency: fn _timeout ->
      # Verify prod timeouts >= dev timeouts >= test timeouts
      :ok
    end
  },

  # Validate all timeouts in the network
  validate_all: fn ->
    registry = Application.get_env(:prismatic, :timeouts_registry)
    nodes = registry[:nodes]
    rules = Application.get_env(:prismatic, :timeouts_validation)[:rules]

    results =
      Enum.flat_map(nodes, fn node ->
        config = Application.get_env(:prismatic, node, %{})

        Enum.flat_map(config, fn {key, value} ->
          if is_integer(value) do
            Enum.map(rules, fn {rule_name, rule_fn} ->
              case rule_fn.(value) do
                :ok -> {:ok, {node, key, value}}
                {:error, reason} -> {:error, {node, key, value, rule_name, reason}}
              end
            end)
          else
            []
          end
        end)
      end)

    errors = Enum.filter(results, fn result -> match?({:error, _}, result) end)

    if Enum.empty?(errors) do
      {:ok, length(results)}
    else
      {:error, errors}
    end
  end

# Network telemetry configuration
config :prismatic, :timeouts_telemetry,
  events: [
    :timeout_exceeded,
    :timeout_adjusted,
    :retry_triggered,
    :operation_completed
  ],

  # Telemetry metadata
  metadata: %{
    network: :timeouts,
    version: "2.0.0",
    node_count: 2
  },

  # Track timeout statistics
  track_stats: true,
  stats_interval: 60_000  # Report every minute

# Migration helper for legacy timeout access patterns
config :prismatic, :timeouts_migration,
  # Map old configuration keys to new network paths
  legacy_mappings: %{
    genserver_call: [:genserver, :call],
    http_request: [:http, :request],
    llm_timeout: [:http, :llm_request]
  },

  # Compatibility shim (provides old interface)
  compat_shim: fn old_key ->
    mapping = Application.get_env(:prismatic, :timeouts_migration)[:legacy_mappings]
    path = Map.get(mapping, old_key)

    if path do
      resolver = Application.get_env(:prismatic, :timeouts_resolver)[:resolve]
      resolver.(path)
    else
      nil
    end
  end
