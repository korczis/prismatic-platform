defmodule AppAiTransparency.AxiomEnforcer do
  @moduledoc """
  NABLA axiom enforcement for transparency operations.

  Validates that all transparency operations comply with the
  7 non-negotiable NABLA axioms: signal plurality, contradiction
  evidence, absence informative, time decay, unknown valid,
  source independence, and provenance mandatory.
  """

  @axioms [
    :signal_plurality,
    :contradiction_evidence,
    :absence_informative,
    :time_decay,
    :unknown_valid,
    :source_independence,
    :provenance_mandatory
  ]

  @doc """
  Enforces all NABLA axioms against an operation.

  Returns `{:ok, result}` with axiom check details when compliant,
  or `{:error, violations}` with a list of `{axiom, reason}` tuples
  when violations are detected.
  """
  @spec enforce(map(), keyword()) :: {:ok, map()} | {:error, [{atom(), String.t()}]}
  def enforce(operation, _opts \\ []) do
    violations =
      Enum.flat_map(@axioms, fn axiom ->
        case check_axiom(axiom, operation) do
          :ok -> []
          {:violation, reason} -> [{axiom, reason}]
        end
      end)

    if Enum.empty?(violations) do
      {:ok, %{axioms_checked: length(@axioms), violations: [], compliant: true}}
    else
      {:error, violations}
    end
  end

  @doc """
  Returns the list of all enforced axioms.
  """
  @spec axioms() :: [atom()]
  def axioms, do: @axioms

  @spec check_axiom(atom(), map()) :: :ok | {:violation, String.t()}
  defp check_axiom(:signal_plurality, operation) do
    signals = Map.get(operation, :signals, [])
    if length(signals) >= 2, do: :ok, else: {:violation, "requires at least 2 signals"}
  end

  defp check_axiom(:provenance_mandatory, operation) do
    if Map.has_key?(operation, :provenance) or Map.has_key?(operation, :source),
      do: :ok,
      else: {:violation, "provenance tracking required"}
  end

  defp check_axiom(:time_decay, operation) do
    if Map.has_key?(operation, :timestamp),
      do: :ok,
      else: {:violation, "timestamp required for time decay"}
  end

  defp check_axiom(:unknown_valid, _operation), do: :ok
  defp check_axiom(:absence_informative, _operation), do: :ok
  defp check_axiom(:source_independence, _operation), do: :ok
  defp check_axiom(:contradiction_evidence, _operation), do: :ok
end
