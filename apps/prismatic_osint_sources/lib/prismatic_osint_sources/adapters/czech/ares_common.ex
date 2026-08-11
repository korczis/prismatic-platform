defmodule PrismaticOsintSources.Adapters.Czech.AresCommon do
  @moduledoc """
  Shared machinery for the ARES sub-register readers.

  ## The sub-registers

  ARES is not one endpoint. `https://ares.gov.cz/ekonomicke-subjekty-v-be/rest`
  serves a plain identity document at `/ekonomicke-subjekty/{ico}` plus ten
  sub-registers, each at `/ekonomicke-subjekty-{code}/{ico}`:

      ros    obchodní rejstřík — statutory bodies, data boxes
      vr     veřejný rejstřík — statutory bodies, shareholders, capital
      rzp    živnostenský rejstřík — trade licences, engaged persons
      res    ČSÚ RES — NACE, institutional sector, size band
      rpsh   politické strany a hnutí
      rcns   církve a náboženské společnosti
      nrpzs  poskytovatelé zdravotních služeb
      szr    zemědělský podnikatel
      ceu    centrální evidence úpadců
      rs

  The identity document's `seznamRegistraci` says, per subject, which of these
  hold a record (`AKTIVNI` vs `NEEXISTUJICI`), so a caller can avoid asking for
  one that cannot answer.

  ## Two kinds of 404

  These are different and must not be conflated — treating the first as a
  transport failure is how a run of perfectly ordinary lookups trips a shared
  circuit breaker:

      {"kod":"NENALEZENO","subKod":"VYSTUP_SUBJEKT_NENALEZEN", ...}
        the endpoint exists; this subject simply has no record in it.
        Mapped to `:not_found`.

      {"timestamp":..., "status":404, "error":"Not Found", "path":...}
        no such endpoint. Mapped to `:unknown_endpoint`.

  ## Personal data

  Several sub-registers embed `datumNarozeni` and full street addresses of named
  private individuals. `natural_person/1` never reads the date of birth and
  keeps location at municipality level. `legal_person/1` retains the seat
  address, which is a public business fact independently retrievable from the
  IČO. Doing this in code rather than by convention means no later edit
  reintroduces it by accident.
  """

  require Logger

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  @detail_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail"
  @request_timeout 15_000

  # Shared with `Czech.Ares` on purpose: every sub-register reaches the same
  # upstream host, so separate buckets would let one logical lookup spend
  # several requests' allowance while accounting for one.
  @source_name "czech_ares"

  @type error_reason ::
          :not_found
          | :unknown_endpoint
          | :invalid_ico
          | :invalid_json
          | :no_records
          | :rate_limited
          | :too_many_results
          | :empty_query
          | {:api_error, non_neg_integer(), String.t()}
          | {:request_failed, term()}

  @typedoc "A person or organization holding a registered position."
  @type holder :: %{
          kind: :person | :organization,
          name: String.t() | nil,
          ico: String.t() | nil,
          municipality: String.t() | nil,
          country: String.t() | nil,
          address: String.t() | nil
        }

  @doc "Human-readable ARES detail page for an IČO. The citable source."
  @spec detail_url(String.t() | nil) :: String.t()
  def detail_url(nil), do: @detail_url
  def detail_url(ico) when is_binary(ico), do: "#{@detail_url}/#{ico}"

  @doc """
  Fetches one sub-register document for an IČO.

  `register` is the endpoint suffix (`"vr"`, `"rzp"`, `"res"`, `"ros"`, …).
  """
  @spec fetch(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, error_reason()}
  def fetch(register, ico, opts \\ []) when is_binary(register) and is_binary(ico) do
    with :ok <- validate_ico(ico),
         :ok <- RateLimiter.check_rate_limit(@source_name) do
      request("#{@base_url}/ekonomicke-subjekty-#{register}/#{ico}", opts)
    end
  end

  @doc """
  Takes a token from the bucket every ARES reader shares.

  Exposed so callers that reach ARES through some other module's function —
  which may not throttle on its own — can still account for the request against
  the same allowance. Charging the same host from two buckets is how one logical
  lookup ends up spending several requests' worth while accounting for one.
  """
  @spec check_rate_limit() :: :ok | {:error, :rate_limited}
  def check_rate_limit, do: RateLimiter.check_rate_limit(@source_name)

  @doc "Rejects anything that is not exactly eight digits, before any request."
  @spec validate_ico(String.t()) :: :ok | {:error, :invalid_ico}
  def validate_ico(ico) when is_binary(ico) do
    if Regex.match?(~r/^\d{8}$/, ico), do: :ok, else: {:error, :invalid_ico}
  end

  def validate_ico(_), do: {:error, :invalid_ico}

  @doc """
  Returns the primary record from a sub-register envelope.

  Envelopes carry `zaznamy`, usually one entry flagged `primarniZaznam`.
  """
  @spec primary_record(map()) :: {:ok, map()} | {:error, :no_records}
  def primary_record(%{"zaznamy" => records}) when is_list(records) and records != [] do
    {:ok, Enum.find(records, List.first(records), &(&1["primarniZaznam"] == true))}
  end

  def primary_record(_), do: {:error, :no_records}

  ## Historised fields

  @doc """
  The value of a historised field that is currently in force.

  Historised fields are lists of `%{"hodnota" => _, "datumZapisu" => _,
  "datumVymazu" => _}`.
  """
  @spec latest_value([map()] | nil) :: term()
  def latest_value(entries) do
    case in_force_entry(entries) do
      nil -> nil
      entry -> entry["hodnota"]
    end
  end

  @doc """
  The entry of a historised field that is currently in force, or the most
  recently written one if every entry has been struck.

  Taking `hd/1` instead returns whichever revision ARES happened to list first,
  which for a subject that has changed its seat, name or court is a struck one.
  """
  @spec in_force_entry([map()] | nil) :: map() | nil
  def in_force_entry(nil), do: nil

  def in_force_entry(entries) when is_list(entries) do
    in_force = Enum.filter(entries, &(is_map(&1) and is_nil(&1["datumVymazu"])))
    candidates = if in_force == [], do: Enum.filter(entries, &is_map/1), else: in_force

    Enum.max_by(candidates, &(&1["datumZapisu"] || ""), fn -> nil end)
  end

  def in_force_entry(_), do: nil

  ## People and organizations

  @doc """
  Minimised description of a natural person.

  The date of birth present in the payload is never read, and location stays at
  municipality level.

  Handles both shapes ARES uses: VR nests the person under `fyzickaOsoba` with
  a full `adresa`, while RZP carries the name fields at the top level with no
  address at all and states nationality in `statniObcanstvi`.
  """
  @spec natural_person(map()) :: holder()
  def natural_person(person) when is_map(person) do
    address = person["adresa"] || %{}

    %{
      kind: :person,
      name: person_name(person),
      ico: nil,
      municipality: address["nazevObce"],
      country: address["kodStatu"] || person["statniObcanstvi"],
      address: nil
    }
  end

  @doc """
  Description of a legal person, retaining its seat address.

  A company seat is a public business fact and is independently retrievable
  from the IČO, so withholding it would protect nothing.
  """
  @spec legal_person(map()) :: holder()
  def legal_person(org) when is_map(org) do
    address = org["adresa"] || %{}

    %{
      kind: :organization,
      name: org["obchodniJmeno"],
      ico: org["ico"],
      municipality: address["nazevObce"],
      country: address["kodStatu"],
      address: address["textovaAdresa"]
    }
  end

  @doc "Used where a payload names neither a natural nor a legal person."
  @spec unknown_holder() :: holder()
  def unknown_holder do
    %{kind: :organization, name: nil, ico: nil, municipality: nil, country: nil, address: nil}
  end

  @doc """
  Full name of a natural person, with academic titles when the payload carries
  them (the RZP sub-register does; VR does not).
  """
  @spec person_name(map()) :: String.t() | nil
  def person_name(person) when is_map(person) do
    [
      person["titulPredJmenem"],
      person["jmeno"],
      person["prijmeni"],
      person["titulZaJmenem"]
    ]
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> case do
      [] -> nil
      parts -> Enum.join(parts, " ")
    end
  end

  ## Scalars

  @doc """
  Parses an ARES monetary amount.

  ARES writes decimals with a semicolon (`"390000000;00"`), and Czech-formatted
  figures use a non-breaking (U+00A0) or narrow no-break (U+202F) space as the
  thousands separator. Stripping only an ASCII space leaves those in place,
  `Decimal.parse/1` then rejects the string, and a real figure is silently
  dropped rather than parsed.
  """
  @spec parse_amount(String.t() | number() | nil) :: Decimal.t() | nil
  def parse_amount(nil), do: nil
  def parse_amount(value) when is_integer(value), do: Decimal.new(value)
  def parse_amount(value) when is_float(value), do: Decimal.from_float(value)

  def parse_amount(value) when is_binary(value) do
    normalized =
      value
      |> String.replace(";", ".")
      |> String.replace(",", ".")
      |> String.replace(~r/[\s\x{00A0}\x{202F}]/u, "")

    case Decimal.parse(normalized) do
      {decimal, ""} -> decimal
      _ -> nil
    end
  end

  def parse_amount(_), do: nil

  @doc "Parses an ARES date, which is ISO 8601 with an optional time part."
  @spec parse_date(String.t() | nil) :: Date.t() | nil
  def parse_date(nil), do: nil

  def parse_date(value) when is_binary(value) do
    case Date.from_iso8601(String.slice(value, 0..9)) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  def parse_date(_), do: nil

  @doc "Timestamp for the moment a document was retrieved."
  @spec retrieved_at() :: DateTime.t()
  def retrieved_at, do: DateTime.utc_now() |> DateTime.truncate(:second)

  ## HTTP

  defp request(url, opts) do
    result =
      Req.get(
        url: url,
        headers: [
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic OSINT Platform/1.0"}
        ],
        receive_timeout: Keyword.get(opts, :timeout, @request_timeout),
        retry: false
      )

    case result do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        decode(body)

      {:ok, %{status: 404, body: body}} ->
        {:error, classify_404(body)}

      {:ok, %{status: 400, body: body}} ->
        {:error, classify_400(body)}

      {:ok, %{status: status, body: body}} ->
        Logger.debug("ARES error: status=#{status} url=#{url}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.debug("ARES request failed: #{inspect(reason)} url=#{url}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.debug("ARES request failed: #{inspect(reason)} url=#{url}")
        {:error, {:request_failed, reason}}
    end
  end

  defp decode(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, _} -> {:error, :invalid_json}
    end
  end

  # ARES answers "this subject has no record here" and "there is no such
  # endpoint" with the same status but different bodies. Only the second is a
  # fault on our side; the first is an ordinary answer.
  @doc false
  @spec classify_404(term()) :: :not_found | :unknown_endpoint
  def classify_404(%{"subKod" => "VYSTUP_SUBJEKT_NENALEZEN"}), do: :not_found
  def classify_404(%{"kod" => "NENALEZENO"}), do: :not_found
  def classify_404(%{"error" => "Not Found"}), do: :unknown_endpoint

  def classify_404(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> classify_404(decoded)
      {:error, _} -> :not_found
    end
  end

  def classify_404(_), do: :not_found

  @doc """
  Distinguishes the two input rejections ARES issues as 400.

  Both are actionable by the caller and neither means the service is unwell, so
  collapsing them into a generic API error tells an operator to investigate an
  outage that is not happening:

    * `VYSTUP_PRILIS_MNOHO_VYSLEDKU` — the query matches more than the 1000
      results ARES will return. Searching a common surname alone reaches this
      routinely. Narrow the query.
    * `VSTUP_PRAZDNY` — no recognised search field was supplied. This is what
      ARES answers when a request names a field it does not index, such as
      `jmeno`, so it usually means the caller's query shape is wrong rather
      than empty.
  """
  @spec classify_400(term()) :: :too_many_results | :empty_query | {:api_error, 400, String.t()}
  def classify_400(%{"subKod" => "VYSTUP_PRILIS_MNOHO_VYSLEDKU"}), do: :too_many_results
  def classify_400(%{"subKod" => "VSTUP_PRAZDNY"}), do: :empty_query

  def classify_400(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> classify_400(decoded)
      {:error, _} -> {:api_error, 400, body}
    end
  end

  def classify_400(body), do: {:api_error, 400, inspect(body)}
end
