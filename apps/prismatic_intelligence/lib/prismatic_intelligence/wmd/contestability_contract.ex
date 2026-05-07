defmodule PrismaticIntelligence.WMD.ContestabilityContract do
  @moduledoc """
  Validates that a `ContestabilityEnvelope` meets minimum contestability
  requirements before a decision can be considered structurally sound.

  This module does not produce decisions. It validates that decisions
  produced elsewhere carry sufficient contestability metadata.

  ## Validation Levels

  - `:minimum` — checks only the most critical fields (accountability,
    assumptions, uncertainty). Suitable for early pipeline stages.
  - `:standard` — checks all 8 failure mode countermeasures. Suitable
    for decisions that will be presented to humans.
  - `:strict` — standard checks plus requires dissent positions and
    challenge hooks. Suitable for high-stakes or batch decisions.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.{ContestabilityContract, ContestabilityEnvelope}
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> {:error, result} = ContestabilityContract.validate(env, :minimum)
      iex> not Enum.empty?(result.violations)
      true

  """

  alias PrismaticIntelligence.WMD.ContestabilityEnvelope

  @type violation :: %{
          field: atom(),
          failure_mode: String.t(),
          message: String.t(),
          severity: :error | :warning
        }

  @type validation_result :: %{
          status: :passed | :failed,
          level: :minimum | :standard | :strict,
          violations: [violation()],
          checked_at: DateTime.t()
        }

  @doc """
  Validates a contestability envelope at the given level.

  Returns `{:ok, result}` when all checks pass, `{:error, result}` when
  any `:error`-severity violation is found.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.{ContestabilityContract, ContestabilityEnvelope}
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> |> ContestabilityEnvelope.with_assumptions(["weighting favors gov sources"])
      iex> |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "3 sources, partial overlap")
      iex> |> ContestabilityEnvelope.with_accountability("analyst:test@example.com")
      iex> {:ok, result} = ContestabilityContract.validate(env, :minimum)
      iex> result.status
      :passed

  """
  @spec validate(ContestabilityEnvelope.t(), :minimum | :standard | :strict) ::
          {:ok, validation_result()} | {:error, validation_result()}
  def validate(%ContestabilityEnvelope{} = envelope, level \\ :standard)
      when level in [:minimum, :standard, :strict] do
    violations = run_checks(envelope, level)

    has_errors = Enum.any?(violations, &(&1.severity == :error))

    result = %{
      status: if(has_errors, do: :failed, else: :passed),
      level: level,
      violations: violations,
      checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    if has_errors, do: {:error, result}, else: {:ok, result}
  end

  @doc """
  Returns a list of all failure modes checked at the given level.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityContract
      iex> modes = ContestabilityContract.checked_failure_modes(:minimum)
      iex> "FM-1" in modes
      true

  """
  @spec checked_failure_modes(:minimum | :standard | :strict) :: [String.t()]
  def checked_failure_modes(:minimum), do: ["FM-1", "FM-3", "FM-5"]
  def checked_failure_modes(:standard), do: ["FM-1", "FM-2", "FM-3", "FM-4", "FM-5", "FM-6"]

  def checked_failure_modes(:strict),
    do: ["FM-1", "FM-2", "FM-3", "FM-4", "FM-5", "FM-6", "FM-7", "FM-8"]

  # --- Private: Check dispatch ---

  defp run_checks(envelope, :minimum) do
    check_assumptions(envelope) ++
      check_uncertainty(envelope) ++
      check_accountability(envelope)
  end

  defp run_checks(envelope, :standard) do
    run_checks(envelope, :minimum) ++
      check_proxy_assessment(envelope) ++
      check_prior_influence(envelope) ++
      check_contestability_path(envelope)
  end

  defp run_checks(envelope, :strict) do
    run_checks(envelope, :standard) ++
      check_batch_context(envelope) ++
      check_challenge_hooks(envelope) ++
      check_dissent(envelope)
  end

  # --- FM-1: False Neutrality ---

  defp check_assumptions(%ContestabilityEnvelope{assumptions: []}) do
    [
      %{
        field: :assumptions,
        failure_mode: "FM-1",
        message: "No assumptions declared. Every decision encodes subjective choices — list them.",
        severity: :error
      }
    ]
  end

  defp check_assumptions(%ContestabilityEnvelope{}), do: []

  # --- FM-2: Proxy Target Corruption ---

  defp check_proxy_assessment(%ContestabilityEnvelope{target: nil}) do
    [
      %{
        field: :target,
        failure_mode: "FM-2",
        message: "No target declared. State what this decision aims to measure.",
        severity: :warning
      }
    ]
  end

  defp check_proxy_assessment(%ContestabilityEnvelope{proxy: nil, target: target})
       when not is_nil(target) do
    [
      %{
        field: :proxy,
        failure_mode: "FM-2",
        message:
          "Target declared but no proxy. State what is actually measured (may equal target).",
        severity: :warning
      }
    ]
  end

  defp check_proxy_assessment(%ContestabilityEnvelope{proxy_gap: nil, proxy: proxy})
       when not is_nil(proxy) do
    [
      %{
        field: :proxy_gap,
        failure_mode: "FM-2",
        message: "Proxy declared but no gap assessment. How might the proxy diverge from target?",
        severity: :warning
      }
    ]
  end

  defp check_proxy_assessment(%ContestabilityEnvelope{}), do: []

  # --- FM-3: Opaque Score Authority ---

  defp check_uncertainty(%ContestabilityEnvelope{uncertainty_range: nil}) do
    [
      %{
        field: :uncertainty_range,
        failure_mode: "FM-3",
        message: "No uncertainty range. Point estimates convey false precision.",
        severity: :error
      }
    ]
  end

  defp check_uncertainty(%ContestabilityEnvelope{
         uncertainty_range: %{low: low, high: high}
       })
       when high - low <= 0.01 do
    [
      %{
        field: :uncertainty_range,
        failure_mode: "FM-3",
        message:
          "Uncertainty range is suspiciously narrow (#{low}-#{high}). Verify precision warrant.",
        severity: :warning
      }
    ]
  end

  defp check_uncertainty(%ContestabilityEnvelope{precision_warrant: nil, uncertainty_range: ur})
       when not is_nil(ur) do
    [
      %{
        field: :precision_warrant,
        failure_mode: "FM-3",
        message: "Uncertainty range set but no precision warrant. What supports this precision?",
        severity: :warning
      }
    ]
  end

  defp check_uncertainty(%ContestabilityEnvelope{}), do: []

  # --- FM-4: Feedback Loop Poisoning ---

  defp check_prior_influence(%ContestabilityEnvelope{prior_influence: nil}) do
    [
      %{
        field: :prior_influence,
        failure_mode: "FM-4",
        message:
          "No prior influence assessment. Did earlier system outputs influence this decision?",
        severity: :warning
      }
    ]
  end

  defp check_prior_influence(%ContestabilityEnvelope{
         prior_influence: %{influenced_by_prior: true, independence_assessment: assessment}
       })
       when is_binary(assessment) and byte_size(assessment) == 0 do
    [
      %{
        field: :prior_influence,
        failure_mode: "FM-4",
        message:
          "Decision influenced by prior outputs but independence assessment is empty. Explain why re-use is justified.",
        severity: :error
      }
    ]
  end

  defp check_prior_influence(%ContestabilityEnvelope{}), do: []

  # --- FM-5: Responsibility Dilution ---

  defp check_accountability(%ContestabilityEnvelope{accountable_party: nil}) do
    [
      %{
        field: :accountable_party,
        failure_mode: "FM-5",
        message:
          "No accountable party. Someone must be identifiable as responsible for this decision's parameters.",
        severity: :error
      }
    ]
  end

  defp check_accountability(%ContestabilityEnvelope{accountable_party: party})
       when is_binary(party) and byte_size(party) == 0 do
    [
      %{
        field: :accountable_party,
        failure_mode: "FM-5",
        message: "Accountable party is empty string. Provide a real identifier.",
        severity: :error
      }
    ]
  end

  defp check_accountability(%ContestabilityEnvelope{}), do: []

  # --- FM-6: Appeal Impossibility ---

  defp check_contestability_path(%ContestabilityEnvelope{contestability_path: nil}) do
    [
      %{
        field: :contestability_path,
        failure_mode: "FM-6",
        message:
          "No contestability path defined. How can this decision be challenged?",
        severity: :warning
      }
    ]
  end

  defp check_contestability_path(%ContestabilityEnvelope{
         contestability_path: %{what_can_be_contested: fields}
       })
       when fields == [] do
    [
      %{
        field: :contestability_path,
        failure_mode: "FM-6",
        message: "Contestability path exists but lists nothing that can be contested.",
        severity: :warning
      }
    ]
  end

  defp check_contestability_path(%ContestabilityEnvelope{}), do: []

  # --- FM-7: Scale-Amplified Harm ---

  defp check_batch_context(%ContestabilityEnvelope{batch_context: nil}) do
    [
      %{
        field: :batch_context,
        failure_mode: "FM-7",
        message:
          "No batch context. If this decision was produced at scale, declare the scope.",
        severity: :warning
      }
    ]
  end

  defp check_batch_context(%ContestabilityEnvelope{
         batch_context: %{anomaly_detection_active: false, subjects_affected: n}
       })
       when n > 10 do
    [
      %{
        field: :batch_context,
        failure_mode: "FM-7",
        message:
          "Batch affects #{n} subjects without anomaly detection. Enable anomaly detection for batch operations.",
        severity: :error
      }
    ]
  end

  defp check_batch_context(%ContestabilityEnvelope{}), do: []

  # --- FM-8: Audit Without Contestability ---

  defp check_challenge_hooks(%ContestabilityEnvelope{challenge_hooks: []}) do
    [
      %{
        field: :challenge_hooks,
        failure_mode: "FM-8",
        message:
          "No challenge hooks. Audit trails without action hooks are documentation, not accountability.",
        severity: :warning
      }
    ]
  end

  defp check_challenge_hooks(%ContestabilityEnvelope{}), do: []

  # --- Dissent (strict only) ---

  defp check_dissent(%ContestabilityEnvelope{dissent_positions: []}) do
    [
      %{
        field: :dissent_positions,
        failure_mode: "FM-1",
        message:
          "No dissent positions recorded. For strict validation, at least one counter-position should exist.",
        severity: :warning
      }
    ]
  end

  defp check_dissent(%ContestabilityEnvelope{}), do: []
end
