defmodule PrismaticOsintSources.Adapters.Czech.Executors do
  @moduledoc """
  Czech enforcement proceedings (exekuce): **not implemented**. Every lookup returns
  `{:error, :not_implemented}` and makes no request.

  ## Why

  This adapter used to query `https://www.exekuce.cz` and read rows with a generic
  `tbody tr` selector. It mapped a `404` to `{:ok, []}`, a page on which no selector matched
  to `{:ok, []}`, and a parse failure to `{:ok, []}` (GitLab #2105). What the site answered
  on 2026-10-18 is recorded in `apps/prismatic/test/fixtures/exekuce/README.md` (GitLab
  #2094, package E):

    * `GET /vyhledavani-search?jmeno=...&typ=debtor` answers `404` with a WordPress
      "Stránka nebyla nalezena" page. `GET /exekutorske-urady` (the office directory) answers
      the same page.
    * `www.exekuce.cz` is a WordPress article site about debt enforcement. It has no debtor
      search, no proceeding detail pages and no office directory.
    * The register of enforcement proceedings is the Central Register of Enforcements
      (Centrální evidence exekucí), run by the Chamber of Executors (Exekutorská komora ČR).
      It is not an anonymous free search and is not used here.

  `Prismatic.OSINT.CzechLegal.Clients.Executors` (apps/prismatic) answers the same way.

  ## Contract

  `{:error, :not_implemented}` is a source failure, not a clean result: callers must report
  enforcement proceedings as **not checked**, never as zero proceedings. The consumers do:

    * `PrismaticCer.Vetting` and `PrismaticCer.Screening` drop `:executors` from
      `sources_checked`, list it in `sources_not_checked` and set `compliant: false` /
      review required.
    * `PrismaticCer.OSINT.LegalEconomicRisk` leaves `:executions` out of `sources_checked`.
    * `PrismaticOsintCzechLegal.Domain.get_company_profile/1` returns the profile of the other
      sources with `:executors` in `sources_not_checked`; its risk assessment scores no
      execution factor.
    * `PrismaticOsintSources.Domains.CzechLegal` gives `nil` executions and a `nil` count,
      with `:executors` in `sources_not_checked` and the risk assessment's `not_checked`.
    * `PrismaticDd.Investigation` records the adapter in its failed sources.

  An implementation must return what the source returns, verified against captured responses
  with a positive control; map parse failures to `{:error, {:parse_error, reason}}` and
  unrecognised `200` pages to `{:error, {:unexpected_page, reason}}`; and return `{:ok, []}`
  only when the source states that nothing matched.

  ## Removed

  Every public function of the old adapter is kept, answering `{:error, :not_implemented}`,
  except `init/0`, which created the `:executors_cache` ETS table. It had no caller (2026-10-19):
  no module calls it by name, nothing calls `init/0` on a list of adapter modules
  (`PrismaticOsintSources.Benchmark.Core` calls `init/1` under a rescue,
  `PrismaticDd.Bulk.Orchestrator` calls `search/2` after `function_exported?/3`), and the
  `Source` behaviour declares no `init`. The umbrella compiles with `--warnings-as-errors`.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-executors",
    name: "Czech Executors Registry",
    description:
      "Czech enforcement proceedings. Not implemented: no free public register is wired, " <>
        "so every lookup returns :not_implemented and is reported as not checked",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Executor Name or Office",
        placeholder: "Name or city",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "executors", "legal", "enforcement", "debt"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Behaviours.Source

  @doc """
  Enforcement proceedings by debtor name. No public source is wired.

      iex> PrismaticOsintSources.Adapters.Czech.Executors.search("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @impl true
  @spec search(String.t(), keyword()) :: {:error, :not_implemented}
  def search(query, _opts \\ []) when is_binary(query), do: not_implemented()

  @doc """
  Details of one enforcement proceeding. No public source is wired.

      iex> PrismaticOsintSources.Adapters.Czech.Executors.get_details("120 EX 1/24")
      {:error, :not_implemented}
  """
  @impl true
  @spec get_details(String.t(), keyword()) :: {:error, :not_implemented}
  def get_details(source_id, _opts \\ []) when is_binary(source_id), do: not_implemented()

  @doc """
  Reports the adapter as unable to serve requests. A reachable host would not make it
  healthy: the adapter cannot answer any query.

      iex> PrismaticOsintSources.Adapters.Czech.Executors.health_check()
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
  Enforcement proceedings by debtor name. No public source is wired.

      iex> PrismaticOsintSources.Adapters.Czech.Executors.search_debtor("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_debtor(String.t()) :: {:error, :not_implemented}
  def search_debtor(debtor_name) when is_binary(debtor_name), do: not_implemented()

  @doc """
  Details of one enforcement proceeding by case number. No public source is wired.

      iex> PrismaticOsintSources.Adapters.Czech.Executors.get_proceeding_details("120 EX 1/24")
      {:error, :not_implemented}
  """
  @spec get_proceeding_details(String.t()) :: {:error, :not_implemented}
  def get_proceeding_details(case_number) when is_binary(case_number), do: not_implemented()

  @doc """
  Directory of executor offices. `www.exekuce.cz/exekutorske-urady` does not exist.

      iex> PrismaticOsintSources.Adapters.Czech.Executors.list_executor_offices()
      {:error, :not_implemented}
  """
  @spec list_executor_offices() :: {:error, :not_implemented}
  def list_executor_offices, do: not_implemented()

  defp not_implemented, do: {:error, :not_implemented}
end
