defmodule PrismaticOsintSources.Adapters.Czech.DatoveSchrankyTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.DatoveSchranky

  @moduletag :unit

  # `function_exported?/3` answers false for a module that is merely not loaded,
  # so these assertions passed or failed depending on test order. Load it.
  setup_all do
    {:module, _} = Code.ensure_loaded(DatoveSchranky)
    :ok
  end

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(DatoveSchranky, :search, 2)
      assert function_exported?(DatoveSchranky, :health_check, 0)
      assert function_exported?(DatoveSchranky, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(DatoveSchranky, :rate_limit_info, 0) do
        result = DatoveSchranky.rate_limit_info()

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
      assert function_exported?(DatoveSchranky, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&DatoveSchranky.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(DatoveSchranky, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(DatoveSchranky)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for DatoveSchranky")
      end
    end
  end

  describe "data box mapping (offline)" do
    test "shapes an ARES record into this adapter's mailbox shape" do
      extract = %{
        ico: "26185610",
        status: "AKTIVNI",
        source_url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610",
        retrieved_at: ~U[2026-08-02 09:00:00Z]
      }

      result = DatoveSchranky.format_box(%{id: "xftccth", type: "20"}, extract)

      assert result.isds_id == "xftccth"
      assert result.box_type == "20"
      assert result.ico == "26185610"
      assert result.source_url =~ "ares.gov.cz"
    end
  end

  describe "refusals where no public service exists (offline)" do
    test "an identifier cannot be resolved back to its holder" do
      # ARES is keyed by ICO, and ISDS publishes its holder list as a periodic
      # bulk file rather than a lookup service. Answering from an identifier
      # alone would mean inventing the subject.
      assert {:error, {:not_implemented, reason}} = DatoveSchranky.get_by_id("xftccth")
      assert reason =~ "ICO"

      assert {:error, {:not_implemented, _}} = DatoveSchranky.search_by_id("xftccth")
      assert {:error, {:not_implemented, _}} = DatoveSchranky.get_status("xftccth")
    end

    test "a name search names the route that does work" do
      assert {:error, {:not_implemented, reason}} = DatoveSchranky.search_by_name("Agrofert")

      assert reason =~ "search_by_ico/2",
             "a refusal should say what to do instead"
    end
  end

  describe "input validation (offline)" do
    test "every public entry point refuses non-string input rather than raising" do
      # Guarding on `when is_binary(...)` with no fallback clause raises
      # FunctionClauseError at the caller. Two functions got a fallback and the
      # rest did not, which the property suite caught as a real crash once it
      # was allowed to run again.
      for call <- [
            fn v -> DatoveSchranky.search(v) end,
            fn v -> DatoveSchranky.search_mailbox(v) end,
            fn v -> DatoveSchranky.search_by_ico(v) end,
            fn v -> DatoveSchranky.search_by_name(v) end,
            fn v -> DatoveSchranky.get_by_id(v) end,
            fn v -> DatoveSchranky.search_by_id(v) end,
            fn v -> DatoveSchranky.get_status(v) end,
            fn v -> DatoveSchranky.get_details(v) end
          ],
          value <- [:atom, nil, 123, %{}, [], {:tuple, 1}] do
        assert call.(value) == {:error, :invalid_query},
               "#{inspect(value)} must be refused, not raised on"
      end
    end
  end

  describe "search-result mapping chain (offline)" do
    test "format_as_search_result/1 reads the keys format_box/2 writes" do
      # These two are written apart and read each other's keys. When they
      # disagreed, map dot-access raised KeyError on every successful lookup —
      # and every test missed it by calling search_by_ico/2, which stops one
      # step short of this.
      extract = %{
        ico: "26185610",
        status: "AKTIVNI",
        source_url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail/26185610",
        retrieved_at: ~U[2026-08-02 09:00:00Z]
      }

      box = DatoveSchranky.format_box(%{id: "xftccth", type: "20"}, extract)
      result = DatoveSchranky.format_as_search_result(box)

      assert result.source == :czech_datove_schranky
      assert result.source_id == "xftccth"
      assert result.url =~ "ares.gov.cz"
      assert result.metadata.mailbox_type == "20"
      assert result.metadata.has_ico
      assert is_float(result.confidence)
      assert result.title =~ "xftccth"

      assert result.title =~ "type 20",
             "the ARES type code is shown as given; the older alphabetic map it " <>
               "used to consult made every real record read \"Unknown\""
    end

    test "a record missing its identifier still maps without raising" do
      extract = %{ico: nil, status: nil, source_url: "https://x.invalid", retrieved_at: nil}

      result =
        %{id: nil, type: nil}
        |> DatoveSchranky.format_box(extract)
        |> DatoveSchranky.format_as_search_result()

      assert result.source_id == nil
      refute result.metadata.has_ico
      assert result.title =~ "Unknown"
    end
  end

  describe "get_details/2 branches (offline)" do
    test "a malformed ICO is refused rather than reported as no record" do
      # A seven-digit ICO is refused by AresRos before any request. A caller
      # must be able to tell "you asked wrongly" from "this subject holds none".
      assert {:error, :invalid_ico} = DatoveSchranky.get_details("1234567")
      assert {:error, :invalid_query} = DatoveSchranky.get_details(:not_a_string)
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.DatoveSchrankyRoutingTest do
  @moduledoc """
  Query-routing regressions, offline and without touching shared state.

  The ISDS-identifier pattern is seven or more alphanumeric characters, which an
  eight-digit IČO also satisfies. Tested in that order, every IČO was routed to
  the identifier branch — which nothing can answer — leaving the ARES-backed
  lookup unreachable through `search/2`, the callback the platform's tool
  dispatcher calls. Earlier tests missed it by calling `search_by_ico/2`
  directly.

  The IČO branch is proven in the live suite, where the register answers: a
  `{:ok, [_ | _]}` there can only come from that branch, and the bug would show
  as `{:error, {:not_implemented, _}}`. Proving it here instead would mean
  draining the process-global token bucket every ARES suite shares.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.DatoveSchranky

  test "a seven-character alphanumeric query routes to the identifier branch" do
    assert {:error, {:not_implemented, reason}} = DatoveSchranky.search_mailbox("xftccth")
    assert reason =~ "ICO"
  end

  test "anything else routes to the name branch" do
    assert {:error, {:not_implemented, reason}} = DatoveSchranky.search_mailbox("Agrofert a.s.")
    assert reason =~ "search_by_ico/2"
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.DatoveSchrankyLiveTest do
  @moduledoc """
  Proves the identifier the old adapter went looking for on
  mojedatovaschranka.cz is published by ARES.

  `async: false`: shares the `czech_ares` bucket with every other live suite.
  """

  use ExUnit.Case, async: false
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.DatoveSchranky

  @moduletag :integration

  test "search_by_ico/2 returns a real ISDS identifier" do
    case with_ares_capacity(fn -> DatoveSchranky.search_by_ico("26185610") end) do
      {:ok, [box | _]} ->
        assert is_binary(box.isds_id) and byte_size(box.isds_id) > 0
        assert box.ico == "26185610"
        assert box.source_url =~ "ares.gov.cz"

      {:ok, []} ->
        flunk("expected a data box for a subject that holds one")

      {:error, reason} ->
        flunk("live data box lookup failed: #{inspect(reason)}")
    end
  end

  test "search/2 with an ICO returns a mapped result rather than raising" do
    # This is the path the platform's tool dispatcher takes. Called through
    # search_by_ico/2 instead, it skips the search-result mapping entirely.
    case with_ares_capacity(fn -> DatoveSchranky.search("26185610") end) do
      {:ok, [result | _]} ->
        assert result.source == :czech_datove_schranky
        assert is_binary(result.source_id)
        assert result.url =~ "ares.gov.cz"

      {:ok, []} ->
        flunk("expected a data box for a subject that holds one")

      {:error, reason} ->
        flunk("live search failed: #{inspect(reason)}")
    end
  end

  test "get_details/2 answers for an ICO, the identifier every sibling adapter uses" do
    case with_ares_capacity(fn -> DatoveSchranky.get_details("26185610") end) do
      {:ok, box} ->
        assert is_binary(box.isds_id)
        assert box.ico == "26185610"

      {:error, reason} ->
        flunk("live get_details failed: #{inspect(reason)}")
    end
  end

  test "a subject the register has no record of is reported as not_found" do
    # 00000000 is well-formed but not a real subject, so ARES answers NENALEZENO.
    # That is different from a subject that exists and holds no box, which is
    # reported as :no_data_box — a sole trader is frequently not required to
    # hold one, and telling a caller such a subject does not exist would be
    # wrong.
    assert {:error, :not_found} =
             with_ares_capacity(fn -> DatoveSchranky.get_details("00000000") end)
  end

  test "an eight-digit query reaches the ICO branch, not the identifier one" do
    # The routing regression: a {:error, {:not_implemented, _}} here would mean
    # the ICO was treated as an ISDS identifier.
    case with_ares_capacity(fn -> DatoveSchranky.search_mailbox("26185610") end) do
      {:ok, [_ | _]} ->
        :ok

      {:error, {:not_implemented, _}} ->
        flunk("an ICO was routed to the identifier branch")

      other ->
        flunk("unexpected: #{inspect(other)}")
    end
  end
end
