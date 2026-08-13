defmodule Prismatic.Simulation.DoctestTest do
  use ExUnit.Case, async: true

  doctest Prismatic.Simulation.Error
  doctest Prismatic.Simulation.Ids
  doctest Prismatic.Simulation.Lifecycle
  doctest Prismatic.Simulation.RNG
  doctest Prismatic.Simulation.RNG.State
  doctest Prismatic.Simulation.Command
  doctest Prismatic.Simulation.Event
  doctest Prismatic.Simulation.State
  doctest Prismatic.Simulation.StateHash
  doctest Prismatic.Simulation.Snapshot
end
