defmodule Prismatic.Dev.Validation.ProfilesTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.{Node, Profiles}

  doctest Profiles

  describe "nodes/0 — registry invariants" do
    test "every node carries absorbed_from provenance" do
      for node <- Profiles.nodes() do
        assert node.absorbed_from != [], "#{node.id} has no provenance"
      end
    end

    test "supersedes always points from a higher profile to a lower one" do
      by_id = Map.new(Profiles.nodes(), &{&1.id, &1})

      for node <- Profiles.nodes(), superseded_id <- node.supersedes do
        superseded = Map.fetch!(by_id, superseded_id)

        assert Node.profile_rank(node.profile) > Node.profile_rank(superseded.profile),
               "#{node.id} (#{node.profile}) must outrank #{superseded_id} (#{superseded.profile})"
      end
    end

    test "requires never crosses to a strictly higher profile" do
      by_id = Map.new(Profiles.nodes(), &{&1.id, &1})

      for node <- Profiles.nodes(), dep_id <- node.requires, Map.has_key?(by_id, dep_id) do
        dep = Map.fetch!(by_id, dep_id)

        assert Node.profile_rank(dep.profile) <= Node.profile_rank(node.profile),
               "#{node.id} requires #{dep_id} from a higher profile — it could never run"
      end
    end

    test "the semantic decisions D1-D3 hold structurally" do
      by_id = Map.new(Profiles.nodes(), &{&1.id, &1})

      # D1: forced compile lives in FULL and supersedes the incremental node.
      assert by_id[:compile_forced].profile == :full
      assert :compile_affected in by_id[:compile_forced].supersedes
      assert by_id[:compile_affected].profile == :fast

      # D2: promo/dd gates are path-scoped.
      assert {:changed_paths, %Regex{}} = by_id[:promo_links].applicability
      assert {:changed_paths, %Regex{}} = by_id[:dd_cases_validate].applicability

      # Merge-result node keeps the #1929-preserving script as implementation
      # and guards against recursion.
      assert {:shell, ["bash", "scripts/ci/quality-merge-result.sh"]} =
               by_id[:merge_result].command

      assert {:env_absent, "PRISMATIC_DEV_IN_MERGE_RESULT"} = by_id[:merge_result].applicability
    end

    test "advisory ratchets stay advisory (Phase promotion is an explicit decision)" do
      by_id = Map.new(Profiles.nodes(), &{&1.id, &1})
      assert by_id[:ratchet_decision_pipeline].class == :advisory
      assert by_id[:ratchet_i18n].class == :advisory
      assert by_id[:credo_advisory].class == :advisory
    end
  end

  describe "for_profile/1" do
    test "cumulative sizes are monotonically non-decreasing" do
      sizes = Enum.map(Node.profiles(), &length(Profiles.for_profile(&1)))
      assert sizes == Enum.sort(sizes)
      assert List.last(sizes) == length(Profiles.nodes())
    end
  end
end
