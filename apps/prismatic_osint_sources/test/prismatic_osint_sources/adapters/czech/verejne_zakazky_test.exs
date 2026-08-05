defmodule PrismaticOsintSources.Adapters.Czech.VerejneZakazkyTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.VerejneZakazky

  @moduletag :unit

  setup_all do
    {:module, _} = Code.ensure_loaded(VerejneZakazky)
    :ok
  end

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(VerejneZakazky, :search, 2)
      assert function_exported?(VerejneZakazky, :health_check, 0)
      assert function_exported?(VerejneZakazky, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(VerejneZakazky, :rate_limit_info, 0) do
        result = VerejneZakazky.rate_limit_info()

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
      assert function_exported?(VerejneZakazky, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&VerejneZakazky.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(VerejneZakazky, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(VerejneZakazky)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for VerejneZakazky")
      end
    end
  end

  describe "what the bulletin can and cannot be asked (offline)" do
    test "searches the endpoint silently ignores are refused, not approximated" do
      # The VVZ search endpoint returns the same unfiltered page whether or not
      # an authority/CPV/title filter is supplied. Answering these would mean
      # presenting unfiltered data as a finding — the exact failure this adapter
      # used to commit by inventing tenders outright.
      for type <- [:title, :supplier_ico, :authority, :cpv_code] do
        assert {:error, {:not_implemented, reason}} =
                 VerejneZakazky.search("cokoliv", type: type)

        assert reason =~ "silently ignores"
        assert reason =~ "Z2022-009997", "a refusal should name the query that does work"
      end
    end

    test "a free-text query is refused rather than answered with everything" do
      assert {:error, {:not_implemented, _}} = VerejneZakazky.search("nemocnice")
    end

    test "non-string input is refused rather than raised on" do
      assert VerejneZakazky.search(:not_a_string) == {:error, :invalid_query}
      assert VerejneZakazky.get_by_id(nil) == {:error, :invalid_query}
    end

    test "bytes that are not valid UTF-8 are refused, not raised on" do
      # is_binary/1 lets these through, and String.trim/1 raises on them, so
      # the guard alone promised more than it delivered.
      garbled = <<0xFF, 0xFE, "Z2022-009997">>

      assert is_binary(garbled), "the premise of this test is that the guard passes"
      assert VerejneZakazky.search(garbled) == {:error, :invalid_query}
      assert VerejneZakazky.get_by_id(garbled) == {:error, :invalid_query}
    end

    test "a tender number is not collapsed into one arbitrary form" do
      # search/2 returns every form for a tender. get_by_id/1 promises a single
      # record, so handed the same identifier it used to keep the first form and
      # drop the rest without saying so.
      assert {:error, {:ambiguous_identifier, reason}} = VerejneZakazky.get_by_id("Z2022-009997")

      assert reason =~ "several forms"
      assert reason =~ "search/2", "the refusal should name the entry point that answers in full"

      assert {:error, {:ambiguous_identifier, _}} = VerejneZakazky.get_details("Z2022-009997")
    end
  end

  describe "search-result mapping (offline)" do
    test "reads the keys the bulletin reader writes" do
      form = %{
        form_number: "F2022-015377",
        tender_number: "Z2022-009997",
        public_id: "abc",
        title: "MOBILNÍ RTG C-RAMENA",
        form_kind: "F14",
        form_kind_label: "F14 - Oprava",
        authorities: [%{ico: "00064211", name: "Fakultní nemocnice Bulovka"}],
        cancelled?: false,
        workflow_state: "STORNOVANO",
        received_at: ~D[2022-04-22],
        published_at: ~D[2022-04-25],
        source_url: "https://vvz.nipez.cz/verejne-zakazky/abc",
        retrieved_at: ~U[2026-08-02 09:00:00Z]
      }

      result = VerejneZakazky.format_as_search_result(form)

      assert result.source == :czech_verejne_zakazky
      assert result.source_id == "F2022-015377"
      assert result.url == "https://vvz.nipez.cz/verejne-zakazky/abc"
      assert result.metadata.tender_number == "Z2022-009997"
      assert result.metadata.contracting_authorities == ["00064211"]
      refute result.metadata.cancelled
      assert result.title =~ "Bulovka"

      refute result.url =~ "zadavaci-dokumentace.pdf",
             "the adapter this replaces produced a citation-shaped link to nothing"
    end
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.VerejneZakazkyBudgetTest do
  @moduledoc """
  What a lookup costs and what may open the breaker.

  `async: false`: these read and drain the shared "czech_verejne_zakazky"
  token bucket, so they cannot run beside anything else touching it.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.VerejneZakazky

  @moduletag :unit

  @source_name "czech_verejne_zakazky"

  test "refusing a query the bulletin cannot answer spends no rate-limit token" do
    # search/2 used to charge a token of its own before delegating, while
    # VestnikVz.fetch/2 charged a second against the same bucket. That halved
    # the budget on every real lookup and, worse, spent one on these refusals —
    # requests that never leave the process.
    #
    # The bucket is created lazily on first use, so seed it and top it up;
    # otherwise there is nothing to measure and the assertion is vacuous.
    RateLimiter.check_rate_limit(@source_name)
    RateLimiter.reset(@source_name)

    %{current_tokens: before} = RateLimiter.get_status(@source_name)

    assert {:error, {:not_implemented, _}} = VerejneZakazky.search("cokoliv", type: :authority)

    %{current_tokens: remaining} = RateLimiter.get_status(@source_name)

    # Half a token of slack: the bucket refills continuously, whereas a real
    # charge is a whole token.
    assert remaining > before - 0.5, "a refusal made before any request must not cost budget"
  end

  test "a drained throttle does not open the circuit breaker" do
    # Draining the bucket makes every guarded lookup refuse before it reaches
    # the network. That is this process throttling itself, not the bulletin
    # failing, so it must not count against the breaker — otherwise a burst of
    # our own requests would block valid lookups for everyone.
    RateLimiter.check_rate_limit(@source_name)
    Enum.each(1..60, fn _ -> RateLimiter.check_rate_limit(@source_name) end)

    Enum.each(1..8, fn _ ->
      assert {:error, :rate_limited} = VerejneZakazky.search("Z2022-009997")
    end)

    assert {:ok, :closed} = VerejneZakazky.circuit_breaker_status(),
           "a throttle this process applied to itself is not an upstream fault"

    RateLimiter.reset(@source_name)
  end
end

defmodule PrismaticOsintSources.Adapters.Czech.VerejneZakazkyLiveTest do
  @moduledoc """
  Proves the adapter reads the real bulletin through the entry point the
  platform's tool dispatcher calls, not through an inner function.

  `async: false`: shares a token bucket with the rest of the suite.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.VerejneZakazky

  @moduletag :integration

  test "search/2 with a tender number returns that tender's forms" do
    case VerejneZakazky.search("Z2022-009997") do
      {:ok, [result | _] = results} ->
        assert length(results) > 1, "a tender accumulates several forms"
        assert result.source == :czech_verejne_zakazky
        assert result.metadata.tender_number == "Z2022-009997"
        assert result.url =~ "vvz.nipez.cz"

      {:ok, []} ->
        flunk("expected forms for a published tender")

      {:error, reason} ->
        flunk("live VVZ search failed: #{inspect(reason)}")
    end
  end

  test "get_by_id/1 answers for a form number" do
    case VerejneZakazky.get_by_id("F2022-015377") do
      {:ok, form} -> assert form.form_number == "F2022-015377"
      {:error, reason} -> flunk("live VVZ lookup failed: #{inspect(reason)}")
    end
  end
end
