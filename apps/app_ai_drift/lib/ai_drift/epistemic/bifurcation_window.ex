defmodule AppAiDrift.Epistemic.BifurcationWindow do
  @moduledoc """
  Ecto schema for tracking epistemic bifurcation windows.

  A bifurcation window represents a period where the epistemic state
  diverges into multiple possible paths, requiring careful monitoring
  and potential intervention.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime_usec]

  @bifurcation_types ~w(divergent oscillating chaotic unstable)
  @resolution_types ~w(convergence timeout intervention forced)
  @statuses ~w(open closed intervened)

  schema "ai_drift_bifurcation_windows" do
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:window_id, :string)

    # Window boundaries
    field(:start_state_id, :string)
    field(:end_state_id, :string)
    field(:started_at, :utc_datetime_usec)
    field(:ended_at, :utc_datetime_usec)
    field(:duration_ms, :integer)

    # Bifurcation characteristics
    field(:bifurcation_type, :string)
    field(:branch_count, :integer, default: 2)
    field(:max_divergence, :float)
    field(:oscillation_frequency, :float)

    # Resolution
    field(:resolution_type, :string)
    field(:resolved_to_state_id, :string)
    field(:resolution_confidence, :float)

    # Impact metrics
    field(:decisions_affected, :integer, default: 0)
    field(:risk_accumulation, :float, default: 0.0)
    field(:stability_impact, :float)

    # Status
    field(:status, :string, default: "open")
    field(:requires_intervention, :boolean, default: false)
    field(:intervention_notes, :string)

    timestamps()
  end

  @required_fields ~w(system_id tenant_id window_id start_state_id started_at
                      bifurcation_type branch_count max_divergence status)a

  @optional_fields ~w(end_state_id ended_at duration_ms oscillation_frequency
                      resolution_type resolved_to_state_id resolution_confidence
                      decisions_affected risk_accumulation stability_impact
                      requires_intervention intervention_notes)a

  @doc """
  Creates a changeset for a bifurcation window.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(window, attrs) do
    window
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:bifurcation_type, @bifurcation_types)
    |> validate_inclusion(:resolution_type, @resolution_types)
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:branch_count, greater_than: 1)
    |> validate_number(:max_divergence, greater_than: 0.0)
    |> validate_number(:oscillation_frequency, greater_than: 0.0, allow_nil: true)
    |> validate_number(:resolution_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_number(:risk_accumulation, greater_than_or_equal_to: 0.0)
    |> validate_number(:stability_impact,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0,
      allow_nil: true
    )
    |> validate_window_closure()
    |> calculate_duration()
  end

  defp validate_window_closure(changeset) do
    status = get_field(changeset, :status)
    end_state_id = get_field(changeset, :end_state_id)
    ended_at = get_field(changeset, :ended_at)
    resolution_type = get_field(changeset, :resolution_type)

    cond do
      status in ~w(closed intervened) and is_nil(end_state_id) ->
        add_error(changeset, :end_state_id, "must be present when window is closed")

      status in ~w(closed intervened) and is_nil(ended_at) ->
        add_error(changeset, :ended_at, "must be present when window is closed")

      status in ~w(closed intervened) and is_nil(resolution_type) ->
        add_error(changeset, :resolution_type, "must be present when window is closed")

      status == "open" and not is_nil(ended_at) ->
        add_error(changeset, :ended_at, "must be nil when window is open")

      true ->
        changeset
    end
  end

  defp calculate_duration(changeset) do
    started_at = get_field(changeset, :started_at)
    ended_at = get_field(changeset, :ended_at)

    if started_at && ended_at do
      duration_ms = DateTime.diff(ended_at, started_at, :millisecond)
      put_change(changeset, :duration_ms, duration_ms)
    else
      changeset
    end
  end

  @doc """
  Determines if a bifurcation window is critical and requires immediate attention.
  """
  @spec critical?(t()) :: boolean()
  def critical?(%__MODULE__{} = window) do
    window.requires_intervention or
      window.bifurcation_type in ~w(chaotic unstable) or
      window.max_divergence > 0.8 or
      window.risk_accumulation > 0.7 or
      (window.branch_count > 3 and window.status == "open")
  end

  @doc """
  Calculates the severity score of a bifurcation window.
  """
  @spec severity_score(t()) :: float()
  def severity_score(%__MODULE__{} = window) do
    base_score =
      case window.bifurcation_type do
        "divergent" -> 0.4
        "oscillating" -> 0.5
        "unstable" -> 0.7
        "chaotic" -> 0.9
        _ -> 0.3
      end

    # Adjust for branch count (more branches = higher severity)
    branch_factor = :math.log(window.branch_count) / :math.log(10)

    # Adjust for divergence
    divergence_factor = window.max_divergence

    # Adjust for risk accumulation
    risk_factor = window.risk_accumulation

    # Calculate weighted severity
    weights = %{
      base: 0.3,
      branches: 0.2,
      divergence: 0.25,
      risk: 0.25
    }

    severity =
      weights.base * base_score +
        weights.branches * min(branch_factor, 1.0) +
        weights.divergence * divergence_factor +
        weights.risk * risk_factor

    # Cap at 1.0
    min(severity, 1.0)
  end

  @doc """
  Determines if a window should auto-close based on timeout.
  Default timeout is 1 hour for non-critical windows.

  DETERMINISM: Requires explicit `current_time` for deterministic replay.
  """
  @spec should_timeout?(t(), integer(), DateTime.t() | nil) :: boolean()
  def should_timeout?(
        %__MODULE__{status: "open"} = window,
        timeout_ms \\ 3_600_000,
        current_time \\ nil
      ) do
    if window.started_at && not critical?(window) && current_time do
      elapsed = DateTime.diff(current_time, window.started_at, :millisecond)
      elapsed > timeout_ms
    else
      false
    end
  end
end
