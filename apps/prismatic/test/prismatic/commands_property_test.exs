defmodule Prismatic.CommandsPropertyTest do
  @moduledoc """
  Phase 5B TACH coverage — property-based tests for `Prismatic.Commands`.

  Focus areas:
  - `.md` filter correctness (must reject non-`.md` files including `.cmd.md`
    variants whose stripped id still survives)
  - Schema invariants on returned command maps (`:id`, `:name`, `:source`,
    `:type`, `:path`)
  - Deduplication invariant of `list_all/0`
  - Category filtering correctness against patterns
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  @moduletag :aiad_phase5b_coverage

  alias Prismatic.Commands

  describe "list_all/0 schema invariants" do
    property "every returned command exposes the required keys" do
      commands = Commands.list_all()

      check all(_ <- constant(:ok), max_runs: 1) do
        for cmd <- commands do
          assert is_map(cmd)
          assert Map.has_key?(cmd, :id)
          assert Map.has_key?(cmd, :name)
          assert Map.has_key?(cmd, :source)
          assert Map.has_key?(cmd, :type)
          assert Map.has_key?(cmd, :path)
          assert String.starts_with?(cmd.name, "/")
          assert cmd.type == :slash_command
          assert cmd.source in [:aiad, :claude]
        end
      end
    end

    property "list_all/0 is deduplicated by :id" do
      check all(_ <- constant(:ok), max_runs: 1) do
        commands = Commands.list_all()
        ids = Enum.map(commands, & &1.id)
        assert ids == Enum.uniq(ids)
      end
    end
  end

  describe "filter correctness" do
    property "aiad commands always end with .md and never .cmd.md leftover" do
      check all(_ <- constant(:ok), max_runs: 1) do
        for cmd <- Commands.list_aiad_commands() do
          assert String.ends_with?(cmd.path, ".md")
          refute String.ends_with?(cmd.id, ".md")
        end
      end
    end

    property "claude commands always end with .md and have :claude source" do
      check all(_ <- constant(:ok), max_runs: 1) do
        for cmd <- Commands.list_claude_commands() do
          assert String.ends_with?(cmd.path, ".md")
          assert cmd.source == :claude
        end
      end
    end
  end

  describe "category filtering" do
    property "list_by_category/1 only returns commands whose id contains a pattern" do
      patterns = %{
        coordination: ~w(supreme archer orchestrate coordinate),
        quality: ~w(test validate check quality credo dialyzer),
        intelligence: ~w(investigate osint intel ghost delta navy),
        evolution: ~w(evolve heal mega auto seadf),
        development: ~w(code fix refactor optimize implement)
      }

      check all(category <- member_of(Map.keys(patterns)), max_runs: 25) do
        results = Commands.list_by_category(category)
        cat_patterns = patterns[category]

        for cmd <- results do
          id_lower = String.downcase(cmd.id)

          assert Enum.any?(cat_patterns, &String.contains?(id_lower, &1)),
                 "command #{cmd.id} not matching any #{category} pattern"
        end
      end
    end

    property "unknown categories return empty list" do
      check all(unknown <- atom(:alphanumeric), max_runs: 25) do
        if unknown not in [:coordination, :quality, :intelligence, :evolution, :development] do
          assert Commands.list_by_category(unknown) == []
        end
      end
    end
  end

  describe "get/1" do
    property "get/1 returns :not_found for ids that are not in list_all/0" do
      check all(random_id <- string(:alphanumeric, min_length: 25, max_length: 40), max_runs: 30) do
        ids = MapSet.new(Commands.list_all(), & &1.id)

        unless MapSet.member?(ids, random_id) do
          assert {:error, :not_found} = Commands.get(random_id)
        end
      end
    end
  end
end
