defmodule PrismaticOsintSources.Adapters.Czech.RzpTest do
  @moduledoc false

  use ExUnit.Case, async: true
  use ExUnitProperties
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.Rzp

  @moduletag :unit

  # `function_exported?/3` answers false for a module that is merely not loaded
  # yet, so these assertions passed or failed depending on whether some earlier
  # test in the same run happened to reference Rzp first. Run this file on its
  # own and three of them failed, on HEAD as much as here. Load it explicitly.
  setup_all do
    {:module, _} = Code.ensure_loaded(Rzp)
    :ok
  end

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(Rzp, :search, 2)
      assert function_exported?(Rzp, :health_check, 0)
      assert function_exported?(Rzp, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(Rzp, :rate_limit_info, 0) do
        result = Rzp.rate_limit_info()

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
      assert function_exported?(Rzp, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&Rzp.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(Rzp, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(Rzp)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for Rzp")
      end
    end
  end

  describe "input robustness (offline)" do
    property "arbitrary non-string input is refused, never raised on" do
      # The generated property suite asserted `result != nil or is_nil(result)`,
      # which holds for every value and therefore proved nothing. What it was
      # reaching for is this: a Source returns a tuple, it does not raise at its
      # callers. Restricted to non-binaries so the property stays offline —
      # a binary query would reach the live register.
      check all(query <- StreamData.filter(StreamData.term(), &(not is_binary(&1)))) do
        assert Rzp.search(query) == {:error, :invalid_query}
        assert Rzp.search(query, type: :ico) == {:error, :invalid_query}
      end
    end

    test "an explicit search type does not bypass the input check" do
      assert Rzp.search(:not_a_string, type: :name) == {:error, :invalid_query}
      assert Rzp.search(12_345_678, type: :ico) == {:error, :invalid_query}
      assert Rzp.search(nil) == {:error, :invalid_query}
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.RzpLiveTest do
  @moduledoc """
  Proves the trade-licence adapter reports the register rather than a fixture
  of invented names.

  `async: false`: shares the `czech_ares` bucket with every other live suite.
  """

  use ExUnit.Case, async: false
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.Rzp

  @moduletag :integration

  describe "real register data (no fabrication)" do
    @describetag :integration

    test "get_by_ico/1 returns the subject's own licences, not a placeholder" do
      case with_ares_capacity(fn -> Rzp.get_by_ico("26185610") end) do
        {:ok, entity} ->
          assert entity.ico == "26185610"
          assert entity.name == "AGROFERT, a.s."

          refute entity.name =~ "Example",
                 "this adapter used to return a fixed \"Example Company s.r.o.\""

          assert entity.trade_licenses != []
          assert entity.trade_licenses_count > 0
          assert entity.status in [:active, :inactive]

        {:error, reason} ->
          flunk("live RZP lookup failed: #{inspect(reason)}")
      end
    end

    test "no fabricated responsible person survives anywhere in the result" do
      case with_ares_capacity(fn -> Rzp.get_by_ico("26185610") end) do
        {:ok, entity} ->
          encoded = inspect(entity, limit: :infinity, printable_limit: :infinity)

          refute encoded =~ "Jan Novák",
                 "this adapter used to invent a responsible person of that name"

          refute encoded =~ "1980-05-10"
          refute encoded =~ "Mock data"
          refute encoded =~ "Česká 123"

        {:error, reason} ->
          flunk("live RZP lookup failed: #{inspect(reason)}")
      end
    end

    test "search/2 by ICO yields a citable ARES source URL, not a session-bound one" do
      case with_ares_capacity(fn -> Rzp.search("26185610") end) do
        {:ok, [result | _]} ->
          assert result.url =~ "ares.gov.cz"
          refute result.url =~ "aps_cacheWEB"

        {:ok, []} ->
          flunk("expected a result for a subject that holds trade licences")

        {:error, reason} ->
          flunk("live RZP search failed: #{inspect(reason)}")
      end
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.RzpBreakerTest do
  @moduledoc """
  The trade-licence adapter declares `CircuitBreakerMixin`, and after the old
  rzp.cz HTTP client was removed nothing in the module invoked it any more — so
  every call was paying the full request timeout during an outage instead of
  failing fast. These tests hold the breaker in the path and keep ordinary
  answers out of its failure count.

  Both cases stay offline. An eight-digit check rejects a short IČO inside
  `AresRzp.fetch/2` before any request, and an exhausted token bucket refuses
  the name path before any request, so each reaches the breaker wrapper without
  touching the network.

  `async: false`: the breaker and the token bucket are process-global.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.CircuitBreaker
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.Rzp

  setup do
    RateLimiter.reset("czech_ares")
    RateLimiter.reset("czech_rzp")
    CircuitBreaker.reset(:rzp)

    on_exit(fn ->
      RateLimiter.reset("czech_ares")
      RateLimiter.reset("czech_rzp")
      CircuitBreaker.reset(:rzp)
    end)

    :ok
  end

  test "a business outcome on the ICO path does not open the breaker" do
    # A seven-digit query is routed to the ICO path and refused by AresRzp's own
    # length check before any request, so this exercises guarded_fetch and the
    # business-outcome wrapping without network access. CircuitBreaker
    # .handle_call_result/3 records every {:error, _} as a failure, so without
    # the wrapping these twelve ordinary refusals would open a breaker whose
    # threshold is five.
    # Eight: above the breaker's five-failure threshold, below the ten-token
    # `czech_rzp` bucket that `search/2` checks first — otherwise the refusal
    # under test is replaced by a throttle refusal from a different bucket.
    Enum.each(1..8, fn _ ->
      assert {:error, :invalid_ico} = Rzp.search("1234567", type: :ico)
    end)

    assert {:ok, :closed} = Rzp.circuit_breaker_status()
  end

  test "the name path is throttled against the shared ARES bucket" do
    # Ares.search_by_name/2 has no throttle of its own — it lives in
    # Ares.search/2's wrapper, which this path does not use. Draining the shared
    # bucket must therefore refuse the call here rather than letting it reach
    # ARES uncounted.
    Enum.each(1..40, fn _ -> RateLimiter.check_rate_limit("czech_ares") end)

    assert {:error, :rate_limited} = Rzp.search("Agrofert", type: :name)
    assert {:error, :rate_limited} = Rzp.search("Novák Jan", type: :person)
  end

  test "throttle refusals on the name path do not open the breaker either" do
    Enum.each(1..40, fn _ -> RateLimiter.check_rate_limit("czech_ares") end)

    Enum.each(1..8, fn _ ->
      assert {:error, :rate_limited} = Rzp.search("Agrofert", type: :name)
    end)

    assert {:ok, :closed} = Rzp.circuit_breaker_status(),
           "a throttle this process applied to itself is not an upstream fault"
  end
end
