defmodule Prismatic.Mycelium.EpistemicGraphTest do
  use ExUnit.Case, async: true
  # Note: doctest disabled - EpistemicGraph is a behaviour module
  # with illustrative examples that aren't meant to be executed
  # doctest Prismatic.Mycelium.EpistemicGraph

  describe "EpistemicGraph module" do
    test "module is defined" do
      # Verify the module exists
      assert Code.ensure_loaded?(Prismatic.Mycelium.EpistemicGraph)
    end
  end
end
