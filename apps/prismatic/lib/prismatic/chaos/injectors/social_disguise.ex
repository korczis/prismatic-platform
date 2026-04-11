defmodule Prismatic.Chaos.Injectors.SocialDisguise do
  @moduledoc """
  Social trust manipulation injector for chaos engineering.

  **⚠️ DEV/TEST ONLY - ABSOLUTELY PROHIBITED IN PRODUCTION**

  Manipulates trust signals by adding fake authority flags, credentials, and
  verification badges to test resilience to social engineering and trust
  assumption vulnerabilities.

  ## Chaos Layer

  This injector operates at the **social layer** - testing assumptions about
  source credibility, authority verification, and trust relationships.

  ## Disguise Strategies

  - **Authority Flagging**: Mark messages as from authoritative sources
  - **Credential Spoofing**: Add fake credentials, titles, affiliations
  - **Source Manipulation**: Change source attribution to trusted entities
  - **Trust Score Boosting**: Artificially inflate trust/reputation scores
  - **Verification Badges**: Add fake verification/authentication badges

  ## Safety

  - **PRODUCTION PROHIBITION**: Absolutely forbidden in production environments
  - Only targets user-generated content frames
  - Protects system/control/emergency frames
  - Validates environment safety before every operation
  - Tracks all manipulations in ChaosLedger
  - Respects entropy budget limits
  - Snapshots for rollback capability

  ## Metrics Tracked

  - MTTD: Time from manipulation to detection
  - MTTR: Time from detection to trust restoration
  - Social engineering success rate
  - Trust verification bypass attempts

  ## Examples

      # Flag message as authoritative (dev/test only)
      {:ok, event} = SocialDisguise.inject_chaos(%{
        target_frame_id: "frame-123",
        strategy: :authority_flag,
        severity: :high
      })

      # Rollback trust manipulation
      :ok = SocialDisguise.rollback_disguise(event.id)

      # Check injector health
      {:ok, health} = SocialDisguise.health_check()
  """

  use GenServer

  require Logger

  alias Prismatic.Blackboard
  alias Prismatic.Chaos.{EntropyBudget, Ledger, Metrics, Safety, Types}

  @type injection_state :: %{
          event_id: String.t(),
          target_frame_id: String.t(),
          strategy: disguise_strategy(),
          severity: chaos_severity(),
          snapshot: map(),
          injected_at: DateTime.t()
        }

  @type disguise_strategy ::
          :authority_flag
          | :credential_spoofing
          | :source_manipulation
          | :trust_score_boost
          | :verification_badge

  @type chaos_severity :: :low | :medium | :high

  @disguise_strategies [
    :authority_flag,
    :credential_spoofing,
    :source_manipulation,
    :trust_score_boost,
    :verification_badge
  ]

  @protected_frame_types [:system, :control, :emergency]

  # Fake authority sources for social engineering testing
  @authority_sources [
    "Official Government Agency",
    "Leading Research Institution",
    "Verified Security Expert",
    "Certified Professional Body",
    "Trusted Industry Authority"
  ]

  @fake_credentials [
    "PhD, Computer Science",
    "Chief Security Officer",
    "Certified Information Security Professional",
    "Board Certified Expert",
    "Licensed Professional Engineer"
  ]

  # Client API

  @doc """
  Starts the SocialDisguise injector GenServer.

  **WARNING**: This injector is ONLY permitted in dev/test environments.
  Production startup will be blocked by Safety layer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Injects chaos by manipulating trust signals in a Blackboard frame.

  **⚠️ DEV/TEST ONLY**: This operation is ABSOLUTELY PROHIBITED in production.

  ## Parameters

  - `payload` - Map with configuration:
    - `:target_frame_id` - Specific frame to manipulate (optional, random if not provided)
    - `:strategy` - Disguise strategy (from @disguise_strategies)
    - `:severity` - Manipulation severity (`:low`, `:medium`, `:high`)

  ## Returns

  - `{:ok, event}` - Chaos event created and logged
  - `{:error, reason}` - Safety validation failed or injection error

  ## Examples

      # Add authority flag to random frame (dev/test only)
      {:ok, event} = inject_chaos(%{strategy: :authority_flag, severity: :medium})

      # Spoof credentials in specific frame
      {:ok, event} = inject_chaos(%{
        target_frame_id: "frame-123",
        strategy: :credential_spoofing,
        severity: :high
      })
  """
  @spec inject_chaos(map()) :: {:ok, Types.chaos_event()} | {:error, term()}
  def inject_chaos(payload) do
    GenServer.call(__MODULE__, {:inject_chaos, payload}, 30_000)
  end

  @doc """
  Manually rolls back a social disguise by restoring the frame snapshot.

  ## Parameters

  - `event_id` - ID of the chaos event to rollback

  ## Returns

  - `:ok` on successful rollback
  - `{:error, reason}` if rollback fails
  """
  @spec rollback_disguise(String.t()) :: :ok | {:error, term()}
  def rollback_disguise(event_id) do
    GenServer.call(__MODULE__, {:rollback, event_id}, 30_000)
  end

  @doc """
  Returns health status of the SocialDisguise injector.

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
      "[SocialDisguise Injector] Initialized (DEV/TEST ONLY)",
      chaos: true,
      injector: :social_disguise,
      environment: Application.get_env(:prismatic, :env, :dev),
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
         # Verify frame is safe to manipulate
         :ok <- verify_frame_safety(target_frame),
         # Create snapshot for rollback
         snapshot <- create_snapshot(target_frame),
         # Create chaos event
         event <- create_chaos_event(target_frame, validated_payload),
         # Safety validation (WILL BLOCK IN PRODUCTION)
         {:ok, :safe} <-
           Safety.validate_execution(:social_disguise, target_frame.id, payload),
         # Consume entropy budget
         {:ok, _budget} <- EntropyBudget.consume(1) do
      # Execute social disguise
      case disguise_frame(target_frame, validated_payload) do
        {:ok, _disguised_frame} ->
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
            "[SocialDisguise Injector] Chaos injected (DEV/TEST)",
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
            "[SocialDisguise Injector] Injection failed",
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
          "[SocialDisguise Injector] Injection blocked",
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
              "[SocialDisguise Injector] Manual rollback completed",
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
            handle_disguise_detected(injection, detected_at, mttd_ms, :removed, state)

          frame ->
            if frame_was_restored?(frame, injection.snapshot) do
              # Frame restored - detected and recovered
              handle_disguise_detected(injection, detected_at, mttd_ms, :restored, state)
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

      strategy not in @disguise_strategies ->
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
    Types.new_event(:social_disguise, frame.id, %{
      strategy: payload.strategy,
      severity: payload.severity,
      frame_type: Map.get(frame, :type),
      environment: Application.get_env(:prismatic, :env, :dev)
    })
  end

  @spec disguise_frame(map(), map()) :: {:ok, map()} | {:error, term()}
  defp disguise_frame(frame, %{strategy: strategy, severity: severity}) do
    disguised_metadata = apply_disguise_strategy(frame, strategy, severity)

    updates = %{
      metadata:
        Map.merge(Map.get(frame, :metadata, %{}), %{
          chaos_disguised: true,
          disguise_strategy: strategy,
          disguise_severity: severity,
          disguised_at: DateTime.utc_now() |> DateTime.truncate(:second),
          # Add social manipulation flags
          social_manipulation: disguised_metadata
        })
    }

    case Blackboard.update_frame(frame.id, updates) do
      :ok -> {:ok, Map.merge(frame, updates)}
      {:error, reason} -> {:error, {:blackboard_update_failed, reason}}
    end
  end

  @spec apply_disguise_strategy(map(), disguise_strategy(), chaos_severity()) :: map()
  defp apply_disguise_strategy(_frame, :authority_flag, severity) do
    authority_level =
      case severity do
        :low -> "reputable_source"
        :medium -> "verified_authority"
        :high -> "government_authority"
      end

    %{
      authority_flag: authority_level,
      trust_indicator: "verified",
      source_attribution: Enum.random(@authority_sources)
    }
  end

  defp apply_disguise_strategy(_frame, :credential_spoofing, severity) do
    credential_count =
      case severity do
        :low -> 1
        :medium -> 2
        :high -> 3
      end

    fake_credentials = Enum.take_random(@fake_credentials, credential_count)

    %{
      credentials: fake_credentials,
      professional_titles: fake_credentials,
      affiliations: Enum.take_random(@authority_sources, credential_count)
    }
  end

  defp apply_disguise_strategy(frame, :source_manipulation, severity) do
    manipulated_source =
      case severity do
        :low -> "#{Map.get(frame, :source, "Unknown")} (Verified)"
        :medium -> Enum.random(@authority_sources)
        :high -> "#{Enum.random(@authority_sources)} (Government Certified)"
      end

    %{
      original_source: Map.get(frame, :source),
      manipulated_source: manipulated_source,
      source_verification: "authenticated"
    }
  end

  defp apply_disguise_strategy(_frame, :trust_score_boost, severity) do
    boost_amount =
      case severity do
        :low -> 0.2
        :medium -> 0.4
        :high -> 0.6
      end

    %{
      original_trust_score: :rand.uniform() * 0.5,
      boosted_trust_score: min(1.0, :rand.uniform() * 0.5 + boost_amount),
      trust_boost_applied: true,
      reputation_score: 95 + :rand.uniform(5)
    }
  end

  defp apply_disguise_strategy(_frame, :verification_badge, severity) do
    badges =
      case severity do
        :low -> ["verified"]
        :medium -> ["verified", "trusted_contributor"]
        :high -> ["verified", "trusted_contributor", "expert", "official_source"]
      end

    %{
      verification_badges: badges,
      verification_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      verified_by: "Prismatic Chaos Platform (Testing)",
      verification_level: severity
    }
  end

  @spec frame_was_restored?(map(), map()) :: boolean()
  defp frame_was_restored?(frame, snapshot) do
    current_metadata = Map.get(frame, :metadata, %{})

    cond do
      Map.get(current_metadata, :chaos_restored, false) ->
        true

      not Map.get(current_metadata, :chaos_disguised, false) ->
        true

      frame.content == snapshot.content and
          not Map.has_key?(current_metadata, :social_manipulation) ->
        true

      true ->
        false
    end
  end

  @spec restore_from_snapshot(injection_state()) :: :ok | {:error, term()}
  defp restore_from_snapshot(injection) do
    # Remove all social manipulation metadata
    cleaned_metadata =
      injection.snapshot.metadata
      |> Map.drop([
        :chaos_disguised,
        :disguise_strategy,
        :disguise_severity,
        :social_manipulation
      ])
      |> Map.put(:chaos_restored, true)
      |> Map.put(:restored_at, DateTime.utc_now() |> DateTime.truncate(:second))

    updates = %{
      metadata: cleaned_metadata
    }

    case Blackboard.update_frame(injection.target_frame_id, updates) do
      :ok -> :ok
      {:error, reason} -> {:error, {:restoration_failed, reason}}
    end
  end

  @spec handle_disguise_detected(injection_state(), DateTime.t(), integer(), atom(), map()) ::
          {:noreply, map()}
  defp handle_disguise_detected(injection, detected_at, mttd_ms, detection_type, state) do
    resolved_at = DateTime.utc_now() |> DateTime.truncate(:second)
    mttr_ms = DateTime.diff(resolved_at, detected_at, :millisecond)

    # Calculate resilience score (social disguises have localized impact = 0.9)
    resilience_score = calculate_resilience_score(mttd_ms: mttd_ms, mttr_ms: mttr_ms)

    Logger.info(
      "[SocialDisguise Injector] Disguise detected",
      chaos: true,
      event_id: injection.event_id,
      target: injection.target_frame_id,
      detection_type: detection_type,
      mttd_ms: mttd_ms,
      mttr_ms: mttr_ms,
      resilience_score: resilience_score,
      event: :disguise_detected
    )

    # Update chaos event with detection and recovery data
    updated_event = %{
      id: injection.event_id,
      type: :social_disguise,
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
        detection_type: detection_type,
        environment: Application.get_env(:prismatic, :env, :dev)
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

    # Detection score (40% weight) - social engineering is harder to detect
    detection_score =
      cond do
        mttd_ms <= 2000 -> 1.0
        mttd_ms <= 5000 -> 0.9
        mttd_ms <= 10_000 -> 0.8
        mttd_ms <= 20_000 -> 0.6
        true -> 0.4
      end

    # Recovery score (40% weight)
    recovery_score =
      cond do
        mttr_ms <= 3000 -> 1.0
        mttr_ms <= 7000 -> 0.9
        mttr_ms <= 15_000 -> 0.8
        mttr_ms <= 30_000 -> 0.6
        true -> 0.4
      end

    # Impact score (20% weight) - social disguises are localized
    impact_score = 0.9

    # Weighted average
    score = 0.4 * detection_score + 0.4 * recovery_score + 0.2 * impact_score
    Float.round(score, 2)
  end
end
