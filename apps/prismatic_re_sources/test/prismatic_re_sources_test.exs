defmodule PrismaticReSourcesTest do
  @moduledoc """
  Tests for the `PrismaticReSources` facade — the registry of real-estate
  market-data source modules consumed by the Prismatic DD residential RE pillar.
  """

  use ExUnit.Case, async: true

  doctest PrismaticReSources

  describe "sources/0" do
    test "returns the registered source modules" do
      assert PrismaticReSources.sources() == [PrismaticReSources.Sreality]
    end

    test "returns a non-empty list of loadable modules" do
      sources = PrismaticReSources.sources()

      assert is_list(sources)
      refute Enum.empty?(sources)

      Enum.each(sources, fn module ->
        assert is_atom(module)
        assert Code.ensure_loaded?(module)
      end)
    end

    test "every registered source implements the Source behaviour" do
      for module <- PrismaticReSources.sources() do
        behaviours =
          module.module_info(:attributes)
          |> Keyword.get_values(:behaviour)
          |> List.flatten()

        assert PrismaticOsintCore.Behaviours.Source in behaviours,
               "#{inspect(module)} must implement PrismaticOsintCore.Behaviours.Source"
      end
    end

    test "is pure and deterministic across repeated calls" do
      assert PrismaticReSources.sources() == PrismaticReSources.sources()
    end
  end
end
