defmodule AppAiDrift.Utils.HyperLogLog do
  @moduledoc """
  Simple HyperLogLog implementation for cardinality estimation.
  This is a temporary implementation until we integrate a proper library.
  """

  import Bitwise

  @doc """
  Creates a new HyperLogLog with given precision (4-16 bits).
  Higher precision = better accuracy but more memory.
  """
  @spec new(integer()) :: map()
  def new(precision \\ 14) when precision >= 4 and precision <= 16 do
    %{
      precision: precision,
      registers: %{},
      m: :math.pow(2, precision) |> round()
    }
  end

  @doc """
  Adds an element to the HyperLogLog.
  """
  @spec add(map(), any()) :: map()
  def add(%{precision: p, registers: regs, m: _m} = hll, element) do
    hash = :erlang.phash2(element, 4_294_967_296)

    # Get the first p bits as the bucket index
    bucket = hash >>> (32 - p)

    # Count leading zeros in the remaining bits
    remaining_bits = hash &&& (1 <<< (32 - p)) - 1
    leading_zeros = count_leading_zeros(remaining_bits, 32 - p) + 1

    # Update the register if this value is larger
    current_value = Map.get(regs, bucket, 0)
    new_value = max(current_value, leading_zeros)

    %{hll | registers: Map.put(regs, bucket, new_value)}
  end

  @doc """
  Estimates the cardinality (distinct count) of added elements.
  """
  @spec cardinality(map()) :: float()
  def cardinality(%{precision: _p, registers: regs, m: m}) do
    # Calculate the raw estimate using harmonic mean
    raw_estimate =
      0..(m - 1)
      |> Enum.map(fn i ->
        val = Map.get(regs, i, 0)
        :math.pow(2, -val)
      end)
      |> Enum.sum()

    raw_estimate = alpha_m(m) * m * m / raw_estimate

    # Apply small range and large range corrections
    cond do
      raw_estimate <= 2.5 * m ->
        # Small range correction
        zeros = Enum.count(0..(m - 1), fn i -> Map.get(regs, i, 0) == 0 end)

        if zeros != 0 do
          m * :math.log(m / zeros)
        else
          raw_estimate
        end

      raw_estimate <= 1 / 30 * :math.pow(2, 32) ->
        # No correction
        raw_estimate

      true ->
        # Large range correction
        -:math.pow(2, 32) * :math.log(1 - raw_estimate / :math.pow(2, 32))
    end
  end

  @doc """
  Merges two HyperLogLog structures.
  Both must have the same precision.
  """
  @spec merge(map(), map()) :: map()
  def merge(%{precision: p1} = hll1, %{precision: p2} = hll2) when p1 == p2 do
    merged_registers =
      Map.merge(
        hll1.registers,
        hll2.registers,
        fn _k, v1, v2 -> max(v1, v2) end
      )

    %{hll1 | registers: merged_registers}
  end

  # Private functions

  defp count_leading_zeros(0, _width), do: 32

  defp count_leading_zeros(n, width) do
    width - (:math.log2(n) |> floor()) - 1
  end

  defp alpha_m(m) do
    cond do
      m >= 128 -> 0.7213 / (1 + 1.079 / m)
      m >= 64 -> 0.709
      m >= 32 -> 0.697
      m >= 16 -> 0.673
      true -> 0.5
    end
  end
end
