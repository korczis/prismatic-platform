defmodule Prismatic.Mycelium.StoreMigrationTest do
  use ExUnit.Case, async: true
  # Note: doctest disabled - StoreMigration has illustrative examples
  # that aren't meant to be executed
  # doctest Prismatic.Mycelium.StoreMigration

  describe "StoreMigration module" do
    test "module is defined" do
      assert Code.ensure_loaded?(Prismatic.Mycelium.StoreMigration)
    end
  end
end
