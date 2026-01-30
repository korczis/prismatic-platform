defmodule PrismaticOverride.ApplicationTest do
  use ExUnit.Case, async: true

  # The Application module starts the supervision tree.
  # We test the module's structure and stop callback here.
  # The full supervision tree is tested by the app starting in test mode.

  describe "stop/1" do
    test "returns :ok" do
      assert :ok = PrismaticOverride.Application.stop(:normal)
    end

    test "accepts any state argument" do
      assert :ok = PrismaticOverride.Application.stop(%{})
      assert :ok = PrismaticOverride.Application.stop(nil)
      assert :ok = PrismaticOverride.Application.stop(:shutdown)
    end
  end

  describe "module structure" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticOverride.Application)
    end

    test "implements Application behaviour" do
      behaviours =
        PrismaticOverride.Application.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Application in behaviours
    end

    test "exports start/2 callback" do
      functions = PrismaticOverride.Application.__info__(:functions)
      assert {:start, 2} in functions
    end

    test "exports stop/1 callback" do
      functions = PrismaticOverride.Application.__info__(:functions)
      assert {:stop, 1} in functions
    end
  end
end
