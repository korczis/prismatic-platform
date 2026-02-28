defmodule PrismaticEmbodiment.CommunityTest do
  use ExUnit.Case, async: true

  alias PrismaticEmbodiment.Community

  describe "load/2" do
    test "loads a community with default options" do
      {:ok, community} = Community.load("test_forum", %{})
      assert %Community{} = community
      assert community.id == "test_forum"
      assert community.name == "test_forum"
      assert community.platform == :custom
      assert community.access_level == :public
      assert community.member_count == 0
      assert community.topics == []
      assert community.metadata == %{}
      assert %DateTime{} = community.loaded_at
    end

    test "loads with explicit platform" do
      {:ok, community} = Community.load("elixir", %{platform: :discourse})
      assert community.platform == :discourse
    end

    test "loads with all platforms" do
      platforms = [
        :discourse,
        :reddit,
        :slack,
        :discord,
        :matrix,
        :telegram,
        :github,
        :gitlab,
        :stack_overflow,
        :custom
      ]

      for platform <- platforms do
        {:ok, community} = Community.load("test_#{platform}", %{platform: platform})
        assert community.platform == platform
      end
    end

    test "loads with custom name" do
      {:ok, community} = Community.load("test_id", %{name: "My Test Forum"})
      assert community.id == "test_id"
      assert community.name == "My Test Forum"
    end

    test "loads with access level" do
      {:ok, community} = Community.load("private_forum", %{access_level: :private})
      assert community.access_level == :private
    end

    test "loads with member count" do
      {:ok, community} = Community.load("big_forum", %{member_count: 50_000})
      assert community.member_count == 50_000
    end

    test "loads with topics" do
      topics = ["elixir", "erlang", "otp"]
      {:ok, community} = Community.load("tech_forum", %{topics: topics})
      assert community.topics == topics
    end

    test "loads with metadata" do
      meta = %{region: "EU", language: "en"}
      {:ok, community} = Community.load("forum", %{metadata: meta})
      assert community.metadata == meta
    end

    test "includes default norms when include_norms is true" do
      {:ok, community} = Community.load("forum", %{include_norms: true})
      assert is_list(community.norms)
      assert length(community.norms) == 3
    end

    test "excludes norms when include_norms is false" do
      {:ok, community} = Community.load("forum", %{include_norms: false})
      assert community.norms == []
    end

    test "includes empty authorities by default" do
      {:ok, community} = Community.load("forum", %{})
      assert community.authorities == []
    end

    test "excludes authorities when include_authorities is false" do
      {:ok, community} = Community.load("forum", %{include_authorities: false})
      assert community.authorities == []
    end

    test "infers hierarchical structure for discourse" do
      {:ok, community} = Community.load("forum", %{platform: :discourse})
      assert community.structure_type == :hierarchical
    end

    test "infers hierarchical structure for reddit" do
      {:ok, community} = Community.load("forum", %{platform: :reddit})
      assert community.structure_type == :hierarchical
    end

    test "infers network structure for slack" do
      {:ok, community} = Community.load("workspace", %{platform: :slack})
      assert community.structure_type == :network
    end

    test "infers hybrid structure for discord" do
      {:ok, community} = Community.load("server", %{platform: :discord})
      assert community.structure_type == :hybrid
    end

    test "infers flat structure for telegram" do
      {:ok, community} = Community.load("group", %{platform: :telegram})
      assert community.structure_type == :flat
    end

    test "infers network structure for matrix" do
      {:ok, community} = Community.load("room", %{platform: :matrix})
      assert community.structure_type == :network
    end

    test "infers hierarchical structure for github" do
      {:ok, community} = Community.load("repo", %{platform: :github})
      assert community.structure_type == :hierarchical
    end

    test "infers hierarchical structure for gitlab" do
      {:ok, community} = Community.load("project", %{platform: :gitlab})
      assert community.structure_type == :hierarchical
    end

    test "infers hierarchical structure for stack_overflow" do
      {:ok, community} = Community.load("tag", %{platform: :stack_overflow})
      assert community.structure_type == :hierarchical
    end

    test "uses explicit structure_type when provided" do
      {:ok, community} =
        Community.load("forum", %{platform: :discourse, structure_type: :flat})

      assert community.structure_type == :flat
    end
  end

  describe "get_structure/1" do
    test "returns structure for hierarchical community" do
      {:ok, community} = Community.load("forum", %{platform: :discourse})
      {:ok, structure} = Community.get_structure(community)
      assert structure.type == :hierarchical
      assert structure.hierarchy_depth == 3
      assert is_map(structure.role_distribution)
      assert is_list(structure.subgroups)
      assert is_map(structure.communication_patterns)
    end

    test "returns structure for flat community" do
      {:ok, community} = Community.load("chat", %{platform: :telegram})
      {:ok, structure} = Community.get_structure(community)
      assert structure.type == :flat
      assert structure.hierarchy_depth == 1
    end

    test "returns structure for network community" do
      {:ok, community} = Community.load("workspace", %{platform: :slack})
      {:ok, structure} = Community.get_structure(community)
      assert structure.type == :network
      assert structure.hierarchy_depth == 1
    end

    test "returns structure for hybrid community" do
      {:ok, community} = Community.load("server", %{platform: :discord})
      {:ok, structure} = Community.get_structure(community)
      assert structure.type == :hybrid
      assert structure.hierarchy_depth == 2
    end

    test "communication patterns identify threaded platforms" do
      {:ok, community} = Community.load("forum", %{platform: :discourse})
      {:ok, structure} = Community.get_structure(community)
      assert structure.communication_patterns.threaded == true
    end

    test "communication patterns identify synchronous platforms" do
      {:ok, community} = Community.load("chat", %{platform: :slack})
      {:ok, structure} = Community.get_structure(community)
      assert structure.communication_patterns.synchronous == true
    end

    test "communication patterns identify direct messaging platforms" do
      {:ok, community} = Community.load("chat", %{platform: :discord})
      {:ok, structure} = Community.get_structure(community)
      assert structure.communication_patterns.direct_messaging == true
    end

    test "subgroups are derived from topics" do
      topics = ["elixir", "erlang"]
      {:ok, community} = Community.load("forum", %{topics: topics})
      {:ok, structure} = Community.get_structure(community)
      assert length(structure.subgroups) == 2
      assert Enum.at(structure.subgroups, 0).topic == "elixir"
      assert Enum.at(structure.subgroups, 1).topic == "erlang"
    end

    test "primary channel varies by platform" do
      platforms_channels = [
        {:discourse, :forum_posts},
        {:reddit, :submissions},
        {:slack, :channels},
        {:discord, :channels},
        {:matrix, :rooms},
        {:telegram, :messages},
        {:github, :issues},
        {:gitlab, :issues},
        {:stack_overflow, :questions},
        {:custom, :posts}
      ]

      for {platform, expected_channel} <- platforms_channels do
        {:ok, community} = Community.load("test", %{platform: platform})
        {:ok, structure} = Community.get_structure(community)
        assert structure.communication_patterns.primary_channel == expected_channel,
               "Expected #{expected_channel} for #{platform}, got #{structure.communication_patterns.primary_channel}"
      end
    end
  end

  describe "identify_authorities/2" do
    test "returns empty list for community with no authorities" do
      {:ok, community} = Community.load("empty_forum", %{})
      {:ok, authorities} = Community.identify_authorities(community)
      assert authorities == []
    end

    test "filters authorities by min_influence" do
      {:ok, community} = Community.load("forum", %{})

      community = %{
        community
        | authorities: [
            %{user_id: "u1", role: :admin, influence_score: 0.9, authority_type: :formal},
            %{user_id: "u2", role: :mod, influence_score: 0.3, authority_type: :formal},
            %{user_id: "u3", role: :expert, influence_score: 0.7, authority_type: :technical}
          ]
      }

      {:ok, authorities} = Community.identify_authorities(community, %{min_influence: 0.5})
      assert length(authorities) == 2
      assert Enum.all?(authorities, fn a -> a.influence_score >= 0.5 end)
    end

    test "filters authorities by authority_types" do
      {:ok, community} = Community.load("forum", %{})

      community = %{
        community
        | authorities: [
            %{user_id: "u1", role: :admin, influence_score: 0.9, authority_type: :formal},
            %{user_id: "u2", role: :expert, influence_score: 0.8, authority_type: :technical},
            %{user_id: "u3", role: :leader, influence_score: 0.7, authority_type: :social}
          ]
      }

      {:ok, authorities} =
        Community.identify_authorities(community, %{authority_types: [:technical]})

      assert length(authorities) == 1
      assert hd(authorities).user_id == "u2"
    end

    test "sorts authorities by influence score descending" do
      {:ok, community} = Community.load("forum", %{})

      community = %{
        community
        | authorities: [
            %{user_id: "u1", role: :mod, influence_score: 0.6, authority_type: :formal},
            %{user_id: "u2", role: :admin, influence_score: 0.9, authority_type: :formal},
            %{user_id: "u3", role: :expert, influence_score: 0.75, authority_type: :formal}
          ]
      }

      {:ok, authorities} = Community.identify_authorities(community)
      scores = Enum.map(authorities, & &1.influence_score)
      assert scores == Enum.sort(scores, :desc)
    end

    test "respects limit option" do
      {:ok, community} = Community.load("forum", %{})

      community = %{
        community
        | authorities:
            Enum.map(1..10, fn i ->
              %{
                user_id: "u#{i}",
                role: :member,
                influence_score: 0.5 + i * 0.01,
                authority_type: :formal
              }
            end)
      }

      {:ok, authorities} = Community.identify_authorities(community, %{limit: 3})
      assert length(authorities) == 3
    end
  end

  describe "detect_norms/2" do
    test "returns all norms by default" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, norms} = Community.detect_norms(community)
      assert length(norms) == 3
    end

    test "filters to only explicit norms" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, norms} = Community.detect_norms(community, %{include_implicit: false})
      assert Enum.all?(norms, fn n -> n.type == :explicit end)
      assert length(norms) == 2
    end

    test "filters to only implicit norms" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, norms} = Community.detect_norms(community, %{include_explicit: false})
      assert Enum.all?(norms, fn n -> n.type == :implicit end)
      assert length(norms) == 1
    end

    test "returns empty list when both types excluded" do
      {:ok, community} = Community.load("forum", %{})

      {:ok, norms} =
        Community.detect_norms(community, %{include_implicit: false, include_explicit: false})

      assert norms == []
    end

    test "norms have expected structure" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, norms} = Community.detect_norms(community)

      for norm <- norms do
        assert is_binary(norm.id)
        assert norm.type in [:explicit, :implicit]
        assert is_binary(norm.description)
        assert norm.enforcement in [:strict, :moderate, :loose]
        assert is_list(norm.examples)
      end
    end
  end

  describe "map_ontology/1" do
    test "returns ontology map for community" do
      {:ok, community} = Community.load("forum", %{topics: ["elixir", "erlang"]})
      {:ok, ontology_map} = Community.map_ontology(community)
      assert Map.has_key?(ontology_map, :concepts)
      assert Map.has_key?(ontology_map, :relationships)
      assert Map.has_key?(ontology_map, :terminology)
      assert Map.has_key?(ontology_map, :value_markers)
    end

    test "concepts are derived from topics" do
      topics = ["ai", "ml"]
      {:ok, community} = Community.load("forum", %{topics: topics})
      {:ok, ontology_map} = Community.map_ontology(community)
      concept_names = Enum.map(ontology_map.concepts, & &1.name)
      assert "ai" in concept_names
      assert "ml" in concept_names
    end

    test "value markers are derived from norms" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, ontology_map} = Community.map_ontology(community)
      assert length(ontology_map.value_markers) == 3

      values = Enum.map(ontology_map.value_markers, & &1.value)
      assert :respect in values
      assert :focus in values
      assert :rigor in values
    end

    test "value marker importance scores reflect enforcement level" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, ontology_map} = Community.map_ontology(community)

      strict_markers =
        Enum.filter(ontology_map.value_markers, fn m ->
          norm = Enum.find(community.norms, fn n -> n.id == m.norm_id end)
          norm && norm.enforcement == :strict
        end)

      for marker <- strict_markers do
        assert marker.importance == 1.0
      end
    end

    test "returns empty concepts for community with no topics" do
      {:ok, community} = Community.load("forum", %{topics: []})
      {:ok, ontology_map} = Community.map_ontology(community)
      assert ontology_map.concepts == []
    end

    test "relationships default to empty list" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, ontology_map} = Community.map_ontology(community)
      assert ontology_map.relationships == []
    end

    test "terminology defaults to empty list" do
      {:ok, community} = Community.load("forum", %{})
      {:ok, ontology_map} = Community.map_ontology(community)
      assert ontology_map.terminology == []
    end
  end
end
