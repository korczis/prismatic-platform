defmodule Prismatic.Chaos.Injectors.DataCorrupt do
  @moduledoc """
  Data corruption injector for Blackboard chaos engineering.

  Mutates Blackboard frames to test data validation, error detection, and
  recovery mechanisms. Tracks MTTD (Mean Time To Detect) and MTTR (Mean Time
  To Recover) for resilience scoring.

  ## Chaos Layer

  This injector operates at the **data layer** - testing data integrity,
  validation logic, error handling, and corruption recovery.

  ## Safety

  - Only operates in dev/test environments by default
  - Creates snapshots before corruption for rollback
  - Validates safety checks before every operation
  - Tracks all corruptions in ChaosLedger
  - Respects entropy budget limits
  - Never corrupts critical system frames

  ## Corruption Strategies

  - `:bit_flip` - Flip random bits in numeric values
  - `:value_corruption` - Replace values with invalid types
  - `:null_injection` - Inject nil/null values
  - `:type_mismatch` - Change value types
  - `:boundary_violation` - Set values outside valid ranges
  - `:encoding_corruption` - Corrupt string encodings
  - `:checksum_break` - Break data integrity checksums

  ## Metrics Tracked

  - MTTD: Time from corruption to detection
  - MTTR: Time from detection to recovery (rollback)
  - Detection rate
  - Recovery success rate
  - Data integrity scores

  ## Examples

      # Corrupt random Blackboard frame
      {:ok, event} = DataCorrupt.inject_chaos(%{
        strategy: :value_corruption
      })

      # Corrupt specific frame
      {:ok, event} = DataCorrupt.inject_chaos(%{
        target_frame: "hypothesis_001",
        strategy: :null_injection
      })

      # Check injector health
      {:ok, health} = DataCorrupt.health_check()
  """

  use GenServer

  require Logger

  alias Prismatic.Blackboard
  alias Prismatic.Chaos.{EntropyBudget, Ledger, Metrics, Safety, Types}

  @type injection_state :: %{
          event_id: String.t(),
          target_frame_id: String.t(),
          snapshot: map(),
          strategy: atom(),
          injected_at: DateTime.t(),
          check_timer: reference()
        }

  @corruption_strategies [
    :bit_flip,
    :value_corruption,
    :null_injection,
    :type_mismatch,
    :boundary_violation,
    :encoding_corruption
  ]

  @protected_frame_types [:system, :control, :emergency]

  # Client API

  @doc """
  Starts the DataCorrupt injector GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Injects chaos by corrupting Blackboard data.

  ## Parameters

  - `payload` - Map with configuration:
    - `:target_frame` - Specific frame ID to corrupt (optional)
    - `:strategy` - Corruption strategy (`:bit_flip`, `:value_corruption`, etc.)
    - `:severity` - Corruption severity `:low`, `:medium`, `:high` (default: `:medium`)

  ## Returns

  - `{:ok, event}` - Chaos event created and logged
  - `{:error, reason}` - Safety validation failed or injection error

  ## Examples

      # Corrupt random frame with bit flip
      {:ok, event} = inject_chaos(%{strategy: :bit_flip})

      # Severe value corruption on specific frame
      {:ok, event} = inject_chaos(%{
        target_frame: "hypothesis_001",
        strategy: :value_corruption,
        severity: :high
      })
  """
  @spec inject_chaos(map()) :: {:ok, Types.chaos_event()} | {:error, term()}
  def inject_chaos(payload) do
    GenServer.call(__MODULE__, {:inject_chaos, payload}, 10_000)
  end

  @doc """
  Manually rollback a corruption using snapshot.

  ## Parameters

  - `event_id` - Event ID of the corruption to rollback
  """
  @spec rollback_corruption(String.t()) :: :ok | {:error, term()}
  def rollback_corruption(event_id) do
    GenServer.call(__MODULE__, {:rollback, event_id}, 30_000)
  end

  @doc """
  Returns health status of the DataCorrupt injector.
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info(
      "[DataCorrupt Injector] Initialized",
      chaos: true,
      injector: :data_corrupt,
      event: :injector_start
    )

    state = %{
      active_injections: %{},
      total_injections: 0,
      successful_detections: 0,
      failed_detections: 0,
      successful_recoveries: 0,
      failed_recoveries: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:inject_chaos, payload}, _from, state) do
    # Validate payload
    with {:ok, validated_payload} <- validate_payload(payload),
         # Select target frame
         {:ok, target_frame} <- select_target_frame(validated_payload),
         # Create chaos event
         event <- create_chaos_event(target_frame, validated_payload),
         # Safety validation
         {:ok, :safe} <-
           Safety.validate_execution(:data_corrupt, target_frame.id, payload),
         # Consume entropy budget
         {:ok, _budget} <- EntropyBudget.consume(1) do
      # Create snapshot before corruption
      snapshot = create_snapshot(target_frame)

      # Execute corruption
      case corrupt_frame(target_frame, validated_payload) do
        {:ok, _corrupted_frame} ->
          # Schedule detection check
          check_timer = Process.send_after(self(), {:check_detection, event.id}, 5000)

          injection_state = %{
            event_id: event.id,
            target_frame_id: target_frame.id,
            snapshot: snapshot,
            strategy: validated_payload.strategy,
            injected_at: event.inserted_at,
            check_timer: check_timer
          }

          # Store injection state
          new_state =
            state
            |> put_in([:active_injections, event.id], injection_state)
            |> update_in([:total_injections], &(&1 + 1))

          # Log to Chaos Ledger
          Ledger.log_event(event)

          # Record in Metrics
          Metrics.record_event(event)

          Logger.info(
            "[DataCorrupt Injector] Chaos injected",
            chaos: true,
            event_id: event.id,
            target: target_frame.id,
            strategy: validated_payload.strategy,
            event: :chaos_injected
          )

          {:reply, {:ok, event}, new_state}

        {:error, reason} ->
          Logger.error(
            "[DataCorrupt Injector] Injection failed",
            chaos: true,
            target: target_frame.id,
            reason: inspect(reason),
            event: :injection_failed
          )

          {:reply, {:error, reason}, state}
      end
    else
      {:error, reason} = error ->
        Logger.warning(
          "[DataCorrupt Injector] Injection blocked",
          chaos: true,
          reason: inspect(reason),
          event: :injection_blocked
        )

        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:rollback, event_id}, _from, state) do
    case Map.get(state.active_injections, event_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      injection ->
        case restore_from_snapshot(injection) do
          :ok ->
            # Cancel check timer
            if injection.check_timer do
              Process.cancel_timer(injection.check_timer)
            end

            # Clean up injection state
            new_state = update_in(state, [:active_injections], &Map.delete(&1, event_id))

            Logger.info(
              "[DataCorrupt Injector] Manual rollback completed",
              chaos: true,
              event_id: event_id,
              event: :manual_rollback
            )

            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    total_detections = state.successful_detections + state.failed_detections
    total_recoveries = state.successful_recoveries + state.failed_recoveries

    detection_rate =
      if total_detections > 0 do
        Float.round(state.successful_detections / total_detections, 2)
      else
        1.0
      end

    recovery_rate =
      if total_recoveries > 0 do
        Float.round(state.successful_recoveries / total_recoveries, 2)
      else
        1.0
      end

    health = %{
      status: if(detection_rate >= 0.7 and recovery_rate >= 0.8, do: :healthy, else: :degraded),
      active_injections: map_size(state.active_injections),
      total_injections: state.total_injections,
      detection_rate: detection_rate,
      recovery_rate: recovery_rate
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_info({:check_detection, event_id}, state) do
    case Map.get(state.active_injections, event_id) do
      nil ->
        # Already cleaned up
        {:noreply, state}

      injection ->
        detected_at = DateTime.utc_now() |> DateTime.truncate(:second)
        mttd_ms = DateTime.diff(detected_at, injection.injected_at, :millisecond)

        # Check if corruption was detected (frame removed or fixed)
        case Blackboard.get_frame(injection.target_frame_id) do
          nil ->
            # Frame removed (detected)
            handle_corruption_detected(injection, detected_at, mttd_ms, :removed, state)

          frame ->
            # Check if frame was fixed (different from corrupted state)
            if frame_was_fixed?(frame, injection.snapshot) do
              handle_corruption_detected(injection, detected_at, mttd_ms, :fixed, state)
            else
              # Not detected yet, check again later
              check_timer = Process.send_after(self(), {:check_detection, event_id}, 3000)

              new_state =
                put_in(
                  state,
                  [:active_injections, event_id, :check_timer],
                  check_timer
                )

              {:noreply, new_state}
            end
        end
    end
  end

  # Private Functions

  @spec validate_payload(map()) :: {:ok, map()} | {:error, term()}
  defp validate_payload(payload) do
    strategy = Map.get(payload, :strategy, :value_corruption)
    severity = Map.get(payload, :severity, :medium)

    cond do
      strategy not in @corruption_strategies ->
        {:error, {:invalid_strategy, strategy}}

      severity not in [:low, :medium, :high] ->
        {:error, {:invalid_severity, severity}}

      true ->
        {:ok,
         %{
           target_frame: Map.get(payload, :target_frame),
           strategy: strategy,
           severity: severity
         }}
    end
  end

  @spec select_target_frame(map()) :: {:ok, map()} | {:error, term()}
  defp select_target_frame(%{target_frame: frame_id}) when not is_nil(frame_id) do
    # Specific frame requested
    # NOTE: get_frame currently returns nil (stub), so this will always return {:error, :frame_not_found}
    # When fully implemented, this will check for protected frame types
    _frame = Blackboard.get_frame(frame_id)
    {:error, {:frame_not_found, frame_id}}

    # Future implementation when get_frame returns actual frames:
    # case Blackboard.get_frame(frame_id) do
    #   nil -> {:error, {:frame_not_found, frame_id}}
    #   frame when is_map(frame) ->
    #     if Map.get(frame, :type) in @protected_frame_types do
    #       {:error, {:protected_frame, frame_id}}
    #     else
    #       {:ok, frame}
    #     end
    # end
  end

  defp select_target_frame(_) do
    # Random frame selection
    case Blackboard.get_all_frames() do
      [] ->
        {:error, :no_frames_available}

      frames ->
        # Filter out protected frames
        corruptible_frames =
          Enum.reject(frames, fn frame -> frame.type in @protected_frame_types end)

        case corruptible_frames do
          [] ->
            {:error, :no_corruptible_frames}

          frames ->
            {:ok, Enum.random(frames)}
        end
    end
  end

  @spec create_chaos_event(map(), map()) :: Types.chaos_event()
  defp create_chaos_event(target_frame, payload) do
    Types.new_event(:data_corrupt, target_frame.id, %{
      strategy: payload.strategy,
      severity: payload.severity,
      frame_type: target_frame.type
    })
  end

  @spec create_snapshot(map()) :: map()
  defp create_snapshot(frame) do
    # Deep copy of frame for rollback
    %{
      id: frame.id,
      type: frame.type,
      content: deep_copy(frame.content),
      source: Map.get(frame, :source),
      metadata: Map.get(frame, :metadata, %{}),
      created_at: Map.get(frame, :created_at)
    }
  end

  @spec deep_copy(term()) :: term()
  defp deep_copy(term) when is_map(term) do
    Map.new(term, fn {k, v} -> {k, deep_copy(v)} end)
  end

  defp deep_copy(term) when is_list(term) do
    Enum.map(term, &deep_copy/1)
  end

  defp deep_copy(term), do: term

  @spec corrupt_frame(map(), map()) :: {:ok, map()} | {:error, term()}
  defp corrupt_frame(frame, %{strategy: strategy, severity: severity}) do
    corrupted_content = apply_corruption_strategy(frame.content, strategy, severity)

    updates = %{
      content: corrupted_content,
      metadata:
        Map.merge(Map.get(frame, :metadata, %{}), %{
          chaos_corrupted: true,
          corruption_strategy: strategy,
          corruption_severity: severity,
          corrupted_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
    }

    case Blackboard.update_frame(frame.id, updates) do
      :ok -> {:ok, %{frame | content: corrupted_content}}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec apply_corruption_strategy(map(), atom(), atom()) :: map()
  defp apply_corruption_strategy(content, :bit_flip, severity) do
    # Flip random bits in numeric values
    flip_count =
      case severity do
        :low -> 1
        :medium -> 3
        :high -> 5
      end

    Enum.reduce(1..flip_count, content, fn _, acc ->
      corrupt_random_number(acc)
    end)
  end

  defp apply_corruption_strategy(content, :null_injection, severity) do
    # Inject nil values
    injection_count =
      case severity do
        :low -> 1
        :medium -> 2
        :high -> 3
      end

    keys = Map.keys(content)

    if keys == [] do
      content
    else
      Enum.reduce(1..injection_count, content, fn _, acc ->
        key = Enum.random(keys)
        Map.put(acc, key, nil)
      end)
    end
  end

  defp apply_corruption_strategy(content, :value_corruption, severity) do
    # Replace values with invalid types
    corruption_count =
      case severity do
        :low -> 1
        :medium -> 2
        :high -> 3
      end

    keys = Map.keys(content)

    if keys == [] do
      content
    else
      Enum.reduce(1..corruption_count, content, fn _, acc ->
        key = Enum.random(keys)
        corrupt_value = generate_corrupt_value()
        Map.put(acc, key, corrupt_value)
      end)
    end
  end

  defp apply_corruption_strategy(content, :type_mismatch, _severity) do
    # Change value types
    Enum.reduce(content, %{}, fn {k, v}, acc ->
      corrupted_value =
        cond do
          is_number(v) -> to_string(v)
          is_binary(v) -> String.length(v)
          is_boolean(v) -> if v, do: 1, else: 0
          is_list(v) -> length(v)
          true -> v
        end

      Map.put(acc, k, corrupted_value)
    end)
  end

  defp apply_corruption_strategy(content, :boundary_violation, _severity) do
    # Set values outside valid ranges
    Enum.reduce(content, %{}, fn {k, v}, acc ->
      corrupted_value =
        cond do
          is_number(v) and v >= 0 -> -abs(v) * 1000
          is_number(v) -> v * 1000
          is_binary(v) -> String.duplicate(v, 100)
          is_list(v) -> List.duplicate(v, 100) |> List.flatten()
          true -> v
        end

      Map.put(acc, k, corrupted_value)
    end)
  end

  defp apply_corruption_strategy(content, :encoding_corruption, _severity) do
    # Corrupt string encodings
    Enum.reduce(content, %{}, fn {k, v}, acc ->
      corrupted_value =
        if is_binary(v) do
          # Insert invalid UTF-8 sequences
          v <> <<255, 254, 253>>
        else
          v
        end

      Map.put(acc, k, corrupted_value)
    end)
  end

  @spec corrupt_random_number(map()) :: map()
  defp corrupt_random_number(content) do
    number_keys =
      Enum.filter(Map.keys(content), fn k ->
        is_number(Map.get(content, k))
      end)

    if number_keys == [] do
      content
    else
      key = Enum.random(number_keys)
      value = Map.get(content, key)
      # Flip a random bit
      bit_position = :rand.uniform(32) - 1
      corrupted = Bitwise.bxor(trunc(value), Bitwise.bsl(1, bit_position))
      Map.put(content, key, corrupted)
    end
  end

  @spec generate_corrupt_value() :: term()
  defp generate_corrupt_value do
    Enum.random([
      :invalid_atom,
      {:tuple, :invalid},
      [1, 2, {:nested, :invalid}],
      %{corrupt: true},
      -999_999,
      "<<CORRUPTED>>",
      <<255, 254, 253>>
    ])
  end

  @spec frame_was_fixed?(map(), map()) :: boolean()
  defp frame_was_fixed?(current_frame, snapshot) do
    # Check if metadata indicates fix or if content restored
    chaos_metadata = get_in(current_frame, [:metadata, :chaos_corrupted])

    chaos_metadata == false or
      current_frame.content == snapshot.content
  end

  @spec restore_from_snapshot(injection_state()) :: :ok | {:error, term()}
  defp restore_from_snapshot(injection) do
    updates = %{
      content: injection.snapshot.content,
      metadata:
        Map.merge(Map.get(injection.snapshot, :metadata, %{}), %{
          chaos_corrupted: false,
          chaos_restored: true,
          restored_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
    }

    Blackboard.update_frame(injection.target_frame_id, updates)
  end

  @spec handle_corruption_detected(injection_state(), DateTime.t(), integer(), atom(), map()) ::
          {:noreply, map()}
  defp handle_corruption_detected(injection, detected_at, mttd_ms, detection_method, state) do
    Logger.info(
      "[DataCorrupt Injector] Corruption detected",
      chaos: true,
      event_id: injection.event_id,
      target: injection.target_frame_id,
      mttd_ms: mttd_ms,
      detection_method: detection_method,
      event: :corruption_detected
    )

    # Attempt recovery (rollback)
    case restore_from_snapshot(injection) do
      :ok ->
        resolved_at = DateTime.utc_now() |> DateTime.truncate(:second)
        mttr_ms = DateTime.diff(resolved_at, detected_at, :millisecond)

        # Calculate resilience score
        resilience_score = calculate_resilience_score(mttd_ms: mttd_ms, mttr_ms: mttr_ms)

        Logger.info(
          "[DataCorrupt Injector] Corruption recovered",
          chaos: true,
          event_id: injection.event_id,
          mttr_ms: mttr_ms,
          resilience_score: resilience_score,
          event: :corruption_recovered
        )

        # Update chaos event
        updated_event = %{
          id: injection.event_id,
          type: :data_corrupt,
          target: injection.target_frame_id,
          payload: %{strategy: injection.strategy},
          inserted_at: injection.injected_at,
          detected_at: detected_at,
          resolved_at: resolved_at,
          outcome: :success,
          resilience_score: resilience_score,
          metadata: %{
            chaos: true,
            mttd_ms: mttd_ms,
            mttr_ms: mttr_ms,
            detection_method: detection_method,
            impact_scope: :localized
          }
        }

        # Log and record
        Ledger.log_event(updated_event)
        Metrics.record_event(updated_event)

        # Clean up
        new_state =
          state
          |> update_in([:active_injections], &Map.delete(&1, injection.event_id))
          |> update_in([:successful_detections], &(&1 + 1))
          |> update_in([:successful_recoveries], &(&1 + 1))

        {:noreply, new_state}

      {:error, _reason} ->
        # Recovery failed
        new_state =
          state
          |> update_in([:successful_detections], &(&1 + 1))
          |> update_in([:failed_recoveries], &(&1 + 1))

        {:noreply, new_state}
    end
  end

  @spec calculate_resilience_score(keyword()) :: float()
  defp calculate_resilience_score(opts) do
    mttd_ms = Keyword.get(opts, :mttd_ms)
    mttr_ms = Keyword.get(opts, :mttr_ms)

    # Detection score (40%)
    detection_score =
      cond do
        mttd_ms <= 1000 -> 1.0
        mttd_ms <= 5000 -> 0.9
        mttd_ms <= 10_000 -> 0.8
        mttd_ms <= 30_000 -> 0.6
        true -> 0.4
      end

    # Recovery score (40%)
    recovery_score =
      cond do
        mttr_ms <= 100 -> 1.0
        mttr_ms <= 500 -> 0.9
        mttr_ms <= 1000 -> 0.8
        mttr_ms <= 5000 -> 0.6
        true -> 0.4
      end

    # Impact score (20%) - data corruption is localized
    impact_score = 0.9

    # Weighted average
    score = 0.4 * detection_score + 0.4 * recovery_score + 0.2 * impact_score
    Float.round(score, 2)
  end
end
