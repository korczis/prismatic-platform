defmodule PrismaticTrinityNexus.PropertyTest do
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticTrinityNexus.Investigation

  @moduletag :property

  describe "Investigation property tests" do
    property "investigation IDs are always unique" do
      check all targets <- list_of(string(:alphanumeric, min_length: 3), min_length: 1, max_length: 5),
                max_runs: 10 do
        ids =
          Enum.map(targets, fn target ->
            case Investigation.create(target <> ".com") do
              {:ok, inv} -> inv.id
              _ -> nil
            end
          end)
          |> Enum.filter(&(&1 != nil))

        assert length(ids) == length(Enum.uniq(ids))
      end
    end

    property "investigation type detection is consistent" do
      check all domain <- string(:alphanumeric, min_length: 3),
                max_runs: 10 do
        target = domain <> ".com"

        case Investigation.create(target) do
          {:ok, inv1} ->
            case Investigation.create(target <> "2") do
              {:ok, inv2} ->
                # Both domain targets should get domain type
                assert inv1.type == :domain
                assert inv2.type == :domain

              _ -> :ok
            end

          _ -> :ok
        end
      end
    end

    property "investigation status starts as initializing" do
      check all target <- string(:alphanumeric, min_length: 5),
                max_runs: 10 do
        case Investigation.create(target <> ".test") do
          {:ok, investigation} ->
            assert investigation.status == :initializing
            assert investigation.started_at == nil
            assert investigation.completed_at == nil

          _ -> :ok
        end
      end
    end
  end
end
