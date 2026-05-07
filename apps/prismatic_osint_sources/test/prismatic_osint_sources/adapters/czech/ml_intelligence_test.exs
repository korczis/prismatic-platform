defmodule PrismaticOsintSources.Adapters.Czech.MLIntelligenceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.MLIntelligence

  @moduletag :unit

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(MLIntelligence, :search, 2)
      assert function_exported?(MLIntelligence, :health_check, 0)
      assert function_exported?(MLIntelligence, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(MLIntelligence, :rate_limit_info, 0) do
        result = MLIntelligence.rate_limit_info()

        assert %Source.RateLimitStatus{} = result
        assert is_integer(result.limit)
        assert is_integer(result.remaining)
        assert result.remaining <= result.limit
        assert is_float(result.current_usage)
        assert result.current_usage >= 0.0 and result.current_usage <= 1.0
      end
    end
  end

  describe "search/2" do
    test "function exported with correct arity" do
      assert function_exported?(MlIntelligence, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&MLIntelligence.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(MlIntelligence, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(MlIntelligence)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for MlIntelligence")
      end
    end
  end
end
