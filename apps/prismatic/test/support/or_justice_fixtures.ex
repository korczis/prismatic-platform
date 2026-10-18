defmodule Prismatic.OrJusticeFixtures do
  @moduledoc """
  Captured pages of the Czech public register (`or.justice.cz`) and an ARES
  record, plus a `Req.Test` plug that serves them the way the real hosts do.

  The pages under `test/fixtures/or_justice/` were fetched from the live site
  on 2026-10-08. They are NOT verbatim: page chrome was removed and every
  natural person (name, birth date, home address) was replaced by a synthetic
  one. `test/fixtures/or_justice/README.md` lists the source URL of every
  file and exactly what was changed. Company data is real.

  `test/fixtures/ares/ekonomicke_subjekty_25725882.json` is the unmodified
  ARES v3 record of REDACTED a.s.; it names no natural person.

  `test/fixtures/isir/` holds three ISIR result pages captured the same day
  (see its README.md), also with page chrome removed; they name no natural
  person.
  """

  @fixtures_dir Path.expand("../fixtures", __DIR__)

  @search_by_ico %{
    "25725882" => "search_ico_25725882.html",
    "27927822" => "search_ico_27927822.html",
    "21612455" => "search_ico_21612455.html",
    "28194306" => "search_ico_28194306_struck_off.html"
  }

  @search_by_name %{
    "REDACTED HOLDING" => "search_name_REDACTED_holding.html",
    "REDACTED HOLDING, SE" => "search_name_REDACTED_holding.html",
    "a" => "search_name_a_no_result_container.html"
  }

  @extracts %{
    "515574" => "extract_platny_515574.html",
    "329650" => "extract_platny_329650.html",
    "1239464" => "extract_platny_1239464.html"
  }

  @doc "Reads a captured `or.justice.cz` page."
  @spec html(String.t()) :: binary()
  def html(name), do: File.read!(Path.join([@fixtures_dir, "or_justice", name]))

  @first_50_rows 50

  @doc """
  A complete "prvních 50" result page.

  The stored fixture `search_name_REDACTED_first_50.html` keeps the register's
  "Počet nalezených subjektů: prvních 50" heading but only the first five of
  its fifty rows (the full page is 115 KB). This rebuilds a fifty-row page by
  repeating those five captured rows ten times and offsetting each copy's
  `subjektId`, so every row stays distinct. Rows 6-50 are therefore copies,
  not captured data.
  """
  @spec first_50_page() :: binary()
  def first_50_page do
    page = html("search_name_REDACTED_first_50.html")
    [head, rest] = String.split(page, ~s(<li class="result ), parts: 2)
    [rows, tail] = String.split(~s(<li class="result ) <> rest, "</ol>", parts: 2)
    captured = length(String.split(rows, ~s(<li class="result ))) - 1
    copies = div(@first_50_rows, captured)

    repeated =
      Enum.map_join(0..(copies - 1), fn copy ->
        Regex.replace(~r/subjektId=(\d+)/, rows, fn _match, id ->
          "subjektId=#{String.to_integer(id) + copy * 10_000_000}"
        end)
      end)

    head <> repeated <> "</ol>" <> tail
  end

  @doc """
  A result page with the given rows.

  Takes the one-row page `search_name_REDACTED_holding.html` (REDACTED HOLDING, SE,
  IČO 27927822, subjektId 329650) and repeats its row once per entry of
  `rows`, each a keyword list: `:ico` (eight digits), `:subjekt_id`, and
  `:struck_off` (adds the register's "Vymazáno" state and drops the
  current-extract link, as the real struck-off row does). The stated count is
  set to the number of rows. Used to build pages the register can return but
  that were not captured, such as two subjects with one name.
  """
  @spec same_name_page([keyword()]) :: binary()
  def same_name_page(rows) do
    page = html("search_name_REDACTED_holding.html")
    [head, rest] = String.split(page, ~s(<li class="result ), parts: 2)
    [row, tail] = String.split(~s(<li class="result ) <> rest, "</ol>", parts: 2)

    head =
      String.replace(head, "subjektů: <span>1</span>", "subjektů: <span>#{length(rows)}</span>")

    head <> Enum.map_join(rows, &same_name_row(row, &1)) <> "</ol>" <> tail
  end

  defp same_name_row(row, opts) do
    <<a::binary-size(3), b::binary-size(2), c::binary-size(3)>> = Keyword.fetch!(opts, :ico)
    gap = ~s(<span style="margin-left: 0.5em"></span>)

    row
    |> String.replace("279#{gap}27#{gap}822", "#{a}#{gap}#{b}#{gap}#{c}")
    |> String.replace("subjektId=329650", "subjektId=#{Keyword.fetch!(opts, :subjekt_id)}")
    |> then(fn row ->
      if Keyword.get(opts, :struck_off, false) do
        row
        |> String.replace(
          "</strong>\n</td>",
          ~s(</strong>\n<br />\n<span class="subject-state vymazano">Vymazáno</span>\n</td>),
          global: false
        )
        |> String.replace(~r{<li><a href="[^"]*typ=PLATNY[^"]*">Výpis platných</a></li>\n?}, "")
      else
        row
      end
    end)
  end

  @doc """
  Reads a captured ISIR ("lustrace") result page from `test/fixtures/isir/`.
  """
  @spec isir(String.t()) :: binary()
  def isir(name), do: File.read!(Path.join([@fixtures_dir, "isir", name]))

  @doc """
  An ISIR result page that states `stated` debtors and lists `listed`.

  Built from the captured one-debtor page by repeating its single entry and
  rewriting the stated count. With `stated` above `listed` this is the page
  ISIR returns when more debtors match than one request holds.
  """
  @spec isir_page(non_neg_integer(), non_neg_integer()) :: binary()
  def isir_page(stated, listed) do
    page = isir("lustrace_ic_25083325_one_debtor.html")
    open = ~s(<tr>\n<td class="underLined">\n<table)
    close = "</td>\n</tr>\n</table>\n</div>"

    [head, rest] = String.split(page, open, parts: 2)
    [entry, tail] = String.split(rest, close, parts: 2)
    row = open <> entry <> "</td>\n</tr>\n"

    String.replace(head, "<b>1</b>", "<b>#{stated}</b>") <>
      String.duplicate(row, listed) <> "</table>\n</div>" <> tail
  end

  @doc """
  An ISIR result page listing one natural person as the debtor.

  No captured page names a natural person, and ISIR's `robots.txt` disallows
  all crawling, so none was fetched: this is the captured one-debtor page with
  the company replaced by the synthetic person `name` (for example
  `"Martin Pavlík"`), born `birth_date`, living at `address`. The IČ is
  emptied and the address row is relabelled "Bydliště" (the label
  `JusticeClient` reads for a person). Case number, court and status stay as
  captured. How ISIR orders a person's first name and surname in the
  "Jméno/název" cell is not captured; the order given in `name` is used.
  """
  @spec isir_person_page(String.t(), String.t(), String.t()) :: binary()
  def isir_person_page(name, birth_date, address) do
    "lustrace_ic_25083325_one_debtor.html"
    |> isir()
    |> String.replace(
      "<td>IČ:</td>\n<td><b>25083325</b></td>",
      "<td>Příjmení:</td>\n<td><b>#{name}</b></td>"
    )
    |> String.replace("Sberbank CZ, a.s. v likvidaci", name)
    |> String.replace(
      "<span class=\"vysledekLustrace\">\n25083325\n</span>",
      ~s(<span class="vysledekLustrace">\n</span>)
    )
    |> String.replace(
      "<span class=\"vysledekLustrace\">\n/\n</span>",
      ~s(<span class="vysledekLustrace">\n/ #{birth_date}\n</span>)
    )
    |> String.replace("Sídlo společnosti:", "Bydliště:")
    |> String.replace("Praha 5, U Trezorky 921/2, PSČ 158 00", address)
    |> String.replace(
      ~r{<a class="hidden_for_print" href="https://or.justice.cz[^"]*">Obchodní rejstřík</a>},
      ""
    )
  end

  @doc """
  The captured one-debtor page with its case shown as `status`, optionally
  marked closed.

  No closed case was captured (and ISIR's `robots.txt` disallows fetching
  one). With `closed: true` every `vysledekLustrace` span becomes
  `skoncenyVysledekLustrace`, the class the register uses for a closed case
  (recorded from live pages in `JusticeClient`'s parser comments); only the
  "Spisová značka" block's class is read. Synthetic apart from the captured
  company, case number and court.
  """
  @spec isir_case_page(String.t(), keyword()) :: binary()
  def isir_case_page(status, opts \\ []) do
    page =
      "lustrace_ic_25083325_one_debtor.html"
      |> isir()
      |> String.replace("\nProhlášený konkurs\n", "\n#{status}\n")

    if Keyword.get(opts, :closed, false) do
      String.replace(
        page,
        ~s(<span class="vysledekLustrace">),
        ~s(<span class="skoncenyVysledekLustrace">)
      )
    else
      page
    end
  end

  @doc "Reads the captured ARES record for `ico`."
  @spec ares(String.t()) :: map()
  def ares(ico) do
    [@fixtures_dir, "ares", "ekonomicke_subjekty_#{ico}.json"]
    |> Path.join()
    |> File.read!()
    |> Jason.decode!()
  end

  @doc """
  Answers a request the way the live hosts do: a known IČO, name or
  `subjektId` gets its captured page; an unknown IČO or name gets the genuine
  zero-hit page; an unknown `subjektId` gets the register's "Nenalezeno" page.
  The name `REDACTED` gets `first_50_page/0`.
  ARES answers the one captured IČO and 404 for any other.
  """
  @spec route(Plug.Conn.t()) :: Plug.Conn.t()
  def route(%Plug.Conn{host: "or.justice.cz"} = conn) do
    conn = Plug.Conn.fetch_query_params(conn)
    params = conn.query_params

    body =
      cond do
        String.ends_with?(conn.request_path, "/rejstrik-firma.vysledky") ->
          html(Map.get(@extracts, params["subjektId"], "extract_invalid_subjekt_id.html"))

        params["nazev"] == "REDACTED" ->
          first_50_page()

        ico = params["ico"] ->
          html(Map.get(@search_by_ico, ico, "search_ico_00000019_zero_hits.html"))

        name = params["nazev"] ->
          html(Map.get(@search_by_name, name, "search_ico_00000019_zero_hits.html"))

        true ->
          # No search parameter: the site renders the bare form.
          html("search_name_a_no_result_container.html")
      end

    Req.Test.html(conn, body)
  end

  # ISIR: the two captured IČO answers; any other IČO gets the zero-debtor page
  # of 25725882 (its criteria line then names another IČO than was asked,
  # which no test relies on).
  def route(%Plug.Conn{host: "isir.justice.cz"} = conn) do
    conn = Plug.Conn.fetch_query_params(conn)

    page =
      case conn.query_params do
        %{"ic" => "25083325"} -> "lustrace_ic_25083325_one_debtor.html"
        %{"nazev_osoby" => "a"} -> "lustrace_nazev_a_too_general.html"
        _other -> "lustrace_ic_25725882_zero_debtors.html"
      end

    Req.Test.html(conn, isir(page))
  end

  def route(%Plug.Conn{host: "ares.gov.cz"} = conn) do
    case conn.path_info |> List.last() do
      "25725882" = ico -> Req.Test.json(conn, ares(ico))
      _other -> Plug.Conn.send_resp(conn, 404, "")
    end
  end
end
