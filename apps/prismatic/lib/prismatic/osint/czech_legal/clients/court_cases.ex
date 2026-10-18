defmodule Prismatic.OSINT.CzechLegal.Clients.CourtCases do
  @moduledoc """
  Czech court proceedings (Infosoud): **not implemented**. Every lookup returns
  `{:error, :not_implemented}` and makes no request.

  ## Why

  This client used to POST a party name to
  `https://infosoud.justice.cz/InfoSoud/public/search.do` and read result rows with CSS
  selectors that no captured page ever contained. Captured on 2026-10-18 (GitLab #2094):

    * `POST /InfoSoud/public/search.do` answers `301 Moved Permanently` to
      `https://infosoud.gov.cz/InfoSoud`. `Req` follows it and receives `200` with an
      18,235-byte Angular application shell (`<app-root></app-root>`, no table, no rows).
      The old client parsed that page into `{:ok, []}`: "no court cases" for a page it never
      read.
    * Infosoud looks a proceeding up by **court plus case number** (spisová značka: senate,
      register type, running number, year). It has no party-name search, so
      `search_civil/1`, `search_criminal/1` and `search_administrative/1` cannot be answered by
      this source.
    * The front end reads its data from an internal, undocumented JSON endpoint
      (`api/v1/rizeni/vyhledej`). It is not a published interface and is not used here.
    * `get_case_details/1` takes only a case number, while the source also needs the court.

  The captured pages and the evidence are in `test/fixtures/infosoud/` (see its README).

  ## Contract

  `{:error, :not_implemented}` is a source failure, not a clean result: callers must report
  court proceedings as **not checked**. `Prismatic.MA.DataCollector` records it as an
  unavailable source and `CourtCasesAgent` returns it as a failed task.

  An implementation must return what the source returns, verified against captured responses
  with a positive control; map parse failures to `{:error, {:parse_error, reason}}` and
  unrecognised `200` pages to `{:error, {:unexpected_page, reason}}`; and return `{:ok, []}`
  only when the source states that nothing matched.
  """

  @behaviour Prismatic.OSINT.CzechLegal.Clients.Behaviour

  @doc """
  Civil proceedings by party name. Infosoud has no party-name search.

      iex> Prismatic.OSINT.CzechLegal.Clients.CourtCases.search_civil("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_civil(String.t()) :: {:error, :not_implemented}
  def search_civil(party_name) when is_binary(party_name), do: not_implemented()

  @doc """
  Criminal proceedings by defendant name. Infosoud has no party-name search.

      iex> Prismatic.OSINT.CzechLegal.Clients.CourtCases.search_criminal("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_criminal(String.t()) :: {:error, :not_implemented}
  def search_criminal(defendant_name) when is_binary(defendant_name), do: not_implemented()

  @doc """
  Administrative proceedings by party name. Infosoud has no party-name search.

      iex> Prismatic.OSINT.CzechLegal.Clients.CourtCases.search_administrative("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_administrative(String.t()) :: {:error, :not_implemented}
  def search_administrative(party_name) when is_binary(party_name), do: not_implemented()

  @doc """
  Details of one proceeding. Infosoud needs the court as well as the case number.

      iex> Prismatic.OSINT.CzechLegal.Clients.CourtCases.get_case_details("5 C 123/2024")
      {:error, :not_implemented}
  """
  @spec get_case_details(String.t()) :: {:error, :not_implemented}
  def get_case_details(case_number) when is_binary(case_number), do: not_implemented()

  @doc """
  Reports the client as unable to serve requests. A reachable host would not make it
  healthy: the client cannot answer any query.

      iex> Prismatic.OSINT.CzechLegal.Clients.CourtCases.health_check()
      {:error, :not_implemented}
  """
  @impl true
  @spec health_check() :: {:error, :not_implemented}
  def health_check, do: not_implemented()

  defp not_implemented, do: {:error, :not_implemented}
end
