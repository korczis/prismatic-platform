defmodule PrismaticWeb.CzechLegal.Clients.InfoSoud do
  @moduledoc """
  Czech court proceedings (InfoSoud): **not implemented**. Every lookup returns
  `{:error, :not_implemented}` (or `{:error, :invalid_params}` for arguments of
  the wrong shape) and makes no request.

  ## Why

  This client sent GET requests to `https://infosoud.justice.cz/InfoSoud/public/vyhledavani.do`
  and `/InfoSoud/seznamJednani`, matched result rows that no captured page ever
  contained, and mapped a `404` to `{:ok, []}`. Captured on 2026-10-18
  (`apps/prismatic/test/fixtures/infosoud/README.md`, GitLab #2094 package E):

    * `infosoud.justice.cz` answers `301 Moved Permanently` to
      `https://infosoud.gov.cz/InfoSoud`, an 18,235-byte Angular application
      shell (`<app-root></app-root>`, no table, no row). The data is fetched by
      the front end from an internal, undocumented JSON endpoint.
    * InfoSoud looks a proceeding up by **court plus case number** (spisová
      značka). It has no search by IČO or by a person's name, so
      `search_by_ico/1`, `search_by_person/1` and `search_court_proceedings/1`
      cannot be answered by this source at all.

  `CzechLegalIntelligence` read every answer as `{:ok, data}` and put the
  list under `:legal_proceedings`, so a company or person read as "no court
  proceedings" from a source that was never read (GitLab #2124).

  ## Contract

  `{:error, :not_implemented}` is a source failure, not a clean result: callers
  must report court proceedings as **not checked**
  (`PrismaticWeb.Contexts.CzechLegalIntelligence.legal_proceedings_entry/1`).
  An implementation needs a court identifier, a decision on the internal JSON
  endpoint (or a published interface) and captured responses with a positive
  control; it returns `{:ok, []}` only when the source states that nothing
  matched. `Prismatic.OSINT.CzechLegal.Clients.CourtCases` is the same finding
  for the domain-core client.
  """

  require Logger

  @type error_reason :: :invalid_params | :not_implemented | :unsupported_entity_type

  @doc """
  Court proceedings of a company by IČO. InfoSoud has no IČO search.

      iex> PrismaticWeb.CzechLegal.Clients.InfoSoud.search_by_ico("25725882")
      {:error, :not_implemented}

      iex> PrismaticWeb.CzechLegal.Clients.InfoSoud.search_by_ico(nil)
      {:error, :invalid_params}
  """
  @spec search_by_ico(String.t()) :: {:error, error_reason()}
  def search_by_ico(ico) when is_binary(ico), do: not_implemented()
  def search_by_ico(_ico), do: {:error, :invalid_params}

  @doc """
  Court proceedings of a person (`:first_name` and `:last_name` required).
  InfoSoud has no party-name search.

      iex> PrismaticWeb.CzechLegal.Clients.InfoSoud.search_by_person(
      ...>   first_name: "Jan",
      ...>   last_name: "Novák"
      ...> )
      {:error, :not_implemented}

      iex> PrismaticWeb.CzechLegal.Clients.InfoSoud.search_by_person(first_name: "Jan")
      {:error, :invalid_params}
  """
  @spec search_by_person(keyword()) :: {:error, error_reason()}
  def search_by_person(opts) when is_list(opts) do
    if is_binary(Keyword.get(opts, :first_name)) and is_binary(Keyword.get(opts, :last_name)),
      do: not_implemented(),
      else: {:error, :invalid_params}
  end

  def search_by_person(_opts), do: {:error, :invalid_params}

  @doc """
  Court proceedings by custom criteria. Not implemented.
  """
  @spec search_court_proceedings(map()) :: {:error, error_reason()}
  def search_court_proceedings(params) when is_map(params), do: not_implemented()
  def search_court_proceedings(_params), do: {:error, :invalid_params}

  @doc """
  Hearing schedule of a court or a case. Not implemented.
  """
  @spec get_hearing_schedule(map()) :: {:error, error_reason()}
  def get_hearing_schedule(params) when is_map(params), do: not_implemented()
  def get_hearing_schedule(_params), do: {:error, :invalid_params}

  @doc """
  Details of one proceeding. InfoSoud does look a proceeding up by court plus
  case number, but only through its internal JSON endpoint, which is not used.
  """
  @spec get_case_details(String.t(), String.t()) :: {:error, error_reason()}
  def get_case_details(case_number, court) when is_binary(case_number) and is_binary(court), do: not_implemented()

  def get_case_details(_case_number, _court), do: {:error, :invalid_params}

  @doc """
  Fetch for the OSINT orchestrator: `:company` (by IČO) or `:person` (by
  "first last"). Not implemented for either.
  """
  @spec fetch(String.t(), atom(), keyword()) :: {:error, error_reason()}
  def fetch(entity_id, entity_type, opts \\ [])

  def fetch(entity_id, :company, _opts), do: search_by_ico(entity_id)

  def fetch(entity_id, :person, _opts) when is_binary(entity_id) do
    case String.split(entity_id, " ", parts: 2) do
      [first_name, last_name] -> search_by_person(first_name: first_name, last_name: last_name)
      _single_word -> {:error, :invalid_params}
    end
  end

  def fetch(_entity_id, :person, _opts), do: {:error, :invalid_params}
  def fetch(_entity_id, _entity_type, _opts), do: {:error, :unsupported_entity_type}

  @doc """
  Reports the client as unable to serve requests, without contacting the host:
  a reachable host would not make a client that cannot answer any query healthy.
  """
  @spec health_check() :: map()
  def health_check do
    %{
      status: :not_implemented,
      available: false,
      response_time_ms: 0,
      endpoints: %{
        search: :not_implemented,
        schedule: :not_implemented,
        case_details: :not_implemented
      },
      checked_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp not_implemented do
    Logger.debug("InfoSoud lookup is not implemented; no request sent")
    {:error, :not_implemented}
  end
end
