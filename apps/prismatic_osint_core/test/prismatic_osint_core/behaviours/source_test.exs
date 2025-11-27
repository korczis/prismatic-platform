defmodule PrismaticOsintCore.Behaviours.SourceTest do
  use ExUnit.Case, async: true

  # Doctests disabled - examples use shorthand module names that don't work in tests
  # TODO(PLAT-14001): Fix Source behaviour doctests [priority:low]
  # doctest PrismaticOsintCore.Behaviours.Source

  describe "behaviour definition" do
    test "defines required callbacks" do
      callbacks = PrismaticOsintCore.Behaviours.Source.behaviour_info(:callbacks)
      assert {:search, 2} in callbacks
      assert {:get_details, 2} in callbacks
      assert {:health_check, 0} in callbacks
      assert {:rate_limit_info, 0} in callbacks
    end
  end
end
