defmodule PrismaticOsintSources.Adapters.Czech.OrRegistryTest do
  @moduledoc """
  Unit tests of the adapter's contract, and the GitLab #2124 regression:
  OrRegistry looked for `table.company-results tbody tr`, `.search-results tr`
  rows with at least three `<td>` and `tr.company-row`. The register's real
  result page (captured 2026-10-08, `apps/prismatic/test/fixtures/or_justice/`)
  lists each subject as an `li.result` holding a `th`/`td` table, so a company
  the register found read as `{:ok, []}`, and a Floki parse error was `[]` too.
  The GenServer path (`execute_or_request/3`) also cached that answer. A search
  is now read only from the register's `#SearchResults` page with its stated
  count; an extract only from `.vypis-c`.

  Every request is answered by a Req adapter installed with
  `Req.default_options/1`, which is global, so the module is not async.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.OrRegistry

  @moduletag :unit

  @or_justice_fixtures Path.expand("../../../../../prismatic/test/fixtures/or_justice", __DIR__)

  # The markup the adapter used to expect; the register never served it.
  @drifted_search_page """
  <html><body>
    <table class="company-results"><tbody>
      <tr>
        <td><a href="/ias/ui/rejstrik-firma.vysledky?subjektId=354402">CS Com Sys s.r.o.</a></td>
        <td>28433203</td><td>s.r.o.</td><td>Městský soud v Praze</td><td>active</td>
      </tr>
    </tbody></table>
  </body></html>
  """

  defp or_page(name), do: File.read!(Path.join(@or_justice_fixtures, name))

  defp html(body) do
    Req.Response.new(status: 200, body: body)
    |> Req.Response.put_header("content-type", "text/html; charset=utf-8")
  end

  # Answers every Req request with `responder.(request)` and reports it.
  defp stub(responder) when is_function(responder, 1) do
    test = self()
    previous = Req.default_options()

    adapter = fn request ->
      send(test, {:request, URI.to_string(request.url)})
      {request, responder.(request)}
    end

    Req.default_options(Keyword.put(previous, :adapter, adapter))
    on_exit(fn -> Req.default_options(previous) end)
  end

  defp stub_page(body), do: stub(fn _request -> html(body) end)

  setup do
    RateLimiter.reset("czech_or_enhanced")
    :ok
  end

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(OrRegistry, :search, 2)
      assert function_exported?(OrRegistry, :health_check, 0)
      assert function_exported?(OrRegistry, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(OrRegistry, :rate_limit_info, 0) do
        result = OrRegistry.rate_limit_info()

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
      assert function_exported?(OrRegistry, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&OrRegistry.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(OrRegistry, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(OrRegistry)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for OrRegistry")
      end
    end
  end

  describe "OrRegistry GenServer path (execute_or_request/3)" do
    setup do
      start_supervised!({OrRegistry, [auto_evolution: false]})
      :ok
    end

    test "reads the register's result page" do
      stub_page(or_page("search_ico_27927822.html"))

      assert {:ok, [result]} = OrRegistry.search("27927822", [])
      assert result.source_id == "329650"
      assert result.data.ico == "27927822"
      assert result.data.company_name == "REDACTED HOLDING, SE"
      assert result.data.registration_court == "Městského soudu v Praze"
      assert_received {:request, url}
      assert url =~ "or.justice.cz/ias/ui/rejstrik-"
    end

    test "{:ok, []} only when the register states zero subjects" do
      stub_page(or_page("search_ico_00000019_zero_hits.html"))

      assert OrRegistry.search("00000019", []) == {:ok, []}
    end

    test "a struck-off subject carries the register's state" do
      stub_page(or_page("search_ico_28194306_struck_off.html"))

      assert {:ok, [result]} = OrRegistry.search("28194306", [])
      assert result.data.status == "vymazáno"
    end

    test "a page in the markup the adapter used to expect is not read as found or empty" do
      stub_page(@drifted_search_page)

      assert OrRegistry.search("28433203", []) ==
               {:error, {:unexpected_page, :no_result_container}}
    end

    test "the bare search form the register shows for a refused query is an error" do
      stub_page(or_page("search_name_a_no_result_container.html"))

      assert OrRegistry.search("a", []) == {:error, {:unexpected_page, :no_result_container}}
    end

    test "a stated count the rows do not match is an error" do
      page =
        "search_ico_27927822.html"
        |> or_page()
        |> String.replace(~r/<li class="result.*<\/li>/s, "")

      stub_page(page)

      assert OrRegistry.search("27927822", []) ==
               {:error, {:unexpected_page, {:result_count_mismatch, stated: 1, parsed: 0}}}
    end

    test "a non-2xx answer is an error" do
      stub(fn _request -> Req.Response.new(status: 503, body: "") end)

      assert OrRegistry.search("27927822", []) == {:error, {:http_error, 503}}
    end

    test "an unread page is not cached: the next search asks the register again" do
      stub_page(@drifted_search_page)
      assert {:error, {:unexpected_page, _}} = OrRegistry.search("27927822", [])

      stub_page(or_page("search_ico_27927822.html"))
      assert {:ok, [%{source_id: "329650"}]} = OrRegistry.search("27927822", [])
    end

    test "the register's \"Nenalezeno\" extract is :not_found" do
      stub_page(or_page("extract_invalid_subjekt_id.html"))

      assert OrRegistry.get_details("999999999", []) == {:error, :not_found}
    end

    test "a page that is not an extract is not read as company details" do
      stub_page(@drifted_search_page)

      assert OrRegistry.get_details("354402", []) ==
               {:error, {:unexpected_page, :no_extract_container}}
    end

    # The detail selectors (`h1.nazev`, `.ico`, ...) match nothing on the real
    # extract, which this adapter cannot read yet. It says so instead of
    # returning details whose every field is nil or "Unknown".
    test "a real extract the adapter cannot read is an error, not empty details" do
      stub_page(or_page("extract_platny_329650.html"))

      assert OrRegistry.get_details("329650", []) ==
               {:error, {:unexpected_page, :unreadable_extract}}
    end

    # The register lists only the first N when the hits run over its limit,
    # "Počet nalezených subjektů: prvních N"; each result says so.
    test "a list the register cut off is read and marked as truncated" do
      page =
        "search_ico_27927822.html"
        |> or_page()
        |> String.replace(
          "Počet nalezených subjektů: <span>1</span>",
          "Počet nalezených subjektů: <span>prvních 1</span>"
        )

      stub_page(page)

      assert {:ok, [result]} = OrRegistry.search("27927822", [])
      assert result.source_id == "329650"
      assert result.metadata.list_truncated == true
    end

    test "a stated count the adapter cannot read is an error" do
      page =
        "search_ico_27927822.html"
        |> or_page()
        |> String.replace(
          "Počet nalezených subjektů: <span>1</span>",
          "Počet nalezených subjektů: <span>mnoho</span>"
        )

      stub_page(page)

      assert OrRegistry.search("27927822", []) ==
               {:error, {:unexpected_page, {:unreadable_result_count, "mnoho"}}}
    end

    test "a result row without a subjektId is an error, not a company with an invented id" do
      page =
        "search_ico_27927822.html"
        |> or_page()
        |> String.replace("subjektId=329650", "subjekt=329650")

      stub_page(page)

      assert {:error, {:unexpected_page, {:unreadable_result, 1, _reason}}} =
               OrRegistry.search("27927822", [])
    end

    test "a body that is not HTML is an error" do
      stub(fn _request -> Req.Response.json(%{"subjekty" => []}) end)

      assert OrRegistry.search("27927822", []) ==
               {:error, {:unexpected_page, :non_html_body}}
    end

    # search/2 and get_details/2 delegate to these while the GenServer runs.
    test "search_enhanced/2 reads the result page and refuses drifted markup" do
      stub_page(or_page("search_ico_27927822.html"))
      assert {:ok, [%{source_id: "329650"}]} = OrRegistry.search_enhanced("27927822", [])

      stub_page(@drifted_search_page)

      assert OrRegistry.search_enhanced("28433203", []) ==
               {:error, {:unexpected_page, :no_result_container}}
    end

    test "get_enhanced_details/2 does not return details it could not read" do
      stub_page(or_page("extract_platny_329650.html"))

      assert OrRegistry.get_enhanced_details("329650", []) ==
               {:error, {:unexpected_page, :unreadable_extract}}
    end
  end

  describe "OrRegistry fallback path (GenServer down)" do
    setup do
      assert GenServer.whereis(OrRegistry) == nil
      :ok
    end

    test "reads the register's result page" do
      stub_page(or_page("search_ico_27927822.html"))

      assert {:ok, [%{source_id: "329650"}]} = OrRegistry.search("27927822", [])
    end

    test "a page in the markup the adapter used to expect is an error" do
      stub_page(@drifted_search_page)

      assert OrRegistry.search("28433203", []) ==
               {:error, {:unexpected_page, :no_result_container}}
    end
  end
end
