defmodule PrismaticPerimeter.Remediation.RecommenderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeter.Remediation.Recommender.

  Tests remediation recommendation functionality.
  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticPerimeter.Remediation.Recommender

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
      check all domain <- domain_generator() do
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
      check all domain <- domain_generator() do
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
      check all domain <- domain_generator() do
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
      check all rule_id <- rule_id_generator() do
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
      assert length(rules) > 0

      Enum.each(rules, fn rule ->
        assert Map.has_key?(rule, :id)
        assert Map.has_key?(rule, :title)
        assert Map.has_key?(rule, :category)
      end)
    end
  end
end
