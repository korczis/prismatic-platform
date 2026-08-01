defmodule PrismaticOsintSources.Adapters.Czech.AresVr do
  @moduledoc """
  ARES *Veřejný rejstřík* (VR) extract — statutory bodies, shareholders and
  supervisory boards with their temporal validity.

  ## Why this module exists

  The plain ARES endpoint (`/ekonomicke-subjekty/{ico}`, used by
  `PrismaticOsintSources.Adapters.Czech.Ares`) returns *identity* data only:
  name, legal form, seat, VAT status. It carries **no** `statutarniOrgany` and
  **no** `akcionari`, so every caller that tried to read officers from it
  received an empty list. Registry relations (who directs, who owns) live
  exclusively on the VR endpoint `/ekonomicke-subjekty-vr/{ico}`.

  This module is the only place in the platform that reads that endpoint.

  ## Temporal model — two independent intervals

  ARES tracks two different things and conflating them produces wrong history:

    * **Record validity** (`datumZapisu` / `datumVymazu`) — when the *registry
      entry* was written and struck. A struck entry means the register no
      longer shows it.
    * **Membership validity** (`clenstvi.vznikClenstvi` / `zanikClenstvi`) —
      when the person actually held the office.

  These routinely differ by months: an officer whose term ended 2018-10-09 may
  have their entry struck 2018-11-21. Both are preserved; `current?` is derived
  from record validity, because that is what the register currently asserts.

  ## Personal data

  The VR payload contains `datumNarozeni` and full street addresses of named
  private individuals. Both are dropped **in code** rather than by convention,
  so no later edit can reintroduce them by accident:

    * natural persons (`fyzickaOsoba`) — municipality and country only; date of
      birth is never read into the result at all;
    * legal persons (`pravnickaOsoba`) — full seat address is retained, because
      a company seat is a public business fact rather than personal data, and
      it is independently retrievable from the IČO.

  A register being public does not make republishing someone's home address
  proportionate.

  ## Source URL

  Every extract carries `source_url` pointing at the human-readable ARES detail
  page, so downstream consumers can cite a primary source rather than this
  tool's output.

  ## Examples

      {:ok, extract} = AresVr.fetch("26185610")

      # current statutory officers only
      extract.bodies
      |> Enum.flat_map(& &1.members)
      |> Enum.filter(& &1.current?)

      # ownership edges, including historical ones
      Enum.map(extract.shareholders, &{&1.name, &1.ico, &1.record_from, &1.record_to})

  ## API documentation

  https://ares.gov.cz/stranky/vyvojar-info
  """

  require Logger

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @base_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest"
  @detail_url "https://ares.gov.cz/ekonomicke-subjekty-v-be/detail"
  # Below the 30s budget the Broadway adapter pipeline allows for a whole
  # `get_details/2`, so an enriched call cannot on its own exhaust a caller's
  # timeout. Override per call with `:timeout` when a longer wait is acceptable.
  @request_timeout 15_000

  # Shares the `czech_ares` bucket with `Czech.Ares` on purpose: both call the
  # same upstream host, so a separate bucket would let a single `get_details/2`
  # spend two requests' worth of the operator's allowance while accounting for
  # one. The dedicated ARES bucket is one of only two configured for Czech
  # sources, which makes the sharing worth stating rather than inferring.
  @source_name "czech_ares"

  @typedoc "A person or organization holding a registered position."
  @type member :: %{
          kind: :person | :organization,
          name: String.t() | nil,
          ico: String.t() | nil,
          role: String.t() | nil,
          engagement_type: String.t() | nil,
          engagement_label: String.t() | nil,
          record_from: Date.t() | nil,
          record_to: Date.t() | nil,
          membership_from: Date.t() | nil,
          membership_to: Date.t() | nil,
          current?: boolean(),
          municipality: String.t() | nil,
          country: String.t() | nil,
          address: String.t() | nil
        }

  @typedoc "A registered body (statutory organ, supervisory board, shareholders)."
  @type body :: %{
          body_name: String.t() | nil,
          body_type: String.t() | nil,
          members: [member()]
        }

  @typedoc "Structured result of a VR lookup."
  @type extract :: %{
          ico: String.t() | nil,
          name: String.t() | nil,
          registry: String.t() | nil,
          status: String.t() | nil,
          legal_form: String.t() | nil,
          file_mark: String.t() | nil,
          registered_at: Date.t() | nil,
          updated_at: Date.t() | nil,
          share_capital: [map()],
          bodies: [body()],
          shareholders: [member()],
          source_url: String.t(),
          retrieved_at: DateTime.t()
        }

  @type error_reason ::
          :not_found
          | :invalid_ico
          | :invalid_json
          | :no_records
          | :rate_limited
          | {:api_error, non_neg_integer(), String.t()}
          | {:request_failed, term()}

  ## Public API

  @doc """
  Fetches and parses the VR extract for the given IČO.

  The IČO must be exactly 8 digits; anything else returns `{:error, :invalid_ico}`
  without issuing a request.
  """
  @spec fetch(String.t(), keyword()) :: {:ok, extract()} | {:error, error_reason()}
  def fetch(ico, opts \\ []) when is_binary(ico) do
    with :ok <- validate_ico(ico),
         :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, payload} <- request(ico, opts) do
      parse(payload, ico)
    end
  end

  @doc """
  Parses an already-fetched VR payload.

  Kept separate from `fetch/2` so the parser can be exercised against stored
  fixtures without network access.
  """
  @spec parse(map(), String.t() | nil) :: {:ok, extract()} | {:error, error_reason()}
  def parse(payload, ico \\ nil)

  def parse(%{"zaznamy" => records}, ico) when is_list(records) and records != [] do
    record = Enum.find(records, List.first(records), &(&1["primarniZaznam"] == true))
    resolved_ico = ico || latest_value(record["ico"]) || payload_ico(record)

    {:ok,
     %{
       ico: resolved_ico,
       name: latest_value(record["obchodniJmeno"]),
       registry: record["rejstrik"],
       status: record["stavSubjektu"],
       legal_form: latest_value(record["pravniForma"]),
       file_mark: format_file_mark(record["spisovaZnacka"]),
       registered_at: parse_date(record["datumZapisu"]),
       updated_at: parse_date(record["datumAktualizace"]),
       share_capital: parse_share_capital(record["zakladniKapital"]),
       bodies: parse_bodies(record["statutarniOrgany"]) ++ parse_bodies(record["ostatniOrgany"]),
       shareholders: parse_shareholders(record["akcionari"]),
       source_url: detail_url(resolved_ico),
       retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  def parse(%{"zaznamy" => _}, _ico), do: {:error, :no_records}
  def parse(_payload, _ico), do: {:error, :no_records}

  @doc """
  Returns only the members that the register currently asserts, across every
  body and the shareholder list.
  """
  @spec current_members(extract()) :: [member()]
  def current_members(%{bodies: bodies, shareholders: shareholders}) do
    bodies
    |> Enum.flat_map(& &1.members)
    |> Kernel.++(shareholders)
    |> Enum.filter(& &1.current?)
  end

  @doc "Human-readable ARES detail page for an IČO."
  @spec detail_url(String.t() | nil) :: String.t()
  def detail_url(nil), do: @detail_url
  def detail_url(ico) when is_binary(ico), do: "#{@detail_url}/#{ico}"

  ## HTTP

  defp validate_ico(ico) do
    if Regex.match?(~r/^\d{8}$/, ico), do: :ok, else: {:error, :invalid_ico}
  end

  defp request(ico, opts) do
    url = "#{@base_url}/ekonomicke-subjekty-vr/#{ico}"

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
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_json}
        end

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.debug("ARES VR error: status=#{status} body=#{inspect(body)}")
        {:error, {:api_error, status, inspect(body)}}

      {:error, %{reason: reason}} ->
        Logger.debug("ARES VR request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}

      {:error, reason} ->
        Logger.debug("ARES VR request failed: #{inspect(reason)}")
        {:error, {:request_failed, reason}}
    end
  end

  ## Parsing — bodies and members

  defp parse_bodies(nil), do: []

  defp parse_bodies(organs) when is_list(organs) do
    Enum.map(organs, fn organ ->
      %{
        body_name: organ["nazevOrganu"],
        body_type: organ["typOrganu"],
        members: parse_members(organ["clenoveOrganu"])
      }
    end)
  end

  defp parse_bodies(_), do: []

  defp parse_shareholders(nil), do: []

  defp parse_shareholders(groups) when is_list(groups) do
    Enum.flat_map(groups, fn group -> parse_members(group["clenoveOrganu"]) end)
  end

  defp parse_shareholders(_), do: []

  defp parse_members(nil), do: []

  defp parse_members(members) when is_list(members) do
    Enum.map(members, &parse_member/1)
  end

  defp parse_members(_), do: []

  defp parse_member(member) do
    record_to = parse_date(member["datumVymazu"])
    membership = get_in(member, ["clenstvi", "clenstvi"]) || %{}

    base = %{
      role: get_in(member, ["clenstvi", "funkce", "nazev"]),
      engagement_type: member["typAngazma"],
      engagement_label: member["nazevAngazma"],
      record_from: parse_date(member["datumZapisu"]),
      record_to: record_to,
      membership_from: parse_date(membership["vznikClenstvi"]),
      membership_to: parse_date(membership["zanikClenstvi"]),
      current?: is_nil(record_to)
    }

    cond do
      is_map(member["fyzickaOsoba"]) -> Map.merge(base, natural_person(member["fyzickaOsoba"]))
      is_map(member["pravnickaOsoba"]) -> Map.merge(base, legal_person(member["pravnickaOsoba"]))
      true -> Map.merge(base, unknown_holder())
    end
  end

  # Natural persons: municipality-level location only. `datumNarozeni` and the
  # street address present in the payload are deliberately never read.
  defp natural_person(person) do
    address = person["adresa"] || %{}

    %{
      kind: :person,
      name: person_name(person),
      ico: nil,
      municipality: address["nazevObce"],
      country: address["kodStatu"],
      address: nil
    }
  end

  # Legal persons: seat address is a public business fact and is retained.
  defp legal_person(org) do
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

  defp unknown_holder do
    %{kind: :organization, name: nil, ico: nil, municipality: nil, country: nil, address: nil}
  end

  defp person_name(person) do
    [person["jmeno"], person["prijmeni"]]
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> case do
      [] -> nil
      parts -> Enum.join(parts, " ")
    end
  end

  ## Parsing — scalar and historised fields

  # Historised fields are lists of `%{"hodnota" => _, "datumZapisu" => _,
  # "datumVymazu" => _}`. The value in force is the one that was never struck;
  # if every entry is struck the most recently written one is returned so the
  # caller still sees the last known state rather than nil.
  defp latest_value(entries) do
    case in_force_entry(entries) do
      nil -> nil
      entry -> entry["hodnota"]
    end
  end

  # Shared by every historised field, so the file mark and the trading name
  # cannot disagree about which revision is current. Taking `hd/1` instead
  # returns whichever revision ARES happened to list first, which for a company
  # that has changed its registered seat or court is a struck one.
  defp in_force_entry(nil), do: nil

  defp in_force_entry(entries) when is_list(entries) do
    in_force = Enum.filter(entries, &(is_map(&1) and is_nil(&1["datumVymazu"])))
    candidates = if in_force == [], do: Enum.filter(entries, &is_map/1), else: in_force

    Enum.max_by(candidates, &(&1["datumZapisu"] || ""), fn -> nil end)
  end

  defp in_force_entry(_), do: nil

  defp payload_ico(record) do
    case record["ico"] do
      value when is_binary(value) -> value
      _ -> nil
    end
  end

  defp format_file_mark(entries) do
    entries
    |> in_force_entry()
    |> build_file_mark()
  end

  defp build_file_mark(nil), do: nil

  defp build_file_mark(entry) do
    [entry["oddil"], entry["vlozka"] && to_string(entry["vlozka"])]
    |> Enum.reject(&is_nil/1)
    |> join_file_mark(entry["soud"])
  end

  defp join_file_mark([], _court), do: nil
  defp join_file_mark(parts, nil), do: Enum.join(parts, " ")
  defp join_file_mark(parts, court), do: "#{Enum.join(parts, " ")} (#{court})"

  defp parse_share_capital(nil), do: []

  defp parse_share_capital(entries) when is_list(entries) do
    Enum.map(entries, fn entry ->
      %{
        type: entry["typJmeni"],
        amount: parse_ares_amount(get_in(entry, ["vklad", "hodnota"])),
        currency: get_in(entry, ["vklad", "typObnos"]),
        paid_up: parse_ares_amount(get_in(entry, ["splaceni", "hodnota"])),
        paid_up_unit: get_in(entry, ["splaceni", "typObnos"]),
        valid_from: parse_date(entry["datumZapisu"]),
        valid_to: parse_date(entry["datumVymazu"])
      }
    end)
  end

  defp parse_share_capital(_), do: []

  # ARES encodes decimals with a semicolon: "390000000;00" means 390000000.00.
  # Parsing this as a plain float silently yields nil, which is how capital
  # figures went missing before.
  @doc false
  @spec parse_ares_amount(String.t() | number() | nil) :: Decimal.t() | nil
  def parse_ares_amount(nil), do: nil
  def parse_ares_amount(value) when is_integer(value), do: Decimal.new(value)

  def parse_ares_amount(value) when is_float(value),
    do: Decimal.from_float(value)

  def parse_ares_amount(value) when is_binary(value) do
    # Thousands separators in Czech-formatted figures are frequently a
    # non-breaking space (U+00A0) or a narrow no-break space (U+202F), not an
    # ASCII space. Stripping only " " leaves those in place, `Decimal.parse/1`
    # then rejects the string, and a real share-capital figure is silently
    # dropped instead of parsed.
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

  def parse_ares_amount(_), do: nil

  defp parse_date(nil), do: nil

  defp parse_date(value) when is_binary(value) do
    case Date.from_iso8601(String.slice(value, 0..9)) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp parse_date(_), do: nil
end
