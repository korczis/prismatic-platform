defmodule PrismaticBifurcation.Nabla.AxiomEnforcement do
  @moduledoc """
  NABLA 7 Axioms Enforcement for Bifurcation Operations.

  Every bifurcation detection and decision must satisfy all 7 axioms.
  Axiom violations trigger automatic VETO through the VetoAuthority.

  ## The 7 Axioms Applied to Bifurcation

  | # | Axiom | Bifurcation Application |
  |---|-------|------------------------|
  | 1 | **Signal Plurality** | Min 2 time series points for detection |
  | 2 | **Contradiction Evidence** | Preserve conflicting detections |
  | 3 | **Absence Informative** | Track expected bifurcations not found |
  | 4 | **Time Decay** | Detection confidence decays over time |
  | 5 | **Unknown Valid** | Unknown bifurcation type is valid |
  | 6 | **Source Independence** | Multiple detectors > single detector |
  | 7 | **Provenance Mandatory** | All detections traceable to source data |

  ## CRITICAL: AXIOMS ARE ABSOLUTE

  ```
  Axioms are NOT preferences. They are NOT suggestions.
  They are CONSTRAINTS that cannot be violated.

  User resistance does NOT override axioms.
  Business pressure does NOT override axioms.
  Time constraints do NOT override axioms.
  ```

  ## Usage

      # Enforce all axioms on detection result
      iex> detection = %{signals: [s1, s2], timestamp: ~U[2024-01-01 12:00:00Z]}
      iex> AxiomEnforcement.enforce_all(detection)
      :ok

      iex> weak_detection = %{signals: [s1]}  # Only 1 signal
      iex> AxiomEnforcement.enforce_all(weak_detection)
      {:violation, :signal_plurality, "Only 1 signal(s) present..."}

  ## Cross-References

  - `PrismaticNabla.Axioms` - Core axiom definitions
  - `PrismaticBifurcation.Epistemic.VetoAuthority` - VETO integration
  - `PrismaticBifurcation.Nabla.TrinityValidation` - Trinity Gate integration
  """

  require Logger

  # Future aliases for integration with other modules
  # alias PrismaticBifurcation.{Detection, State, Types}

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  The seven axiom identifiers from NABLA.
  """
  @type axiom ::
          :signal_plurality
          | :contradiction_evidence
          | :absence_informative
          | :time_decay
          | :unknown_valid
          | :source_independence
          | :provenance_mandatory

  @typedoc """
  Result of checking a single axiom.
  """
  @type axiom_check :: %{
          axiom: axiom(),
          compliant: boolean(),
          violation_reason: String.t() | nil,
          remediation: String.t() | nil
        }

  @typedoc """
  Enforcement result.
  """
  @type enforcement_result :: :ok | {:violation, axiom(), String.t()}

  # ---------------------------------------------------------------------------
  # Constants
  # ---------------------------------------------------------------------------

  @axiom_order [
    :signal_plurality,
    :contradiction_evidence,
    :absence_informative,
    :time_decay,
    :unknown_valid,
    :source_independence,
    :provenance_mandatory
  ]

  # Time decay constants
  @decay_rate_per_hour 0.01
  # Maximum age in hours before detection is considered fully stale (1 week)
  @max_age_hours 168
  @stale_threshold 0.5

  # Suppress unused warning - @max_age_hours is documented for reference
  _ = @max_age_hours

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Enforce all 7 axioms on bifurcation detection result.

  Checks each axiom in order and returns on first failure.
  This is the primary enforcement mechanism for bifurcation operations.

  ## Parameters

  - `detection_result` - Detection result containing:
    - `:signals` or `:supporting_signals` - List of signal maps
    - `:timestamp` - Detection timestamp
    - `:source` or `:provenance` - Source information
    - `:type` - Detected bifurcation type
    - `:confidence` - Detection confidence

  ## Returns

  - `:ok` - All 7 axioms are satisfied
  - `{:violation, axiom, reason}` - First axiom that failed

  ## Examples

      iex> detection = %{
      ...>   signals: [
      ...>     %{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "detector_a"},
      ...>     %{id: 2, timestamp: ~U[2024-01-01 12:00:00Z], source: "detector_b"}
      ...>   ],
      ...>   type: :hopf,
      ...>   confidence: 0.85
      ...> }
      iex> AxiomEnforcement.enforce_all(detection)
      :ok

      iex> single_signal = %{
      ...>   signals: [%{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "detector"}]
      ...> }
      iex> {:violation, :signal_plurality, _reason} = AxiomEnforcement.enforce_all(single_signal)
      iex> true
      true

      iex> hidden_contradictions = %{
      ...>   signals: [
      ...>     %{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"},
      ...>     %{id: 2, timestamp: ~U[2024-01-01 12:00:00Z], source: "b"}
      ...>   ],
      ...>   contradiction_resolution: :hide
      ...> }
      iex> {:violation, :contradiction_evidence, _reason} = AxiomEnforcement.enforce_all(hidden_contradictions)
      iex> true
      true
  """
  @spec enforce_all(map()) :: enforcement_result()
  def enforce_all(detection_result) do
    Logger.debug("AxiomEnforcement: Checking all 7 axioms")

    @axiom_order
    |> Enum.reduce_while(:ok, fn axiom, :ok ->
      case check_axiom(axiom, detection_result) do
        %{compliant: true} ->
          {:cont, :ok}

        %{compliant: false, violation_reason: reason} ->
          Logger.warning("AxiomEnforcement: VIOLATION axiom=#{axiom} reason=#{reason}")
          {:halt, {:violation, axiom, reason}}
      end
    end)
  end

  @doc """
  Check specific axiom compliance for detection.

  ## Parameters

  - `axiom` - Which axiom to check
  - `detection_result` - Detection data to validate

  ## Returns

  axiom_check struct with compliance status and details.

  ## Examples

      iex> detection = %{
      ...>   signals: [
      ...>     %{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"},
      ...>     %{id: 2, timestamp: ~U[2024-01-01 12:00:00Z], source: "b"}
      ...>   ]
      ...> }
      iex> result = AxiomEnforcement.check_axiom(:signal_plurality, detection)
      iex> result.compliant
      true

      iex> single = %{signals: [%{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"}]}
      iex> result = AxiomEnforcement.check_axiom(:signal_plurality, single)
      iex> result.compliant
      false

      iex> hidden = %{
      ...>   signals: [
      ...>     %{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"},
      ...>     %{id: 2, timestamp: ~U[2024-01-01 12:00:00Z], source: "b"}
      ...>   ],
      ...>   contradiction_resolution: :hide
      ...> }
      iex> result = AxiomEnforcement.check_axiom(:contradiction_evidence, hidden)
      iex> result.compliant
      false
  """
  @spec check_axiom(axiom(), map()) :: axiom_check()
  def check_axiom(:signal_plurality, detection_result) do
    signals = extract_signals(detection_result)
    count = length(signals)

    if count >= 2 do
      %{
        axiom: :signal_plurality,
        compliant: true,
        violation_reason: nil,
        remediation: nil
      }
    else
      %{
        axiom: :signal_plurality,
        compliant: false,
        violation_reason: "Only #{count} signal(s) present. Minimum 2 required for meaningful analysis.",
        remediation: "Gather at least #{2 - count} additional signal(s) before detection"
      }
    end
  end

  def check_axiom(:contradiction_evidence, detection_result) do
    resolution_method = Map.get(detection_result, :contradiction_resolution, :preserve)

    if resolution_method in [:preserve, :track, nil] do
      %{
        axiom: :contradiction_evidence,
        compliant: true,
        violation_reason: nil,
        remediation: nil
      }
    else
      %{
        axiom: :contradiction_evidence,
        compliant: false,
        violation_reason:
          "Contradictions must be preserved as evidence, not #{resolution_method}.",
        remediation: "Set contradiction_resolution to :preserve and maintain both signals"
      }
    end
  end

  def check_axiom(:absence_informative, detection_result) do
    track_absence = Map.get(detection_result, :track_absence, true)

    if track_absence != false do
      %{
        axiom: :absence_informative,
        compliant: true,
        violation_reason: nil,
        remediation: nil
      }
    else
      %{
        axiom: :absence_informative,
        compliant: false,
        violation_reason: "Absence tracking explicitly disabled.",
        remediation: "Enable absence tracking to capture missing expected signals"
      }
    end
  end

  def check_axiom(:time_decay, detection_result) do
    signals = extract_signals(detection_result)

    if all_have_timestamps?(signals) do
      %{
        axiom: :time_decay,
        compliant: true,
        violation_reason: nil,
        remediation: nil
      }
    else
      missing_count = Enum.count(signals, &(not has_timestamp?(&1)))

      %{
        axiom: :time_decay,
        compliant: false,
        violation_reason:
          "#{missing_count} signal(s) missing timestamps. All signals must have timestamps for time decay.",
        remediation: "Add :timestamp or :created_at to all signals"
      }
    end
  end

  def check_axiom(:unknown_valid, detection_result) do
    force_conclusion = Map.get(detection_result, :force_conclusion, false)

    if not force_conclusion do
      %{
        axiom: :unknown_valid,
        compliant: true,
        violation_reason: nil,
        remediation: nil
      }
    else
      %{
        axiom: :unknown_valid,
        compliant: false,
        violation_reason: "force_conclusion is true. Unknown must be allowed as valid state.",
        remediation: "Set force_conclusion to false. Accept :unknown as valid bifurcation type"
      }
    end
  end

  def check_axiom(:source_independence, detection_result) do
    signals = extract_signals(detection_result)
    sources = Enum.map(signals, &Map.get(&1, :source))
    unique_sources = Enum.uniq(sources)

    correlation_acknowledged = Map.get(detection_result, :correlation_acknowledged, false)

    cond do
      # All sources unique - independent
      length(sources) == length(unique_sources) ->
        %{
          axiom: :source_independence,
          compliant: true,
          violation_reason: nil,
          remediation: nil
        }

      # Correlation acknowledged - acceptable
      correlation_acknowledged ->
        %{
          axiom: :source_independence,
          compliant: true,
          violation_reason: nil,
          remediation: nil
        }

      # Duplicate sources without acknowledgment
      true ->
        duplicate_count = length(sources) - length(unique_sources)

        %{
          axiom: :source_independence,
          compliant: false,
          violation_reason:
            "#{duplicate_count} correlated source(s) detected without acknowledgment.",
          remediation:
            "Set correlation_acknowledged: true or use independent sources. Correlated sources = 1 signal."
        }
    end
  end

  def check_axiom(:provenance_mandatory, detection_result) do
    signals = extract_signals(detection_result)

    if all_have_provenance?(signals) do
      %{
        axiom: :provenance_mandatory,
        compliant: true,
        violation_reason: nil,
        remediation: nil
      }
    else
      missing_count = Enum.count(signals, &(not has_provenance?(&1)))

      %{
        axiom: :provenance_mandatory,
        compliant: false,
        violation_reason: "#{missing_count} signal(s) missing provenance information.",
        remediation: "Add :source, :provenance, or :origin to all signals"
      }
    end
  end

  @doc """
  Convert detection to axiom-checkable context.

  Normalizes detection result into a format suitable for axiom checking.

  ## Examples

      iex> detection = %{
      ...>   signals: [%{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"}],
      ...>   contradictions: [%{a: :hopf, b: :saddle}]
      ...> }
      iex> context = AxiomEnforcement.detection_to_axiom_context(detection)
      iex> context.signals == context.supporting_signals
      true
      iex> context.contradictions
      [%{a: :hopf, b: :saddle}]
  """
  @spec detection_to_axiom_context(map()) :: map()
  def detection_to_axiom_context(detection_result) do
    signals = extract_signals(detection_result)

    %{
      signals: signals,
      supporting_signals: signals,
      contradictions: Map.get(detection_result, :contradictions, []),
      contradiction_resolution: Map.get(detection_result, :contradiction_resolution, :preserve),
      track_absence: Map.get(detection_result, :track_absence, true),
      force_conclusion: Map.get(detection_result, :force_conclusion, false),
      correlation_acknowledged: Map.get(detection_result, :correlation_acknowledged, false),
      timestamp: Map.get(detection_result, :timestamp, DateTime.utc_now())
    }
  end

  @doc """
  Apply time decay to detection confidence based on Axiom 4.

  Confidence decays linearly with age. After @max_age_hours (168 = 1 week),
  confidence is reduced to @stale_threshold.

  ## Parameters

  - `detection_result` - Detection with :confidence and :timestamp
  - `current_time` - Current time for age calculation

  ## Returns

  Detection result with updated :confidence and :decay_applied flag

  ## Examples

      iex> old_time = DateTime.add(DateTime.utc_now(), -48, :hour)
      iex> detection = %{confidence: 1.0, timestamp: old_time}
      iex> result = AxiomEnforcement.apply_time_decay(detection)
      iex> result.decay_applied
      true
      iex> result.confidence < 1.0
      true

      iex> fresh = %{confidence: 1.0, timestamp: DateTime.utc_now()}
      iex> result = AxiomEnforcement.apply_time_decay(fresh)
      iex> result.confidence >= 0.99
      true
  """
  @spec apply_time_decay(map(), DateTime.t()) :: map()
  def apply_time_decay(detection_result, current_time \\ DateTime.utc_now()) do
    original_confidence = Map.get(detection_result, :confidence, 1.0)
    detection_time = Map.get(detection_result, :timestamp, current_time)

    age_hours = DateTime.diff(current_time, detection_time, :hour)

    # Calculate decay
    decay_factor = min(1.0, age_hours * @decay_rate_per_hour)
    decayed_confidence = max(@stale_threshold, original_confidence * (1.0 - decay_factor))

    detection_result
    |> Map.put(:confidence, decayed_confidence)
    |> Map.put(:original_confidence, original_confidence)
    |> Map.put(:decay_applied, true)
    |> Map.put(:age_hours, age_hours)
    |> Map.put(:decay_factor, decay_factor)
  end

  @doc """
  Mark detection as "unknown type" per Axiom 5 when uncertain.

  When confidence is too low to determine bifurcation type, marking
  as :unknown is the epistemically correct action.

  ## Parameters

  - `detection_result` - Detection to mark

  ## Returns

  Detection with :type set to :unknown and original type preserved

  ## Examples

      iex> detection = %{type: :hopf, confidence: 0.3}
      iex> result = AxiomEnforcement.mark_unknown_type(detection)
      iex> result.type
      :unknown
      iex> result.original_type
      :hopf
  """
  @spec mark_unknown_type(map()) :: map()
  def mark_unknown_type(detection_result) do
    original_type = Map.get(detection_result, :type)

    detection_result
    |> Map.put(:type, :unknown)
    |> Map.put(:original_type, original_type)
    |> Map.put(:unknown_reason, "Axiom 5 - Insufficient confidence for type determination")
  end

  @doc """
  Validate source independence for multi-detector results.

  Returns true if sources are independent, false if correlated.

  ## Examples

      iex> independent = [
      ...>   %{signals: [%{source: "a"}]},
      ...>   %{signals: [%{source: "b"}]}
      ...> ]
      iex> AxiomEnforcement.validate_source_independence(independent)
      true

      iex> correlated = [
      ...>   %{signals: [%{source: "same"}]},
      ...>   %{signals: [%{source: "same"}]}
      ...> ]
      iex> AxiomEnforcement.validate_source_independence(correlated)
      false
  """
  @spec validate_source_independence([map()]) :: boolean()
  def validate_source_independence(detection_results) when is_list(detection_results) do
    sources =
      detection_results
      |> Enum.flat_map(fn result ->
        signals = extract_signals(result)
        Enum.map(signals, &Map.get(&1, :source))
      end)
      |> Enum.reject(&is_nil/1)

    unique_sources = Enum.uniq(sources)

    # Independent if all sources are unique
    length(sources) == length(unique_sources)
  end

  @doc """
  Get all axioms with descriptions.

  ## Examples

      iex> axioms = AxiomEnforcement.all_axioms()
      iex> length(axioms)
      7
      iex> {first_axiom, _description} = List.first(axioms)
      iex> first_axiom
      :signal_plurality
  """
  @spec all_axioms() :: [{axiom(), String.t()}]
  def all_axioms do
    [
      {:signal_plurality, "No single signal is meaningful"},
      {:contradiction_evidence, "Contradiction is evidence"},
      {:absence_informative, "Absence of evidence is informative"},
      {:time_decay, "Time decay applies to all beliefs"},
      {:unknown_valid, "Unknown is a valid and often correct state"},
      {:source_independence, "Independent sources carry more epistemic weight"},
      {:provenance_mandatory, "All data must have traceable origin"}
    ]
  end

  @doc """
  Check all axioms and return detailed report.

  ## Examples

      iex> valid = %{
      ...>   signals: [
      ...>     %{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"},
      ...>     %{id: 2, timestamp: ~U[2024-01-01 12:00:00Z], source: "b"}
      ...>   ]
      ...> }
      iex> report = AxiomEnforcement.full_compliance_report(valid)
      iex> report.compliant
      true
      iex> length(report.checks)
      7

      iex> invalid = %{signals: [%{id: 1, timestamp: ~U[2024-01-01 12:00:00Z], source: "a"}]}
      iex> report = AxiomEnforcement.full_compliance_report(invalid)
      iex> report.compliant
      false
      iex> length(report.violations) > 0
      true
  """
  @spec full_compliance_report(map()) :: %{compliant: boolean(), checks: [axiom_check()]}
  def full_compliance_report(detection_result) do
    checks = Enum.map(@axiom_order, &check_axiom(&1, detection_result))
    all_compliant = Enum.all?(checks, & &1.compliant)

    %{
      compliant: all_compliant,
      checks: checks,
      violations: Enum.filter(checks, &(not &1.compliant)),
      timestamp: DateTime.utc_now()
    }
  end

  # ---------------------------------------------------------------------------
  # Private: Helper Functions
  # ---------------------------------------------------------------------------

  defp extract_signals(detection_result) when is_map(detection_result) do
    Map.get(
      detection_result,
      :signals,
      Map.get(detection_result, :supporting_signals, [])
    )
  end

  defp extract_signals(_), do: []

  defp all_have_timestamps?(signals) when is_list(signals) do
    Enum.all?(signals, &has_timestamp?/1)
  end

  defp all_have_timestamps?(_), do: true

  defp has_timestamp?(signal) when is_map(signal) do
    Map.has_key?(signal, :timestamp) or Map.has_key?(signal, :created_at)
  end

  defp has_timestamp?(_), do: false

  defp all_have_provenance?(signals) when is_list(signals) do
    Enum.all?(signals, &has_provenance?/1)
  end

  defp all_have_provenance?(_), do: true

  defp has_provenance?(signal) when is_map(signal) do
    Map.has_key?(signal, :source) or
      Map.has_key?(signal, :provenance) or
      Map.has_key?(signal, :origin)
  end

  defp has_provenance?(_), do: false
end
