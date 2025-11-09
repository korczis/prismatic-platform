defmodule Prismatic.OSINT.Sources.EmailIntelligenceAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.Sources.EmailIntelligenceAdapter
  alias Prismatic.OSINT.Sources.SourceBehaviour

  describe "SourceBehaviour implementation" do
    test "search/2 returns valid search results" do
      {:ok, results} = EmailIntelligenceAdapter.search("john@example.com", [])

      assert is_list(results)
      assert length(results) == 1

      result = List.first(results)
      assert result.source == :email_intelligence
      assert result.source_id == "john@example.com"
      assert is_binary(result.title)
      assert is_map(result.data)
      assert is_float(result.confidence)
      assert %DateTime{} = result.timestamp
    end

    test "health_check/0 returns ok status" do
      assert :ok = EmailIntelligenceAdapter.health_check()
    end

    test "rate_limit_info/0 returns rate limit status" do
      status = EmailIntelligenceAdapter.rate_limit_info()

      assert %SourceBehaviour.RateLimitStatus{} = status
      assert status.limit == 1000
      assert status.remaining == 1000
      assert status.current_usage == 0.0
    end
  end

  describe "collect/2" do
    test "performs comprehensive email intelligence gathering" do
      {:ok, result} = EmailIntelligenceAdapter.collect("john.doe@example.com")

      assert result.email == "john.doe@example.com"
      assert is_map(result.validation)
      assert is_float(result.risk_score)
      assert is_float(result.confidence)
      assert %DateTime{} = result.timestamp
    end
  end
end
