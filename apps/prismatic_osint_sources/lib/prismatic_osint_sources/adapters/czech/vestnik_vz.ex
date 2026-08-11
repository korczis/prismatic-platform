defmodule PrismaticOsintSources.Adapters.Czech.VestnikVz do
  @moduledoc """
  Věstník veřejných zakázek (VVZ) reader — the Czech public procurement
  bulletin, published by the Ministry for Regional Development.

  ## Why this module exists

  `PrismaticOsintSources.Adapters.Czech.VerejneZakazky` returned invented
  tenders: a fixed "P21V00000123" awarded to "Winning Supplier s.r.o." by
  "Město Brno", with a link to
  `…/document/{id}/zadavaci-dokumentace.pdf` — a citation-shaped URL leading
  nowhere. It aimed at `vestnikverejnychzakazek.cz`, which no longer resolves.

  The bulletin moved to `vvz.nipez.cz`, whose single-page application is backed
  by a public, unauthenticated JSON API at `api.vvz.nipez.cz`.

  ## The trap this module exists to avoid

  The search endpoint **silently ignores filters it does not support**. Asking
  for one authority's tenders returns the same unfiltered page as asking for
  nothing, and that page mixes six different authorities. Verified:

      /api/submissions/search?formGroup=vz                          -> 10 items
      /api/submissions/search?formGroup=vz&data.zadavatele.ico=…    -> the same 10

  An adapter that passed an IČO and trusted the answer would report every tender
  on the page as that authority's. Only the filters proven to narrow the result
  are offered here; the rest are refused rather than approximated.

  | Filter                      | Honoured |
  |-----------------------------|----------|
  | `data.evCisloZakazkyVvz`    | yes — every form for one tender |
  | `variableId`                | yes — one form |
  | `publicId`                  | yes — one form |
  | `page`                      | yes |
  | `data.zadavatele.ico`       | **no, silently ignored** |
  | `search` / `fulltext`       | **no, silently ignored** |
  | `workflowPlaceCode`         | **no, silently ignored** |
  | `data.druhFormulare`        | **no, silently ignored** |
  | `itemsPerPage`              | **no, silently ignored** |

  ## Vocabulary

  A *tender* (`evCisloZakazkyVvz`, e.g. `Z2022-009997`) collects several
  *forms* (`variableId`, e.g. `F2022-015377`) — the original notice, corrections,
  the award, a cancellation. `by_tender/2` returns them all, which is what makes
  a procurement history legible.

  ## Examples

      {:ok, forms} = VestnikVz.by_tender("Z2022-009997")
      Enum.map(forms, & &1.form_kind)

      {:ok, [form]} = VestnikVz.by_form_number("F2022-015377")
      form.authorities
  """

  require Logger

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://api.vvz.nipez.cz/api/submissions/search"
  @public_url "https://vvz.nipez.cz/verejne-zakazky"
  @form_group "vz"
  @source_name "czech_verejne_zakazky"
  @request_timeout 20_000

  @typedoc "A contracting authority named on a form."
  @type authority :: %{ico: String.t() | nil, name: String.t() | nil}

  @typedoc "One published form within a tender."
  @type form :: %{
          form_number: String.t() | nil,
          tender_number: String.t() | nil,
          public_id: String.t() | nil,
          title: String.t() | nil,
          form_kind: String.t() | nil,
          form_kind_label: String.t() | nil,
          authorities: [authority()],
          cancelled?: boolean(),
          workflow_state: String.t() | nil,
          received_at: Date.t() | nil,
          published_at: Date.t() | nil,
          source_url: String.t(),
          retrieved_at: DateTime.t()
        }

  @type error_reason ::
          :not_found
          | :rate_limited
          | :invalid_json
          | :unsupported_filter
          | {:api_error, non_neg_integer(), String.t()}
          | {:request_failed, term()}

  ## Public API

  @doc """
  Every published form belonging to one tender, given its VVZ number
  (`"Z2022-009997"`).

  This is the query worth having: the original notice, any corrections, the
  award and a cancellation all carry the same tender number.
  """
  @spec by_tender(String.t(), keyword()) :: {:ok, [form()]} | {:error, error_reason()}
  def by_tender(tender_number, opts \\ []) when is_binary(tender_number) do
    fetch([{"data.evCisloZakazkyVvz", tender_number}], opts)
  end

  @doc "One form, given its VVZ form number (`\"F2022-015377\"`)."
  @spec by_form_number(String.t(), keyword()) :: {:ok, [form()]} | {:error, error_reason()}
  def by_form_number(form_number, opts \\ []) when is_binary(form_number) do
    fetch([{"variableId", form_number}], opts)
  end

  @doc "One form, given the public identifier used in its bulletin URL."
  @spec by_public_id(String.t(), keyword()) :: {:ok, [form()]} | {:error, error_reason()}
  def by_public_id(public_id, opts \\ []) when is_binary(public_id) do
    fetch([{"publicId", public_id}], opts)
  end

  @doc """
  A page of recently published forms.

  Page size is the server's; `itemsPerPage` is among the parameters the API
  ignores, so asking for a different one would silently return the default.
  """
  @spec recent(keyword()) :: {:ok, [form()]} | {:error, error_reason()}
  def recent(opts \\ []) do
    page = Keyword.get(opts, :page, 1)
    fetch([{"page", to_string(page)}, {"order[createdAt]", "desc"}], opts)
  end

  @doc """
  How long a single bulletin request is allowed to take, in milliseconds.

  Exposed so a caller wrapping these reads in a circuit breaker can give the
  breaker the same budget; a shorter one would kill slow-but-healthy responses
  and record them as upstream faults.
  """
  @spec request_timeout() :: pos_integer()
  def request_timeout, do: @request_timeout

  @doc "Public bulletin URL for a form, given its public identifier."
  @spec public_url(String.t() | nil) :: String.t()
  def public_url(nil), do: @public_url
  def public_url(public_id) when is_binary(public_id), do: "#{@public_url}/#{public_id}"

  @doc """
  Parses an already-fetched search payload, so the parser can be exercised
  against stored fixtures without network access.
  """
  @spec parse([map()] | term()) :: {:ok, [form()]} | {:error, :invalid_json}
  def parse(items) when is_list(items), do: {:ok, Enum.map(items, &parse_form/1)}
  def parse(_), do: {:error, :invalid_json}

  ## HTTP

  defp fetch(params, opts) do
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, body} <- request([{"formGroup", @form_group} | params], opts) do
      parse(body)
    end
  end

  defp request(params, opts) do
    result =
      Req.get(
        url: @base_url,
        params: params,
        headers: [
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic OSINT Platform/1.0"}
        ],
        receive_timeout: Keyword.get(opts, :timeout, @request_timeout),
        retry: false
      )

    case result do
      {:ok, %{status: 200, body: body}} when is_list(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        decode(body)

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      # The API answers a rejected filter with a FILTER_CONSTRAINT_VIOLATION
      # rather than a generic 400. Naming it separately keeps "you asked for
      # something this endpoint cannot filter on" apart from "the service is
      # unwell", which is the distinction a caller can act on.
      {:ok, %{status: 400, body: body}} ->
        {:error, classify_400(body)}

      {:ok, %{status: status, body: body}} ->
        Logger.debug("VVZ error: status=#{status}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  defp decode(body) do
    case Jason.decode(body) do
      {:ok, decoded} when is_list(decoded) -> {:ok, decoded}
      _ -> {:error, :invalid_json}
    end
  end

  defp classify_400(%{"code" => "FILTER_CONSTRAINT_VIOLATION"}), do: :unsupported_filter

  defp classify_400(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> classify_400(decoded)
      _ -> {:api_error, 400, body}
    end
  end

  defp classify_400(body), do: {:api_error, 400, inspect(body)}

  ## Parsing

  defp parse_form(item) when is_map(item) do
    data = item["data"] || %{}
    public_id = plain(item["publicId"])

    %{
      form_number: plain(item["variableId"]),
      tender_number: plain(data["evCisloZakazkyVvz"]),
      public_id: public_id,
      title: plain(data["nazevZakazky"]),
      form_kind: plain(data["druhFormulare"]),
      form_kind_label: plain(data["uzivatelskyNazevFormulare"]),
      authorities: parse_authorities(data["zadavatele"]),
      cancelled?: data["zakazkaZrusena"] == true,
      workflow_state: plain(item["workflowPlaceCode"]),
      received_at: parse_date(data["datumPrijetiVvz"]),
      published_at: parse_date(data["datumUverejneniVvz"]),
      source_url: public_url(public_id),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_form(_), do: unknown_form()

  defp unknown_form do
    %{
      form_number: nil,
      tender_number: nil,
      public_id: nil,
      title: nil,
      form_kind: nil,
      form_kind_label: nil,
      authorities: [],
      cancelled?: false,
      workflow_state: nil,
      received_at: nil,
      published_at: nil,
      source_url: public_url(nil),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # A malformed entry degrades to a blank authority rather than raising, the
  # same way parse_form/1 tolerates a non-map item in the results list. The
  # bulletin has only ever returned maps here, but one bad element should not
  # cost the caller the whole page.
  defp parse_authorities(list) when is_list(list) do
    Enum.map(list, fn
      entry when is_map(entry) -> %{ico: plain(entry["ico"]), name: plain(entry["nazev"])}
      _ -> %{ico: nil, name: nil}
    end)
  end

  defp parse_authorities(_), do: []

  # Dates arrive as full ISO 8601 with an offset ("2022-04-25T00:00:00+02:00").
  defp parse_date(value) when is_binary(value) do
    case Date.from_iso8601(String.slice(value, 0..9)) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_date(_), do: nil

  defp plain(value) when is_binary(value), do: value
  defp plain(_), do: nil
end
