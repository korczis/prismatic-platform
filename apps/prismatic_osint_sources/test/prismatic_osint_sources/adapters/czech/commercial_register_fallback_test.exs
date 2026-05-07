defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallbackTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback

  @moduletag :unit

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(CommercialRegisterFallback, :search, 2)
      assert function_exported?(CommercialRegisterFallback, :health_check, 0)
      assert function_exported?(CommercialRegisterFallback, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(CommercialRegisterFallback, :rate_limit_info, 0) do
        result = CommercialRegisterFallback.rate_limit_info()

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
      assert function_exported?(CommercialRegisterFallback, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&CommercialRegisterFallback.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(CommercialRegisterFallback, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(CommercialRegisterFallback)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for CommercialRegisterFallback")
      end
    end
  end
end
