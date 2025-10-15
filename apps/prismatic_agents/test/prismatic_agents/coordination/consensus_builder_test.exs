defmodule PrismaticAgents.Coordination.ConsensusBuilderTest do
  use ExUnit.Case, async: true

  alias PrismaticAgents.Coordination.ConsensusBuilder

  @opinion1 %{
    agent_id: "agent1",
    opinion: "Use PostgreSQL",
    confidence: 0.95,
    authority: :strategic,
    metadata: %{}
  }
  @opinion2 %{
    agent_id: "agent2",
    opinion: "Consider PostgreSQL or MySQL",
    confidence: 0.85,
    authority: :specialist,
    metadata: %{}
  }
  @opinion3 %{
    agent_id: "agent3",
    opinion: "PostgreSQL preferred",
    confidence: 0.90,
    authority: :specialist,
    metadata: %{}
  }
  @contradict1 %{
    agent_id: "agent4",
    opinion: "Yes, use Redis",
    confidence: 0.8,
    authority: :standard,
    metadata: %{}
  }
  @contradict2 %{
    agent_id: "agent5",
    opinion: "No, avoid Redis",
    confidence: 0.7,
    authority: :standard,
    metadata: %{}
  }

  describe "build_consensus/2" do
    test "returns consensus for weighted majority" do
      opinions = [@opinion1, @opinion2, @opinion3]
      assert {:ok, consensus} = ConsensusBuilder.build_consensus(opinions, algorithm: :weighted_majority)
      assert consensus.consensus_opinion =~ "PostgreSQL"
      assert consensus.consensus_score > 0.5
      assert consensus.supporting_agents == 3
      assert consensus.dissenting_agents == 0
      assert consensus.algorithm == :weighted_majority
    end

    test "returns error for insufficient consensus" do
      opinions = [
        %{@opinion1 | confidence: 0.4},
        %{@opinion2 | confidence: 0.3},
        %{@opinion3 | confidence: 0.2}
      ]
      assert {:error, {:insufficient_consensus, score, min}} =
               ConsensusBuilder.build_consensus(opinions, algorithm: :weighted_majority, min_agreement: 0.9)
      assert score < min
    end

    test "returns error for unknown algorithm" do
      opinions = [@opinion1, @opinion2]
      assert {:error, {:unknown_algorithm, :not_real}} =
               ConsensusBuilder.build_consensus(opinions, algorithm: :not_real)
    end

    test "returns error for no opinions" do
      assert {:error, :no_opinions} = ConsensusBuilder.build_consensus([])
    end

    test "returns single opinion consensus" do
      assert {:ok, consensus} = ConsensusBuilder.build_consensus([@opinion1])
      assert consensus.consensus_opinion == @opinion1.opinion
      assert consensus.supporting_agents == 1
      assert consensus.dissenting_agents == 0
      assert consensus.algorithm == :single_opinion
    end
  end

  describe "identify_conflicts/1" do
    test "detects direct contradictions" do
      opinions = [@contradict1, @contradict2]
      conflicts = ConsensusBuilder.identify_conflicts(opinions)
      assert length(conflicts) == 1
      conflict = hd(conflicts)
      assert conflict.severity in [:low, :medium, :high, :critical]
      assert conflict.resolution_strategy in [:escalate, :authority_override, :confidence_weighted, :majority_vote]
    end

    test "returns empty list when no conflicts" do
      opinions = [@opinion1, @opinion2]
      assert ConsensusBuilder.identify_conflicts(opinions) == []
    end
  end

  describe "resolve_conflict/2" do
    test "resolves by authority_override" do
      opinions = [
        %{@opinion1 | authority: :strategic, confidence: 0.7},
        %{@opinion2 | authority: :standard, confidence: 0.9}
      ]
      [conflict] = ConsensusBuilder.identify_conflicts(opinions)
      assert {:ok, winner} = ConsensusBuilder.resolve_conflict(conflict, :authority_override)
      assert winner.authority == :strategic
    end

    test "resolves by majority_vote" do
      opinions = [
        %{@opinion1 | opinion: "A"},
        %{@opinion2 | opinion: "A"},
        %{@opinion3 | opinion: "B"}
      ]
      conflict = %{
        topic: "test",
        opinions: opinions,
        severity: :medium,
        resolution_strategy: :majority_vote
      }
      assert {:ok, winner} = ConsensusBuilder.resolve_conflict(conflict, :majority_vote)
      assert winner.opinion in ["A", "B"]
    end

    test "resolves by confidence_weighted" do
      opinions = [
        %{@opinion1 | confidence: 0.6},
        %{@opinion2 | confidence: 0.9}
      ]
      conflict = %{
        topic: "test",
        opinions: opinions,
        severity: :medium,
        resolution_strategy: :confidence_weighted
      }
      assert {:ok, winner} = ConsensusBuilder.resolve_conflict(conflict, :confidence_weighted)
      assert winner.confidence == 0.9
    end

    test "returns escalate for unknown strategy" do
      opinions = [@opinion1, @opinion2]
      conflict = %{
        topic: "test",
        opinions: opinions,
        severity: :medium,
        resolution_strategy: :unknown
      }
      assert {:error, {:unknown_strategy, :unknown}} = ConsensusBuilder.resolve_conflict(conflict, :unknown)
    end
  end
end
