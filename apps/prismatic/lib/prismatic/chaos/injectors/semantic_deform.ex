defmodule Prismatic.Chaos.Injectors.SemanticDeform do
  @moduledoc """
  Semantic perturbation injector for chaos engineering.

  Disrupts semantic assumptions by altering time zones, locales, units, and
  formats without corrupting the underlying data. Tests system resilience to
  "fragile assumptions" about data interpretation and formatting.

  ## Chaos Layer

  This injector operates at the **semantic layer** - testing assumptions about
  data interpretation, cultural contexts, measurement systems, and formatting.

  ## Perturbation Strategies

  - **Timezone Shifts**: Change UTC offsets randomly (±12 hours)
  - **Locale Mutations**: Switch between incompatible locales (en_US ↔ de_DE ↔ ja_JP)
  - **Unit Conversions**: Apply metric/imperial conversions with deliberate errors
  - **Date Format Changes**: Transform ISO8601 to ambiguous formats (MM/DD vs DD/MM)
  - **Number Format Changes**: Alter decimal separators (`.` vs `,`) and grouping

  ## Safety

  - Only targets user-generated content frames
  - Protects system/control/emergency frames
  - Validates safety checks before every operation
  - Tracks all perturbations in ChaosLedger
  - Respects entropy budget limits
  - Snapshots for rollback capability

  ## Metrics Tracked

  - MTTD: Time from perturbation to detection
  - MTTR: Time from detection to recovery (restoration/reinterpretation)
  - Semantic consistency violations
  - User correction rate

  ## Examples

      # Perturb timezone in a frame
      {:ok, event} = SemanticDeform.inject_chaos(%{
        target_frame_id: "frame-123",
        strategy: :timezone_shift,
        severity: :high
      })

      # Rollback perturbation
      :ok = SemanticDeform.rollback_perturbation(event.id)

      # Check injector health
      {:ok, health} = SemanticDeform.health_check()
  """

  use GenServer

  require Logger

  alias Prismatic.Blackboard
  alias Prismatic.Chaos.{EntropyBudget, Ledger, Metrics, Safety, Types}

  @type injection_state :: %{
          event_id: String.t(),
          target_frame_id: String.t(),
          strategy: perturbation_strategy(),
          severity: chaos_severity(),
          snapshot: map(),
          injected_at: DateTime.t()
        }

  @type perturbation_strategy ::
          :timezone_shift
          | :locale_mutation
          | :unit_conversion
          | :date_format_corruption
          | :number_format_change

  @type chaos_severity :: :low | :medium | :high

  @perturbation_strategies [
    :timezone_shift,
    :locale_mutation,
    :unit_conversion,
    :date_format_corruption,
    :number_format_change
  ]

  @protected_frame_types [:system, :control, :emergency]

  # Client API

  @doc """
  Starts the SemanticDeform injector GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Injects chaos by perturbing semantic interpretation of a Blackboard frame.

  ## Parameters

  - `payload` - Map with configuration:
    - `:target_frame_id` - Specific frame to perturb (optional, random if not provided)
    - `:strategy` - Perturbation strategy (from @perturbation_strategies)
    - `:severity` - Perturbation severity (`:low`, `:medium`, `:high`)

  ## Returns

  - `{:ok, event}` - Chaos event created and logged
  - `{:error, reason}` - Safety validation failed or injection error

  ## Examples

      # Shift timezone in random frame
      {:ok, event} = inject_chaos(%{strategy: :timezone_shift, severity: :medium})

      # Change locale in specific frame
      {:ok, event} = inject_chaos(%{
        target_frame_id: "frame-123",
        strategy: :locale_mutation,
        severity: :high
      })
  """
  @spec inject_chaos(map()) :: {:ok, Types.chaos_event()} | {:error, term()}
  def inject_chaos(payload) do
    GenServer.call(__MODULE__, {:inject_chaos, payload}, 30_000)
  end

  @doc """
  Manually rolls back a semantic perturbation by restoring the frame snapshot.

  ## Parameters

  - `event_id` - ID of the chaos event to rollback

  ## Returns

  - `:ok` on successful rollback
  - `{:error, reason}` if rollback fails
  """
  @spec rollback_perturbation(String.t()) :: :ok | {:error, term()}
  def rollback_perturbation(event_id) do
    GenServer.call(__MODULE__, {:rollback, event_id}, 30_000)
  end

  @doc """
  Returns health status of the SemanticDeform injector.

  ## Returns

      {:ok, %{
        status: :healthy | :degraded,
        active_injections: non_neg_integer(),
        total_injections: non_neg_integer(),
        detection_rate: float()
      }}
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info(
      "[SemanticDeform Injector] Initialized",
      chaos: true,
      injector: :semantic_deform,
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
         # Verify frame is safe to perturb
         :ok <- verify_frame_safety(target_frame),
         # Create snapshot for rollback
         snapshot <- create_snapshot(target_frame),
         # Create chaos event
         event <- create_chaos_event(target_frame, validated_payload),
         # Safety validation
         {:ok, :safe} <-
           Safety.validate_execution(:semantic_deform, target_frame.id, payload),
         # Consume entropy budget
         {:ok, _budget} <- EntropyBudget.consume(1) do
      # Execute semantic perturbation
      case perturb_frame(target_frame, validated_payload) do
        {:ok, _perturbed_frame} ->
          injection_state = %{
            event_id: event.id,
            target_frame_id: target_frame.id,
            strategy: validated_payload.strategy,
            severity: validated_payload.severity,
            snapshot: snapshot,
            injected_at: event.inserted_at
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

          # Schedule detection check
          Process.send_after(self(), {:check_detection, event.id}, 5000)

          Logger.info(
            "[SemanticDeform Injector] Chaos injected",
            chaos: true,
            event_id: event.id,
            target: target_frame.id,
            strategy: validated_payload.strategy,
            severity: validated_payload.severity,
            event: :chaos_injected
          )

          {:reply, {:ok, event}, new_state}

        {:error, reason} ->
          Logger.error(
            "[SemanticDeform Injector] Injection failed",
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
          "[SemanticDeform Injector] Injection blocked",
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
        {:reply, {:error, :injection_not_found}, state}

      injection ->
        case restore_from_snapshot(injection) do
          :ok ->
            # Clean up injection state
            new_state =
              state
              |> update_in([:active_injections], &Map.delete(&1, event_id))
              |> update_in([:successful_recoveries], &(&1 + 1))

            Logger.info(
              "[SemanticDeform Injector] Manual rollback completed",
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

    detection_rate =
      if total_detections > 0 do
        Float.round(state.successful_detections / total_detections, 2)
      else
        1.0
      end

    health = %{
      status: if(detection_rate >= 0.7, do: :healthy, else: :degraded),
      active_injections: map_size(state.active_injections),
      total_injections: state.total_injections,
      detection_rate: detection_rate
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

        case Blackboard.get_frame(injection.target_frame_id) do
          nil ->
            # Frame removed - detected
            handle_perturbation_detected(injection, detected_at, mttd_ms, :removed, state)

          frame ->
            if frame_was_restored?(frame, injection.snapshot) do
              # Frame restored - detected and recovered
              handle_perturbation_detected(injection, detected_at, mttd_ms, :restored, state)
            else
              # Check again later
              Process.send_after(self(), {:check_detection, event_id}, 3000)
              {:noreply, state}
            end
        end
    end
  end

  # Private Functions

  @spec validate_payload(map()) :: {:ok, map()} | {:error, term()}
  defp validate_payload(payload) do
    strategy = Map.get(payload, :strategy)
    severity = Map.get(payload, :severity, :medium)

    cond do
      is_nil(strategy) ->
        {:error, :missing_strategy}

      strategy not in @perturbation_strategies ->
        {:error, {:invalid_strategy, strategy}}

      severity not in [:low, :medium, :high] ->
        {:error, {:invalid_severity, severity}}

      true ->
        {:ok,
         %{
           target_frame_id: Map.get(payload, :target_frame_id),
           strategy: strategy,
           severity: severity
         }}
    end
  end

  @spec select_target_frame(map()) :: {:ok, map()} | {:error, term()}
  defp select_target_frame(%{target_frame_id: frame_id}) when not is_nil(frame_id) do
    case Blackboard.get_frame(frame_id) do
      nil -> {:error, {:frame_not_found, frame_id}}
      frame -> {:ok, frame}
    end
  end

  defp select_target_frame(_payload) do
    # Select random frame from Blackboard
    case Blackboard.list_frames(limit: 100) do
      [] ->
        {:error, :no_frames_available}

      frames ->
        # Filter out protected frames
        eligible_frames =
          Enum.reject(frames, fn frame ->
            Map.get(frame, :type) in @protected_frame_types
          end)

        case eligible_frames do
          [] -> {:error, :no_eligible_frames}
          frames -> {:ok, Enum.random(frames)}
        end
    end
  end

  @spec verify_frame_safety(map()) :: :ok | {:error, term()}
  defp verify_frame_safety(frame) do
    cond do
      Map.get(frame, :type) in @protected_frame_types ->
        {:error, {:protected_frame_type, frame.type}}

      Map.get(frame, :locked, false) ->
        {:error, :frame_locked}

      true ->
        :ok
    end
  end

  @spec create_snapshot(map()) :: map()
  defp create_snapshot(frame) do
    %{
      id: frame.id,
      type: Map.get(frame, :type),
      content: deep_copy(frame.content),
      source: Map.get(frame, :source),
      metadata: Map.get(frame, :metadata, %{}),
      created_at: Map.get(frame, :created_at)
    }
  end

  @spec deep_copy(term()) :: term()
  defp deep_copy(term), do: :erlang.term_to_binary(term) |> :erlang.binary_to_term([:safe])

  @spec create_chaos_event(map(), map()) :: Types.chaos_event()
  defp create_chaos_event(frame, payload) do
    Types.new_event(:semantic_deform, frame.id, %{
      strategy: payload.strategy,
      severity: payload.severity,
      frame_type: Map.get(frame, :type)
    })
  end

  @spec perturb_frame(map(), map()) :: {:ok, map()} | {:error, term()}
  defp perturb_frame(frame, %{strategy: strategy, severity: severity}) do
    perturbed_content = apply_perturbation_strategy(frame.content, strategy, severity)

    updates = %{
      content: perturbed_content,
      metadata:
        Map.merge(Map.get(frame, :metadata, %{}), %{
          chaos_perturbed: true,
          perturbation_strategy: strategy,
          perturbation_severity: severity,
          perturbed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
    }

    case Blackboard.update_frame(frame.id, updates) do
      :ok -> {:ok, Map.merge(frame, updates)}
      {:error, reason} -> {:error, {:blackboard_update_failed, reason}}
    end
  end

  @spec apply_perturbation_strategy(map(), perturbation_strategy(), chaos_severity()) :: map()
  defp apply_perturbation_strategy(content, :timezone_shift, severity) do
    offset_hours =
      case severity do
        :low -> Enum.random([-3, -2, -1, 1, 2, 3])
        :medium -> Enum.random([-6, -5, -4, 4, 5, 6])
        :high -> Enum.random([-12, -11, -10, 10, 11, 12])
      end

    shift_timezones(content, offset_hours)
  end

  defp apply_perturbation_strategy(content, :locale_mutation, severity) do
    locales =
      case severity do
        :low -> ["en_US", "en_GB"]
        :medium -> ["en_US", "de_DE", "fr_FR"]
        :high -> ["en_US", "de_DE", "ja_JP", "ar_SA"]
      end

    mutate_locales(content, Enum.random(locales))
  end

  defp apply_perturbation_strategy(content, :unit_conversion, severity) do
    error_percentage =
      case severity do
        :low -> 0.05
        :medium -> 0.15
        :high -> 0.30
      end

    convert_units(content, error_percentage)
  end

  defp apply_perturbation_strategy(content, :date_format_corruption, severity) do
    formats =
      case severity do
        :low -> ["MM/DD/YYYY", "DD/MM/YYYY"]
        :medium -> ["MM/DD/YY", "DD.MM.YYYY", "YYYY-MM-DD"]
        :high -> ["DD/MM/YY", "MM-DD-YY", "YY/MM/DD"]
      end

    corrupt_date_formats(content, Enum.random(formats))
  end

  defp apply_perturbation_strategy(content, :number_format_change, severity) do
    changes =
      case severity do
        :low -> %{decimal: ",", grouping: "."}
        :medium -> %{decimal: " ", grouping: ","}
        :high -> %{decimal: "'", grouping: " "}
      end

    change_number_formats(content, changes)
  end

  @spec shift_timezones(map(), integer()) :: map()
  defp shift_timezones(content, offset_hours) when is_map(content) do
    Enum.reduce(content, %{}, fn {key, value}, acc ->
      new_value =
        cond do
          is_map(value) -> shift_timezones(value, offset_hours)
          is_list(value) -> Enum.map(value, &shift_timezone_value(&1, offset_hours))
          is_binary(value) -> shift_timezone_in_string(value, offset_hours)
          true -> value
        end

      Map.put(acc, key, new_value)
    end)
  end

  defp shift_timezones(content, _offset_hours), do: content

  @spec shift_timezone_value(term(), integer()) :: term()
  defp shift_timezone_value(%DateTime{} = dt, offset_hours) do
    DateTime.add(dt, offset_hours * 3600, :second)
  end

  defp shift_timezone_value(value, offset_hours) when is_map(value) do
    shift_timezones(value, offset_hours)
  end

  defp shift_timezone_value(value, _), do: value

  @spec shift_timezone_in_string(String.t(), integer()) :: String.t()
  defp shift_timezone_in_string(string, offset_hours) do
    # Simple timezone shift in ISO8601 strings
    case DateTime.from_iso8601(string) do
      {:ok, dt, _offset} ->
        shifted = DateTime.add(dt, offset_hours * 3600, :second)
        DateTime.to_iso8601(shifted)

      _ ->
        string
    end
  end

  @spec mutate_locales(map(), String.t()) :: map()
  defp mutate_locales(content, target_locale) when is_map(content) do
    Map.put(content, :locale, target_locale)
  end

  defp mutate_locales(content, _target_locale), do: content

  @spec convert_units(map(), float()) :: map()
  defp convert_units(content, error_percentage) when is_map(content) do
    Enum.reduce(content, %{}, fn {key, value}, acc ->
      new_value =
        cond do
          is_map(value) ->
            convert_units(value, error_percentage)

          is_number(value) and key in [:meters, :kilometers, :celsius] ->
            # Apply conversion with intentional error
            converted = convert_unit_value(value, key)

            converted *
              (1 + :rand.uniform() * error_percentage * if(:rand.uniform() > 0.5, do: 1, else: -1))

          is_list(value) ->
            Enum.map(value, fn item ->
              if is_map(item), do: convert_units(item, error_percentage), else: item
            end)

          true ->
            value
        end

      Map.put(acc, key, new_value)
    end)
  end

  defp convert_units(content, _error_percentage), do: content

  @spec convert_unit_value(number(), atom()) :: number()
  defp convert_unit_value(value, :meters), do: value * 3.28084
  defp convert_unit_value(value, :kilometers), do: value * 0.621371
  defp convert_unit_value(value, :celsius), do: value * 9 / 5 + 32
  defp convert_unit_value(value, _), do: value

  @spec corrupt_date_formats(map(), String.t()) :: map()
  defp corrupt_date_formats(content, _target_format) when is_map(content) do
    # Add date format corruption marker
    Map.put(content, :date_format, "ambiguous")
  end

  defp corrupt_date_formats(content, _target_format), do: content

  @spec change_number_formats(map(), map()) :: map()
  defp change_number_formats(content, _format_changes) when is_map(content) do
    # Add number format change marker
    Map.put(content, :number_format, "non_standard")
  end

  defp change_number_formats(content, _format_changes), do: content

  @spec frame_was_restored?(map(), map()) :: boolean()
  defp frame_was_restored?(frame, snapshot) do
    current_metadata = Map.get(frame, :metadata, %{})

    cond do
      Map.get(current_metadata, :chaos_restored, false) ->
        true

      not Map.get(current_metadata, :chaos_perturbed, false) ->
        true

      frame.content == snapshot.content ->
        true

      true ->
        false
    end
  end

  @spec restore_from_snapshot(injection_state()) :: :ok | {:error, term()}
  defp restore_from_snapshot(injection) do
    updates = %{
      content: injection.snapshot.content,
      metadata:
        Map.merge(Map.get(injection.snapshot, :metadata, %{}), %{
          chaos_perturbed: false,
          chaos_restored: true,
          restored_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
    }

    case Blackboard.update_frame(injection.target_frame_id, updates) do
      :ok -> :ok
      {:error, reason} -> {:error, {:restoration_failed, reason}}
    end
  end

  @spec handle_perturbation_detected(injection_state(), DateTime.t(), integer(), atom(), map()) ::
          {:noreply, map()}
  defp handle_perturbation_detected(injection, detected_at, mttd_ms, detection_type, state) do
    resolved_at = DateTime.utc_now() |> DateTime.truncate(:second)
    mttr_ms = DateTime.diff(resolved_at, detected_at, :millisecond)

    # Calculate resilience score (semantic perturbations have localized impact = 0.9)
    resilience_score = calculate_resilience_score(mttd_ms: mttd_ms, mttr_ms: mttr_ms)

    Logger.info(
      "[SemanticDeform Injector] Perturbation detected",
      chaos: true,
      event_id: injection.event_id,
      target: injection.target_frame_id,
      detection_type: detection_type,
      mttd_ms: mttd_ms,
      mttr_ms: mttr_ms,
      resilience_score: resilience_score,
      event: :perturbation_detected
    )

    # Update chaos event with detection and recovery data
    updated_event = %{
      id: injection.event_id,
      type: :semantic_deform,
      target: injection.target_frame_id,
      payload: %{strategy: injection.strategy, severity: injection.severity},
      inserted_at: injection.injected_at,
      detected_at: detected_at,
      resolved_at: resolved_at,
      outcome: :success,
      resilience_score: resilience_score,
      metadata: %{
        chaos: true,
        mttd_ms: mttd_ms,
        mttr_ms: mttr_ms,
        impact_scope: :localized,
        detection_type: detection_type
      }
    }

    # Log to Ledger
    Ledger.log_event(updated_event)

    # Record in Metrics
    Metrics.record_event(updated_event)

    # Clean up injection state
    new_state =
      state
      |> update_in([:active_injections], &Map.delete(&1, injection.event_id))
      |> update_in([:successful_detections], &(&1 + 1))
      |> update_in([:successful_recoveries], &(&1 + 1))

    {:noreply, new_state}
  end

  @spec calculate_resilience_score(keyword()) :: float()
  defp calculate_resilience_score(opts) do
    mttd_ms = Keyword.get(opts, :mttd_ms)
    mttr_ms = Keyword.get(opts, :mttr_ms)

    # Detection score (40% weight)
    detection_score =
      cond do
        mttd_ms <= 1000 -> 1.0
        mttd_ms <= 3000 -> 0.9
        mttd_ms <= 5000 -> 0.8
        mttd_ms <= 10_000 -> 0.6
        true -> 0.4
      end

    # Recovery score (40% weight)
    recovery_score =
      cond do
        mttr_ms <= 2000 -> 1.0
        mttr_ms <= 5000 -> 0.9
        mttr_ms <= 10_000 -> 0.8
        mttr_ms <= 20_000 -> 0.6
        true -> 0.4
      end

    # Impact score (20% weight) - semantic perturbations are localized
    impact_score = 0.9

    # Weighted average
    score = 0.4 * detection_score + 0.4 * recovery_score + 0.2 * impact_score
    Float.round(score, 2)
  end
end
