defmodule PrismaticOsintCore.Investigation.OrchestratorTest do
  @moduledoc """
  Tests for the Investigation Orchestrator module.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Investigation.Orchestrator
  alias PrismaticOsintCore.Schemas.Finding

  # =============================================================================
  # Test Source Mock
  # =============================================================================

  defmodule MockSource do
    @moduledoc false

    @behaviour PrismaticOsintCore.Behaviours.Source

    @impl true
    def search(query, opts \\ []) do
      # Simulate a successful search
      target_type = Keyword.get(opts, :target_type, :unknown)

      results = [
        %{
          source: :mock_source,
          source_id: "mock-#{:rand.uniform(1000)}",
          title: "Mock Finding for #{query}",
          url: "https://example.com/#{query}",
          data: %{query: query, target_type: target_type},
          confidence: 0.85,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{mock: true}
        }
      ]

      {:ok, results}
    end

    @impl true
    def get_details(_source_id, _opts \\ []) do
      {:ok, %{details: "mock details"}}
    end

    @impl true
    def health_check do
      :ok
    end

    @impl true
    def rate_limit_info do
      %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
        limit: 100,
        remaining: 99,
        reset_at: nil,
        current_usage: 0.01
      }
    end
  end

  defmodule FailingSource do
    @moduledoc false

    @behaviour PrismaticOsintCore.Behaviours.Source

    @impl true
    def search(_query, _opts \\ []) do
      {:error, :source_unavailable}
    end

    @impl true
    def get_details(_source_id, _opts \\ []) do
      {:error, :not_implemented}
    end

    @impl true
    def health_check do
      {:error, :unhealthy}
    end

    @impl true
    def rate_limit_info do
      %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
        limit: 0,
        remaining: 0,
        reset_at: nil,
        current_usage: 1.0
      }
    end
  end

  # =============================================================================
  # Tests: new/2
  # =============================================================================

  describe "new/2" do
    test "creates investigation with default options" do
      investigation = Orchestrator.new("test@example.com")

      assert investigation.target == "test@example.com"
      assert investigation.target_type == :unknown
      assert investigation.strategy == :standard
      assert investigation.status == :pending
      assert investigation.sources == []
      assert is_binary(investigation.id)
      assert %DateTime{} = investigation.created_at
    end

    test "creates investigation with custom target type" do
      investigation = Orchestrator.new("test@example.com", target_type: :email)

      assert investigation.target_type == :email
    end

    test "creates investigation with quick strategy" do
      investigation = Orchestrator.new("example.com", strategy: :quick)

      assert investigation.strategy == :quick
      assert investigation.max_concurrency == 5
      assert investigation.timeout == 10_000
    end

    test "creates investigation with comprehensive strategy" do
      investigation = Orchestrator.new("example.com", strategy: :comprehensive)

      assert investigation.strategy == :comprehensive
      assert investigation.max_concurrency == 20
      assert investigation.timeout == 60_000
    end

    test "creates investigation with stealth strategy" do
      investigation = Orchestrator.new("example.com", strategy: :stealth)

      assert investigation.strategy == :stealth
      assert investigation.max_concurrency == 1
    end

    test "creates investigation with custom metadata" do
      investigation = Orchestrator.new("example.com", metadata: %{case_id: "case-123"})

      assert investigation.metadata == %{case_id: "case-123"}
    end

    test "generates unique IDs for each investigation" do
      inv1 = Orchestrator.new("target1")
      inv2 = Orchestrator.new("target2")

      assert inv1.id != inv2.id
    end
  end

  # =============================================================================
  # Tests: add_source/2
  # =============================================================================

  describe "add_source/2" do
    test "adds source module to investigation" do
      investigation =
        Orchestrator.new("test@example.com")
        |> Orchestrator.add_source(MockSource)

      assert investigation.sources == [MockSource]
    end

    test "adds multiple sources sequentially" do
      investigation =
        Orchestrator.new("test@example.com")
        |> Orchestrator.add_source(MockSource)
        |> Orchestrator.add_source(FailingSource)

      assert investigation.sources == [MockSource, FailingSource]
    end

    test "raises for module not implementing Source behaviour" do
      assert_raise ArgumentError, ~r/must implement/, fn ->
        Orchestrator.new("test")
        |> Orchestrator.add_source(String)
      end
    end
  end

  # =============================================================================
  # Tests: add_sources/2
  # =============================================================================

  describe "add_sources/2" do
    test "adds multiple sources at once" do
      investigation =
        Orchestrator.new("test@example.com")
        |> Orchestrator.add_sources([MockSource, FailingSource])

      assert investigation.sources == [MockSource, FailingSource]
    end

    test "handles empty list" do
      investigation =
        Orchestrator.new("test@example.com")
        |> Orchestrator.add_sources([])

      assert investigation.sources == []
    end
  end

  # =============================================================================
  # Tests: execute/1
  # =============================================================================

  describe "execute/1" do
    test "returns error when no sources configured" do
      investigation = Orchestrator.new("test@example.com")

      assert {:error, :no_sources_configured} = Orchestrator.execute(investigation)
    end

    test "executes single source successfully" do
      investigation =
        Orchestrator.new("test@example.com", target_type: :email)
        |> Orchestrator.add_source(MockSource)

      {:ok, result} = Orchestrator.execute(investigation)

      assert result.status == :completed
      assert result.target == "test@example.com"
      assert result.sources_queried == 1
      assert length(result.successful_sources) == 1
      assert length(result.failed_sources) == 0
      assert length(result.findings) >= 1
      assert result.total_duration_ms >= 0
    end

    test "executes multiple sources in parallel" do
      investigation =
        Orchestrator.new("test@example.com", target_type: :email)
        |> Orchestrator.add_sources([MockSource, MockSource])

      {:ok, result} = Orchestrator.execute(investigation)

      assert result.status == :completed
      assert result.sources_queried == 2
      assert length(result.successful_sources) == 2
    end

    test "handles source failures gracefully" do
      investigation =
        Orchestrator.new("test@example.com", target_type: :email)
        |> Orchestrator.add_sources([MockSource, FailingSource])

      {:ok, result} = Orchestrator.execute(investigation)

      assert result.status == :partial
      assert length(result.successful_sources) == 1
      assert length(result.failed_sources) == 1
    end

    test "returns partial status when all sources fail" do
      investigation =
        Orchestrator.new("test@example.com", target_type: :email)
        |> Orchestrator.add_source(FailingSource)

      {:ok, result} = Orchestrator.execute(investigation)

      assert result.status == :failed
      assert length(result.findings) == 0
    end

    test "includes timing information in result" do
      investigation =
        Orchestrator.new("test@example.com")
        |> Orchestrator.add_source(MockSource)

      {:ok, result} = Orchestrator.execute(investigation)

      assert %DateTime{} = result.started_at
      assert %DateTime{} = result.completed_at
      assert is_integer(result.total_duration_ms)
      assert result.total_duration_ms >= 0
    end
  end

  # =============================================================================
  # Tests: aggregate_findings/2
  # =============================================================================

  describe "aggregate_findings/2" do
    test "aggregates empty findings list" do
      {:ok, result} = Orchestrator.aggregate_findings([])

      assert result.findings == []
      assert result.original_count == 0
      assert result.deduplicated_count == 0
      assert result.duplicates_removed == 0
    end

    test "aggregates single finding" do
      finding =
        Finding.new(
          title: "Test Finding",
          category: :identity,
          risk_level: :low,
          confidence: 0.8
        )

      {:ok, result} = Orchestrator.aggregate_findings([finding])

      assert length(result.findings) == 1
      assert result.original_count == 1
      assert result.deduplicated_count == 1
      assert result.duplicates_removed == 0
    end

    test "deduplicates findings with same title and source" do
      finding1 =
        Finding.new(
          title: "Duplicate Finding",
          category: :identity,
          source_type: :registry,
          risk_level: :low,
          confidence: 0.7,
          metadata: %{source_id: "same-id"}
        )

      finding2 =
        Finding.new(
          title: "Duplicate Finding",
          category: :identity,
          source_type: :registry,
          risk_level: :medium,
          confidence: 0.9,
          metadata: %{source_id: "same-id"}
        )

      {:ok, result} = Orchestrator.aggregate_findings([finding1, finding2])

      assert result.original_count == 2
      assert result.deduplicated_count == 1
      assert result.duplicates_removed == 1

      # Should keep the one with higher confidence
      [merged] = result.findings
      assert merged.confidence >= 0.9
    end

    test "keeps distinct findings separate" do
      finding1 =
        Finding.new(
          title: "Finding A",
          category: :identity,
          risk_level: :low,
          confidence: 0.8
        )

      finding2 =
        Finding.new(
          title: "Finding B",
          category: :financial,
          risk_level: :high,
          confidence: 0.9
        )

      {:ok, result} = Orchestrator.aggregate_findings([finding1, finding2])

      assert result.deduplicated_count == 2
      assert result.duplicates_removed == 0
    end

    test "calculates aggregation confidence" do
      finding1 =
        Finding.new(
          title: "Multi-Source Finding",
          category: :identity,
          source_type: :registry,
          risk_level: :low,
          confidence: 0.8,
          metadata: %{source_id: "same"}
        )

      finding2 =
        Finding.new(
          title: "Multi-Source Finding",
          category: :identity,
          source_type: :registry,
          risk_level: :low,
          confidence: 0.85,
          metadata: %{source_id: "same"}
        )

      {:ok, result} = Orchestrator.aggregate_findings([finding1, finding2])

      assert result.aggregation_confidence > 0.5
    end
  end

  # =============================================================================
  # Tests: Helper Functions
  # =============================================================================

  describe "status/1" do
    test "returns investigation status" do
      investigation = Orchestrator.new("test")

      assert Orchestrator.status(investigation) == :pending
    end
  end

  describe "has_sources?/1" do
    test "returns false when no sources" do
      investigation = Orchestrator.new("test")

      refute Orchestrator.has_sources?(investigation)
    end

    test "returns true when sources configured" do
      investigation =
        Orchestrator.new("test")
        |> Orchestrator.add_source(MockSource)

      assert Orchestrator.has_sources?(investigation)
    end
  end

  describe "source_count/1" do
    test "returns zero for new investigation" do
      investigation = Orchestrator.new("test")

      assert Orchestrator.source_count(investigation) == 0
    end

    test "returns correct count after adding sources" do
      investigation =
        Orchestrator.new("test")
        |> Orchestrator.add_sources([MockSource, FailingSource])

      assert Orchestrator.source_count(investigation) == 2
    end
  end
end
