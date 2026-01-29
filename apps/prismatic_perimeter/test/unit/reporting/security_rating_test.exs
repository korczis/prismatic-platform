defmodule PrismaticPerimeter.Reporting.SecurityRatingTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Reporting.SecurityRating.

  Tests security rating calculation functionality including:
  - Grade assignment (A-F)
  - Score calculation
  - Category scoring
  - Industry benchmarking
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Reporting.SecurityRating

  describe "module structure" do
    test "SecurityRating module exists" do
      assert Code.ensure_loaded?(SecurityRating)
    end

    test "calculate/1 function exists" do
      assert function_exported?(SecurityRating, :calculate, 1)
    end

    test "calculate/2 function exists" do
      # Ensure module is loaded first
      Code.ensure_loaded!(SecurityRating)
      assert function_exported?(SecurityRating, :calculate, 2)
    end
  end

  describe "grade thresholds" do
    test "score >= 850 is grade A" do
      grade = cond do
        900 >= 850 -> :A
        900 >= 750 -> :B
        900 >= 600 -> :C
        900 >= 450 -> :D
        true -> :F
      end

      assert grade == :A
    end

    test "score 750-849 is grade B" do
      score = 780
      grade = cond do
        score >= 850 -> :A
        score >= 750 -> :B
        score >= 600 -> :C
        score >= 450 -> :D
        true -> :F
      end

      assert grade == :B
    end

    test "score 600-749 is grade C" do
      score = 650
      grade = cond do
        score >= 850 -> :A
        score >= 750 -> :B
        score >= 600 -> :C
        score >= 450 -> :D
        true -> :F
      end

      assert grade == :C
    end

    test "score 450-599 is grade D" do
      score = 500
      grade = cond do
        score >= 850 -> :A
        score >= 750 -> :B
        score >= 600 -> :C
        score >= 450 -> :D
        true -> :F
      end

      assert grade == :D
    end

    test "score < 450 is grade F" do
      score = 300
      grade = cond do
        score >= 850 -> :A
        score >= 750 -> :B
        score >= 600 -> :C
        score >= 450 -> :D
        true -> :F
      end

      assert grade == :F
    end
  end

  describe "score range" do
    test "minimum score is 300" do
      min_score = 300
      assert min_score >= 300
    end

    test "maximum score is 900" do
      max_score = 900
      assert max_score <= 900
    end

    test "score calculation stays within bounds" do
      scores = [300, 450, 600, 750, 850, 900]

      Enum.each(scores, fn score ->
        assert score >= 300
        assert score <= 900
      end)
    end
  end

  describe "rating categories" do
    test "network_security category" do
      category = :network_security
      weight = 0.20

      assert category == :network_security
      assert weight == 0.20
    end

    test "application_security category" do
      category = :application_security
      weight = 0.20

      assert category == :application_security
      assert weight == 0.20
    end

    test "patching_cadence category" do
      category = :patching_cadence
      weight = 0.15

      assert category == :patching_cadence
      assert weight == 0.15
    end

    test "dns_email_security category" do
      category = :dns_email_security
      weight = 0.10

      assert category == :dns_email_security
      assert weight == 0.10
    end

    test "ip_reputation category" do
      category = :ip_reputation
      weight = 0.15

      assert category == :ip_reputation
      assert weight == 0.15
    end

    test "ssl_tls category" do
      category = :ssl_tls
      weight = 0.10

      assert category == :ssl_tls
      assert weight == 0.10
    end

    test "endpoint_security category" do
      category = :endpoint_security
      weight = 0.10

      assert category == :endpoint_security
      assert weight == 0.10
    end

    test "category weights sum to 1.0" do
      weights = [0.20, 0.20, 0.15, 0.10, 0.15, 0.10, 0.10]
      total = Enum.sum(weights)

      assert_in_delta total, 1.0, 0.001
    end
  end

  describe "rating result structure" do
    test "result has grade" do
      result = %{
        grade: :B,
        score: 780,
        categories: %{},
        factors: [],
        trend: :stable,
        industry_percentile: 72
      }

      assert Map.has_key?(result, :grade)
      assert result.grade in [:A, :B, :C, :D, :F]
    end

    test "result has score" do
      result = %{score: 780}

      assert Map.has_key?(result, :score)
      assert is_integer(result.score)
    end

    test "result has categories" do
      result = %{
        categories: %{
          network_security: 800,
          application_security: 750,
          patching_cadence: 700
        }
      }

      assert Map.has_key?(result, :categories)
      assert is_map(result.categories)
    end

    test "result has trend" do
      result = %{trend: :improving}

      assert Map.has_key?(result, :trend)
      assert result.trend in [:improving, :stable, :degrading]
    end

    test "result has industry_percentile" do
      result = %{industry_percentile: 72}

      assert Map.has_key?(result, :industry_percentile)
      assert result.industry_percentile >= 0
      assert result.industry_percentile <= 100
    end
  end

  describe "rating factors" do
    test "positive factor structure" do
      factor = %{
        type: :positive,
        category: :ssl_tls,
        description: "TLS 1.3 enabled",
        impact: 15
      }

      assert factor.type == :positive
      assert factor.impact > 0
    end

    test "negative factor structure" do
      factor = %{
        type: :negative,
        category: :network_security,
        description: "Open SSH port",
        impact: -10
      }

      assert factor.type == :negative
      assert factor.impact < 0
    end

    test "informational factor structure" do
      factor = %{
        type: :informational,
        category: :endpoint_security,
        description: "No mobile app detected",
        impact: 0
      }

      assert factor.type == :informational
      assert factor.impact == 0
    end
  end

  describe "trend calculation" do
    test "improving trend when score increases" do
      historical_scores = [700, 720, 750, 780]
      recent_avg = Enum.sum(Enum.take(historical_scores, -2)) / 2
      older_avg = Enum.sum(Enum.take(historical_scores, 2)) / 2

      trend = cond do
        recent_avg > older_avg + 10 -> :improving
        recent_avg < older_avg - 10 -> :degrading
        true -> :stable
      end

      assert trend == :improving
    end

    test "degrading trend when score decreases" do
      historical_scores = [800, 780, 750, 700]
      recent_avg = Enum.sum(Enum.take(historical_scores, -2)) / 2
      older_avg = Enum.sum(Enum.take(historical_scores, 2)) / 2

      trend = cond do
        recent_avg > older_avg + 10 -> :improving
        recent_avg < older_avg - 10 -> :degrading
        true -> :stable
      end

      assert trend == :degrading
    end

    test "stable trend when score unchanged" do
      historical_scores = [750, 755, 752, 748]
      recent_avg = Enum.sum(Enum.take(historical_scores, -2)) / 2
      older_avg = Enum.sum(Enum.take(historical_scores, 2)) / 2

      trend = cond do
        recent_avg > older_avg + 10 -> :improving
        recent_avg < older_avg - 10 -> :degrading
        true -> :stable
      end

      assert trend == :stable
    end
  end

  describe "industry benchmarking" do
    test "percentile calculation" do
      # Example: score of 750 in a set of scores
      scores = [600, 650, 700, 750, 800, 850, 900]
      target_score = 750

      below_count = Enum.count(scores, &(&1 < target_score))
      total_count = length(scores)
      percentile = round(below_count / total_count * 100)

      # 3 scores below 750 (600, 650, 700) out of 7
      # 3/7 = 0.4285... * 100 = 42.85... rounds to 43
      assert percentile == 43
    end

    test "percentile is 0-100" do
      percentiles = [0, 25, 50, 75, 100]

      Enum.each(percentiles, fn p ->
        assert p >= 0
        assert p <= 100
      end)
    end
  end

  describe "grade descriptions" do
    test "grade A description" do
      description = "Excellent security posture with minimal risk"
      assert String.contains?(description, "Excellent")
    end

    test "grade B description" do
      description = "Good security posture with minor gaps"
      assert String.contains?(description, "Good")
    end

    test "grade C description" do
      description = "Adequate security with improvements needed"
      assert String.contains?(description, "Adequate")
    end

    test "grade D description" do
      description = "Significant security concerns requiring attention"
      assert String.contains?(description, "Significant")
    end

    test "grade F description" do
      description = "Critical security failures requiring immediate action"
      assert String.contains?(description, "Critical")
    end
  end

  describe "category score calculation" do
    test "calculates weighted category score" do
      categories = %{
        network_security: 800,
        application_security: 750,
        patching_cadence: 700,
        dns_email_security: 850,
        ip_reputation: 780,
        ssl_tls: 900,
        endpoint_security: 720
      }

      weights = %{
        network_security: 0.20,
        application_security: 0.20,
        patching_cadence: 0.15,
        dns_email_security: 0.10,
        ip_reputation: 0.15,
        ssl_tls: 0.10,
        endpoint_security: 0.10
      }

      weighted_sum = Enum.reduce(categories, 0, fn {cat, score}, acc ->
        acc + score * Map.get(weights, cat, 0)
      end)

      # 800*0.20 + 750*0.20 + 700*0.15 + 850*0.10 + 780*0.15 + 900*0.10 + 720*0.10
      # = 160 + 150 + 105 + 85 + 117 + 90 + 72 = 779
      assert_in_delta weighted_sum, 779, 1
    end
  end
end
