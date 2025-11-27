defmodule PrismaticOsintCore.Behaviours.ProviderTest do
  use ExUnit.Case, async: true

  # Doctests disabled - examples use shorthand module names that don't work in tests
  # TODO(PLAT-14002): Fix Provider behaviour doctests [priority:low]
  # doctest PrismaticOsintCore.Behaviours.Provider

  describe "behaviour definition" do
    test "defines required callbacks" do
      callbacks = PrismaticOsintCore.Behaviours.Provider.behaviour_info(:callbacks)
      assert {:init, 1} in callbacks
      assert {:run, 2} in callbacks
      assert {:name, 0} in callbacks
    end
  end
end
