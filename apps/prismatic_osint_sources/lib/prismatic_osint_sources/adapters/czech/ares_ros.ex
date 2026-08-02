defmodule PrismaticOsintSources.Adapters.Czech.AresRos do
  @moduledoc """
  ARES *Registr osob* (ROS) extract — data boxes, agenda authorisations and
  statutory bodies as the base register records them.

  ## What it answers that the others do not

  Two things live only here:

    * **Data box identifiers** (`datoveSchranky`). The ISDS box of a subject is
      published as part of its ROS record. `Czech.DatoveSchranky` was aiming at
      `mojedatovaschranka.cz` expecting a JSON search API that does not exist;
      the identifier it wanted was in ARES all along.
    * **Agenda authorisations** (`evidenceAgendy`) — which public-administration
      agenda the subject is registered under, by which authority, and for how
      long.

  Statutory bodies appear here too, but `Czech.AresVr` remains the source for
  them: VR records when each membership began and ended, and ROS does not. What
  ROS adds is a validity flag from the population register (`platnostUdajeRob`),
  exposed as `name_verified?`, saying whether ROB considers the recorded name
  correct.

  ## Personal data

  ROS nests a natural person's details under `osobaFyzicka.osobaRob` and states
  their date of birth. The date of birth is never read. ROS carries no address
  for these people.

  ## Examples

      {:ok, extract} = AresRos.fetch("26185610")

      Enum.map(extract.data_boxes, & &1.id)
      #=> ["xftccth"]

      extract.agenda_authorisations
      |> Enum.filter(& &1.current?)
      |> Enum.map(& &1.agenda)
  """

  alias PrismaticOsintSources.Adapters.Czech.AresCommon

  @register "ros"

  @typedoc "An ISDS data box the subject holds."
  @type data_box :: %{id: String.t() | nil, type: String.t() | nil}

  @typedoc "A registration under a public-administration agenda."
  @type agenda :: %{
          agenda: String.t() | nil,
          authority_ico: String.t() | nil,
          name: String.t() | nil,
          valid_from: Date.t() | nil,
          valid_to: Date.t() | nil,
          current?: boolean(),
          municipality: String.t() | nil,
          address: String.t() | nil
        }

  @typedoc "A member of a statutory body as the base register records it."
  @type body_member :: %{
          kind: :person | :organization,
          name: String.t() | nil,
          ico: String.t() | nil,
          name_verified?: boolean()
        }

  @typedoc "Structured result of a ROS lookup."
  @type extract :: %{
          ico: String.t() | nil,
          legal_form: String.t() | nil,
          status: String.t() | nil,
          registered_at: Date.t() | nil,
          updated_at: Date.t() | nil,
          data_boxes: [data_box()],
          agenda_authorisations: [agenda()],
          statutory_bodies: [body_member()],
          source_url: String.t(),
          retrieved_at: DateTime.t()
        }

  @type error_reason :: AresCommon.error_reason()

  @doc """
  Fetches and parses the base-register extract for the given IČO.

  A subject absent from ROS yields `{:error, :not_found}`, which is an answer
  rather than a fault.
  """
  @spec fetch(String.t(), keyword()) :: {:ok, extract()} | {:error, error_reason()}
  def fetch(ico, opts \\ []) when is_binary(ico) do
    with {:ok, payload} <- AresCommon.fetch(@register, ico, opts) do
      parse(payload, ico)
    end
  end

  @doc """
  Parses an already-fetched ROS payload, so the parser can be exercised against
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

  @doc """
  Identifiers of every data box the subject holds.

  Convenience for the common case, which is wanting the identifier rather than
  the record around it.
  """
  @spec data_box_ids(extract()) :: [String.t()]
  def data_box_ids(%{data_boxes: boxes}) do
    boxes |> Enum.map(& &1.id) |> Enum.filter(&is_binary/1)
  end

  ## Parsing

  defp build_extract(record, ico) do
    resolved_ico = ico || plain(record["ico"])

    %{
      ico: resolved_ico,
      legal_form: nested_value(record["pravniFormaRos"]),
      status: plain(record["stavSubjektu"]),
      registered_at: AresCommon.parse_date(record["datumVzniku"]),
      updated_at: AresCommon.parse_date(record["datumAktualizace"]),
      data_boxes: parse_data_boxes(record["datoveSchranky"]),
      agenda_authorisations: parse_agendas(record["evidenceAgendy"]),
      statutory_bodies: parse_bodies(record["statutarniOrgany"]),
      source_url: AresCommon.detail_url(resolved_ico),
      retrieved_at: AresCommon.retrieved_at()
    }
  end

  defp parse_data_boxes(boxes) when is_list(boxes) do
    Enum.map(boxes, fn box ->
      %{id: plain(box["identifikatorDs"]), type: plain(box["typDatoveSchranky"])}
    end)
  end

  defp parse_data_boxes(_), do: []

  defp parse_agendas(agendas) when is_list(agendas) do
    Enum.map(agendas, fn entry ->
      valid_to = nested_date(entry["datumZanikuOpravneni"])
      seat = entry |> Map.get("adresySidla", []) |> first_map()

      %{
        agenda: plain(entry["agenda"]),
        authority_ico: plain(entry["ovm"]),
        name: nested_value(entry["obchodniJmeno"]),
        valid_from: nested_date(entry["datumVznikuOpravneni"]),
        valid_to: valid_to,
        current?: is_nil(valid_to),
        municipality: seat["nazevObce"],
        address: seat["textovaAdresa"]
      }
    end)
  end

  defp parse_agendas(_), do: []

  defp parse_bodies(members) when is_list(members) do
    Enum.map(members, &parse_body_member/1)
  end

  defp parse_bodies(_), do: []

  defp parse_body_member(member) do
    natural = get_in(member, ["osobaFyzicka", "osobaRob"])
    legal = member["osobaPravnicka"]

    cond do
      is_map(natural) and map_size(natural) > 0 -> natural_person(natural)
      is_map(legal) and map_size(legal) > 0 -> legal_person(legal)
      true -> %{kind: :organization, name: nil, ico: nil, name_verified?: false}
    end
  end

  # The date of birth sitting alongside these name fields is never read. ROB
  # states per field whether it considers the value correct; a name is reported
  # as verified only when both parts say so, since a surname flagged wrong makes
  # the whole name unreliable.
  defp natural_person(rob) do
    %{
      kind: :person,
      name: rob_name(rob),
      ico: nil,
      name_verified?: rob_verified?(rob["jmeno"]) and rob_verified?(rob["prijmeni"])
    }
  end

  defp legal_person(org) do
    %{
      kind: :organization,
      name: nested_value(org["obchodniJmeno"]),
      ico: plain(org["ico"]),
      name_verified?: false
    }
  end

  defp rob_name(rob) do
    [nested_value(rob["jmeno"]), nested_value(rob["prijmeni"])]
    |> Enum.reject(&(is_nil(&1) or &1 == ""))
    |> case do
      [] -> nil
      parts -> Enum.join(parts, " ")
    end
  end

  defp rob_verified?(%{"platnostUdajeRob" => "spravny"}), do: true
  defp rob_verified?(_), do: false

  # ROS wraps scalars as %{"hodnota" => _} and dates as %{"datum" => _}, and
  # uses an empty map rather than null for "not set".
  defp nested_value(%{"hodnota" => value}) when is_binary(value), do: value
  defp nested_value(_), do: nil

  defp nested_date(%{"datum" => value}), do: AresCommon.parse_date(value)
  defp nested_date(_), do: nil

  defp first_map([entry | _]) when is_map(entry), do: entry
  defp first_map(_), do: %{}

  defp plain(value) when is_binary(value), do: value
  defp plain(_), do: nil
end
