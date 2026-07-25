defmodule Prismatic.Commands.MetaEvolveCommandTest do
  @moduledoc """
  Regression/coverage tests for `Prismatic.Commands.MetaEvolveCommand` (TACH pillar).

  Scope note: `execute/2` dispatches "status" and non-dry-run "3nl" actions to live
  `Prismatic.AutoEvolve.MetaEvolution.{Orchestrator, Level1, Level2, Level3, State}`
  GenServers that are not started under the application supervision tree. These tests
  deliberately avoid those two live-call paths (to stay fast/isolated and avoid global
  process-name contention with `test/prismatic/autoevolve/meta_evolution_test.exs`) and
  instead exercise every other action handler plus the pure/simulated code paths,
  including the `# ZERO:BARE_RESCUE_OK` guarded arithmetic in `run_breeding_cycle/3`
  (via the "breed" action) and the `ArgumentError`-guarded flag parsing in
  `parse_flags/1` (via `parse_args/1`).
  """

  use ExUnit.Case, async: true

  alias Prismatic.Commands.MetaEvolveCommand

  describe "execute/2 - breed action (run_breeding_cycle/3 arithmetic)" do
    test "computes breeding results deterministically for given population/generations" do
      assert {:ok, data} =
               MetaEvolveCommand.execute("breed",
                 population_size: 20,
                 generations: 5,
                 fitness_threshold: 0.9,
                 format: :json
               )

      assert data.results.variants_generated == 20 * 5
      assert data.results.successful_variants == trunc(20 * 0.3)
      assert data.results.average_fitness == 0.87
      assert data.results.best_fitness == 0.94
      assert data.results.promoted_variants == 3
      assert data.population_size == 20
      assert data.generations == 5
      assert data.fitness_threshold == 0.9
      assert %DateTime{} = data.timestamp
    end

    test "uses default population/generations/fitness_threshold when not supplied" do
      assert {:ok, data} = MetaEvolveCommand.execute("breed", format: :json)

      assert data.population_size == 20
      assert data.generations == 5
      assert data.fitness_threshold == 0.85
      assert data.results.variants_generated == 100
      assert data.results.successful_variants == trunc(20 * 0.3)
    end

    test "handles a zero population size without raising" do
      assert {:ok, data} =
               MetaEvolveCommand.execute("breed",
                 population_size: 0,
                 generations: 5,
                 format: :json
               )

      assert data.results.variants_generated == 0
      assert data.results.successful_variants == 0
    end

    test "returns generic text response for default :text format" do
      assert {:ok, response} =
               MetaEvolveCommand.execute("breed", population_size: 10, generations: 2)

      assert is_binary(response)
      assert response =~ "Meta-Evolution Operation Completed"
    end
  end

  describe "execute/2 - genetic action" do
    test "extracts genetic material with fitness scores (json format)" do
      assert {:ok, data} = MetaEvolveCommand.execute("genetic", scope: "agents", format: :json)

      assert data.scope == "agents"
      assert length(data.traits) == 3
      assert %DateTime{} = data.extraction_timestamp
      assert length(data.fitness_scores) == 3
      assert Enum.all?(data.fitness_scores, &Map.has_key?(&1, :fitness))
    end

    test "defaults scope to ecosystem when not supplied" do
      assert {:ok, data} = MetaEvolveCommand.execute("genetic", format: :json)
      assert data.scope == "ecosystem"
    end
  end

  describe "execute/2 - feedback/heal/amplify/converge/fusion actions" do
    test "feedback integrates and returns completed status" do
      assert {:ok, data} = MetaEvolveCommand.execute("feedback", format: :json)
      assert data.integration_status == :completed
      assert data.feedback_processed.feedback_entries_processed == 15
      assert %DateTime{} = data.timestamp
    end

    test "heal resolves issues and returns completed status" do
      assert {:ok, data} = MetaEvolveCommand.execute("heal", format: :json)
      assert data.healing_status == :completed
      assert data.issues_resolved.issues_resolved == 3
      assert data.issues_resolved.infrastructure_health == 0.98
    end

    test "amplify amplifies patterns for a given scope" do
      assert {:ok, data} =
               MetaEvolveCommand.execute("amplify", scope: "workflows", format: :json)

      assert data.amplification_status == :completed
      assert data.scope == "workflows"
      assert data.patterns_amplified.patterns_amplified == 3
    end

    test "converge merges branches using a given strategy" do
      assert {:ok, data} =
               MetaEvolveCommand.execute("converge", strategy: "diversity_first", format: :json)

      assert data.convergence_status == :completed
      assert data.strategy == "diversity_first"
      assert data.branches_merged.branches_merged == 2
    end

    test "converge defaults strategy to best_fitness" do
      assert {:ok, data} = MetaEvolveCommand.execute("converge", format: :json)
      assert data.strategy == "best_fitness"
    end

    test "fusion runs mycelial-mendel fusion cycle" do
      assert {:ok, data} = MetaEvolveCommand.execute("fusion", format: :json)
      assert data.fusion_status == :completed
      assert data.fusion_results.fusion_effectiveness == 0.84
    end

    test "feedback/heal/amplify/converge/fusion all return generic text in :text format" do
      for action <- ["feedback", "heal", "amplify", "converge", "fusion"] do
        assert {:ok, response} = MetaEvolveCommand.execute(action)
        assert is_binary(response), "expected #{action} to return text, got: #{inspect(response)}"
        assert response =~ "Meta-Evolution Operation Completed"
      end
    end
  end

  describe "execute/2 - introspect action" do
    test "computes effectiveness score from analysis (json format)" do
      assert {:ok, data} =
               MetaEvolveCommand.execute("introspect",
                 depth: "deep",
                 scope: "agents",
                 format: :json
               )

      assert data.depth == "deep"
      assert data.scope == "agents"
      assert_in_delta data.effectiveness_score, 0.986, 0.0001
      assert is_list(data.recommendations)
      assert length(data.recommendations) == 3
      assert data.analysis.health_score == 0.92
    end

    test "defaults depth/scope when not supplied" do
      assert {:ok, data} = MetaEvolveCommand.execute("introspect", format: :json)
      assert data.depth == "standard"
      assert data.scope == "ecosystem"
    end
  end

  describe "execute/2 - 3nl action (dry-run preview, no GenServer required)" do
    test "previews 3nl evolution without side effects" do
      assert {:ok, data} =
               MetaEvolveCommand.execute("3nl",
                 level: 2,
                 iterations: 7,
                 dry_run: true,
                 format: :json
               )

      assert data.level == 2
      assert data.iterations == 7
      assert data.estimated_duration_ms == 7 * 1000 * 2
      assert data.dry_run == true
      assert is_list(data.expected_improvements)
    end

    test "defaults level to 1 and iterations to 10 when dry-running" do
      assert {:ok, data} = MetaEvolveCommand.execute("3nl", dry_run: true, format: :json)
      assert data.level == 1
      assert data.iterations == 10
      assert data.estimated_duration_ms == 10 * 1000 * 1
    end
  end

  describe "execute/2 - unknown action and error propagation" do
    test "returns unknown_action error for an unrecognized action" do
      assert {:error, {:unknown_action, "bogus"}} = MetaEvolveCommand.execute("bogus")
    end

    test "returns unknown_action error regardless of requested format" do
      assert {:error, {:unknown_action, "bogus"}} =
               MetaEvolveCommand.execute("bogus", format: :json)
    end
  end

  describe "parse_args/1 (parse_flags/1 ArgumentError-guarded flag parsing)" do
    test "parses a bare action with no flags" do
      assert {:ok, {"status", []}} = MetaEvolveCommand.parse_args("/meta-evolve status")
    end

    test "parses string-valued flags" do
      assert {:ok, {"introspect", flags}} =
               MetaEvolveCommand.parse_args("/meta-evolve introspect --depth deep --scope agents")

      assert Keyword.get(flags, :depth) == "deep"
      assert Keyword.get(flags, :scope) == "agents"
    end

    test "parses integer-valued flags for level/iterations" do
      assert {:ok, {"3nl", flags}} =
               MetaEvolveCommand.parse_args("/meta-evolve 3nl --level 2 --iterations 10")

      assert Keyword.get(flags, :level) == 2
      assert Keyword.get(flags, :iterations) == 10
      assert is_integer(Keyword.get(flags, :level))
      assert is_integer(Keyword.get(flags, :iterations))
    end

    test "handles a boolean flag without a following value" do
      assert {:ok, {"3nl", flags}} = MetaEvolveCommand.parse_args("/meta-evolve 3nl --dry_run")
      assert Keyword.get(flags, :dry_run) == true
    end

    test "returns invalid_args for an empty command string" do
      assert {:error, :invalid_args} = MetaEvolveCommand.parse_args("/meta-evolve")
      assert {:error, :invalid_args} = MetaEvolveCommand.parse_args("/meta-evolve   ")
    end

    test "handles case-insensitive /meta-evolve prefix" do
      assert {:ok, {"status", []}} = MetaEvolveCommand.parse_args("/META-EVOLVE status")
      assert {:ok, {"status", []}} = MetaEvolveCommand.parse_args("/Meta-Evolve status")
    end
  end

  describe "help/0" do
    test "documents all actions and common options" do
      help = MetaEvolveCommand.help()

      assert is_binary(help)
      assert help =~ "/meta-evolve"
      assert help =~ "status"
      assert help =~ "introspect"
      assert help =~ "breed"
      assert help =~ "genetic"
      assert help =~ "feedback"
      assert help =~ "heal"
      assert help =~ "amplify"
      assert help =~ "converge"
      assert help =~ "fusion"
      assert help =~ "--level"
      assert help =~ "--iterations"
      assert help =~ "3NL Levels"
    end
  end
end
