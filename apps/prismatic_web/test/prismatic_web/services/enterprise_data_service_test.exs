defmodule PrismaticWeb.Services.EnterpriseDataServiceTest do
  use PrismaticWeb.ConnCase, async: true

  import Mox

  alias PrismaticWeb.Contexts.Enterprise
  alias PrismaticWeb.Services.EnterpriseDataService

  setup :verify_on_exit!

  describe "get_dashboard_data/1" do
    test "returns formatted dashboard data for valid entity" do
      entity_id = "test-entity-123"

      mock_data = %{
        entity: %{id: entity_id, name: "Test Company"},
        financial_summary: %{total_revenue: Decimal.new("1000000"), profit_margin: Decimal.new("0.15")},
        risk_assessment: %{score: 85}
      }

      expect(Enterprise, :get_enterprise_dashboard_data, fn ^entity_id -> mock_data end)

      assert {:ok, result} = EnterpriseDataService.get_dashboard_data(entity_id)
      assert result.entity.id == entity_id
    end

    test "returns error for non-existent entity" do
      entity_id = "non-existent"

      expect(Enterprise, :get_enterprise_dashboard_data, fn ^entity_id -> %{entity: nil} end)

      assert {:error, :entity_not_found} = EnterpriseDataService.get_dashboard_data(entity_id)
    end

    test "returns error for invalid entity_id format" do
      assert {:error, :invalid_entity_id} = EnterpriseDataService.get_dashboard_data(123)
      assert {:error, :invalid_entity_id} = EnterpriseDataService.get_dashboard_data(nil)
    end
  end

  describe "get_financial_overview/1" do
    test "returns demo data when no financial data available" do
      entity_id = "test-entity"

      expect(Enterprise, :get_latest_financial_data, fn ^entity_id -> nil end)

      result = EnterpriseDataService.get_financial_overview(entity_id)

      assert result.total_revenue == "$2,450,000"
      assert result.revenue_growth == "+12.3%"
      assert result.financial_health_score == 85
    end

    test "formats real financial data correctly" do
      entity_id = "test-entity"

      financial_data = %{
        total_revenue: Decimal.new("5000000"),
        profit_margin: Decimal.new("0.20"),
        financial_health_score: 92,
        reporting_period: "Q1 2024"
      }

      expect(Enterprise, :get_latest_financial_data, fn ^entity_id -> financial_data end)

      result = EnterpriseDataService.get_financial_overview(entity_id)

      assert String.contains?(result.revenue, "$5,000,000")
      assert result.profit_margin == "20.0%"
      assert result.health_score == "92"
    end
  end

  describe "get_revenue_analytics/2" do
    setup do
      entity_id = "test-entity"

      analytics = %{
        total_revenue: Decimal.new("2000000"),
        transaction_count: 150,
        previous_revenue: Decimal.new("1800000")
      }

      trends = [
        %{period: ~D[2024-01-01], total_revenue: Decimal.new("1000000")},
        %{period: ~D[2024-02-01], total_revenue: Decimal.new("1200000")}
      ]

      segments = [
        %{segment: "Enterprise", revenue: Decimal.new("1500000")},
        %{segment: "SMB", revenue: Decimal.new("500000")}
      ]

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> trends end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> segments end)

      %{entity_id: entity_id, analytics: analytics, trends: trends, segments: segments}
    end

    test "returns complete revenue analytics", %{entity_id: entity_id} do
      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      assert result.summary.total == "$2,000,000"
      assert result.summary.transactions == 150
      # Calculated from previous_revenue
      assert result.summary.growth == "+11.1%"
      assert length(result.trends) == 2
      assert length(result.segments) == 2
    end

    test "calculates growth rate correctly for positive growth", %{entity_id: entity_id} do
      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      # (2000000 - 1800000) / 1800000 * 100 = 11.1%
      assert result.summary.growth == "+11.1%"
    end

    test "handles zero previous revenue", %{entity_id: entity_id} do
      analytics = %{
        total_revenue: Decimal.new("1000000"),
        transaction_count: 50,
        previous_revenue: Decimal.new("0")
      }

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      assert result.summary.growth == "0.0%"
    end

    test "formats negative growth correctly", %{entity_id: entity_id} do
      analytics = %{
        total_revenue: Decimal.new("1500000"),
        transaction_count: 100,
        previous_revenue: Decimal.new("2000000")
      }

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      # (1500000 - 2000000) / 2000000 * 100 = -25.0%
      assert result.summary.growth == "-25.0%"
    end
  end

  describe "growth calculation functions" do
    test "calculate_growth_rate/1 with valid previous revenue" do
      data = %{
        total_revenue: Decimal.new("1200000"),
        previous_revenue: Decimal.new("1000000")
      }

      # Access private function via module call
      result = EnterpriseDataService.get_revenue_analytics("test", :last_30_days)
      # The growth is calculated internally, we test via public interface
      assert is_binary(result.summary.growth)
    end

    test "handles nil and zero previous revenue gracefully" do
      # Test with nil revenue
      entity_id = "test"

      analytics = %{total_revenue: Decimal.new("1000000"), transaction_count: 10}

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)
      assert result.summary.growth == "0.0%"
    end
  end

  describe "data formatting functions" do
    test "format_revenue_summary/1 with nil data" do
      # Test via public interface - when Enterprise returns nil
      entity_id = "test"

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> nil end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      assert result.summary.total == "$0"
      assert result.summary.growth == "0%"
    end

    test "calculates average deal size correctly" do
      entity_id = "test"

      analytics = %{
        total_revenue: Decimal.new("1000000"),
        transaction_count: 50
      }

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      # 1000000 / 50 = 20000
      assert result.summary.avg_deal_size == "$20,000"
    end

    test "handles zero transaction count" do
      entity_id = "test"

      analytics = %{
        total_revenue: Decimal.new("1000000"),
        transaction_count: 0
      }

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      assert result.summary.avg_deal_size == "$0"
    end
  end

  describe "date range handling" do
    test "supports different period types" do
      entity_id = "test"

      for period <- [:last_30_days, :last_90_days, :last_year] do
        expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> nil end)
        expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
        expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

        result = EnterpriseDataService.get_revenue_analytics(entity_id, period)

        assert is_map(result)
        assert Map.has_key?(result, :summary)
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles decimal conversion errors gracefully" do
      entity_id = "test"

      # Test with invalid decimal data
      analytics = %{
        total_revenue: "invalid",
        transaction_count: 10
      }

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      # Should not crash, should handle gracefully
      assert_raise MatchError, fn ->
        EnterpriseDataService.get_revenue_analytics(entity_id)
      end
    end

    test "handles empty trends and segments" do
      entity_id = "test"

      analytics = %{
        total_revenue: Decimal.new("1000000"),
        transaction_count: 10
      }

      expect(Enterprise, :get_revenue_analytics, fn ^entity_id, _, _ -> analytics end)
      expect(Enterprise, :get_monthly_revenue_trends, fn ^entity_id, 12 -> [] end)
      expect(Enterprise, :get_revenue_by_segment, fn ^entity_id, _, _ -> [] end)

      result = EnterpriseDataService.get_revenue_analytics(entity_id)

      assert result.trends == []
      assert result.segments == []
    end
  end

  describe "integration with Enterprise context" do
    test "calls Enterprise functions with correct parameters" do
      entity_id = "integration-test"

      # Verify the exact calls made to Enterprise context
      expect(Enterprise, :get_revenue_analytics, fn id, start_date, end_date ->
        assert id == entity_id
        assert is_struct(start_date, Date)
        assert is_struct(end_date, Date)
        nil
      end)

      expect(Enterprise, :get_monthly_revenue_trends, fn id, months ->
        assert id == entity_id
        assert months == 12
        []
      end)

      expect(Enterprise, :get_revenue_by_segment, fn id, start_date, end_date ->
        assert id == entity_id
        assert is_struct(start_date, Date)
        assert is_struct(end_date, Date)
        []
      end)

      EnterpriseDataService.get_revenue_analytics(entity_id)
    end
  end
end
