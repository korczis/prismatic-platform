defmodule PrismaticOsintSources.Adapters.Czech.AresRzp do
  @moduledoc """
  ARES *Živnostenský rejstřík* (RZP) extract — trade licences, the people
  engaged in them, and premises counts.

  ## Why this module exists

  `PrismaticOsintSources.Adapters.Czech.Rzp` returned invented data: a fixed
  "Example Company s.r.o." with a responsible person named "Jan Novák, nar.
  1980-05-10". That is worse than an error, because it reads like a finding.

  The real register is a first-class ARES sub-register at
  `/ekonomicke-subjekty-rzp/{ico}`. It answers with the subject's licences,
  each with its own validity, the persons responsible for them, and counts of
  active versus terminated licences and premises.

  ## Temporal model

  Every licence carries `datumVzniku` / `datumZaniku` and every engagement
  `platnostOd` / `platnostDo`. A licence or engagement is current when its end
  date is absent — the same rule the VR sub-register uses for struck entries,
  so both read consistently.

  ## Personal data

  The payload names private individuals and states their dates of birth. The
  date of birth is never read; see
  `PrismaticOsintSources.Adapters.Czech.AresCommon.natural_person/1`. RZP
  carries no addresses for these people at all.

  ## Examples

      {:ok, extract} = AresRzp.fetch("26185610")

      extract.licence_counts.active
      #=> 3

      # what the subject is currently licensed to do
      extract.licences |> Enum.filter(& &1.current?) |> Enum.map(& &1.subject)
  """

  alias PrismaticOsintSources.Adapters.Czech.AresCommon

  @register "rzp"

  @typedoc "A person engaged in the register, with the period of that engagement."
  @type engagement :: %{
          kind: :person | :organization,
          name: String.t() | nil,
          ico: String.t() | nil,
          municipality: String.t() | nil,
          country: String.t() | nil,
          address: String.t() | nil,
          engagement_type: String.t() | nil,
          valid_from: Date.t() | nil,
          valid_to: Date.t() | nil,
          current?: boolean()
        }

  @typedoc "A single trade licence."
  @type licence :: %{
          subject: String.t() | nil,
          kind: String.t() | nil,
          valid_from: Date.t() | nil,
          valid_to: Date.t() | nil,
          current?: boolean(),
          updated_at: Date.t() | nil,
          activities: [%{name: String.t() | nil, valid_from: Date.t() | nil}],
          responsible_persons: [engagement()]
        }

  @typedoc "Counts the register reports directly rather than us deriving them."
  @type counts :: %{
          total: non_neg_integer() | nil,
          active: non_neg_integer() | nil,
          terminated: non_neg_integer() | nil,
          suspended: non_neg_integer() | nil,
          interrupted: non_neg_integer() | nil
        }

  @typedoc "Structured result of an RZP lookup."
  @type extract :: %{
          ico: String.t() | nil,
          name: String.t() | nil,
          legal_form: String.t() | nil,
          subject_type: String.t() | nil,
          trade_office: String.t() | nil,
          registered_at: Date.t() | nil,
          updated_at: Date.t() | nil,
          licence_counts: counts(),
          premises_counts: counts(),
          licences: [licence()],
          engaged_persons: [engagement()],
          source_url: String.t(),
          retrieved_at: DateTime.t()
        }

  @type error_reason :: AresCommon.error_reason()

  @doc """
  Fetches and parses the trade-licence extract for the given IČO.

  A subject with no trade licence at all yields `{:error, :not_found}`, which is
  an answer rather than a fault.
  """
  @spec fetch(String.t(), keyword()) :: {:ok, extract()} | {:error, error_reason()}
  def fetch(ico, opts \\ []) when is_binary(ico) do
    with {:ok, payload} <- AresCommon.fetch(@register, ico, opts) do
      parse(payload, ico)
    end
  end

  @doc """
  Parses an already-fetched RZP payload, so the parser can be exercised against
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

  @doc "Licences the register currently asserts."
  @spec current_licences(extract()) :: [licence()]
  def current_licences(%{licences: licences}), do: Enum.filter(licences, & &1.current?)

  @doc """
  People currently engaged, across the subject-level engagements and the
  persons responsible for individual licences.
  """
  @spec current_people(extract()) :: [engagement()]
  def current_people(%{engaged_persons: engaged, licences: licences}) do
    (engaged ++ Enum.flat_map(licences, & &1.responsible_persons))
    |> Enum.filter(& &1.current?)
  end

  ## Parsing

  defp build_extract(record, ico) do
    resolved_ico = ico || record["ico"]

    %{
      ico: resolved_ico,
      name: record["obchodniJmeno"],
      legal_form: record["pravniForma"],
      subject_type: record["typSubjektu"],
      trade_office: record["zivnostenskyUrad"],
      registered_at: AresCommon.parse_date(record["datumVzniku"]),
      updated_at: AresCommon.parse_date(record["datumAktualizace"]),
      licence_counts: counts(record["zivnostiStav"]),
      premises_counts: counts(record["provozovnyStav"]),
      licences: parse_licences(record["zivnosti"]),
      engaged_persons: parse_engagements(record["angazovaneOsoby"]),
      source_url: AresCommon.detail_url(resolved_ico),
      retrieved_at: AresCommon.retrieved_at()
    }
  end

  # Reported by the register rather than derived from the returned rows: the
  # rows can be paged or filtered, the counts are the register's own answer.
  defp counts(stav) when is_map(stav) do
    %{
      total: stav["pocetCelkem"],
      active: stav["pocetAktivnich"],
      terminated: stav["pocetZaniklych"],
      suspended: stav["pocetPozastavenych"],
      interrupted: stav["pocetPrerusenych"]
    }
  end

  defp counts(_),
    do: %{total: nil, active: nil, terminated: nil, suspended: nil, interrupted: nil}

  defp parse_licences(licences) when is_list(licences) do
    Enum.map(licences, fn licence ->
      valid_to = AresCommon.parse_date(licence["datumZaniku"])

      %{
        subject: licence["predmetPodnikani"],
        kind: licence["druhZivnosti"],
        valid_from: AresCommon.parse_date(licence["datumVzniku"]),
        valid_to: valid_to,
        current?: is_nil(valid_to),
        updated_at: AresCommon.parse_date(licence["datumAktualizace"]),
        activities: parse_activities(licence["oboryCinnosti"]),
        responsible_persons: parse_engagements(licence["odpovedniZastupci"])
      }
    end)
  end

  defp parse_licences(_), do: []

  # A "free trade" licence names a generic subject ("Výroba, obchod a služby
  # neuvedené v přílohách 1 až 3"), and the fields of activity underneath it are
  # the only record of what the holder actually does. Absent on regulated
  # licences, where the subject itself is specific.
  defp parse_activities(activities) when is_list(activities) do
    Enum.map(activities, fn activity ->
      %{
        name: activity["oborNazev"],
        valid_from: AresCommon.parse_date(activity["platnostOd"])
      }
    end)
  end

  defp parse_activities(_), do: []

  defp parse_engagements(people) when is_list(people) do
    Enum.map(people, &parse_engagement/1)
  end

  defp parse_engagements(_), do: []

  defp parse_engagement(person) do
    valid_to = AresCommon.parse_date(person["platnostDo"])

    person
    |> holder()
    |> Map.merge(%{
      engagement_type: person["typAngazma"],
      valid_from: AresCommon.parse_date(person["platnostOd"]),
      valid_to: valid_to,
      current?: is_nil(valid_to)
    })
  end

  # RZP states a person's name at the top level rather than nesting it, and
  # names a legal person with `obchodniJmeno` plus `ico`.
  defp holder(%{"obchodniJmeno" => name} = org) when is_binary(name),
    do: AresCommon.legal_person(org)

  defp holder(%{"prijmeni" => surname} = person) when is_binary(surname),
    do: AresCommon.natural_person(person)

  defp holder(%{"jmeno" => given} = person) when is_binary(given),
    do: AresCommon.natural_person(person)

  defp holder(_), do: AresCommon.unknown_holder()
end
