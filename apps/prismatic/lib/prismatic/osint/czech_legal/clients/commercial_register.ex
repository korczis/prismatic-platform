defmodule Prismatic.OSINT.CzechLegal.Clients.CommercialRegister do
  @moduledoc """
  Client for the Czech public register (Veřejný rejstřík, `or.justice.cz`).

  ## Endpoints (verified against the live site)

    * Search: `https://or.justice.cz/ias/ui/rejstrik-$firma?ico=<ico>` or
      `?nazev=<name>`; every hit links to its `subjektId`.
    * Current extract:
      `https://or.justice.cz/ias/ui/rejstrik-firma.vysledky?subjektId=<id>&typ=PLATNY`
    * Full extract (history): the same with `typ=UPLNY`. Its URL is returned
      with every hit; its content is not parsed here.

  Searches always send `jenPlatne=VSECHNY`. The site default (`PLATNE`) hides
  struck-off subjects, so a deleted company would read as "not registered".

  ## Result contract

    * `{:ok, []}` — the register answered and reported zero subjects.
    * `{:ok, hits}` — what the register returned, including the real
      `subjektId` of every hit.
    * `{:error, reason}` — the register could not be read: transport failure,
      a non-200 status, or a page that is not a result list (the site answers
      refused queries with HTTP 200 and a bare form). This is never folded
      into `{:ok, []}`.

  Parsing lives in `Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.Parser`.

  ## Configuration

      config :prismatic, Prismatic.OSINT.CzechLegal.Clients.CommercialRegister,
        rate_limit_ms: 2_000

  `rate_limit_ms` is the least time between two requests to the register
  (default 2 s), counted across every process of the VM through
  `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`; without that limiter a
  lookup is `{:error, :rate_limiter_not_started}` and sends nothing. The
  HTTP layer is `Prismatic.OSINT.CzechLegal.Clients.Base`, which tests point
  at a `Req.Test` stub through `:czech_legal_req_options`.
  """

  alias Prismatic.OSINT.CzechLegal.Clients.Base
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.Parser

  require Logger

  @base_url "https://or.justice.cz/ias/ui"
  @search_endpoint "#{@base_url}/rejstrik-$firma"
  @extract_endpoint "#{@base_url}/rejstrik-firma.vysledky"
  @documents_endpoint "#{@base_url}/vypis-sl-firma"
  @default_rate_limit_ms 2_000
  @request_timeout 30_000
  @name_search_modes %{starts_with: "STARTS_WITH", word_prefix: "CONTAINS"}
  @page_sizes [50, 200, 500]

  @typedoc "A search hit as returned by the register, plus the URLs derived from its `subjektId`."
  @type hit :: %{
          subjekt_id: String.t(),
          company_name: String.t(),
          ico: String.t() | nil,
          file_reference: String.t() | nil,
          file_number: String.t() | nil,
          registration_court: String.t() | nil,
          registration_date: Date.t() | nil,
          registered_office: String.t() | nil,
          subject_state: String.t() | nil,
          struck_off: boolean(),
          has_current_extract: boolean(),
          extract_url: String.t() | nil,
          full_extract_url: String.t(),
          documents_url: String.t(),
          source_url: String.t()
        }

  @typedoc "Hits of one search plus whether the register cut the list off."
  @type search_page :: %{
          hits: [hit()],
          truncated: boolean(),
          stated_count: non_neg_integer() | nil
        }

  @type error ::
          :invalid_ico
          | :invalid_name
          | :invalid_subjekt_id
          | {:http_error, pos_integer()}
          | {:transport_error, term()}
          | {:unexpected_page, term()}
          | {:parse_error, term()}
          | :rate_limiter_not_started
          | {:rate_limiter_unavailable, term()}
          | term()

  @doc """
  Search for a subject by IČO.

  The IČO is reduced to its digits and left-padded to eight, the form the
  register prints. Anything that is not one to eight digits is
  `{:error, :invalid_ico}` and no request is made.
  """
  @spec search_by_ico(String.t()) :: {:ok, [hit()]} | {:error, error()}
  def search_by_ico(ico) when is_binary(ico) do
    with {:ok, normalized} <- normalize_ico(ico) do
      Logger.info("Czech Commercial Register IČO search: #{normalized}")
      search([{"ico", normalized}, {"jenPlatne", "VSECHNY"}])
    end
  end

  @doc """
  Search for subjects by name.

  ## Options

    * `:mode` — the site's "Typ hledání v názvu" select (labels read from the
      live form on 2026-10-08): `:starts_with` (default) sends `STARTS_WITH`,
      labelled "Od začátku" — the name begins with the query; `:word_prefix`
      sends `CONTAINS`, labelled "Dle začátku slov" — the query words begin
      words anywhere in the name. Despite its value, `CONTAINS` is not a
      substring search: `OLDING, SE` finds nothing, `HOLDING, SE` finds
      "REDACTED HOLDING, SE".
    * `:max_results` — `50`, `200` or `500` (default `500`).

  The result is the plain list of hits. When the register has more subjects
  than `:max_results` it returns only the first N; this function cannot show
  that, so a caller for whom a missing name matters must use
  `search_page_by_name/2` and read `:truncated`.
  """
  @spec search_by_name(String.t(), keyword()) :: {:ok, [hit()]} | {:error, error()}
  def search_by_name(company_name, opts \\ []) when is_binary(company_name) and is_list(opts) do
    with {:ok, page} <- search_page_by_name(company_name, opts), do: {:ok, page.hits}
  end

  @doc """
  Search for subjects by name and say whether the list is complete.

  Same options as `search_by_name/2`. Returns `%{hits: hits, truncated:
  boolean, stated_count: n | nil}`. `truncated: true` means the register
  answered "prvních N": more subjects match than were returned, the total is
  not stated (`stated_count: nil`), and the absence of a name from `hits`
  proves nothing.
  """
  @spec search_page_by_name(String.t(), keyword()) :: {:ok, search_page()} | {:error, error()}
  def search_page_by_name(company_name, opts \\ [])
      when is_binary(company_name) and is_list(opts) do
    with {:ok, name} <- normalize_name(company_name),
         {:ok, mode} <- fetch_option(@name_search_modes, Keyword.get(opts, :mode, :starts_with)),
         {:ok, page_size} <- page_size(Keyword.get(opts, :max_results, 500)) do
      Logger.info("Czech Commercial Register name search: #{name}")

      search_page([
        {"nazev", name},
        {"typHledani", mode},
        {"jenPlatne", "VSECHNY"},
        {"polozek", Integer.to_string(page_size)}
      ])
    end
  end

  @doc """
  Fetch and parse the current extract (`typ=PLATNY`) of a subject.

  `subjekt_id` is the register's own identifier, taken from a search hit.
  Fields the extract does not carry are `nil`; nothing is defaulted.
  """
  @spec get_company_details(String.t()) :: {:ok, map()} | {:error, error()}
  def get_company_details(subjekt_id) when is_binary(subjekt_id) do
    if Regex.match?(~r/^\d+$/, subjekt_id) do
      Logger.info("Czech Commercial Register extract fetch: subjektId=#{subjekt_id}")
      url = extract_url(subjekt_id, "PLATNY")

      with {:ok, html} <- fetch(@extract_endpoint, [{"subjektId", subjekt_id}, {"typ", "PLATNY"}]),
           {:ok, extract} <- Parser.parse_extract(html) do
        {:ok,
         Map.merge(extract, %{
           subjekt_id: subjekt_id,
           extract_type: :current,
           fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
           source_url: url
         })}
      else
        {:error, reason} = error ->
          Logger.error("Commercial Register extract unreadable: #{inspect(reason)}")
          error
      end
    else
      {:error, :invalid_subjekt_id}
    end
  end

  @doc """
  Health check: the search form is reachable.
  """
  @spec health_check() :: {:ok, :healthy} | {:error, term()}
  def health_check do
    case Base.get(@search_endpoint, timeout: 10_000) do
      {:ok, _body} -> {:ok, :healthy}
      {:error, reason} -> {:error, reason}
    end
  end

  # ---------------------------------------------------------------------------
  # Request plumbing
  # ---------------------------------------------------------------------------

  defp search(params) do
    with {:ok, page} <- search_page(params), do: {:ok, page.hits}
  end

  defp search_page(params) do
    with {:ok, html} <- fetch(@search_endpoint, params),
         {:ok, page} <- Parser.parse_search_page(html) do
      if page.truncated do
        Logger.warning(
          "Commercial Register returned only the first #{length(page.hits)} subjects; " <>
            "the list is incomplete"
        )
      end

      {:ok, %{page | hits: Enum.map(page.hits, &with_urls/1)}}
    else
      {:error, reason} = error ->
        Logger.error("Commercial Register search unreadable: #{inspect(reason)}")
        error
    end
  end

  # One polite request, spaced from every other request to the register in
  # this VM. Every non-success is an error; HTTP 404 on these endpoints means
  # the endpoint is wrong, not that a company is absent.
  defp fetch(url, params) do
    with :ok <- Base.rate_limit(__MODULE__, rate_limit_ms()) do
      case Base.get(url, params: params, timeout: @request_timeout) do
        {:ok, body} when is_binary(body) -> {:ok, body}
        {:ok, _other} -> {:error, {:unexpected_page, :non_html_body}}
        {:error, :not_found} -> {:error, {:http_error, 404}}
        {:error, :rate_limited} -> {:error, {:http_error, 429}}
        {:error, {:http_error, status, _body}} -> {:error, {:http_error, status}}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  defp with_urls(hit) do
    Map.merge(hit, %{
      extract_url: if(hit.has_current_extract, do: extract_url(hit.subjekt_id, "PLATNY")),
      full_extract_url: extract_url(hit.subjekt_id, "UPLNY"),
      documents_url: "#{@documents_endpoint}?subjektId=#{hit.subjekt_id}",
      source_url: @search_endpoint
    })
  end

  defp extract_url(subjekt_id, type) do
    "#{@extract_endpoint}?subjektId=#{subjekt_id}&typ=#{type}"
  end

  defp normalize_ico(ico) do
    digits = String.replace(ico, ~r/\D/, "")

    if byte_size(digits) in 1..8 do
      {:ok, String.pad_leading(digits, 8, "0")}
    else
      {:error, :invalid_ico}
    end
  end

  # Punctuation is part of a registered name ("REDACTED HOLDING, SE",
  # "REDACTED a.s."); stripping it makes the register miss the company.
  defp normalize_name(name) do
    case name |> String.replace(~r/\s+/u, " ") |> String.trim() do
      "" -> {:error, :invalid_name}
      normalized -> {:ok, normalized}
    end
  end

  defp fetch_option(options, key) do
    case Map.fetch(options, key) do
      {:ok, value} -> {:ok, value}
      :error -> {:error, {:invalid_option, key}}
    end
  end

  defp page_size(size) when size in @page_sizes, do: {:ok, size}
  defp page_size(size), do: {:error, {:invalid_option, size}}

  defp rate_limit_ms do
    :prismatic
    |> Application.get_env(__MODULE__, [])
    |> Keyword.get(:rate_limit_ms, @default_rate_limit_ms)
  end
end
