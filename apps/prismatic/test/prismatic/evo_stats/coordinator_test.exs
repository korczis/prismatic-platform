defmodule Prismatic.EvoStats.CoordinatorTest do
  @moduledoc """
  Tests for `Prismatic.EvoStats.Coordinator.evolve/1`.

  Breeding used to read the Coordinator's own configuration, so every generation
  after the first had the default population of 50, whatever population the caller
  asked for (#2046).

  Not async: the Coordinator is an application-global GenServer.
  """

  use ExUnit.Case, async: false

  alias Prismatic.EvoStats.Coordinator

  # Deterministic objective with its maximum, 0.0, at x = 1.0.
  defp peak_at_one(params, _opts), do: -:math.pow(params.x - 1.0, 2)

  defp run(opts) do
    [simulation_fn: &peak_at_one/2, initial_params: %{x: 0.5}, generations: 3, mc_iterations: 3]
    |> Keyword.merge(opts)
    |> Coordinator.evolve()
  end

  test "every generation keeps the requested population size" do
    for size <- [6, 9] do
      assert {:ok, result} = run(population_size: size)
      assert result.final_population_size == size
      assert length(result.history) == 3
    end
  end
end
