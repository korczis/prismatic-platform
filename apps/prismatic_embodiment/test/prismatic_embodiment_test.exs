defmodule PrismaticEmbodimentTest do
  use ExUnit.Case, async: true

  alias PrismaticEmbodiment.Community

  describe "version/0" do
    test "returns the current version string" do
      assert PrismaticEmbodiment.version() == "0.1.0"
    end

    test "returns a binary" do
      assert is_binary(PrismaticEmbodiment.version())
    end
  end

  describe "status/0" do
    test "returns a map with version" do
      status = PrismaticEmbodiment.status()
      assert status.version == "0.1.0"
    end

    test "returns capabilities list" do
      status = PrismaticEmbodiment.status()
      assert is_list(status.capabilities)
      assert :community_analysis in status.capabilities
      assert :presence_analysis in status.capabilities
      assert :reputation_tracking in status.capabilities
      assert :language_adaptation in status.capabilities
      assert :trust_analysis in status.capabilities
      assert :ontology_extraction in status.capabilities
    end

    test "returns limitations list" do
      status = PrismaticEmbodiment.status()
      assert is_list(status.limitations)
      assert :no_persistent_identity in status.limitations
      assert :no_social_memory in status.limitations
      assert :no_autonomous_posting in status.limitations
      assert :read_only_operations in status.limitations
    end

    test "returns safety constraints all set to false" do
      status = PrismaticEmbodiment.status()
      assert status.safety_constraints.persistent_presence == false
      assert status.safety_constraints.autonomous_interaction == false
      assert status.safety_constraints.identity_persistence == false
    end

    test "includes a timestamp" do
      status = PrismaticEmbodiment.status()
      assert %DateTime{} = status.timestamp
    end
  end

  describe "enter_community/2" do
    test "successfully creates a community context with valid id" do
      {:ok, context} = PrismaticEmbodiment.enter_community("test_forum", %{})
      assert is_binary(context.id)
      assert String.starts_with?(context.id, "ctx_test_forum_")
      assert %Community{} = context.community
      assert context.metadata == %{}
      assert %DateTime{} = context.created_at
    end

    test "creates context with platform option" do
      {:ok, context} =
        PrismaticEmbodiment.enter_community("elixir_forum", %{platform: :discourse})

      assert context.community.platform == :discourse
    end

    test "creates context with metadata" do
      meta = %{source: "test", priority: :high}

      {:ok, context} =
        PrismaticEmbodiment.enter_community("forum", %{metadata: meta})

      assert context.metadata == meta
    end

    test "generates unique context ids for same community" do
      {:ok, ctx1} = PrismaticEmbodiment.enter_community("same_forum", %{})
      {:ok, ctx2} = PrismaticEmbodiment.enter_community("same_forum", %{})
      assert ctx1.id != ctx2.id
    end

    test "context id contains community id" do
      {:ok, context} = PrismaticEmbodiment.enter_community("my_community", %{})
      assert String.contains?(context.id, "my_community")
    end
  end

  describe "build_presence/2" do
    setup do
      {:ok, context} = PrismaticEmbodiment.enter_community("presence_test", %{})
      %{context: context}
    end

    test "returns presence analysis for valid context", %{context: context} do
      {:ok, presence} = PrismaticEmbodiment.build_presence(context, %{})
      assert Map.has_key?(presence, :activity_patterns)
      assert Map.has_key?(presence, :engagement_metrics)
      assert Map.has_key?(presence, :temporal_patterns)
      assert Map.has_key?(presence, :consistency_score)
      assert Map.has_key?(presence, :presence_strength)
      assert %DateTime{} = presence.analyzed_at
    end

    test "returns presence with timeframe option", %{context: context} do
      {:ok, presence} = PrismaticEmbodiment.build_presence(context, %{timeframe: :week})
      assert is_list(presence.activity_patterns)
    end

    test "returns error for invalid context" do
      invalid_context = %{id: nil, community: nil, created_at: DateTime.utc_now()}
      assert {:error, :invalid_context} = PrismaticEmbodiment.build_presence(invalid_context, %{})
    end

    test "returns error for missing context keys" do
      assert {:error, :invalid_context} = PrismaticEmbodiment.build_presence(%{}, %{})
    end
  end

  describe "accumulate_reputation/3" do
    setup do
      {:ok, context} = PrismaticEmbodiment.enter_community("rep_test", %{})
      %{context: context}
    end

    test "returns reputation analysis for valid context and user", %{context: context} do
      {:ok, reputation} = PrismaticEmbodiment.accumulate_reputation(context, "user_42", %{})
      assert Map.has_key?(reputation, :total_score)
      assert Map.has_key?(reputation, :user_id)
      assert reputation.user_id == "user_42"
      assert Map.has_key?(reputation, :percentile)
      assert Map.has_key?(reputation, :metrics)
      assert Map.has_key?(reputation, :trajectory)
      assert Map.has_key?(reputation, :authority_domains)
    end

    test "returns error for invalid context" do
      assert {:error, :invalid_context} =
               PrismaticEmbodiment.accumulate_reputation(%{}, "user_1", %{})
    end

    test "reputation contains numeric total_score", %{context: context} do
      {:ok, reputation} = PrismaticEmbodiment.accumulate_reputation(context, "user_99", %{})
      assert is_number(reputation.total_score)
    end

    test "reputation contains metrics list", %{context: context} do
      {:ok, reputation} =
        PrismaticEmbodiment.accumulate_reputation(context, "user_5", %{
          metrics: [:karma, :endorsements]
        })

      assert is_list(reputation.metrics)
      metric_types = Enum.map(reputation.metrics, & &1.type)
      assert :karma in metric_types
      assert :endorsements in metric_types
    end
  end

  describe "adapt_language/2" do
    setup do
      {:ok, context} = PrismaticEmbodiment.enter_community("lang_test", %{platform: :discourse})
      %{context: context}
    end

    test "returns language adaptation for valid context", %{context: context} do
      {:ok, adaptation} = PrismaticEmbodiment.adapt_language(context, %{})
      assert Map.has_key?(adaptation, :terminology)
      assert Map.has_key?(adaptation, :slang)
      assert Map.has_key?(adaptation, :abbreviations)
      assert Map.has_key?(adaptation, :formality_profile)
      assert Map.has_key?(adaptation, :tone_profile)
      assert Map.has_key?(adaptation, :communication_patterns)
    end

    test "returns error for invalid context" do
      assert {:error, :invalid_context} = PrismaticEmbodiment.adapt_language(%{}, %{})
    end

    test "terminology is a list", %{context: context} do
      {:ok, adaptation} = PrismaticEmbodiment.adapt_language(context, %{})
      assert is_list(adaptation.terminology)
    end
  end

  describe "extract_ontology/2" do
    test "returns error for invalid context" do
      assert {:error, :invalid_context} = PrismaticEmbodiment.extract_ontology(%{}, %{})
    end

    test "extract_ontology validates context before calling Ontology.extract" do
      # The facade extract_ontology/2 passes map opts to Ontology.extract/2 which
      # expects keyword opts. The invalid context path short-circuits before that call.
      invalid = %{other: "data"}
      assert {:error, :invalid_context} = PrismaticEmbodiment.extract_ontology(invalid, %{})
    end

    test "extract_ontology raises when Ontology.extract receives map opts" do
      # This documents a known interface mismatch: the facade passes map opts
      # but Ontology.extract/2 expects keyword opts (uses Keyword.get).
      {:ok, context} =
        PrismaticEmbodiment.enter_community("onto_test", %{platform: :github})

      assert_raise FunctionClauseError, fn ->
        PrismaticEmbodiment.extract_ontology(context, %{})
      end
    end
  end

  describe "analyze_trust/1" do
    setup do
      {:ok, context} =
        PrismaticEmbodiment.enter_community("trust_test", %{
          platform: :discourse,
          member_count: 500
        })

      %{context: context}
    end

    test "returns trust analysis for valid context", %{context: context} do
      {:ok, analysis} = PrismaticEmbodiment.analyze_trust(context)
      assert is_float(analysis.overall_trust)
      assert analysis.overall_trust >= 0.0
      assert analysis.overall_trust <= 1.0
      assert Map.has_key?(analysis, :trust_network)
      assert Map.has_key?(analysis, :authority_figures)
      assert Map.has_key?(analysis, :trust_indicators)
    end

    test "trust network contains nodes and edges", %{context: context} do
      {:ok, analysis} = PrismaticEmbodiment.analyze_trust(context)
      assert Map.has_key?(analysis.trust_network, :nodes)
      assert Map.has_key?(analysis.trust_network, :edges)
      assert Map.has_key?(analysis.trust_network, :clusters)
    end

    test "trust indicators include expected types", %{context: context} do
      {:ok, analysis} = PrismaticEmbodiment.analyze_trust(context)
      indicator_names = Enum.map(analysis.trust_indicators, & &1.indicator)
      assert :reputation_distribution in indicator_names
      assert :engagement_consistency in indicator_names
      assert :authority_concentration in indicator_names
      assert :interaction_reciprocity in indicator_names
    end

    test "trust indicator weights sum to 1.0", %{context: context} do
      {:ok, analysis} = PrismaticEmbodiment.analyze_trust(context)
      total_weight = Enum.reduce(analysis.trust_indicators, 0.0, fn i, acc -> acc + i.weight end)
      assert_in_delta total_weight, 1.0, 0.001
    end

    test "returns error for invalid context" do
      assert {:error, :invalid_context} = PrismaticEmbodiment.analyze_trust(%{})
    end

    test "authority figures are sorted by authority score", %{context: context} do
      {:ok, analysis} = PrismaticEmbodiment.analyze_trust(context)
      scores = Enum.map(analysis.authority_figures, & &1.authority_score)
      assert scores == Enum.sort(scores, :desc)
    end
  end
end
