defmodule Prismatic.Detection.Registry do
  @moduledoc """
  Registry for detection sources and signal type validation.

  Maintains the canonical list of detection engines and their
  supported signal types for validation and routing.

  ## Architecture

  The Registry provides a centralized configuration for all detection
  sources integrated into the OSINT platform. Each source declares:

  - Supported investigation types (email, domain, IP, phone, etc.)
  - Supported signal types (threat, anomaly, pattern, correlation, indicator)
  - Default severity mapping
  - Rate limiting and timeout configuration
  - API endpoint and authentication requirements

  ## Registration

  Sources can be registered dynamically at runtime or configured statically
  via application config. Dynamic registration enables hot-swapping of
  detection engines without system restart.

  ## Usage Examples

      # Register a new detection source
      Registry.register_source(:haveibeenpwned, %{
        types: [:email],
        signals: [:threat],
        default_severity: :critical,
        timeout_ms: 5_000,
        rate_limit: {100, :minute}
      })

      # Query registered sources
      sources = Registry.get_sources()
      email_sources = Registry.get_sources_for_type(:email)

      # Validate source capabilities
      Registry.validate_source_type(:haveibeenpwned, :email)  # => true
      Registry.validate_signal_capability(:haveibeenpwned, :threat)  # => true

  ## Built-in Sources

  The platform includes several pre-registered OSINT sources:

  - `:haveibeenpwned` - Email breach detection
  - `:reputation_api` - Email/domain reputation analysis
  - `:whois_api` - Domain WHOIS lookups
  - `:dns_analyzer` - DNS security analysis
  - `:ip_reputation` - IP address reputation
  - `:geolocation_api` - IP geolocation

  """

  use GenServer
  require Logger

  @type source_id :: atom()
  @type investigation_type :: :email | :domain | :ip | :phone | :url | :generic
  @type signal_type :: :threat | :anomaly | :pattern | :correlation | :indicator
  @type severity :: :low | :medium | :high | :critical

  @type source_config :: %{
          types: [investigation_type()],
          signals: [signal_type()],
          default_severity: severity(),
          timeout_ms: pos_integer(),
          rate_limit: {pos_integer(), :second | :minute | :hour} | nil,
          enabled: boolean()
        }

  @type t :: %{
          sources: %{source_id() => source_config()},
          type_index: %{investigation_type() => [source_id()]},
          signal_index: %{signal_type() => [source_id()]}
        }

  # Client API

  @doc """
  Starts the Detection Registry GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  - `:sources` - Initial source configurations

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Registers a detection source with its configuration.

  ## Parameters

  - `source_id` - Unique atom identifier for the source
  - `config` - Source configuration map

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on validation failure

  ## Examples

      Registry.register_source(:haveibeenpwned, %{
        types: [:email],
        signals: [:threat],
        default_severity: :critical,
        timeout_ms: 5_000,
        rate_limit: {100, :minute},
        enabled: true
      })

  """
  @spec register_source(source_id(), source_config()) :: :ok | {:error, term()}
  def register_source(source_id, config) when is_atom(source_id) and is_map(config) do
    case validate_source_config(config) do
      :ok -> GenServer.call(__MODULE__, {:register_source, source_id, config}, 5_000)
      error -> error
    end
  end

  @doc """
  Unregisters a detection source.

  ## Parameters

  - `source_id` - Source identifier to remove

  ## Returns

  - `:ok` on success
  - `{:error, :not_found}` if source doesn't exist

  """
  @spec unregister_source(source_id()) :: :ok | {:error, :not_found}
  def unregister_source(source_id) when is_atom(source_id) do
    GenServer.call(__MODULE__, {:unregister_source, source_id}, 5_000)
  end

  @doc """
  Gets all registered detection sources.

  ## Returns

  List of source IDs

  """
  @spec get_sources() :: [source_id()]
  def get_sources do
    GenServer.call(__MODULE__, :get_sources, 1_000)
  end

  @doc """
  Gets configuration for a specific source.

  ## Returns

  - `{:ok, config}` if source exists
  - `{:error, :not_found}` otherwise

  """
  @spec get_source_config(source_id()) :: {:ok, source_config()} | {:error, :not_found}
  def get_source_config(source_id) when is_atom(source_id) do
    GenServer.call(__MODULE__, {:get_source_config, source_id}, 1_000)
  end

  @doc """
  Gets all sources that support a given investigation type.

  ## Examples

      Registry.get_sources_for_type(:email)
      # => [:haveibeenpwned, :reputation_api, :whois_api]

  """
  @spec get_sources_for_type(investigation_type()) :: [source_id()]
  def get_sources_for_type(investigation_type) when is_atom(investigation_type) do
    GenServer.call(__MODULE__, {:get_sources_for_type, investigation_type}, 1_000)
  end

  @doc """
  Gets all sources that can generate a specific signal type.

  ## Examples

      Registry.get_sources_for_signal(:threat)
      # => [:haveibeenpwned, :reputation_api, :ip_reputation]

  """
  @spec get_sources_for_signal(signal_type()) :: [source_id()]
  def get_sources_for_signal(signal_type) when is_atom(signal_type) do
    GenServer.call(__MODULE__, {:get_sources_for_signal, signal_type}, 1_000)
  end

  @doc """
  Validates if a source supports a given investigation type.

  ## Returns

  - `true` if supported
  - `false` otherwise

  """
  @spec validate_source_type(source_id(), investigation_type()) :: boolean()
  def validate_source_type(source_id, investigation_type) do
    case get_source_config(source_id) do
      {:ok, config} -> investigation_type in config.types
      {:error, :not_found} -> false
    end
  end

  @doc """
  Validates if a source can generate a specific signal type.

  ## Returns

  - `true` if supported
  - `false` otherwise

  """
  @spec validate_signal_capability(source_id(), signal_type()) :: boolean()
  def validate_signal_capability(source_id, signal_type) do
    case get_source_config(source_id) do
      {:ok, config} -> signal_type in config.signals
      {:error, :not_found} -> false
    end
  end

  @doc """
  Enables a detection source.

  """
  @spec enable_source(source_id()) :: :ok | {:error, :not_found}
  def enable_source(source_id) when is_atom(source_id) do
    GenServer.call(__MODULE__, {:update_source_status, source_id, true}, 5_000)
  end

  @doc """
  Disables a detection source.

  """
  @spec disable_source(source_id()) :: :ok | {:error, :not_found}
  def disable_source(source_id) when is_atom(source_id) do
    GenServer.call(__MODULE__, {:update_source_status, source_id, false}, 5_000)
  end

  @doc """
  Gets all enabled detection sources.

  """
  @spec get_enabled_sources() :: [source_id()]
  def get_enabled_sources do
    GenServer.call(__MODULE__, :get_enabled_sources, 1_000)
  end

  @doc """
  Returns default/built-in source configurations.

  These are automatically registered on GenServer startup.

  """
  @spec default_sources() :: %{source_id() => source_config()}
  def default_sources do
    %{
      haveibeenpwned: %{
        types: [:email],
        signals: [:threat],
        default_severity: :critical,
        timeout_ms: 5_000,
        rate_limit: {100, :minute},
        enabled: true
      },
      reputation_api: %{
        types: [:email, :domain, :ip],
        signals: [:threat, :anomaly],
        default_severity: :medium,
        timeout_ms: 3_000,
        rate_limit: {1000, :minute},
        enabled: true
      },
      whois_api: %{
        types: [:domain],
        signals: [:indicator],
        default_severity: :low,
        timeout_ms: 2_000,
        rate_limit: nil,
        enabled: true
      },
      dns_analyzer: %{
        types: [:domain, :url],
        signals: [:anomaly, :threat],
        default_severity: :medium,
        timeout_ms: 5_000,
        rate_limit: {500, :minute},
        enabled: true
      },
      ip_reputation: %{
        types: [:ip],
        signals: [:threat, :anomaly],
        default_severity: :high,
        timeout_ms: 3_000,
        rate_limit: {1000, :minute},
        enabled: true
      },
      geolocation_api: %{
        types: [:ip],
        signals: [:indicator],
        default_severity: :low,
        timeout_ms: 2_000,
        rate_limit: {2000, :minute},
        enabled: true
      }
    }
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    initial_sources = Keyword.get(opts, :sources, %{})

    state = %{
      sources: Map.merge(default_sources(), initial_sources),
      type_index: %{},
      signal_index: %{}
    }

    # Build indexes
    state = rebuild_indexes(state)

    Logger.info("Detection.Registry started with #{map_size(state.sources)} sources")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:register_source, source_id, config}, _from, state) do
    updated_sources = Map.put(state.sources, source_id, config)
    updated_state = %{state | sources: updated_sources} |> rebuild_indexes()

    Logger.info("Registered detection source: #{source_id}")

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  def handle_call({:unregister_source, source_id}, _from, state) do
    case Map.fetch(state.sources, source_id) do
      {:ok, _config} ->
        updated_sources = Map.delete(state.sources, source_id)
        updated_state = %{state | sources: updated_sources} |> rebuild_indexes()

        Logger.info("Unregistered detection source: #{source_id}")

        {:reply, :ok, updated_state}

      :error ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_sources, _from, state) do
    {:reply, Map.keys(state.sources), state}
  end

  @impl GenServer
  def handle_call({:get_source_config, source_id}, _from, state) do
    case Map.fetch(state.sources, source_id) do
      {:ok, config} -> {:reply, {:ok, config}, state}
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_sources_for_type, investigation_type}, _from, state) do
    sources = Map.get(state.type_index, investigation_type, [])
    {:reply, sources, state}
  end

  @impl GenServer
  def handle_call({:get_sources_for_signal, signal_type}, _from, state) do
    sources = Map.get(state.signal_index, signal_type, [])
    {:reply, sources, state}
  end

  @impl GenServer
  def handle_call({:update_source_status, source_id, enabled}, _from, state) do
    case Map.fetch(state.sources, source_id) do
      {:ok, config} ->
        updated_config = Map.put(config, :enabled, enabled)
        updated_sources = Map.put(state.sources, source_id, updated_config)
        updated_state = %{state | sources: updated_sources}

        status = if enabled, do: "enabled", else: "disabled"
        Logger.info("Detection source #{source_id} #{status}")

        {:reply, :ok, updated_state}

      :error ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_enabled_sources, _from, state) do
    enabled_sources =
      state.sources
      |> Enum.filter(fn {_id, config} -> config.enabled end)
      |> Enum.map(fn {id, _config} -> id end)

    {:reply, enabled_sources, state}
  end

  # Private Functions

  @spec validate_source_config(map()) :: :ok | {:error, String.t()}
  defp validate_source_config(config) do
    required_keys = [:types, :signals, :default_severity, :timeout_ms, :enabled]

    with :ok <- validate_required_keys(config, required_keys),
         :ok <- validate_types_list(config.types),
         :ok <- validate_signals_list(config.signals),
         :ok <- validate_severity(config.default_severity),
         :ok <- validate_timeout(config.timeout_ms),
         :ok <- validate_rate_limit(Map.get(config, :rate_limit)) do
      :ok
    end
  end

  @spec validate_required_keys(map(), [atom()]) :: :ok | {:error, String.t()}
  defp validate_required_keys(config, required_keys) do
    missing_keys = required_keys -- Map.keys(config)

    if Enum.empty?(missing_keys) do
      :ok
    else
      {:error, "missing required keys: #{inspect(missing_keys)}"}
    end
  end

  @spec validate_types_list([investigation_type()]) :: :ok | {:error, String.t()}
  defp validate_types_list(types) when is_list(types) do
    valid_types = [:email, :domain, :ip, :phone, :url, :generic]
    invalid_types = types -- valid_types

    if Enum.empty?(invalid_types) do
      :ok
    else
      {:error, "invalid investigation types: #{inspect(invalid_types)}"}
    end
  end

  defp validate_types_list(_), do: {:error, "types must be a list"}

  @spec validate_signals_list([signal_type()]) :: :ok | {:error, String.t()}
  defp validate_signals_list(signals) when is_list(signals) do
    valid_signals = [:threat, :anomaly, :pattern, :correlation, :indicator]
    invalid_signals = signals -- valid_signals

    if Enum.empty?(invalid_signals) do
      :ok
    else
      {:error, "invalid signal types: #{inspect(invalid_signals)}"}
    end
  end

  defp validate_signals_list(_), do: {:error, "signals must be a list"}

  @spec validate_severity(severity()) :: :ok | {:error, String.t()}
  defp validate_severity(severity) when severity in [:low, :medium, :high, :critical], do: :ok
  defp validate_severity(severity), do: {:error, "invalid severity: #{inspect(severity)}"}

  @spec validate_timeout(pos_integer()) :: :ok | {:error, String.t()}
  defp validate_timeout(timeout) when is_integer(timeout) and timeout > 0, do: :ok
  defp validate_timeout(_), do: {:error, "timeout_ms must be positive integer"}

  @spec validate_rate_limit(term()) :: :ok | {:error, String.t()}
  defp validate_rate_limit(nil), do: :ok

  defp validate_rate_limit({count, unit})
       when is_integer(count) and count > 0 and unit in [:second, :minute, :hour], do: :ok

  defp validate_rate_limit(_),
    do: {:error, "rate_limit must be {count, :second | :minute | :hour} or nil"}

  @spec rebuild_indexes(t()) :: t()
  defp rebuild_indexes(state) do
    # Build type index (investigation_type -> [source_id])
    type_index =
      state.sources
      |> Enum.reduce(%{}, fn {source_id, config}, acc ->
        Enum.reduce(config.types, acc, fn type, acc2 ->
          Map.update(acc2, type, [source_id], &[source_id | &1])
        end)
      end)

    # Build signal index (signal_type -> [source_id])
    signal_index =
      state.sources
      |> Enum.reduce(%{}, fn {source_id, config}, acc ->
        Enum.reduce(config.signals, acc, fn signal_type, acc2 ->
          Map.update(acc2, signal_type, [source_id], &[source_id | &1])
        end)
      end)

    %{state | type_index: type_index, signal_index: signal_index}
  end
end
