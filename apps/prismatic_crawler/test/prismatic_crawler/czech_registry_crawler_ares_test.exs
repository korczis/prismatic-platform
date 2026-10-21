defmodule PrismaticCrawler.CzechRegistryCrawlerAresTest do
  @moduledoc """
  Regression for GitLab #2143 (crawler item): the ARES crawl of an
  investigation sent a `GET` with a `dotaz` query string that ARES v3 does not
  have, turned every failed search into `[]`, read a `200` body without
  `ekonomickeSubjekty` as `[]`, and reported `total_found: length(results)`.
  An unread ARES crawl therefore read as 0 business records.

  The crawl now POSTs the v3 search (`.../ekonomicke-subjekty/vyhledat`,
  `obchodniJmeno`) and its entry is `status: :not_checked` when no strategy
  answered, `status: :incomplete` when some failed, with `total_found: nil` in
  both; only a crawl in which every strategy answered has an integer count.

  The HTTP module is swapped through
  `config :prismatic_crawler, :czech_registry_http_client`, so the suite is
  `async: false`. The stub runs in the test process and answers from a
  responder kept in its process dictionary.
  """
  use ExUnit.Case, async: false

  alias PrismaticCrawler.CzechRegistryCrawler

  @moduletag :capture_log

  @search_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat"

  doctest CzechRegistryCrawler, only: [crawl_ares_registry: 2, assess_financial_risk: 2]

  defmodule StubHttp do
    @moduledoc false

    # Records each request in the caller's mailbox and answers it with the
    # responder the test put in the process dictionary.
    @spec post(String.t(), String.t(), list()) :: {:ok, map()} | {:error, term()}
    def post(url, body, headers) do
      send(self(), {:ares_request, :post, url, body, headers})
      respond({:post, url, Jason.decode!(body)})
    end

    @spec get(String.t(), list()) :: {:ok, map()} | {:error, term()}
    def get(url, headers) do
      send(self(), {:ares_request, :get, url, nil, headers})
      respond({:get, url})
    end

    defp respond(request) do
      responder = Process.get(:ares_stub_responder, fn _request -> {:error, :no_responder} end)
      responder.(request)
    end
  end

  @http_key :czech_registry_http_client

  setup do
    previous = Application.fetch_env(:prismatic_crawler, @http_key)
    Application.put_env(:prismatic_crawler, @http_key, StubHttp)

    on_exit(fn ->
      case previous do
        {:ok, module} -> Application.put_env(:prismatic_crawler, @http_key, module)
        :error -> Application.delete_env(:prismatic_crawler, @http_key)
      end
    end)

    :ok
  end

  defp strategy(query, type, relevance), do: %{query: query, type: type, relevance: relevance}

  defp one_strategy, do: %{strategies: [strategy("Jan Novák", :exact_match, 95)]}

  defp respond_with(fun), do: Process.put(:ares_stub_responder, fun)

  defp json(status, body), do: {:ok, %{status: status, body: Jason.encode!(body)}}

  describe "a search that was not read" do
    test "an HTTP 503 is not checked, not 0 records" do
      respond_with(fn {:post, _url, _body} -> {:ok, %{status: 503, body: ""}} end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.status == :not_checked
      assert entry.total_found == nil
      assert entry.reason == {:search_failed, [{:http_error, 503}]}
      assert entry.results == []
    end

    test "a transport error is not checked, not 0 records" do
      respond_with(fn {:post, _url, _body} -> {:error, :timeout} end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.status == :not_checked
      assert entry.total_found == nil
      assert entry.reason == {:search_failed, [:timeout]}
    end

    test "a 200 body without ekonomickeSubjekty is not checked" do
      respond_with(fn {:post, _url, _body} ->
        json(200, %{"kod" => "CHYBA_VSTUPU", "popis" => "Chybný vstup"})
      end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.status == :not_checked
      assert entry.total_found == nil
      assert {:search_failed, [{:unexpected_response, {:keys, ["kod", "popis"]}}]} = entry.reason
    end
  end

  test "one failed and one answered strategy is incomplete and not counted" do
    respond_with(fn
      {:post, _url, %{"obchodniJmeno" => "Jan Novák"}} ->
        {:ok, %{status: 503, body: ""}}

      {:post, _url, %{"obchodniJmeno" => "Novák"}} ->
        json(200, %{
          "pocetCelkem" => 1,
          "ekonomickeSubjekty" => [%{"ico" => "12345678", "obchodniJmeno" => "Novák s.r.o."}]
        })

      {:get, _detail_url} ->
        json(200, %{"ico" => "12345678", "pravniForma" => "112"})
    end)

    analysis = %{
      strategies: [strategy("Jan Novák", :exact_match, 95), strategy("Novák", :normalized, 90)]
    }

    entry = CzechRegistryCrawler.crawl_ares_registry(analysis)

    assert entry.status == :incomplete
    assert entry.total_found == nil

    assert entry.failed_strategies == [
             %{query: "Jan Novák", type: :exact_match, reason: {:http_error, 503}}
           ]

    assert [record] = entry.results
    assert record["ico"] == "12345678"
    assert record["pravniForma"] == "112"
    assert record.search_strategy == :normalized
  end

  describe "pocetCelkem decides whether a search answer is complete (GitLab #2122)" do
    test "a page shorter than pocetCelkem is incomplete, not the full count" do
      respond_with(fn
        {:post, _url, _body} ->
          json(200, %{
            "pocetCelkem" => 1543,
            "ekonomickeSubjekty" => [%{"ico" => "12345678", "obchodniJmeno" => "Novák s.r.o."}]
          })

        {:get, _detail_url} ->
          {:ok, %{status: 404, body: ""}}
      end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.status == :incomplete
      assert entry.total_found == nil
      assert entry.failed_strategies == []

      assert entry.truncated_strategies == [
               %{query: "Jan Novák", type: :exact_match, read: 1, total: 1543}
             ]

      assert [%{"ico" => "12345678"}] = entry.results
    end

    test "a list without pocetCelkem is not checked, not 0 records" do
      respond_with(fn {:post, _url, _body} -> json(200, %{"ekonomickeSubjekty" => []}) end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.status == :not_checked
      assert entry.total_found == nil

      assert entry.reason ==
               {:search_failed, [{:unexpected_response, {:keys, ["ekonomickeSubjekty"]}}]}
    end

    test "an empty page under a positive pocetCelkem is not checked" do
      respond_with(fn {:post, _url, _body} ->
        json(200, %{"pocetCelkem" => 12, "ekonomickeSubjekty" => []})
      end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.status == :not_checked
      assert entry.total_found == nil
    end
  end

  describe "the report over an ARES entry that was not read in full" do
    test "financial risk is not assessed when ARES was not read" do
      results = %{
        ares: %{status: :not_checked, total_found: nil, results: []},
        justice_or: %{total_found: 0, results: []},
        cuzk: %{total_found: 0, results: []},
        isir: %{total_found: 0, results: []}
      }

      risk = CzechRegistryCrawler.assess_financial_risk(results, %{})

      assert risk.risk_score == nil
      assert risk.risk_level == :not_assessed
      assert risk.not_read == [:ares]
      refute Map.has_key?(risk, :asset_diversification)
    end

    test "financial risk is not assessed when ARES was only partly read" do
      results = %{ares: %{status: :incomplete, total_found: nil, results: [%{"ico" => "1"}]}}

      risk = CzechRegistryCrawler.assess_financial_risk(results, %{})

      assert risk.risk_level == :not_assessed
      assert risk.reason == {:not_read, [:ares]}
    end

    # Positive control: business registries read in full are scored.
    test "financial risk is scored when the business registries were read" do
      results = %{
        ares: %{total_found: 0, results: []},
        justice_or: %{total_found: 0, results: []}
      }

      risk = CzechRegistryCrawler.assess_financial_risk(results, %{})

      assert risk.risk_score == 50
      assert risk.risk_level == :elevated_risk
      assert risk.asset_diversification.business_assets == 0
    end

    test "a partly read ARES is not counted as searched and is named" do
      results = %{
        ares: %{status: :incomplete, total_found: nil, results: [%{"ico" => "1"}]},
        isir: %{total_found: 0, results: []}
      }

      completeness = CzechRegistryCrawler.assess_investigation_completeness(results)

      assert completeness.registries_searched == 1
      assert completeness.registries_incomplete == [:ares]
      assert completeness.registries_not_checked == []
    end
  end

  describe "the full report over an ARES entry that was not read in full" do
    defp registries_read_empty do
      for key <- [:justice_or, :cuzk, :isir, :czso, :professional], into: %{} do
        {key, %{registry: Atom.to_string(key), total_found: 0, results: []}}
      end
    end

    defp report_for(results) do
      CzechRegistryCrawler.build_intelligence_report("Jan Novák", results, search_analysis())
    end

    defp search_analysis do
      %{strategies: [strategy("Jan Novák", :exact_match, 95)], confidence_level: :high}
    end

    test "an unread ARES is named and its financial risk is not assessed" do
      ares = %{
        registry: "ARES Business Registry",
        status: :not_checked,
        reason: {:search_failed, [:timeout]},
        total_found: nil
      }

      results = Map.put(registries_read_empty(), :ares, Map.put(ares, :results, []))

      report = report_for(results)

      assert report.investigation_metadata.registries_not_checked == [:ares]
      assert report.investigation_metadata.total_records_discovered == 0
      assert report.financial_risk_assessment.risk_score == nil
      assert report.financial_risk_assessment.risk_level == :not_assessed
      assert report.executive_summary.investigation_completeness.registries_not_checked == [:ares]
    end

    test "a partly read ARES with v3 records is named, not counted as searched" do
      record = %{"ico" => "12345678", "obchodniJmeno" => "Jan Novák s.r.o.", "stav" => "AKTIVNI"}

      ares = %{
        registry: "ARES Business Registry",
        status: :incomplete,
        failed_strategies: [],
        truncated_strategies: [%{query: "Novák", type: :exact_match, read: 1, total: 1543}],
        total_found: nil,
        results: [record]
      }

      results = Map.put(registries_read_empty(), :ares, ares)

      report = report_for(results)

      assert report.investigation_metadata.registries_incomplete == [:ares]
      assert report.investigation_metadata.registries_searched == 5
      assert report.financial_risk_assessment.reason == {:not_read, [:ares]}
      assert report.executive_summary.investigation_completeness.registries_incomplete == [:ares]
    end

    # Positive control: an ARES read in full is scored in the full report.
    test "an ARES read in full is scored" do
      ares = %{registry: "ARES Business Registry", total_found: 0, results: []}
      results = Map.put(registries_read_empty(), :ares, ares)

      report = report_for(results)

      assert is_integer(report.financial_risk_assessment.risk_score)
      assert report.investigation_metadata.registries_not_checked == []
      assert report.investigation_metadata.registries_incomplete == []
    end
  end

  describe "search answers across strategies" do
    test "a subject found by two strategies is one record" do
      respond_with(fn
        {:post, _url, _body} ->
          json(200, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [%{"ico" => "12345678"}]})

        {:get, _detail_url} ->
          {:ok, %{status: 404, body: ""}}
      end)

      analysis = %{
        strategies: [strategy("Jan Novák", :exact_match, 95), strategy("Novák", :normalized, 90)]
      }

      entry = CzechRegistryCrawler.crawl_ares_registry(analysis)

      assert entry.total_found == 1
      assert [%{"ico" => "12345678", search_strategy: :exact_match}] = entry.results
    end

    test "an IČO that is not eight digits is not put into the detail URL" do
      respond_with(fn {:post, _url, _body} ->
        json(200, %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [%{"ico" => "../admin"}]})
      end)

      entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

      assert entry.total_found == 1
      refute_received {:ares_request, :get, _url, _body, _headers}
    end
  end

  # The stub stands in for PrismaticCrawler.HttpClient: the functions it
  # replaces exist there with the arities the crawler calls, and their
  # success value is a Finch response carrying `status` and `body`.
  test "PrismaticCrawler.HttpClient has the post/3 and get/2 the crawler calls" do
    assert Code.ensure_loaded?(PrismaticCrawler.HttpClient)
    assert function_exported?(PrismaticCrawler.HttpClient, :post, 3)
    assert function_exported?(PrismaticCrawler.HttpClient, :get, 2)
    assert %{status: 200, body: "{}"} = %Finch.Response{status: 200, body: "{}"}
  end

  # Positive control: ARES answered and found nothing; that is a count of 0.
  test "an answered search with no subjects counts 0 and is not marked unread" do
    respond_with(fn {:post, _url, _body} ->
      json(200, %{"pocetCelkem" => 0, "ekonomickeSubjekty" => []})
    end)

    entry = CzechRegistryCrawler.crawl_ares_registry(one_strategy())

    assert entry.total_found == 0
    assert entry.results == []
    refute Map.has_key?(entry, :status)
  end

  test "the search is the ARES v3 POST by obchodniJmeno, without dotaz" do
    respond_with(fn {:post, _url, _body} ->
      json(200, %{"pocetCelkem" => 0, "ekonomickeSubjekty" => []})
    end)

    CzechRegistryCrawler.crawl_ares_registry(one_strategy())

    assert_received {:ares_request, :post, url, body, headers}
    assert url == @search_url
    refute url =~ "dotaz"

    decoded = Jason.decode!(body)
    assert decoded == %{"obchodniJmeno" => "Jan Novák", "start" => 0, "pocet" => 100}
    refute Map.has_key?(decoded, "dotaz")
    assert {"Content-Type", "application/json"} in headers

    refute_received {:ares_request, :get, _url, _body, _headers}
  end
end
