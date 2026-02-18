defmodule PrismaticHydraNexus.Resolution.Pipeline do
  @moduledoc """
  Broadway pipeline for high-throughput entity resolution processing.

  Processes batches of Hydra change events through the entity resolution
  engine using Broadway for backpressure management and efficient batching.

  ## Pipeline Architecture

  ```
  Producer (GenStage - internal queue)
      |
      v
  Processors (5 concurrent, resolution per message)
      |
      +-- resolved_batcher (batch size 50)
      |       |
      |       v
      |   Resolved Batch Handler (store + metrics)
      |
      +-- error_batcher (batch size 20)
              |
              v
          Error Batch Handler (dead letter + alerts)
  ```

  ## Message Format

  Broadway messages contain:
  - `:data` - The Hydra change event map
  - `:metadata` - Processing metadata (timestamps, source info)

  ## Usage

      # Start the pipeline
      PrismaticHydraNexus.Resolution.Pipeline.start_link([])

      # Enqueue events for resolution
      PrismaticHydraNexus.Resolution.Pipeline.Producer.enqueue(event)

      # Get pipeline metrics
      PrismaticHydraNexus.Resolution.Pipeline.metrics()
  """

  use Broadway

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.CanonicalStore
  alias PrismaticNexus.Resolution.Engine

  @doc """
  Starts the resolution Broadway pipeline.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    processor_count = Keyword.get(opts, :processor_count, 5)
    batch_size = Keyword.get(opts, :batch_size, 50)
    batch_timeout = Keyword.get(opts, :batch_timeout, 1_000)

    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {PrismaticHydraNexus.Resolution.Pipeline.Producer, []},
        concurrency: 1
      ],
      processors: [
        default: [concurrency: processor_count, max_demand: 10]
      ],
      batchers: [
        resolved: [concurrency: 2, batch_size: batch_size, batch_timeout: batch_timeout],
        error: [concurrency: 1, batch_size: 20, batch_timeout: 5_000]
      ]
    )
  end

  @doc """
  Returns pipeline metrics.
  """
  @spec metrics() :: map()
  def metrics do
    PrismaticHydraNexus.Resolution.Pipeline.Producer.metrics()
  end

  # -- Broadway Callbacks --

  @impl true
  @spec handle_message(atom(), Broadway.Message.t(), map()) :: Broadway.Message.t()
  def handle_message(_processor, %Broadway.Message{data: event} = message, _context) do
    start_time = System.monotonic_time(:microsecond)

    case resolve_event(event) do
      {:ok, result} ->
        end_time = System.monotonic_time(:microsecond)
        processing_time = end_time - start_time

        emit_telemetry(:message_resolved, %{
          action: result.action,
          entity_id: result.entity.id,
          processing_time_us: processing_time
        })

        message
        |> Broadway.Message.update_data(fn _data -> result end)
        |> Broadway.Message.put_batcher(:resolved)

      {:error, reason} ->
        emit_telemetry(:message_failed, %{reason: reason})

        message
        |> Broadway.Message.update_data(fn data -> %{event: data, error: reason} end)
        |> Broadway.Message.put_batcher(:error)
    end
  end

  @impl true
  @spec handle_batch(:resolved | :error, [Broadway.Message.t()], map(), map()) ::
          [Broadway.Message.t()]
  def handle_batch(:resolved, messages, _batch_info, _context) do
    resolved_count = length(messages)

    actions =
      messages
      |> Enum.map(fn msg -> msg.data.action end)
      |> Enum.frequencies()

    emit_telemetry(:resolved_batch_processed, %{
      count: resolved_count,
      actions: actions
    })

    messages
  end

  def handle_batch(:error, messages, _batch_info, _context) do
    error_count = length(messages)

    emit_telemetry(:error_batch_processed, %{
      count: error_count,
      errors: Enum.map(messages, fn msg -> Map.get(msg.data, :error) end)
    })

    messages
  end

  # -- Private Functions --

  @spec resolve_event(map()) :: {:ok, map()} | {:error, term()}
  defp resolve_event(%{payload: payload, metadata: metadata} = _event) do
    adapter_key = Map.get(payload, :adapter_key) || Map.get(metadata, :adapter_key, "unknown")
    category = extract_category(adapter_key)
    data = Map.get(payload, :data, payload)

    case build_entity(adapter_key, category, data) do
      {:ok, entity} ->
        Engine.resolve(entity)

      {:error, reason} ->
        {:error, {:entity_build_failed, reason}}
    end
  end

  defp resolve_event(event) when is_map(event) do
    # Handle simplified event format
    adapter_key = Map.get(event, :adapter_key, "unknown")
    category = extract_category(adapter_key)
    data = Map.get(event, :data, event)

    case build_entity(adapter_key, category, data) do
      {:ok, entity} -> Engine.resolve(entity)
      {:error, reason} -> {:error, {:entity_build_failed, reason}}
    end
  end

  @spec build_entity(String.t(), atom(), map()) :: {:ok, Canonical.t()} | {:error, term()}
  defp build_entity(adapter_key, category, data) do
    entity_type = detect_entity_type(category, data)
    name = extract_name(data)
    identifiers = extract_identifiers(category, data)

    evidence =
      Evidence.new(
        source_adapter: adapter_key,
        source_category: category,
        confidence: confidence_for_category(category),
        raw_data: data
      )

    Canonical.new(entity_type, name, identifiers, evidence: [evidence])
  end

  @spec detect_entity_type(atom(), map()) :: Canonical.entity_type()
  defp detect_entity_type(:czech, data) do
    cond do
      Map.has_key?(data, :ico) or Map.has_key?(data, "ico") -> :company
      Map.has_key?(data, :jmeno) or Map.has_key?(data, "jmeno") -> :person
      true -> :company
    end
  end

  defp detect_entity_type(:sanctions, _), do: :person
  defp detect_entity_type(:eu, _), do: :company
  defp detect_entity_type(:uk, _), do: :company
  defp detect_entity_type(:us, _), do: :company

  defp detect_entity_type(:global, data) do
    cond do
      Map.has_key?(data, :domain) or Map.has_key?(data, "domain") -> :domain
      Map.has_key?(data, :ip) or Map.has_key?(data, "ip") -> :ip_address
      Map.has_key?(data, :email) or Map.has_key?(data, "email") -> :email
      true -> :organization
    end
  end

  defp detect_entity_type(_, _), do: :organization

  @spec extract_name(map()) :: String.t()
  defp extract_name(data) do
    name_keys = [:name, "name", :nazev, "nazev", :canonical_name, :jmeno, "jmeno",
                 :domain, "domain", :email, "email", :ip, "ip"]

    Enum.find_value(name_keys, "Unknown Entity", fn key ->
      case Map.get(data, key) do
        nil -> nil
        "" -> nil
        value when is_binary(value) -> value
        _ -> nil
      end
    end)
  end

  @spec extract_identifiers(atom(), map()) :: map()
  defp extract_identifiers(:czech, data) do
    extract_keys(data, [:ico, "ico", :dic, "dic"])
  end

  defp extract_identifiers(_category, data) do
    extract_keys(data, [:id, "id", :domain, "domain", :ip, "ip", :email, "email",
                        :company_number, "company_number", :cik, "cik"])
  end

  @spec extract_keys(map(), [atom() | String.t()]) :: map()
  defp extract_keys(data, keys) do
    found =
      Enum.reduce(keys, %{}, fn key, acc ->
        case Map.get(data, key) do
          nil -> acc
          value -> Map.put(acc, normalize_key(key), value)
        end
      end)

    if map_size(found) == 0, do: %{raw_hash: :erlang.phash2(data)}, else: found
  end

  @spec normalize_key(atom() | String.t()) :: atom()
  defp normalize_key(key) when is_atom(key), do: key
  defp normalize_key(key) when is_binary(key), do: String.to_atom(key)

  @spec confidence_for_category(atom()) :: float()
  defp confidence_for_category(:czech), do: 0.95
  defp confidence_for_category(:sanctions), do: 0.98
  defp confidence_for_category(:eu), do: 0.90
  defp confidence_for_category(:uk), do: 0.90
  defp confidence_for_category(:us), do: 0.90
  defp confidence_for_category(:global), do: 0.75
  defp confidence_for_category(:universal), do: 0.70
  defp confidence_for_category(_), do: 0.50

  @spec extract_category(String.t()) :: atom()
  defp extract_category(adapter_key) do
    case String.split(adapter_key, "_", parts: 2) do
      [cat | _] -> String.to_atom(cat)
      _ -> :unknown
    end
  rescue
    _ -> :unknown
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra_nexus, :resolution_pipeline, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
