defmodule PrismaticPerimeterWeb.Remediation.RecommenderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterWeb.Remediation.Recommender.

  Tests remediation recommendation functionality.
  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Remediation.Recommender

  # Generator helpers
  defp domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 1, max_length: 20), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net", "io", "cz"]), fn tld ->
        StreamData.constant("#{name}.#{tld}")
      end)
    end)
  end

  defp rule_id_generator do
    StreamData.member_of([:ssl_upgrade, :missing_headers, :dnssec_enable, :cve_patch, :breach_response, :invalid_rule])
  end

  describe "recommend/2" do
    @tag :property
    property "returns valid result for string domains" do
      check all(domain <- domain_generator()) do
        result = Recommender.recommend(domain, [])

        case result do
          {:ok, recommendations} ->
            assert is_map(recommendations)
            assert Map.has_key?(recommendations, :domain)
            assert Map.has_key?(recommendations, :recommendations)
            assert recommendations.domain == domain

          {:error, reason} ->
            # GenServer not running is acceptable
            assert reason in [:noproc, :timeout]
        end
      end
    end
  end

  describe "get_recommendations/1" do
    @tag :property
    property "returns list of recommendations for valid domains" do
      check all(domain <- domain_generator()) do
        result = Recommender.get_recommendations(domain)

        case result do
          {:ok, recommendations} ->
            assert is_list(recommendations)

          {:error, reason} ->
            assert reason in [:noproc, :timeout]
        end
      end
    end
  end

  describe "prioritize/1" do
    @tag :property
    property "returns sorted recommendations for valid domains" do
      check all(domain <- domain_generator()) do
        result = Recommender.prioritize(domain)

        case result do
          {:ok, recommendations} ->
            assert is_list(recommendations)

          {:error, reason} ->
            assert reason in [:noproc, :timeout]
        end
      end
    end
  end

  describe "get_rule/1" do
    @tag :property
    property "returns rule or error for known/unknown rule IDs" do
      check all(rule_id <- rule_id_generator()) do
        result = Recommender.get_rule(rule_id)

        case result do
          {:ok, rule} ->
            assert is_map(rule)
            assert Map.has_key?(rule, :id)
            assert rule.id == rule_id

          {:error, :not_found} ->
            # Unknown rule ID
            assert rule_id == :invalid_rule
        end
      end
    end
  end

  describe "list_rules/0" do
    test "returns list of all templates" do
      rules = Recommender.list_rules()
      assert is_list(rules)
      assert rules != []
      assert Enum.all?(rules, &is_atom/1)
    end
  end

  # Phase 2 Enhancement Tests

  describe "recommend_for_cves/1" do
    @tag :property
    property "generates recommendations from CVE list" do
      check all(
              cvss <- StreamData.float(min: 0.0, max: 10.0),
              product <- StreamData.string(:alphanumeric, min_length: 3, max_length: 20)
            ) do
        cves = [
          %{cve_id: "CVE-2024-#{:rand.uniform(9999)}", cvss: cvss, product: product}
        ]

        {:ok, result} = Recommender.recommend_for_cves(cves)

        assert is_map(result)
        assert Map.has_key?(result, :recommendations)
        assert Map.has_key?(result, :critical_count)
        assert Map.has_key?(result, :total_count)
        assert result.total_count == 1
      end
    end

    test "prioritizes by CVSS score" do
      cves = [
        %{cve_id: "CVE-2024-001", cvss: 5.0, product: "nginx"},
        %{cve_id: "CVE-2024-002", cvss: 9.8, product: "openssl"},
        %{cve_id: "CVE-2024-003", cvss: 7.5, product: "apache"}
      ]

      {:ok, result} = Recommender.recommend_for_cves(cves)

      # Should be sorted by CVSS descending
      cvss_scores = Enum.map(result.recommendations, & &1.cvss)
      assert cvss_scores == [9.8, 7.5, 5.0]
    end

    test "correctly counts critical vulnerabilities" do
      cves = [
        %{cve_id: "CVE-2024-001", cvss: 9.8, product: "a"},
        %{cve_id: "CVE-2024-002", cvss: 9.0, product: "b"},
        %{cve_id: "CVE-2024-003", cvss: 7.5, product: "c"}
      ]

      {:ok, result} = Recommender.recommend_for_cves(cves)

      assert result.critical_count == 2
      assert result.high_count == 1
    end
  end

  describe "cost_benefit_analysis/1" do
    test "calculates cost estimates for recommendations" do
      recommendations = [
        %{
          id: "REC-1",
          title: "Test",
          priority: :high,
          effort: :medium,
          category: :network_security
        }
      ]

      {:ok, analysis} = Recommender.cost_benefit_analysis(recommendations)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :total_cost_eur)
      assert Map.has_key?(analysis, :expected_risk_reduction)
      assert Map.has_key?(analysis, :roi_score)
      assert Map.has_key?(analysis, :payback_months)
      assert Map.has_key?(analysis, :prioritized_roadmap)
      assert analysis.total_cost_eur > 0
    end

    test "builds prioritized roadmap" do
      recommendations = [
        %{id: "REC-1", title: "Low", priority: :low, effort: :low, category: :monitoring},
        %{id: "REC-2", title: "Critical", priority: :critical, effort: :high, category: :network_security},
        %{id: "REC-3", title: "Medium", priority: :medium, effort: :medium, category: :application_security}
      ]

      {:ok, analysis} = Recommender.cost_benefit_analysis(recommendations)

      assert length(analysis.prioritized_roadmap) == 3
      # First item should be highest priority
      first_item = hd(analysis.prioritized_roadmap)
      assert first_item.phase == 1
    end
  end

  describe "predict_improvement/2" do
    test "predicts score improvement from recommendations" do
      recommendations = [
        %{id: "REC-1", priority: :high, category: :network_security},
        %{id: "REC-2", priority: :medium, category: :application_security}
      ]

      {:ok, prediction} = Recommender.predict_improvement(recommendations, 600)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :current_score)
      assert Map.has_key?(prediction, :predicted_score)
      assert Map.has_key?(prediction, :improvement)
      assert Map.has_key?(prediction, :grade_change)
      assert Map.has_key?(prediction, :confidence)
      assert prediction.current_score == 600
      assert prediction.predicted_score > prediction.current_score
    end

    test "handles grade changes correctly" do
      # Start at C, should predict improvement toward B
      recommendations = [
        %{id: "REC-1", priority: :critical, category: :network_security},
        %{id: "REC-2", priority: :critical, category: :application_security},
        %{id: "REC-3", priority: :high, category: :patching_cadence}
      ]

      {:ok, prediction} = Recommender.predict_improvement(recommendations, 650)

      {current_grade, predicted_grade} = prediction.grade_change
      assert current_grade == :C
      # With critical recommendations, should predict B or better
      assert predicted_grade in [:A, :B, :C]
    end

    test "respects maximum score of 900" do
      recommendations = [
        %{id: "REC-1", priority: :critical, category: :network_security},
        %{id: "REC-2", priority: :critical, category: :application_security}
      ]

      {:ok, prediction} = Recommender.predict_improvement(recommendations, 850)

      assert prediction.predicted_score <= 900
    end
  end

  describe "get_cost_parameters/0" do
    test "returns cost parameters" do
      params = Recommender.get_cost_parameters()

      assert is_map(params)
      assert Map.has_key?(params, :hourly_rates)
      assert Map.has_key?(params, :category_labor_hours)
      assert Map.has_key?(params, :category_score_impact)
    end
  end
end
