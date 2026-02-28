defmodule PrismaticCore.Mycelial.Signal do
  @moduledoc """
  Mycelial Signal data structure and protocols.

  Signals are the fundamental unit of communication in the mycelial network,
  enabling cross-domain coordination, pattern propagation, and collective
  intelligence across all platform components.

  ## Signal Types

  | Type | Priority | Propagation | Purpose |
  |------|----------|-------------|---------|
  | `:drift_detected` | high | broadcast | Source drift notification |
  | `:pattern_learned` | normal | learning | Cross-domain learning |
  | `:knowledge_update` | normal | subscribers | State synchronization |
  | `:fix_propagated` | high | similar_adapters | Automated healing |
  | `:consensus_reached` | high | broadcast | Collective decisions |
  | `:threshold_adapted` | low | domain_local | Adaptive tuning |
  | `:health_changed` | normal | hub | Health status change |

  ## Architecture

  ```
  +================================================================================+
  |                           MYCELIAL SIGNAL                                       |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  SIGNAL CORE      |    |   METADATA          |    |  PROPAGATION         |   |
  |  |  - type           |    |   - source_domain   |    |  - priority          |   |
  |  |  - payload        |    |   - timestamp       |    |  - ttl               |   |
  |  |  - correlation_id |    |   - version         |    |  - hop_count         |   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Usage

      # Create a new signal
      signal = Signal.new(:drift_detected, :osint_sources, %{
        adapter_id: :czech_justice,
        drift_type: :html_structure_change,
        severity: :high
      })

      # Check signal validity
      {:ok, validated} = Signal.validate(signal)

      # Serialize for network transmission
      {:ok, binary} = Signal.encode(signal)
      {:ok, decoded} = Signal.decode(binary)

  ## Doctrine Compliance

  ```yaml
  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
  ```
  """

  @type priority :: :critical | :high | :normal | :low
  @type propagation_mode :: :broadcast | :learning | :subscribers | :similar_adapters |
                            :domain_local | :hub | :requesting
  @type signal_type :: :drift_detected | :pattern_learned | :knowledge_update |
                       :fix_propagated | :consensus_reached | :threshold_adapted |
                       :health_changed | :inference_complete | :algorithm_tuned |
                       :learning_recorded | :strategy_updated

  @type t :: %__MODULE__{
          id: String.t(),
          type: signal_type(),
          source_domain: atom(),
          target_domains: [atom()] | :all,
          payload: map(),
          priority: priority(),
          propagation: propagation_mode(),
          correlation_id: String.t(),
          timestamp: DateTime.t(),
          ttl: pos_integer(),
          hop_count: non_neg_integer(),
          max_hops: pos_integer(),
          version: String.t(),
          metadata: map()
        }

  @enforce_keys [:id, :type, :source_domain, :payload, :timestamp]
  defstruct [
    :id,
    :type,
    :source_domain,
    target_domains: :all,
    payload: %{},
    priority: :normal,
    propagation: :broadcast,
    correlation_id: nil,
    timestamp: nil,
    ttl: 300_000,
    hop_count: 0,
    max_hops: 5,
    version: "1.0.0",
    metadata: %{}
  ]

  @signal_configs %{
    drift_detected: %{priority: :high, propagation: :broadcast},
    fix_propagated: %{priority: :high, propagation: :similar_adapters},
    health_changed: %{priority: :normal, propagation: :hub},
    pattern_learned: %{priority: :normal, propagation: :learning},
    knowledge_update: %{priority: :normal, propagation: :subscribers},
    inference_complete: %{priority: :high, propagation: :requesting},
    consensus_reached: %{priority: :high, propagation: :broadcast},
    threshold_adapted: %{priority: :low, propagation: :domain_local},
    algorithm_tuned: %{priority: :low, propagation: :domain_local},
    learning_recorded: %{priority: :low, propagation: :hub},
    strategy_updated: %{priority: :normal, propagation: :learning}
  }

  @doc """
  Creates a new mycelial signal.

  ## Parameters

  - `type` - Signal type (atom)
  - `source_domain` - Originating domain
  - `payload` - Signal payload data
  - `opts` - Additional options:
    - `:priority` - Override default priority
    - `:correlation_id` - Link to related signals
    - `:target_domains` - Specific targets (default: :all)
    - `:ttl` - Time-to-live in milliseconds
    - `:metadata` - Additional metadata

  ## Returns

  A new Signal struct with generated ID and timestamp.

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      iex> signal.type
      :drift_detected
      iex> signal.priority
      :high
  """
  @spec new(signal_type(), atom(), map(), keyword()) :: t()
  def new(type, source_domain, payload, opts \\ []) do
    config = Map.get(@signal_configs, type, %{priority: :normal, propagation: :broadcast})

    correlation_id = Keyword.get(opts, :correlation_id) || generate_correlation_id()

    %__MODULE__{
      id: generate_signal_id(),
      type: type,
      source_domain: source_domain,
      target_domains: Keyword.get(opts, :target_domains, :all),
      payload: payload,
      priority: Keyword.get(opts, :priority, config.priority),
      propagation: Keyword.get(opts, :propagation, config.propagation),
      correlation_id: correlation_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:millisecond),
      ttl: Keyword.get(opts, :ttl, 300_000),
      hop_count: 0,
      max_hops: Keyword.get(opts, :max_hops, 5),
      version: "1.0.0",
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Validates a signal for correctness.

  ## Validations

  - Required fields present
  - Valid signal type
  - Valid priority
  - TTL positive
  - Hop count within limits

  ## Returns

  - `{:ok, signal}` - Signal is valid
  - `{:error, reason}` - Validation failure

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint, %{})
      iex> {:ok, _} = Signal.validate(signal)
  """
  @spec validate(t()) :: {:ok, t()} | {:error, term()}
  def validate(%__MODULE__{} = signal) do
    with :ok <- validate_type(signal.type),
         :ok <- validate_priority(signal.priority),
         :ok <- validate_ttl(signal.ttl),
         :ok <- validate_hops(signal.hop_count, signal.max_hops),
         :ok <- validate_payload(signal.payload) do
      {:ok, signal}
    end
  end

  @doc """
  Checks if a signal has expired based on its TTL.

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint, %{}, ttl: 1)
      iex> Process.sleep(5)
      iex> Signal.expired?(signal)
      true
  """
  @spec expired?(t()) :: boolean()
  def expired?(%__MODULE__{timestamp: timestamp, ttl: ttl}) do
    now = DateTime.utc_now()
    age_ms = DateTime.diff(now, timestamp, :millisecond)
    age_ms > ttl
  end

  @doc """
  Checks if a signal can continue propagating.

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint, %{})
      iex> Signal.can_propagate?(signal)
      true
  """
  @spec can_propagate?(t()) :: boolean()
  def can_propagate?(%__MODULE__{hop_count: hops, max_hops: max_hops}) do
    hops < max_hops
  end

  @doc """
  Increments the hop count for a signal being forwarded.

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint, %{})
      iex> forwarded = Signal.forward(signal)
      iex> forwarded.hop_count
      1
  """
  @spec forward(t()) :: t()
  def forward(%__MODULE__{hop_count: hops} = signal) do
    %{signal | hop_count: hops + 1}
  end

  @doc """
  Encodes a signal for network transmission.

  ## Returns

  - `{:ok, binary}` - Encoded signal
  - `{:error, reason}` - Encoding failed

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint, %{key: "value"})
      iex> {:ok, encoded} = Signal.encode(signal)
      iex> is_binary(encoded)
      true
  """
  @spec encode(t()) :: {:ok, binary()} | {:error, term()}
  def encode(%__MODULE__{} = signal) do
    try do
      data = %{
        id: signal.id,
        type: signal.type,
        source_domain: signal.source_domain,
        target_domains: signal.target_domains,
        payload: signal.payload,
        priority: signal.priority,
        propagation: signal.propagation,
        correlation_id: signal.correlation_id,
        timestamp: DateTime.to_iso8601(signal.timestamp),
        ttl: signal.ttl,
        hop_count: signal.hop_count,
        max_hops: signal.max_hops,
        version: signal.version,
        metadata: signal.metadata
      }

      {:ok, :erlang.term_to_binary(data)}
    rescue
      e -> {:error, {:encoding_failed, Exception.message(e)}}
    end
  end

  @doc """
  Decodes a signal from network transmission.

  ## Returns

  - `{:ok, signal}` - Decoded signal
  - `{:error, reason}` - Decoding failed

  ## Examples

      iex> signal = Signal.new(:drift_detected, :osint, %{})
      iex> {:ok, encoded} = Signal.encode(signal)
      iex> {:ok, decoded} = Signal.decode(encoded)
      iex> decoded.type
      :drift_detected
  """
  @spec decode(binary()) :: {:ok, t()} | {:error, term()}
  def decode(binary) when is_binary(binary) do
    try do
      data = :erlang.binary_to_term(binary, [:safe])

      signal = %__MODULE__{
        id: data.id,
        type: data.type,
        source_domain: data.source_domain,
        target_domains: data.target_domains,
        payload: data.payload,
        priority: data.priority,
        propagation: data.propagation,
        correlation_id: data.correlation_id,
        timestamp: parse_timestamp(data.timestamp),
        ttl: data.ttl,
        hop_count: data.hop_count,
        max_hops: data.max_hops,
        version: data.version,
        metadata: data.metadata
      }

      {:ok, signal}
    rescue
      e -> {:error, {:decoding_failed, Exception.message(e)}}
    end
  end

  @doc """
  Returns default configuration for a signal type.

  ## Examples

      iex> config = Signal.default_config(:drift_detected)
      iex> config.priority
      :high
  """
  @spec default_config(signal_type()) :: map()
  def default_config(type) do
    Map.get(@signal_configs, type, %{priority: :normal, propagation: :broadcast})
  end

  @doc """
  Returns all valid signal types.
  """
  @spec valid_types() :: [signal_type()]
  def valid_types do
    Map.keys(@signal_configs)
  end

  @doc """
  Computes a hash of the signal for deduplication.
  """
  @spec hash(t()) :: binary()
  def hash(%__MODULE__{id: id, type: type, source_domain: domain, payload: payload}) do
    data = {id, type, domain, payload}

    :crypto.hash(:sha256, :erlang.term_to_binary(data))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)
  end

  # Private Functions

  defp generate_signal_id do
    "sig_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  defp generate_correlation_id do
    "cor_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp validate_type(type) when type in [
    :drift_detected, :pattern_learned, :knowledge_update,
    :fix_propagated, :consensus_reached, :threshold_adapted,
    :health_changed, :inference_complete, :algorithm_tuned,
    :learning_recorded, :strategy_updated
  ], do: :ok
  defp validate_type(_), do: {:error, :invalid_signal_type}

  defp validate_priority(p) when p in [:critical, :high, :normal, :low], do: :ok
  defp validate_priority(_), do: {:error, :invalid_priority}

  defp validate_ttl(ttl) when is_integer(ttl) and ttl > 0, do: :ok
  defp validate_ttl(_), do: {:error, :invalid_ttl}

  defp validate_hops(hops, max) when is_integer(hops) and hops >= 0 and hops <= max, do: :ok
  defp validate_hops(_, _), do: {:error, :invalid_hop_count}

  defp validate_payload(payload) when is_map(payload), do: :ok
  defp validate_payload(_), do: {:error, :invalid_payload}

  defp parse_timestamp(timestamp) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end
  defp parse_timestamp(%DateTime{} = dt), do: dt
  defp parse_timestamp(_), do: DateTime.utc_now()
end
