defmodule PrismaticOsintSources.Adapters.Czech.ResTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.Res

  @moduletag :unit

  # `function_exported?/3` answers false for a module that is merely not loaded
  # yet, so these assertions passed or failed depending on whether some earlier
  # test in the same run referenced Res first. Load it explicitly.
  setup_all do
    {:module, _} = Code.ensure_loaded(Res)
    :ok
  end

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(Res, :search, 2)
      assert function_exported?(Res, :health_check, 0)
      assert function_exported?(Res, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(Res, :rate_limit_info, 0) do
        result = Res.rate_limit_info()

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
      assert function_exported?(Res, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&Res.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(Res, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(Res)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for Res")
      end
    end
  end

  describe "real register (offline)" do
    test "a non-string query is refused rather than raised on" do
      # String.trim/1 raises on a non-binary, and every path below reaches a
      # real service now.
      assert Res.search(:not_a_string) == {:error, :invalid_query}
      assert Res.search(nil) == {:error, :invalid_query}
      assert Res.search(12_345_678) == {:error, :invalid_query}
    end

    test "get_activities/1 refuses a non-string ICO" do
      assert Res.get_activities(:nope) == {:error, :invalid_ico}
    end
  end

  describe "identity search-result mapping (offline)" do
    test "marks results as resolved through the identity index" do
      entity = %{ico: "26185610", name: "AGROFERT, a.s.", legal_form: %{code: "121"}}

      result = Res.identity_as_search_result(entity)

      assert result.source == :czech_res
      assert result.source_id == "26185610"
      assert result.title == "AGROFERT, a.s."
      assert result.url == "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610"
      assert result.data == entity

      assert result.metadata.resolved_via == :ares_identity_index,
             "an identity record must not be mistaken for a statistical one"
    end

    test "survives an entity naming nothing" do
      result = Res.identity_as_search_result(%{})

      assert result.title == "Unknown"
      assert result.source_id == nil
      assert result.url =~ "ares.gov.cz"
    end
  end

  describe "shared rate-limit accounting (offline)" do
    alias PrismaticOsintCore.Infrastructure.RateLimiter

    setup do
      RateLimiter.reset("czech_ares")
      on_exit(fn -> RateLimiter.reset("czech_ares") end)
      :ok
    end

    test "a register read does not charge the shared bucket twice" do
      # AresRes reaches the register through AresCommon.fetch/3, which takes its
      # own token. A second check in this module's guard would spend two tokens
      # per lookup while accounting for one.
      #
      # A seven-digit ICO is rejected by AresCommon.fetch/3 *before* it takes a
      # token, so a correctly-wired guard consumes nothing here. A guard that
      # charged the bucket itself would consume one.
      before = RateLimiter.get_status("czech_ares")

      assert {:error, :invalid_ico} = Res.get_activities("1234567")

      assert RateLimiter.get_status("czech_ares") == before
    end
  end
end
