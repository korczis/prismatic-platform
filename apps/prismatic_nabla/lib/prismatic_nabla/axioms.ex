defmodule PrismaticNabla.Axioms do
  @moduledoc """
  # Level 0: The 5 Non-Negotiable Operating Axioms

  These axioms MUST be maintained even if the user resists.

  ## The Axioms

  1. **Signal Plurality**: No single signal is meaningful
  2. **Contradiction Evidence**: Contradiction is evidence
  3. **Absence Informative**: Absence of evidence is informative
  4. **Time Decay**: Time decay applies to all beliefs
  5. **Unknown Valid**: "Unknown" is a valid and often correct state

  ## Enforcement

  All axioms are enforced on every hypothesis generation and evaluation.
  Violations are reported with specific axiom ID and reason.
  """

  @axioms [
    {:signal_plurality, "No single signal is meaningful"},
    {:contradiction_evidence, "Contradiction is evidence"},
    {:absence_informative, "Absence of evidence is informative"},
    {:time_decay, "Time decay applies to all beliefs"},
    {:unknown_valid, "Unknown is a valid and often correct state"}
  ]

  @type axiom ::
          :signal_plurality
          | :contradiction_evidence
          | :absence_informative
          | :time_decay
          | :unknown_valid

  @type axiom_result :: :compliant | {:violation, axiom(), String.t()}

  @doc """
  Returns all axioms with their descriptions.
  """
  @spec all() :: [{axiom(), String.t()}]
  def all, do: @axioms

  @doc """
  Returns a specific axiom's description.
  """
  @spec get(axiom()) :: String.t() | nil
  def get(axiom_id) do
    @axioms
    |> Enum.find(fn {id, _desc} -> id == axiom_id end)
    |> case do
      {_id, desc} -> desc
      nil -> nil
    end
  end

  @doc """
  Enforces all axioms on the given context.
  Returns `:ok` if all pass, or `{:violation, axiom, reason}` on first failure.
  """
  @spec enforce_all(map() | struct()) :: :ok | {:violation, axiom(), String.t()}
  def enforce_all(context) do
    @axioms
    |> Enum.reduce_while(:ok, fn {axiom_id, _desc}, :ok ->
      case check_axiom(axiom_id, context) do
        :compliant -> {:cont, :ok}
        {:violation, reason} -> {:halt, {:violation, axiom_id, reason}}
      end
    end)
  end

  @doc """
  Checks a specific axiom against data.
  """
  @spec check_axiom(axiom(), term()) :: :compliant | {:violation, String.t()}
  def check_axiom(:signal_plurality, context) do
    signals = extract_signals(context)

    if length(signals) >= 2 do
      :compliant
    else
      {:violation, "Only #{length(signals)} signal(s) present. Minimum 2 required for meaningful analysis."}
    end
  end

  def check_axiom(:contradiction_evidence, context) do
    # Contradictions must be preserved, not hidden
    if contradictions_preserved?(context) do
      :compliant
    else
      {:violation, "Contradictions must be preserved as evidence, not hidden or resolved by averaging."}
    end
  end

  def check_axiom(:absence_informative, context) do
    # Absence must be tracked and considered
    if absence_tracked?(context) do
      :compliant
    else
      {:violation, "Absence of expected signals must be tracked and considered informative."}
    end
  end

  def check_axiom(:time_decay, context) do
    # All beliefs must have timestamps for decay calculation
    if timestamps_present?(context) do
      :compliant
    else
      {:violation, "All signals and beliefs must have timestamps for time decay calculation."}
    end
  end

  def check_axiom(:unknown_valid, context) do
    # Unknown state must be allowed
    if unknown_state_allowed?(context) do
      :compliant
    else
      {:violation, "Unknown must be allowed as a valid epistemic state. Do not force conclusions."}
    end
  end

  # Private helpers

  defp extract_signals(context) when is_map(context) do
    Map.get(context, :signals, Map.get(context, :supporting_signals, []))
  end

  defp extract_signals(%{signals: signals}), do: signals
  defp extract_signals(%{supporting_signals: signals}), do: signals
  defp extract_signals(_), do: []

  defp contradictions_preserved?(context) when is_map(context) do
    _contradictions = Map.get(context, :contradictions, [])
    resolution_method = Map.get(context, :contradiction_resolution, :preserve)

    # Must preserve contradictions, not average them
    resolution_method != :average and resolution_method != :hide
  end

  defp contradictions_preserved?(_), do: true

  defp absence_tracked?(context) when is_map(context) do
    # Check if absence tracking is enabled
    Map.get(context, :track_absence, true)
  end

  defp absence_tracked?(_), do: true

  defp timestamps_present?(context) when is_map(context) do
    signals = extract_signals(context)

    Enum.all?(signals, fn signal ->
      Map.has_key?(signal, :timestamp) or Map.has_key?(signal, :created_at)
    end)
  end

  defp timestamps_present?(_), do: true

  defp unknown_state_allowed?(context) when is_map(context) do
    # Check if unknown state is not explicitly forbidden
    !Map.get(context, :force_conclusion, false)
  end

  defp unknown_state_allowed?(_), do: true
end
