defmodule PrismaticOsintSources.Adapters.Czech.ContentEncodingOfflineTest do
  @moduledoc """
  Offline regression tests for #2095: a registry response whose body Req left
  compressed must come back as `{:error, {:undecoded_content_encoding, codecs}}`,
  never as `{:ok, []}` or as a record with every field nil.

  The adapters have no injection seam, so every request is answered by a Req
  adapter function installed through `Req.default_options/1`. That setting is
  global, so this module cannot run concurrently with other Req users.

  The undecodable case uses the `x-unsupported` codec, which Req never decodes,
  so the assertions hold whether or not the optional `:brotli` library is loaded.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.{Justice, OrRegistry, RejstrikFirem}

  @moduletag :unit

  @undecodable_body <<0x8B, 0x00, 0xFF, 0x13, 0x37, 0x00, 0x42>>

  # Captured or.justice.cz pages, kept with the domain-core client that they
  # were captured for (see that directory's README).
  @or_justice_fixtures Path.expand("../../../../../prismatic/test/fixtures/or_justice", __DIR__)

  # Answers every Req request with `responder.(request)`; no socket is opened.
  defp stub(responder) when is_function(responder, 1) do
    previous = Req.default_options()

    adapter = fn request -> {request, responder.(request)} end
    Req.default_options(Keyword.put(previous, :adapter, adapter))

    on_exit(fn -> Req.default_options(previous) end)
  end

  defp html_response(body) do
    Req.Response.new(status: 200, body: body)
    |> Req.Response.put_header("content-type", "text/html; charset=utf-8")
  end

  defp gzip_response(html) do
    html
    |> :zlib.gzip()
    |> html_response()
    |> Req.Response.put_header("content-encoding", "gzip")
  end

  defp undecodable_response do
    @undecodable_body
    |> html_response()
    |> Req.Response.put_header("content-encoding", "x-unsupported")
  end

  defp report_accept_encoding(test_pid, request) do
    send(test_pid, {:accept_encoding, Req.Request.get_header(request, "accept-encoding")})
  end

  defp refute_brotli_advertised(values) do
    unless Code.ensure_loaded?(:brotli) do
      tokens =
        values
        |> Enum.flat_map(&String.split(&1, ","))
        |> Enum.map(&(&1 |> String.split(";") |> hd() |> String.trim() |> String.downcase()))

      refute "br" in tokens
    end
  end

  # Justice.search/2 first opens a session with a GET to the portal (answered
  # plain, with a cookie), then POSTs the search form.
  defp justice_responder(search_response) do
    fn
      %Req.Request{method: :post} ->
        search_response

      %Req.Request{} ->
        Req.Response.new(status: 200, body: "<html></html>")
        |> Req.Response.put_header("set-cookie", "JSESSIONID=test; Path=/")
    end
  end

  describe "OrRegistry (fallback path production uses)" do
    # The register's real answer to `rejstrik-$firma?ico=27927822`, captured
    # 2026-10-08 for the domain-core client. Since GitLab #2124 the adapter
    # reads only the register's own result markup; the hand-written
    # `table.company-results` page that stood here never existed on the site.
    @or_search_page File.read!(Path.join(@or_justice_fixtures, "search_ico_27927822.html"))

    setup do
      # search/2 and get_details/2 take basic_search/basic_get_details only while
      # the GenServer is down, which is how production runs it.
      assert GenServer.whereis(OrRegistry) == nil,
             "OrRegistry GenServer is running; these tests target the fallback path"

      :ok
    end

    test "decodes a gzip search page it asked for and parses the companies" do
      test_pid = self()

      stub(fn request ->
        report_accept_encoding(test_pid, request)
        gzip_response(@or_search_page)
      end)

      assert {:ok, [result]} = OrRegistry.search("27927822", [])
      assert result.data.ico == "27927822"

      assert_received {:accept_encoding, accept_encoding}
      assert accept_encoding != [], "basic_search must ask Req to decompress"
      refute_brotli_advertised(accept_encoding)
    end

    test "search refuses a body Req left compressed instead of returning {:ok, []}" do
      stub(fn _request -> undecodable_response() end)

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               OrRegistry.search("CS Com Sys", [])
    end

    test "get_details refuses a body Req left compressed" do
      stub(fn _request -> undecodable_response() end)

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               OrRegistry.get_details("354402", [])
    end
  end

  describe "RejstrikFirem" do
    @rejstrik_page """
    <html><head><title>CS Com Sys s.r.o. - Rejstřík firem</title></head>
    <body><h1>CS Com Sys s.r.o.</h1><p>IČO 28433203</p></body></html>
    """

    test "decodes a gzip company page and parses the company" do
      test_pid = self()

      stub(fn request ->
        report_accept_encoding(test_pid, request)
        gzip_response(@rejstrik_page)
      end)

      assert {:ok, company} = RejstrikFirem.get_company("28433203")
      assert company.name == "CS Com Sys s.r.o."

      assert_received {:accept_encoding, accept_encoding}
      refute_brotli_advertised(accept_encoding)
    end

    test "refuses a body Req left compressed instead of a company with nil fields" do
      stub(fn _request -> undecodable_response() end)

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               RejstrikFirem.get_company("28433203")
    end
  end

  describe "Justice (osint_sources adapter)" do
    @justice_search_page """
    <html><body><div class="vysledky"><table><tbody>
      <tr>
        <td><a href="https://or.justice.cz/ias/ui/subjekt/354402">CS Com Sys s.r.o.</a></td>
        <td>28433203</td>
        <td>s.r.o.</td>
        <td>Městský soud v Praze</td>
      </tr>
    </tbody></table></div></body></html>
    """

    setup do
      # search/2 reads the session and cache ETS tables that init/0 creates.
      Justice.init()
      :ok
    end

    test "decodes a gzip search page and parses the companies" do
      stub(justice_responder(gzip_response(@justice_search_page)))

      assert {:ok, [result | _]} = Justice.search("CS Com Sys", search_type: :name)
      assert result.data.ico == "28433203"
    end

    test "refuses a body Req left compressed instead of returning {:ok, []}" do
      stub(justice_responder(undecodable_response()))

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               Justice.search("CS Com Sys", search_type: :name)
    end

    test "get_details refuses a detail page Req left compressed" do
      stub(justice_get_responder("rejstrik-firma.vysledky", undecodable_response()))

      # A unique id keeps the detail ETS cache out of the way.
      company_id = "9#{System.unique_integer([:positive])}"

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               Justice.get_details(company_id, [])
    end

    test "get_documents refuses a documents page Req left compressed" do
      stub(justice_get_responder("/dokumenty", undecodable_response()))

      assert {:error, {:undecoded_content_encoding, ["x-unsupported"]}} =
               Justice.get_documents("28433203", [])
    end
  end

  # Justice.get_details/2 and get_documents/2 open the session with a plain GET
  # to the portal, then GET a page whose URL contains `marker`.
  defp justice_get_responder(marker, page_response) do
    fn %Req.Request{url: url} ->
      if String.contains?(URI.to_string(url), marker) do
        page_response
      else
        Req.Response.new(status: 200, body: "<html></html>")
        |> Req.Response.put_header("set-cookie", "JSESSIONID=test; Path=/")
      end
    end
  end
end
