defmodule Prismatic.Simulation.Ids do
  @moduledoc """
  Deterministic identifier derivation for the simulation kernel.

  Event identity must be **replay-stable**: replaying the same simulation must
  reproduce byte-identical event IDs. Therefore no random UUIDs are generated
  inside the deterministic core. IDs are derived by hashing stable inputs and
  formatting the digest as a canonical UUID string.

  Wall-clock-based or random IDs are the responsibility of persistence adapters
  outside the deterministic decision path, never of this module.
  """

  @doc """
  Deterministic event ID from the owning simulation and the event sequence.

  ## Examples

      iex> a = Prismatic.Simulation.Ids.event_id("sim-1", 1)
      iex> b = Prismatic.Simulation.Ids.event_id("sim-1", 1)
      iex> a == b
      true
      iex> Prismatic.Simulation.Ids.event_id("sim-1", 1) != Prismatic.Simulation.Ids.event_id("sim-1", 2)
      true
  """
  @spec event_id(String.t(), non_neg_integer()) :: String.t()
  def event_id(simulation_id, sequence)
      when is_binary(simulation_id) and is_integer(sequence) and sequence >= 0 do
    derive("event", ["#{simulation_id}", "#{sequence}"])
  end

  @doc """
  Deterministic root simulation ID from scenario id and seed.

  ## Examples

      iex> Prismatic.Simulation.Ids.simulation_id("counter", 7) == Prismatic.Simulation.Ids.simulation_id("counter", 7)
      true
  """
  @spec simulation_id(term(), integer()) :: String.t()
  def simulation_id(scenario_id, seed) do
    derive("sim", ["#{inspect(scenario_id)}", "#{seed}"])
  end

  @doc """
  Deterministic branch simulation ID from parent, fork sequence and branch seed.
  """
  @spec branch_id(String.t(), non_neg_integer(), integer()) :: String.t()
  def branch_id(parent_id, fork_sequence, branch_seed)
      when is_binary(parent_id) and is_integer(fork_sequence) and is_integer(branch_seed) do
    derive("branch", ["#{parent_id}", "#{fork_sequence}", "#{branch_seed}"])
  end

  # Hash the namespaced, delimited inputs and format the first 16 bytes as a
  # canonical 8-4-4-4-12 UUID string. Delimiting avoids ambiguity between inputs.
  defp derive(namespace, parts) do
    payload = Enum.join(["prismatic.simulation", namespace | parts], "|")

    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2),
      e::binary-size(6), _rest::binary>> = :crypto.hash(:sha256, payload)

    [a, b, c, d, e]
    |> Enum.map(&Base.encode16(&1, case: :lower))
    |> Enum.join("-")
  end
end
