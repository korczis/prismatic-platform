defmodule Prismatic.AIAD.BootstrapServicePropertyTest do
  @moduledoc """
  Phase 5B TACH coverage — property-based tests for
  `Prismatic.AIAD.BootstrapService`.

  Focus areas:
  - ETS-backed lookups return `{:error, :not_found}` rather than crashing
    when tables are missing or keys are absent.
  - `health/0` always returns a map with the contract keys.
  - `search_agents/1` honors the criteria invariants (when ETS empty → []).
  - `list_agents/0`, `list_commands/0` return lists regardless of ETS state.
  - Public API arity surface compiles and is callable.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  @moduletag :aiad_phase5b_coverage

  alias Prismatic.AIAD.BootstrapService

  describe "module surface" do
    test "exports the expected public functions" do
      assert Code.ensure_loaded?(BootstrapService)
      exports = BootstrapService.__info__(:functions)

      for fa <- [
            {:get_agent, 1},
            {:list_agents, 0},
            {:search_agents, 1},
            {:get_command, 1},
            {:list_commands, 0},
            {:get_policy, 1},
            {:health, 0},
            {:reload, 0},
            {:ready?, 0}
          ] do
        assert fa in exports, "missing #{inspect(fa)}"
      end
    end
  end

  describe "ETS lookup contract (no service running)" do
    property "get_agent/1 returns {:error, :not_found} for arbitrary ids" do
      check all(id <- string(:alphanumeric, min_length: 1, max_length: 40), max_runs: 50) do
        assert {:error, :not_found} = BootstrapService.get_agent(id)
      end
    end

    property "get_command/1 returns {:error, :not_found} for arbitrary names" do
      check all(name <- string(:alphanumeric, min_length: 1, max_length: 40), max_runs: 50) do
        assert {:error, :not_found} = BootstrapService.get_command(name)
      end
    end

    property "get_policy/1 returns {:error, :not_found} for arbitrary names" do
      check all(name <- string(:alphanumeric, min_length: 1, max_length: 40), max_runs: 50) do
        assert {:error, :not_found} = BootstrapService.get_policy(name)
      end
    end
  end

  describe "list functions" do
    test "list_agents/0 and list_commands/0 always return a list" do
      assert is_list(BootstrapService.list_agents())
      assert is_list(BootstrapService.list_commands())
    end

    property "search_agents/1 returns a (possibly empty) list of maps" do
      check all(
              cap <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 25
            ) do
        results = BootstrapService.search_agents(capability: cap)
        assert is_list(results)
        Enum.each(results, fn agent -> assert is_map(agent) end)
      end
    end
  end

  describe "health/0 contract" do
    test "returns a map with documented keys" do
      h = BootstrapService.health()
      assert is_map(h)
      assert Map.has_key?(h, :status)
      assert Map.has_key?(h, :agents)
      assert Map.has_key?(h, :commands)
      assert Map.has_key?(h, :policies)
      assert Map.has_key?(h, :ready)
    end
  end
end
