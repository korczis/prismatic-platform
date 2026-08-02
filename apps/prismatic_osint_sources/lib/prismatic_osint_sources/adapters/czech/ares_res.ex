defmodule PrismaticOsintSources.Adapters.Czech.AresRes do
  @moduledoc """
  ARES *Registr ekonomických subjektů* (RES, ČSÚ) extract — statistical
  classification of a subject.

  ## Why this module exists

  `PrismaticOsintSources.Adapters.Czech.Res` issued requests to
  `https://apl.czso.cz/res/api/v1/subjects/by-ico/{ico}`, expecting REST and
  JSON. That path answers 404: ČSÚ publishes no such API. The adapter was well
  formed and aimed at nothing, so it never returned data and never said why.

  RES is in fact a first-class ARES sub-register at
  `/ekonomicke-subjekty-res/{ico}`, alongside nine others on the same host.

  ## What it answers

  Classification rather than identity: the subject's NACE activity codes, its
  predominant activity, the institutional sector under ESA 2010, the employee
  size band, and its territorial codes. It carries no officers and no ownership
  — those are the VR sub-register's answer.

  ## Codes are not decoded here

  `institutional_sector` and `size_band` are ČSÚ codebook codes ("11002",
  "310"). They are exposed verbatim rather than mapped to labels, because a
  mapping invented from context would be indistinguishable from one taken from
  the codebook, and the codebook is not in this repository. A caller that needs
  labels should resolve them against the published codebook and say so.

  ## Examples

      {:ok, extract} = AresRes.fetch("26185610")

      extract.predominant_activity
      #=> "46850"

      length(extract.activities)
      #=> 15
  """

  alias PrismaticOsintSources.Adapters.Czech.AresCommon

  @register "res"

  @typedoc "Statistical classification of an economic subject."
  @type extract :: %{
          ico: String.t() | nil,
          name: String.t() | nil,
          legal_form: String.t() | nil,
          registered_at: Date.t() | nil,
          updated_at: Date.t() | nil,
          activities: [String.t()],
          activities_nace2008: [String.t()],
          predominant_activity: String.t() | nil,
          predominant_activity_nace2008: String.t() | nil,
          institutional_sector: String.t() | nil,
          size_band: String.t() | nil,
          territorial_unit: String.t() | nil,
          district_nuts_lau: String.t() | nil,
          municipality: String.t() | nil,
          region: String.t() | nil,
          seat_address: String.t() | nil,
          source_url: String.t(),
          retrieved_at: DateTime.t()
        }

  @type error_reason :: AresCommon.error_reason()

  @doc """
  Fetches and parses the statistical extract for the given IČO.

  A subject absent from RES yields `{:error, :not_found}`, which is an answer
  rather than a fault.
  """
  @spec fetch(String.t(), keyword()) :: {:ok, extract()} | {:error, error_reason()}
  def fetch(ico, opts \\ []) when is_binary(ico) do
    with {:ok, payload} <- AresCommon.fetch(@register, ico, opts) do
      parse(payload, ico)
    end
  end

  @doc """
  Parses an already-fetched RES payload, so the parser can be exercised against
  stored fixtures without network access.
  """
  @spec parse(map(), String.t() | nil) :: {:ok, extract()} | {:error, error_reason()}
  def parse(payload, ico \\ nil)

  def parse(payload, ico) when is_map(payload) do
    with {:ok, record} <- AresCommon.primary_record(payload) do
      {:ok, build_extract(record, ico)}
    end
  end

  def parse(_payload, _ico), do: {:error, :no_records}

  ## Parsing

  defp build_extract(record, ico) do
    resolved_ico = ico || plain(record["ico"])
    seat = record["sidlo"] || %{}
    stats = record["statistickeUdaje"] || %{}

    %{
      ico: resolved_ico,
      name: record["obchodniJmeno"],
      legal_form: record["pravniForma"],
      registered_at: AresCommon.parse_date(record["datumVzniku"]),
      updated_at: AresCommon.parse_date(record["datumAktualizace"]),
      activities: codes(record["czNace"]),
      activities_nace2008: codes(record["czNace2008"]),
      predominant_activity: plain(record["czNacePrevazujici"]),
      predominant_activity_nace2008: plain(record["czNacePrevazujici2008"]),
      institutional_sector: plain(stats["institucionalniSektor2010"]),
      size_band: plain(stats["kategoriePoctuPracovniku"]),
      territorial_unit: plain(record["zakladniUzemniJednotka"]),
      district_nuts_lau: plain(record["okresNutsLau"]),
      municipality: seat["nazevObce"],
      region: seat["nazevKraje"],
      seat_address: seat["textovaAdresa"],
      source_url: AresCommon.detail_url(resolved_ico),
      retrieved_at: AresCommon.retrieved_at()
    }
  end

  # NACE arrives as a flat list of code strings, unlike the historised
  # {hodnota, datumZapisu} shape other sub-registers use for their scalars.
  defp codes(values) when is_list(values), do: Enum.filter(values, &is_binary/1)
  defp codes(_), do: []

  # Everything downstream, including `AresCommon.detail_url/1`, expects a string
  # or nothing. Passing an unexpected shape through would move the failure to a
  # function clause somewhere further away from the payload that caused it.
  defp plain(value) when is_binary(value), do: value
  defp plain(_), do: nil
end
