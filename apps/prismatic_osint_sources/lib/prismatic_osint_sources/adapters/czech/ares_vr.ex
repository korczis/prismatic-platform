defmodule PrismaticOsintSources.Adapters.Czech.AresVr do
  @moduledoc """
  ARES *Veřejný rejstřík* (VR) extract — statutory bodies, shareholders and
  supervisory boards with their temporal validity.

  ## Why this module exists

  The plain ARES endpoint (`/ekonomicke-subjekty/{ico}`, used by
  `PrismaticOsintSources.Adapters.Czech.Ares`) returns *identity* data only:
  name, legal form, seat, VAT status. It carries **no** `statutarniOrgany` and
  **no** `akcionari`, so every caller that tried to read officers from it
  received an empty list. Registry relations (who directs, who owns) live on
  the VR sub-register.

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

  Shared parsing, personal-data minimisation and transport live in
  `PrismaticOsintSources.Adapters.Czech.AresCommon`.

  ## Examples

      {:ok, extract} = AresVr.fetch("26185610")

      # current statutory officers only
      extract.bodies
      |> Enum.flat_map(& &1.members)
      |> Enum.filter(& &1.current?)

      # ownership edges, including historical ones
      Enum.map(extract.shareholders, &{&1.name, &1.ico, &1.record_from, &1.record_to})
  """

  alias PrismaticOsintSources.Adapters.Czech.AresCommon

  @register "vr"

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

  @type error_reason :: AresCommon.error_reason()

  ## Public API

  @doc """
  Fetches and parses the VR extract for the given IČO.

  The IČO must be exactly 8 digits; anything else returns `{:error, :invalid_ico}`
  without issuing a request. A subject with no commercial-register entry — a
  sole trader, for instance — yields `{:error, :not_found}`, which is an answer
  rather than a fault.
  """
  @spec fetch(String.t(), keyword()) :: {:ok, extract()} | {:error, error_reason()}
  def fetch(ico, opts \\ []) when is_binary(ico) do
    with {:ok, payload} <- AresCommon.fetch(@register, ico, opts) do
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

  def parse(payload, ico) when is_map(payload) do
    with {:ok, record} <- AresCommon.primary_record(payload) do
      {:ok, build_extract(record, ico)}
    end
  end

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
  defdelegate detail_url(ico), to: AresCommon

  @doc false
  @spec parse_ares_amount(String.t() | number() | nil) :: Decimal.t() | nil
  defdelegate parse_ares_amount(value), to: AresCommon, as: :parse_amount

  ## Parsing

  defp build_extract(record, ico) do
    resolved_ico = ico || AresCommon.latest_value(record["ico"]) || plain_ico(record["ico"])

    %{
      ico: resolved_ico,
      name: AresCommon.latest_value(record["obchodniJmeno"]),
      registry: record["rejstrik"],
      status: record["stavSubjektu"],
      legal_form: AresCommon.latest_value(record["pravniForma"]),
      file_mark: format_file_mark(record["spisovaZnacka"]),
      registered_at: AresCommon.parse_date(record["datumZapisu"]),
      updated_at: AresCommon.parse_date(record["datumAktualizace"]),
      share_capital: parse_share_capital(record["zakladniKapital"]),
      bodies: parse_bodies(record["statutarniOrgany"]) ++ parse_bodies(record["ostatniOrgany"]),
      shareholders: parse_shareholders(record["akcionari"]),
      source_url: AresCommon.detail_url(resolved_ico),
      retrieved_at: AresCommon.retrieved_at()
    }
  end

  # ARES has returned a plain string here in every response observed, but the
  # field is historised elsewhere in the same document, so it could arrive as a
  # list. Anything that is not a string is discarded rather than passed on:
  # `AresCommon.detail_url/1` matches only nil or a binary, so a stray list
  # would raise there instead of the extract simply carrying no IČO.
  defp plain_ico(value) when is_binary(value), do: value
  defp plain_ico(_), do: nil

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

  defp parse_shareholders(groups) when is_list(groups) do
    Enum.flat_map(groups, fn group -> parse_members(group["clenoveOrganu"]) end)
  end

  defp parse_shareholders(_), do: []

  defp parse_members(members) when is_list(members), do: Enum.map(members, &parse_member/1)
  defp parse_members(_), do: []

  defp parse_member(member) do
    record_to = AresCommon.parse_date(member["datumVymazu"])
    membership = get_in(member, ["clenstvi", "clenstvi"]) || %{}

    base = %{
      role: get_in(member, ["clenstvi", "funkce", "nazev"]),
      engagement_type: member["typAngazma"],
      engagement_label: member["nazevAngazma"],
      record_from: AresCommon.parse_date(member["datumZapisu"]),
      record_to: record_to,
      membership_from: AresCommon.parse_date(membership["vznikClenstvi"]),
      membership_to: AresCommon.parse_date(membership["zanikClenstvi"]),
      current?: is_nil(record_to)
    }

    Map.merge(base, holder(member))
  end

  defp holder(%{"fyzickaOsoba" => person}) when is_map(person),
    do: AresCommon.natural_person(person)

  defp holder(%{"pravnickaOsoba" => org}) when is_map(org), do: AresCommon.legal_person(org)
  defp holder(_), do: AresCommon.unknown_holder()

  defp format_file_mark(entries) do
    entries
    |> AresCommon.in_force_entry()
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

  defp parse_share_capital(entries) when is_list(entries) do
    Enum.map(entries, fn entry ->
      %{
        type: entry["typJmeni"],
        amount: AresCommon.parse_amount(get_in(entry, ["vklad", "hodnota"])),
        currency: get_in(entry, ["vklad", "typObnos"]),
        paid_up: AresCommon.parse_amount(get_in(entry, ["splaceni", "hodnota"])),
        paid_up_unit: get_in(entry, ["splaceni", "typObnos"]),
        valid_from: AresCommon.parse_date(entry["datumZapisu"]),
        valid_to: AresCommon.parse_date(entry["datumVymazu"])
      }
    end)
  end

  defp parse_share_capital(_), do: []
end
