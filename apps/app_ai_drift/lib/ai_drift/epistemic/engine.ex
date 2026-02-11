defmodule AppAiDrift.Epistemic.Engine do
  @moduledoc """
  Main interface for the Epistemic Engine.

  Provides high-level functions for epistemic state management,
  bifurcation detection, and integration with the AI Drift platform.
  """

  alias AppAiDrift.Repo
  alias AppAiDrift.Epistemic.{State, BifurcationWindow, Evidence, PersistenceWindow}
  import Ecto.Query

  require Logger

  # State type thresholds
  @critical_confidence 0.3
  @critical_uncertainty 0.8
  @bifurcation_divergence 0.5
  @stability_threshold 0.7

  @doc """
  Processes an AI Drift event and updates epistemic state.
  """
  @spec process_event(map()) :: {:ok, State.t()} | {:error, term()}
  def process_event(%{tenant_id: tenant_id, system_id: system_id, event_time: event_time} = event) do
    bucket_start = calculate_bucket_start(event_time)
    bucket_size_sec = Map.get(event, :bucket_size_sec, 60)
    engine_version = Map.get(event, :engine_version, "1.0.0")
    ruleset_hash = Map.get(event, :ruleset_hash, "default")

    compute_new_epistemic_state(
      tenant_id,
      system_id,
      bucket_start,
      bucket_size_sec,
      engine_version,
      ruleset_hash,
      event
    )
  end

  @doc """
  Detects if system is entering a bifurcation state.
  """
  @spec detect_bifurcation(State.t(), State.t(), DateTime.t(), integer()) ::
          {:ok, BifurcationWindow.t() | nil} | {:error, term()}
  def detect_bifurcation(
        %State{} = previous_state,
        %State{} = current_state,
        bucket_start,
        _bucket_size_sec
      ) do
    divergence = State.distance(previous_state, current_state)

    cond do
      # Check if we're entering bifurcation
      divergence > @bifurcation_divergence and current_state.contradiction_count > 0 ->
        open_bifurcation_window(current_state, divergence, bucket_start)

      # Check if existing bifurcation should be closed
      active_window = get_active_bifurcation(current_state.tenant_id, current_state.system_id) ->
        maybe_close_bifurcation(active_window, current_state, bucket_start)

      true ->
        {:ok, nil}
    end
  end

  @doc """
  Retrieves current epistemic health status for a system.
  """
  @spec get_health(String.t(), String.t()) :: map()
  def get_health(tenant_id, system_id) do
    current_state = get_current_state(tenant_id, system_id)
    active_bifurcations = get_active_bifurcations(tenant_id, system_id)
    recent_evidence = get_recent_evidence(tenant_id, system_id, 100)

    %{
      current_state: summarize_state(current_state),
      stability_score: if(current_state, do: State.stability_score(current_state), else: 0.0),
      active_bifurcations: length(active_bifurcations),
      critical_bifurcations: Enum.count(active_bifurcations, &BifurcationWindow.critical?/1),
      evidence_health: analyze_evidence_health(recent_evidence),
      requires_intervention: requires_intervention?(current_state, active_bifurcations),
      recommendations: generate_recommendations(current_state, active_bifurcations)
    }
  end

  @doc """
  Forces resolution of an active bifurcation window.
  """
  @spec resolve_bifurcation(String.t(), String.t(), String.t(), map()) ::
          {:ok, BifurcationWindow.t()} | {:error, term()}
  def resolve_bifurcation(tenant_id, system_id, window_id, resolution_params) do
    with {:ok, window} <- get_bifurcation_window(tenant_id, system_id, window_id),
         :ok <- validate_resolution(window, resolution_params),
         {:ok, resolved_window} <- close_bifurcation_window(window, resolution_params) do
      Logger.info("Bifurcation window #{window_id} resolved for #{system_id}")
      {:ok, resolved_window}
    end
  end

  # Private functions

  defp calculate_bucket_start(event_time) do
    event_timestamp = DateTime.to_unix(event_time)
    bucket_timestamp = div(event_timestamp, 60) * 60
    DateTime.from_unix!(bucket_timestamp)
  end

  defp compute_new_epistemic_state(
         tenant_id,
         system_id,
         bucket_start,
         bucket_size_sec,
         engine_version,
         ruleset_hash,
         event
       ) do
    Repo.transaction(fn ->
      with {:ok, current_state} <-
             get_or_create_current_state(
               tenant_id,
               system_id,
               bucket_start,
               bucket_size_sec,
               engine_version,
               ruleset_hash
             ),
           {:ok, evidence} <- extract_evidence(event, current_state.id),
           {:ok, new_state} <-
             calculate_new_state(current_state, evidence, event, bucket_start, bucket_size_sec),
           {:ok, saved_state} <- save_state(new_state),
           :ok <- check_bifurcation(current_state, saved_state, bucket_start, bucket_size_sec),
           :ok <- update_persistence_windows(saved_state, event) do
        saved_state
      else
        {:error, reason} -> Repo.rollback(reason)
        error -> Repo.rollback(error)
      end
    end)
  end

  defp get_or_create_current_state(
         tenant_id,
         system_id,
         bucket_start,
         bucket_size_sec,
         engine_version,
         ruleset_hash
       ) do
    case Repo.get_by(State,
           tenant_id: tenant_id,
           system_id: system_id,
           bucket_start: bucket_start,
           bucket_size_sec: bucket_size_sec,
           engine_version: engine_version,
           ruleset_hash: ruleset_hash
         ) do
      nil ->
        create_initial_state(
          tenant_id,
          system_id,
          bucket_start,
          bucket_size_sec,
          engine_version,
          ruleset_hash
        )

      state ->
        {:ok, state}
    end
  end

  defp get_current_state(tenant_id, system_id) do
    State
    |> where([s], s.tenant_id == ^tenant_id and s.system_id == ^system_id)
    |> order_by([s], desc: s.observed_at)
    |> limit(1)
    |> Repo.one()
  end

  defp create_initial_state(
         tenant_id,
         system_id,
         bucket_start,
         bucket_size_sec,
         engine_version,
         ruleset_hash
       ) do
    attrs = %{
      tenant_id: tenant_id,
      system_id: system_id,
      state_id: generate_state_id(),
      state_type: "nominal",
      confidence: 1.0,
      uncertainty: 0.0,
      entropy: 0.0,
      coherence: 1.0,
      # Neutral initial state
      state_vector: List.duplicate(0.5, 128),
      state_dimensions: 128,
      evidence_count: 1,
      contradiction_count: 0,
      signal_strength: 1.0,
      bucket_start: bucket_start,
      bucket_size_sec: bucket_size_sec,
      engine_version: engine_version,
      ruleset_hash: ruleset_hash,
      observed_at: bucket_start,
      last_event_at: bucket_start
    }

    %State{}
    |> State.changeset(attrs)
    |> Repo.insert()
  end

  defp extract_evidence(event, state_id) do
    evidence_items =
      [
        # Extract metric evidence
        if event.confidence do
          %{
            state_id: state_id,
            system_id: event.system_id,
            tenant_id: event.tenant_id,
            evidence_type: "metric",
            evidence_source: "event_confidence",
            evidence_key: "confidence",
            evidence_value: %{"confidence" => event.confidence},
            confidence: 1.0,
            weight: 1.0,
            observed_at: event.timestamp
          }
        end,

        # Extract feature evidence
        if event.features do
          Enum.map(event.features, fn {key, value} ->
            %{
              state_id: state_id,
              system_id: event.system_id,
              tenant_id: event.tenant_id,
              evidence_type: "metric",
              evidence_source: "event_features",
              evidence_key: "feature_#{key}",
              evidence_value: %{key => value},
              confidence: 0.8,
              weight: 0.8,
              observed_at: event.timestamp
            }
          end)
        end
      ]
      |> List.flatten()
      |> Enum.reject(&is_nil/1)

    # Insert evidence
    {_count, _} = Repo.insert_all(Evidence, evidence_items)
    {:ok, evidence_items}
  end

  defp calculate_new_state(previous_state, evidence_items, event, bucket_start, bucket_size_sec) do
    # Aggregate evidence
    evidence_summary = Evidence.aggregate(evidence_items)

    # Calculate new epistemic values
    new_confidence = calculate_confidence(previous_state.confidence, evidence_summary, event)
    new_uncertainty = calculate_uncertainty(evidence_summary)
    new_entropy = calculate_entropy(previous_state.entropy, evidence_summary)
    new_coherence = calculate_coherence(evidence_summary)

    # Update state vector (simplified - in practice would use ML model)
    new_vector = update_state_vector(previous_state.state_vector, event)

    # Determine state type
    new_state_type = determine_state_type(new_confidence, new_uncertainty, new_coherence)

    attrs = %{
      tenant_id: previous_state.tenant_id,
      system_id: previous_state.system_id,
      state_id: generate_state_id(),
      previous_state_id: previous_state.state_id,
      state_type: new_state_type,
      confidence: new_confidence,
      uncertainty: new_uncertainty,
      entropy: new_entropy,
      coherence: new_coherence,
      state_vector: new_vector,
      state_dimensions: length(new_vector),
      evidence_count: evidence_summary.count,
      contradiction_count: evidence_summary.contradiction_count,
      signal_strength: evidence_summary.average_confidence,
      bucket_start: bucket_start,
      bucket_size_sec: bucket_size_sec,
      engine_version: previous_state.engine_version,
      ruleset_hash: previous_state.ruleset_hash,
      observed_at: bucket_start,
      transition_duration_ms:
        calculate_transition_duration(previous_state, bucket_start, bucket_size_sec),
      metadata: event.metadata,
      feature_snapshot: event.features
    }

    State.changeset(%State{}, attrs)
    |> Ecto.Changeset.apply_action(:validate)
  end

  defp calculate_confidence(prev_confidence, evidence_summary, event) do
    # Weighted average with decay
    decay_factor = 0.9
    event_weight = if event.confidence, do: 0.3, else: 0.1

    new_confidence =
      decay_factor * prev_confidence +
        event_weight * (event.confidence || prev_confidence) +
        (1 - decay_factor - event_weight) * evidence_summary.average_confidence

    # Clamp to [0, 1]
    max(0.0, min(1.0, new_confidence))
  end

  defp calculate_uncertainty(evidence_summary) do
    # Higher contradictions = higher uncertainty
    base_uncertainty = evidence_summary.contradiction_count / max(evidence_summary.count, 1)

    # Low evidence count also increases uncertainty
    evidence_penalty = if evidence_summary.count < 10, do: 0.2, else: 0.0

    max(0.0, min(1.0, base_uncertainty + evidence_penalty))
  end

  defp calculate_entropy(prev_entropy, evidence_summary) do
    # Entropy increases with contradictions and decreases with consistent evidence
    change_rate = 0.1
    direction = if evidence_summary.contradiction_count > 0, do: 1, else: -1

    new_entropy = prev_entropy + change_rate * direction
    # No upper bound on entropy
    max(0.0, new_entropy)
  end

  defp calculate_coherence(evidence_summary) do
    # Coherence is inverse of contradiction ratio
    if evidence_summary.count > 0 do
      1.0 - evidence_summary.contradiction_count / evidence_summary.count
    else
      # Neutral coherence when no evidence
      0.5
    end
  end

  defp update_state_vector(prev_vector, event) do
    # Simple momentum update (in practice, use proper ML model)
    momentum = 0.95
    learning_rate = 0.05

    # Generate perturbation from event
    perturbation =
      prev_vector
      |> Enum.with_index()
      |> Enum.map(fn {val, idx} ->
        # Use event features to perturb specific dimensions
        feature_impact =
          if event.features do
            feature_key = "dim_#{idx}"
            Map.get(event.features, feature_key, 0.0)
          else
            0.0
          end

        noise = (:rand.uniform() - 0.5) * 0.01
        val * momentum + learning_rate * (feature_impact + noise)
      end)

    # Normalize to unit sphere
    magnitude = :math.sqrt(Enum.reduce(perturbation, 0, fn x, acc -> acc + x * x end))

    if magnitude > 0 do
      Enum.map(perturbation, &(&1 / magnitude))
    else
      perturbation
    end
  end

  defp determine_state_type(confidence, uncertainty, coherence) do
    cond do
      confidence < @critical_confidence -> "critical"
      uncertainty > @critical_uncertainty -> "bifurcating"
      coherence < 0.3 -> "degraded"
      confidence > 0.8 and uncertainty < 0.2 -> "stable"
      confidence < 0.5 -> "recovering"
      true -> "nominal"
    end
  end

  defp calculate_transition_duration(previous_state, bucket_start, bucket_size_sec) do
    # Compute duration using bucket timestamps only, never wall-clock
    if previous_state.bucket_start do
      DateTime.diff(bucket_start, previous_state.bucket_start, :millisecond)
    else
      # For the first state in a sequence, use bucket size as duration
      bucket_size_sec * 1000
    end
  end

  defp save_state(changeset) do
    Repo.insert(changeset)
  end

  defp check_bifurcation(previous_state, current_state, bucket_start, bucket_size_sec) do
    case detect_bifurcation(previous_state, current_state, bucket_start, bucket_size_sec) do
      {:ok, _window} ->
        :ok

      {:error, reason} ->
        Logger.warning("Bifurcation detection failed: #{inspect(reason)}")
        :ok
    end
  end

  defp open_bifurcation_window(state, divergence, bucket_start) do
    attrs = %{
      tenant_id: state.tenant_id,
      system_id: state.system_id,
      window_id: "bif-#{generate_state_id()}",
      start_state_id: state.id,
      started_at: bucket_start,
      bifurcation_type: classify_bifurcation(state, divergence),
      # Initially assume binary bifurcation
      branch_count: 2,
      max_divergence: divergence,
      status: "open",
      requires_intervention: divergence > 0.8
    }

    %BifurcationWindow{}
    |> BifurcationWindow.changeset(attrs)
    |> Repo.insert()
  end

  defp classify_bifurcation(state, divergence) do
    cond do
      state.entropy > 5.0 -> "chaotic"
      state.coherence < 0.3 -> "unstable"
      divergence > 0.7 -> "divergent"
      true -> "oscillating"
    end
  end

  defp maybe_close_bifurcation(nil, _, _), do: {:ok, nil}

  defp maybe_close_bifurcation(window, current_state, bucket_start) do
    if current_state.stability_score > @stability_threshold do
      close_bifurcation_window(
        window,
        %{
          resolution_type: "convergence",
          resolved_to_state_id: current_state.state_id,
          resolution_confidence: current_state.confidence
        },
        bucket_start
      )
    else
      {:ok, window}
    end
  end

  defp close_bifurcation_window(window, resolution_params, ended_at \\ nil) do
    # Use provided ended_at or derive from window start + reasonable duration
    final_ended_at = ended_at || DateTime.add(window.started_at, 60, :second)

    attrs =
      Map.merge(resolution_params, %{
        end_state_id: resolution_params.resolved_to_state_id,
        ended_at: final_ended_at,
        status: "closed"
      })

    window
    |> BifurcationWindow.changeset(attrs)
    |> Repo.update()
  end

  defp get_active_bifurcation(tenant_id, system_id) do
    BifurcationWindow
    |> where([b], b.tenant_id == ^tenant_id and b.system_id == ^system_id)
    |> where([b], b.status == "open")
    |> order_by([b], desc: b.started_at)
    |> limit(1)
    |> Repo.one()
  end

  defp get_active_bifurcations(tenant_id, system_id) do
    BifurcationWindow
    |> where([b], b.tenant_id == ^tenant_id and b.system_id == ^system_id)
    |> where([b], b.status == "open")
    |> Repo.all()
  end

  defp get_bifurcation_window(tenant_id, system_id, window_id) do
    window =
      Repo.get_by(BifurcationWindow,
        tenant_id: tenant_id,
        system_id: system_id,
        window_id: window_id
      )

    if window, do: {:ok, window}, else: {:error, :not_found}
  end

  defp validate_resolution(_window, _params), do: :ok

  defp update_persistence_windows(state, _event) do
    # Update relevant persistence windows (simplified)
    metrics = ["confidence", "uncertainty", "entropy"]

    Enum.each(metrics, fn metric ->
      update_persistence_window(
        state.tenant_id,
        state.system_id,
        metric,
        Map.get(state, String.to_existing_atom(metric))
      )
    end)

    :ok
  end

  defp update_persistence_window(tenant_id, system_id, metric_key, value) do
    case get_or_create_persistence_window(tenant_id, system_id, metric_key) do
      {:ok, window} ->
        case PersistenceWindow.add_value(window, value) do
          {:state_change, updated_window, new_state} ->
            Repo.update(PersistenceWindow.changeset(updated_window, %{}))
            Logger.info("Persistence window #{metric_key} changed to #{new_state}")

          {:ok, updated_window} ->
            Repo.update(PersistenceWindow.changeset(updated_window, %{}))
        end

      _ ->
        :ok
    end
  end

  defp get_or_create_persistence_window(tenant_id, system_id, metric_key) do
    case Repo.get_by(PersistenceWindow,
           tenant_id: tenant_id,
           system_id: system_id,
           metric_key: metric_key
         ) do
      nil ->
        attrs = %{
          tenant_id: tenant_id,
          system_id: system_id,
          metric_key: metric_key,
          window_type: "smoothing",
          window_size_ms: 1000,
          minimum_samples: 10,
          activation_threshold: 0.5,
          current_state: "inactive"
        }

        %PersistenceWindow{}
        |> PersistenceWindow.changeset(attrs)
        |> Repo.insert()

      window ->
        {:ok, window}
    end
  end

  defp get_recent_evidence(tenant_id, system_id, limit) do
    Evidence
    |> where([e], e.tenant_id == ^tenant_id and e.system_id == ^system_id)
    |> order_by([e], desc: e.observed_at)
    |> limit(^limit)
    |> Repo.all()
  end

  defp summarize_state(nil), do: nil

  defp summarize_state(state) do
    %{
      state_id: state.state_id,
      state_type: state.state_type,
      confidence: state.confidence,
      uncertainty: state.uncertainty,
      entropy: state.entropy,
      coherence: state.coherence,
      critical: State.critical?(state),
      observed_at: state.observed_at
    }
  end

  defp analyze_evidence_health(evidence_list) do
    valid_count = Enum.count(evidence_list, &Evidence.valid?(&1, nil))
    total_weight = evidence_list |> Enum.map(&Evidence.effective_weight(&1, nil)) |> Enum.sum()

    %{
      total_evidence: length(evidence_list),
      valid_evidence: valid_count,
      validity_ratio:
        if(length(evidence_list) > 0, do: valid_count / length(evidence_list), else: 0),
      total_weight: total_weight,
      average_weight:
        if(length(evidence_list) > 0, do: total_weight / length(evidence_list), else: 0)
    }
  end

  defp requires_intervention?(state, bifurcations) do
    (state && State.critical?(state)) or
      Enum.any?(bifurcations, &BifurcationWindow.critical?/1)
  end

  defp generate_recommendations(state, bifurcations) do
    recommendations = []

    recommendations =
      if state && state.confidence < 0.5 do
        ["Investigate low confidence state" | recommendations]
      else
        recommendations
      end

    recommendations =
      if state && state.uncertainty > 0.7 do
        ["High uncertainty detected - consider additional monitoring" | recommendations]
      else
        recommendations
      end

    recommendations =
      if length(bifurcations) > 0 do
        ["#{length(bifurcations)} active bifurcation(s) require attention" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(bifurcations, & &1.requires_intervention) do
        ["CRITICAL: Manual intervention required for bifurcation" | recommendations]
      else
        recommendations
      end

    if length(recommendations) == 0 do
      ["System operating within normal parameters"]
    else
      recommendations
    end
  end

  defp generate_state_id do
    Ecto.UUID.generate()
  end
end
