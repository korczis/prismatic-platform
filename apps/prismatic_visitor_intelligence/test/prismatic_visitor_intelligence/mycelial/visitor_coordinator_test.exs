defmodule PrismaticVisitorIntelligence.Mycelial.VisitorCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Mycelial.VisitorCoordinator

  @moduletag :mycelial

  setup do
    name = :"visitor_coord_test_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = VisitorCoordinator.start_link(name: name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    end)

    %{pid: pid, name: name}
  end

  describe "start_link/1" do
    test "starts the visitor coordinator" do
      name = :"vis_start_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = VisitorCoordinator.start_link(name: name)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "get_domain_health/0" do
    test "returns health report", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.domain == :visitor
      assert health.overall_health in [:healthy, :degraded, :unhealthy]
      assert is_float(health.health_score)
      assert is_map(health.categories)
      assert is_integer(health.total_sources)
      assert is_integer(health.active_sources)
      assert %DateTime{} = health.last_updated
    end

    test "includes all source categories", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      expected_categories = [
        :ip_intelligence,
        :company_identification,
        :domain_intelligence,
        :business_data
      ]

      for category <- expected_categories do
        assert Map.has_key?(health.categories, category),
               "Expected category #{category} in health report"
      end
    end

    test "category health includes source counts", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      for {_category, cat_health} <- health.categories do
        assert is_float(cat_health.avg_reliability)
        assert is_integer(cat_health.source_count)
        assert is_integer(cat_health.active_count)
        assert is_integer(cat_health.degraded_count)
      end
    end

    test "initially all sources are active", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.active_sources == health.total_sources
      assert health.degraded_sources == 0
      assert health.circuit_open == 0
    end
  end

  describe "record_source_result/2" do
    test "records successful result", %{name: name} do
      GenServer.cast(
        name,
        {:record_source_result, :clearbit,
         %{
           success: true,
           latency_ms: 250,
           quality_score: 0.92
         }}
      )

      Process.sleep(50)

      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :clearbit}, 5_000)
      assert reliability[:clearbit].total_requests == 1
    end

    test "records failed result", %{name: name} do
      GenServer.cast(
        name,
        {:record_source_result, :clearbit,
         %{
           success: false,
           latency_ms: 5000,
           quality_score: 0.0
         }}
      )

      Process.sleep(50)

      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :clearbit}, 5_000)
      clearbit = reliability[:clearbit]
      assert clearbit.total_requests == 1
    end

    test "consecutive failures degrade source status", %{name: name} do
      for _ <- 1..5 do
        GenServer.cast(
          name,
          {:record_source_result, :zoominfo,
           %{
             success: false,
             latency_ms: 10_000
           }}
        )
      end

      Process.sleep(100)

      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :zoominfo}, 5_000)
      assert reliability[:zoominfo].status in [:degraded, :circuit_open]
      assert reliability[:zoominfo].consecutive_failures >= 3
    end

    test "ignores unknown sources", %{name: name} do
      GenServer.cast(
        name,
        {:record_source_result, :nonexistent_source,
         %{
           success: true,
           latency_ms: 100
         }}
      )

      Process.sleep(50)

      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)
      # No crash, health still works
      assert is_map(health)
    end

    test "updates latency with exponential moving average", %{name: name} do
      # Record several results with different latencies
      GenServer.cast(
        name,
        {:record_source_result, :maxmind,
         %{
           success: true,
           latency_ms: 200,
           quality_score: 0.9
         }}
      )

      GenServer.cast(
        name,
        {:record_source_result, :maxmind,
         %{
           success: true,
           latency_ms: 100,
           quality_score: 0.9
         }}
      )

      Process.sleep(100)

      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :maxmind}, 5_000)
      # Latency should be somewhere between initial (50) and recorded values
      assert reliability[:maxmind].latency_ms > 0
    end
  end

  describe "fuse_results/1" do
    test "fuses results from multiple sources", %{name: name} do
      results = [
        %{source: :maxmind, data: %{country: "US", city: "San Francisco", isp: "Cloudflare"}},
        %{source: :ipinfo, data: %{country: "US", city: "San Francisco", org: "Cloudflare Inc"}}
      ]

      {:ok, fused} = GenServer.call(name, {:fuse_results, results}, 5_000)

      assert fused.source_count == 2
      assert is_integer(fused.field_count)
      assert is_integer(fused.conflicts)
      assert is_float(fused.overall_agreement)
      assert %DateTime{} = fused.fusion_timestamp
    end

    test "detects conflicts between sources", %{name: name} do
      results = [
        %{source: :maxmind, data: %{country: "US", city: "San Francisco"}},
        %{source: :ipinfo, data: %{country: "US", city: "Mountain View"}}
      ]

      {:ok, fused} = GenServer.call(name, {:fuse_results, results}, 5_000)

      # city should be a conflict
      assert fused.conflicts >= 1
    end

    test "agreement is 1.0 when all sources agree", %{name: name} do
      results = [
        %{source: :maxmind, data: %{country: "DE", isp: "Hetzner"}},
        %{source: :ipinfo, data: %{country: "DE", isp: "Hetzner"}}
      ]

      {:ok, fused} = GenServer.call(name, {:fuse_results, results}, 5_000)

      assert fused.conflicts == 0
      assert fused.overall_agreement == 1.0
    end

    test "tracks provenance for each field", %{name: name} do
      results = [
        %{source: :clearbit, data: %{company: "Acme Corp", industry: "Tech"}},
        %{source: :zoominfo, data: %{company: "Acme Corp", employees: 500}}
      ]

      {:ok, fused} = GenServer.call(name, {:fuse_results, results}, 5_000)

      for {_field, info} <- fused.fused_data do
        assert is_list(info.sources)
        assert info.sources != []
        assert is_integer(info.source_count)
        assert is_boolean(info.conflict)
        assert is_float(info.agreement_ratio)
      end
    end

    test "handles empty results", %{name: name} do
      {:ok, fused} = GenServer.call(name, {:fuse_results, []}, 5_000)

      assert fused.source_count == 0
      assert fused.field_count == 0
    end
  end

  describe "optimal_sources/2" do
    test "returns sources for IP intelligence", %{name: name} do
      {:ok, sources} = GenServer.call(name, {:optimal_sources, :ip_intelligence, []}, 5_000)

      assert is_list(sources)
      assert sources != []

      # All returned sources should be IP intelligence sources
      ip_sources = [:maxmind, :ipinfo, :ipdata, :ip2location, :abuseipdb]

      for source <- sources do
        assert source in ip_sources, "#{source} is not an IP intelligence source"
      end
    end

    test "returns sources for company identification", %{name: name} do
      {:ok, sources} = GenServer.call(name, {:optimal_sources, :company_identification, []}, 5_000)

      assert is_list(sources)
      company_sources = [:clearbit, :zoominfo, :hunter_io, :fullcontact]

      for source <- sources do
        assert source in company_sources
      end
    end

    test "filters GDPR-safe sources when requested", %{name: name} do
      {:ok, sources} = GenServer.call(name, {:optimal_sources, :company_identification, gdpr_only: true}, 5_000)

      # Company identification sources are not GDPR-safe
      assert sources == []
    end

    test "respects max_sources limit", %{name: name} do
      {:ok, sources} = GenServer.call(name, {:optimal_sources, :ip_intelligence, max_sources: 2}, 5_000)

      assert length(sources) <= 2
    end

    test "returns sources sorted by reliability-latency score", %{name: name} do
      {:ok, sources} = GenServer.call(name, {:optimal_sources, :ip_intelligence, []}, 5_000)

      # MaxMind should be first (highest reliability, lowest latency)
      if sources != [] do
        assert hd(sources) == :maxmind
      end
    end
  end

  describe "get_source_reliability/1" do
    test "returns reliability for all sources", %{name: name} do
      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :all}, 5_000)

      assert is_map(reliability)
      assert Map.has_key?(reliability, :maxmind)
      assert Map.has_key?(reliability, :clearbit)

      for {_id, r} <- reliability do
        assert is_float(r.reliability)
        assert is_number(r.latency_ms)
        assert is_integer(r.total_requests)
        assert is_float(r.success_rate)
        assert r.status in [:active, :degraded, :circuit_open]
      end
    end

    test "returns reliability for specific source", %{name: name} do
      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :maxmind}, 5_000)

      assert Map.has_key?(reliability, :maxmind)
      assert reliability[:maxmind].reliability == 0.95
    end

    test "returns error for unknown source", %{name: name} do
      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :unknown_source}, 5_000)
      assert Map.has_key?(reliability, :error)
    end
  end

  describe "aggregate_confidence/1" do
    test "aggregates independent confidence scores", %{name: name} do
      {:ok, confidence} = GenServer.call(name, {:aggregate_confidence, [0.8, 0.7, 0.6]}, 5_000)

      # Bayesian: 1 - (1-0.8)(1-0.7)(1-0.6) = 1 - 0.2*0.3*0.4 = 1 - 0.024 = 0.976
      assert_in_delta confidence, 0.976, 0.001
    end

    test "single high confidence stays high", %{name: name} do
      {:ok, confidence} = GenServer.call(name, {:aggregate_confidence, [0.95]}, 5_000)
      assert_in_delta confidence, 0.95, 0.001
    end

    test "multiple low confidences combine to higher", %{name: name} do
      {:ok, confidence} = GenServer.call(name, {:aggregate_confidence, [0.3, 0.3, 0.3]}, 5_000)

      # 1 - 0.7^3 = 1 - 0.343 = 0.657
      assert confidence > 0.3
      assert_in_delta confidence, 0.657, 0.001
    end

    test "empty scores return 0.0", %{name: name} do
      {:ok, confidence} = GenServer.call(name, {:aggregate_confidence, []}, 5_000)
      assert confidence == 0.0
    end

    test "perfect confidence stays at 1.0", %{name: name} do
      {:ok, confidence} = GenServer.call(name, {:aggregate_confidence, [1.0]}, 5_000)
      assert_in_delta confidence, 1.0, 0.001
    end

    test "result is always bounded [0, 1]", %{name: name} do
      {:ok, c1} = GenServer.call(name, {:aggregate_confidence, [0.99, 0.99, 0.99]}, 5_000)
      assert c1 >= 0.0
      assert c1 <= 1.0

      {:ok, c2} = GenServer.call(name, {:aggregate_confidence, [0.01, 0.01]}, 5_000)
      assert c2 >= 0.0
      assert c2 <= 1.0
    end
  end

  describe "check_gdpr_constraints/1" do
    test "clears non-PII requests", %{name: name} do
      result =
        GenServer.call(
          name,
          {:check_gdpr_constraints,
           %{
             requires_pii: false,
             region: :us,
             sources: [:maxmind, :ipinfo]
           }},
          5_000
        )

      assert result == {:ok, :clear}
    end

    test "clears PII requests for non-EU regions", %{name: name} do
      result =
        GenServer.call(
          name,
          {:check_gdpr_constraints,
           %{
             requires_pii: true,
             region: :us,
             sources: [:clearbit, :zoominfo]
           }},
          5_000
        )

      assert result == {:ok, :clear}
    end

    test "blocks non-GDPR-safe sources for EU PII requests", %{name: name} do
      result =
        GenServer.call(
          name,
          {:check_gdpr_constraints,
           %{
             requires_pii: true,
             region: :eu,
             sources: [:clearbit, :zoominfo, :maxmind]
           }},
          5_000
        )

      case result do
        {:error, :gdpr_blocked, blocked} ->
          assert :clearbit in blocked
          assert :zoominfo in blocked
          refute :maxmind in blocked

        {:ok, :clear} ->
          flunk("Expected GDPR blocking for non-safe sources in EU")
      end
    end

    test "allows GDPR-safe sources for EU PII requests", %{name: name} do
      result =
        GenServer.call(
          name,
          {:check_gdpr_constraints,
           %{
             requires_pii: true,
             region: :eu,
             sources: [:maxmind, :ipinfo]
           }},
          5_000
        )

      assert result == {:ok, :clear}
    end
  end

  describe "apply_cross_domain_fix/2" do
    test "applies source reliability update", %{name: name} do
      result =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :source_reliability_update,
           %{
             origin_domain: :czech_legal,
             strategy: :adaptive_retry
           }},
          5_000
        )

      assert result == :ok
    end

    test "applies GDPR policy update", %{name: name} do
      result =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :gdpr_policy_update,
           %{
             origin_domain: :eu,
             blocked_sources: [:new_blocked_source]
           }},
          5_000
        )

      assert result == :ok
    end

    test "handles unknown fix types gracefully", %{name: name} do
      result =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :unknown_fix_type,
           %{
             origin_domain: :network
           }},
          5_000
        )

      assert result == :ok
    end
  end

  describe "visitor coordinator invariants" do
    test "reliability scores are bounded [0, 1]", %{name: name} do
      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :all}, 5_000)

      for {_id, r} <- reliability do
        assert r.reliability >= 0.0
        assert r.reliability <= 1.0
      end
    end

    test "health score is bounded [0, 1]", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      assert health.health_score >= 0.0
      assert health.health_score <= 1.0
    end

    test "success rate is bounded [0, 1]", %{name: name} do
      # Record some results
      GenServer.cast(name, {:record_source_result, :maxmind, %{success: true, latency_ms: 50}})
      GenServer.cast(name, {:record_source_result, :maxmind, %{success: false, latency_ms: 100}})
      Process.sleep(100)

      {:ok, reliability} = GenServer.call(name, {:get_source_reliability, :maxmind}, 5_000)
      rate = reliability[:maxmind].success_rate

      assert rate >= 0.0
      assert rate <= 1.0
    end

    test "fusion agreement is bounded [0, 1]", %{name: name} do
      results = [
        %{source: :maxmind, data: %{country: "US"}},
        %{source: :ipinfo, data: %{country: "DE"}}
      ]

      {:ok, fused} = GenServer.call(name, {:fuse_results, results}, 5_000)

      assert fused.overall_agreement >= 0.0
      assert fused.overall_agreement <= 1.0
    end

    test "source categories sum to total sources", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_domain_health, 5_000)

      category_total =
        health.categories
        |> Enum.map(fn {_, c} -> c.source_count end)
        |> Enum.sum()

      assert category_total == health.total_sources
    end
  end
end
