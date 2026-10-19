defmodule PrismaticOsintSources.Adapters.Czech.CourtCases do
  @moduledoc """
  Czech court proceedings (Infosoud): **not implemented**. Every lookup returns
  `{:error, :not_implemented}` and makes no request.

  ## Why

  This adapter used to POST a party name to
  `https://infosoud.justice.cz/InfoSoud/public/search.do` and read result rows with CSS
  selectors that no captured page ever contained. It mapped a `404` to `{:ok, []}`, and a
  `200` page on which no selector matched to `{:ok, []}` as well (GitLab #2105). What the
  endpoint answered on 2026-10-18 is recorded in
  `apps/prismatic/test/fixtures/infosoud/README.md` (GitLab #2094, package E):

    * `POST /InfoSoud/public/search.do` answers `301 Moved Permanently` to
      `https://infosoud.gov.cz/InfoSoud`. `Req` follows it and receives `200` with an Angular
      application shell (`<app-root></app-root>`, no table, no rows), which the old parser read
      as "no court cases".
    * Infosoud looks a proceeding up by **court plus case number** (spisová značka). It has no
      party-name search, so `search/2`, `search_civil/1`, `search_criminal/1` and
      `search_administrative/1` cannot be answered by this source.
    * `get_details/2` takes only a case number, while the source also needs the court.

  `Prismatic.OSINT.CzechLegal.Clients.CourtCases` (apps/prismatic) answers the same way.

  ## Contract

  `{:error, :not_implemented}` is a source failure, not a clean result: callers must report
  court proceedings as **not checked**, never as zero cases. The consumers do:

    * `PrismaticCer.Vetting`, `PrismaticCer.Screening` and `PrismaticCer.MinimalVetting` drop
      `:court_cases` from `sources_checked`, list it in `sources_not_checked` and set
      `compliant: false` / review required.
    * `PrismaticCer.OSINT.SupplierRisk` marks an affiliated company only partly verified and
      lists `:court_cases` in the profile's `sources_not_checked`; `PrismaticCer.Screening`
      then reports its supplier-risk sources as not checked.
    * `PrismaticCer.OSINT.LegalEconomicRisk` leaves `:court_cases` out of `sources_checked`.
    * `PrismaticOsintCzechLegal.Domain.get_company_profile/1` returns the profile of the other
      sources with `:court_cases` in `sources_not_checked`; its risk assessment scores no
      court factor.
    * `PrismaticOsintSources.Domains.CzechLegal` gives `nil` court cases and a `nil` count,
      with `:court_cases` in `sources_not_checked` and the risk assessment's `not_checked`.
    * `PrismaticDd.Investigation` records the adapter in its failed sources.

  An implementation must return what the source returns, verified against captured responses
  with a positive control; map parse failures to `{:error, {:parse_error, reason}}` and
  unrecognised `200` pages to `{:error, {:unexpected_page, reason}}`; and return `{:ok, []}`
  only when the source states that nothing matched.

  ## Removed

  Every public function of the old adapter is kept, answering `{:error, :not_implemented}`,
  except `init/0`, which created the `:court_cases_cache` ETS table. It had no caller (2026-10-19):
  no module calls it by name, nothing calls `init/0` on a list of adapter modules
  (`PrismaticOsintSources.Benchmark.Core` calls `init/1` under a rescue,
  `PrismaticDd.Bulk.Orchestrator` calls `search/2` after `function_exported?/3`), and the
  `Source` behaviour declares no `init`. The umbrella compiles with `--warnings-as-errors`.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-court-cases",
    name: "Czech Court Cases Database",
    description:
      "Czech court proceedings (Infosoud). Not implemented: Infosoud has no party-name " <>
        "search, so every lookup returns :not_implemented and is reported as not checked",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Party Name or Case Number",
        placeholder: "Jan Novák or 15 C 123/2024",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "court", "cases", "legal", "proceedings", "justice"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Behaviours.Source

  @doc """
  Court proceedings by party name. Infosoud has no party-name search.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search("ACME", case_type: :civil)
      {:error, :not_implemented}
  """
  @impl true
  @spec search(String.t(), keyword()) :: {:error, :not_implemented}
  def search(query, _opts \\ []) when is_binary(query), do: not_implemented()

  @doc """
  Details of one proceeding. Infosoud needs the court as well as the case number.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_details("5 C 123/2024")
      {:error, :not_implemented}
  """
  @impl true
  @spec get_details(String.t(), keyword()) :: {:error, :not_implemented}
  def get_details(source_id, _opts \\ []) when is_binary(source_id), do: not_implemented()

  @doc """
  Reports the adapter as unable to serve requests. A reachable host would not make it
  healthy: the adapter cannot answer any query.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.health_check()
      {:error, :not_implemented}
  """
  @impl true
  @spec health_check() :: {:error, :not_implemented}
  def health_check, do: not_implemented()

  @doc """
  The adapter sends no requests, so nothing of a rate limit is used.
  """
  @impl true
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 0,
      remaining: 0,
      reset_at: nil,
      current_usage: 0.0
    }
  end

  @doc """
  Civil proceedings by party name. Infosoud has no party-name search.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_civil("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_civil(String.t()) :: {:error, :not_implemented}
  def search_civil(party_name) when is_binary(party_name), do: not_implemented()

  @doc """
  Criminal proceedings by defendant name. Infosoud has no party-name search.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_criminal("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_criminal(String.t()) :: {:error, :not_implemented}
  def search_criminal(defendant_name) when is_binary(defendant_name), do: not_implemented()

  @doc """
  Administrative proceedings by party name. Infosoud has no party-name search.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_administrative("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_administrative(String.t()) :: {:error, :not_implemented}
  def search_administrative(party_name) when is_binary(party_name), do: not_implemented()

  @doc """
  Details of one proceeding by case number. Infosoud needs the court as well.

      iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_case_details("5 C 123/2024")
      {:error, :not_implemented}
  """
  @spec get_case_details(String.t()) :: {:error, :not_implemented}
  def get_case_details(case_number) when is_binary(case_number), do: not_implemented()

  defp not_implemented, do: {:error, :not_implemented}
end
