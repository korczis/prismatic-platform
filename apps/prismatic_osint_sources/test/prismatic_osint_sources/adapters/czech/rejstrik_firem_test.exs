defmodule PrismaticOsintSources.Adapters.Czech.RejstrikFiremTest do
  @moduledoc """
  Unit tests of the adapter's contract, and the GitLab #2124 regression:
  RejstrikFirem turned any `200` page into a company named after its `<h1>` or
  `<title>`, ownership and executives without their section into `{:ok, []}`,
  and every failed lookup in `search/2` into `{:ok, []}`. A page is now the
  company's only when its first IČO-labelled number is the requested IČO.

  Every request is answered by a Req adapter installed with
  `Req.default_options/1`, which is global, so the module is not async.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.RejstrikFirem

  @moduletag :unit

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

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert function_exported?(RejstrikFirem, :search, 2)
      assert function_exported?(RejstrikFirem, :health_check, 0)
      assert function_exported?(RejstrikFirem, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      if function_exported?(RejstrikFirem, :rate_limit_info, 0) do
        result = RejstrikFirem.rate_limit_info()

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
      assert function_exported?(RejstrikFirem, :search, 2)
    end

    test "accepts query string and options" do
      assert is_function(&RejstrikFirem.search/2, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(RejstrikFirem, :health_check, 0)
    end
  end

  describe "module documentation" do
    test "has @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(RejstrikFirem)

      case module_doc do
        %{"en" => doc} ->
          assert is_binary(doc)
          assert String.length(doc) > 50

        _ ->
          flunk("Module documentation missing for RejstrikFirem")
      end
    end
  end

  describe "RejstrikFirem" do
    @company_page """
    <html><head><title>CS Com Sys s.r.o. - Rejstřík firem</title></head>
    <body><h1>CS Com Sys s.r.o.</h1><p>IČO 284 33 203</p></body></html>
    """

    @other_page """
    <html><head><title>Rejstřík firem - kurzy.cz</title></head>
    <body><h1>Vyhledávání firem</h1><p>Zadejte název nebo IČO.</p></body></html>
    """

    test "a company page that states the IČO is read" do
      stub_page(@company_page)

      assert {:ok, %{name: "CS Com Sys s.r.o.", ico: "28433203"}} =
               RejstrikFirem.get_company("28433203")
    end

    test "a 200 page that does not state the IČO is not that company" do
      stub_page(@other_page)

      assert RejstrikFirem.get_company("28433203") ==
               {:error, {:unexpected_page, :ico_not_on_page}}
    end

    test "a not-found page that repeats the requested IČO is not that company" do
      stub_page("""
      <html><body><h1>Firma nenalezena</h1>
      <p>Firma s IČO 28433203 nebyla nalezena.</p></body></html>
      """)

      assert RejstrikFirem.get_company("28433203") ==
               {:error, {:unexpected_page, :not_found_page}}
    end

    test "another company's page that lists the requested IČO is not that company" do
      stub_page("""
      <html><body><h1>Jiná firma a.s.</h1><p>IČO: 123 45 678</p>
      <h2>Firmy na stejné adrese</h2><p>CS Com Sys s.r.o., IČO 28433203</p></body></html>
      """)

      assert RejstrikFirem.get_company("28433203") ==
               {:error, {:unexpected_page, :ico_not_on_page}}
    end

    test "search/2 returns the error instead of {:ok, []}" do
      stub_page(@other_page)

      assert RejstrikFirem.search("28433203", []) ==
               {:error, {:unexpected_page, :ico_not_on_page}}
    end

    test "ownership without its section is an error, not an empty list" do
      stub_page(@company_page)

      assert RejstrikFirem.get_ownership("28433203") ==
               {:error, {:unexpected_page, {:no_section, :ownership}}}
    end

    test "ownership is read from one fetch of the company page" do
      stub_page(@company_page)

      assert {:error, _} = RejstrikFirem.get_ownership("28433203")
      assert_received {:request, _url}
      refute_received {:request, _url}
    end

    test "executives without their section are an error, not an empty list" do
      stub_page(@company_page)

      assert RejstrikFirem.get_executives("28433203") ==
               {:error, {:unexpected_page, {:no_section, :executives}}}
    end

    test "ownership is not read from a page that is not the company's" do
      stub_page(@other_page)

      assert RejstrikFirem.get_ownership("28433203") ==
               {:error, {:unexpected_page, :ico_not_on_page}}
    end

    # The not-found wording counts only in the heading or title and next to
    # the labelled IČO; elsewhere on a company page it says nothing.
    test "a company page with not-found wording far from its IČO is read" do
      stub_page("""
      <html><head><title>CS Com Sys s.r.o. - Rejstřík firem</title></head>
      <body><h1>CS Com Sys s.r.o.</h1><p>IČO 284 33 203</p>
      <p>Sídlo: Praha 4, Na Pankráci 1724/129. Firma je zapsána v obchodním rejstříku Sídlo: Praha 4, Na Pankráci 1724/129. Firma je zapsána v obchodním rejstříku Sídlo: Praha 4, Na Pankráci 1724/129. Firma je zapsána v obchodním rejstříku </p>
      <footer>Hledaná stránka neexistuje? Napište nám.</footer></body></html>
      """)

      assert {:ok, %{ico: "28433203", name: "CS Com Sys s.r.o."}} =
               RejstrikFirem.get_company("28433203")
    end

    test "a not-found sentence next to the IČO under a neutral heading is not that company" do
      stub_page("""
      <html><body><h1>Vyhledávání firem</h1>
      <p>Firma s IČO 28433203 nebyla nalezena.</p></body></html>
      """)

      assert RejstrikFirem.get_company("28433203") ==
               {:error, {:unexpected_page, :not_found_page}}
    end

    test "a longer number after the IČO label is not the requested IČO" do
      stub_page("""
      <html><body><h1>Jiná firma a.s.</h1><p>IČO: 284332031</p></body></html>
      """)

      assert RejstrikFirem.get_company("28433203") ==
               {:error, {:unexpected_page, :ico_not_on_page}}
    end

    # Positive controls for the sections: an entry the extractors can read is
    # returned. (The extractors are not verified against a captured kurzy.cz
    # page; see the adapter.)
    test "ownership with a readable entry is read" do
      stub_page("""
      <html><body><h1>CS Com Sys s.r.o.</h1><p>IČO 284 33 203</p>
      <table><tr><td>Společník Jan Novák – 60 %</td></tr></table></body></html>
      """)

      assert {:ok, [%{ownership_percentage: 60, name: name}]} =
               RejstrikFirem.get_ownership("28433203")

      assert name =~ "Jan Novák"
    end

    test "executives with a readable entry are read" do
      stub_page("""
      <html><body><h1>CS Com Sys s.r.o.</h1><p>IČO 284 33 203</p>
      <table><tr><td>Jednatel: Jan Novák</td></tr></table></body></html>
      """)

      assert {:ok, [%{name: "Jan Novák", role: "jednatel"}]} =
               RejstrikFirem.get_executives("28433203")
    end

    test "a section with no readable entry is an error, not an empty list" do
      stub_page("""
      <html><body><h1>CS Com Sys s.r.o.</h1><p>IČO 284 33 203</p>
      <h2>Společníci</h2></body></html>
      """)

      assert RejstrikFirem.get_ownership("28433203") ==
               {:error, {:unexpected_page, {:unreadable_section, :ownership}}}
    end

    test "a body that is not HTML is not read as a company" do
      stub(fn _request -> Req.Response.json(%{"ico" => "28433203"}) end)

      assert RejstrikFirem.get_company("28433203") ==
               {:error, {:unexpected_page, :non_html_body}}
    end
  end
end
