defmodule Prismatic.OSINT.CzechLegal.Clients.Executors do
  @moduledoc """
  Czech enforcement proceedings (exekuce): **not implemented**. Every lookup returns
  `{:error, :not_implemented}` and makes no request.

  ## Why

  This client used to query `https://www.exekuce.cz` and read rows with a generic
  `tbody tr` selector, mapping a parse failure to `{:ok, []}`. Captured on 2026-10-18
  (GitLab #2094):

    * `GET /vyhledavani-search?jmeno=...&typ=debtor` answers `404` with a 61,890-byte
      WordPress "Stránka nebyla nalezena" page. `GET /exekutorske-urady` (the office
      directory) answers the same page.
    * `www.exekuce.cz` is a WordPress article site about debt enforcement. Its only form is
      the WordPress site search (`GET /?s=`); it has no debtor search, no proceeding detail
      pages and no office directory. Its `robots.txt` disallows only `/wp-admin/` and
      `/wp-includes/`: the requests were allowed, the endpoints are absent.
    * The register of enforcement proceedings is the Central Register of Enforcements
      (Centrální evidence exekucí), run by the Chamber of Executors (Exekutorská komora ČR).
      It is not an anonymous free search and is not used here.

  The captured pages are in `test/fixtures/exekuce/` (see its README).

  ## Contract

  `{:error, :not_implemented}` is a source failure, not a clean result: callers must report
  enforcement proceedings as **not checked**. `Prismatic.MA.DataCollector` records it as an
  unavailable source and `ExecutorsAgent` returns it as a failed task.

  An implementation must return what the source returns, verified against captured responses
  with a positive control; map parse failures to `{:error, {:parse_error, reason}}` and
  unrecognised `200` pages to `{:error, {:unexpected_page, reason}}`; and return `{:ok, []}`
  only when the source states that nothing matched.
  """

  @behaviour Prismatic.OSINT.CzechLegal.Clients.Behaviour

  @doc """
  Enforcement proceedings by debtor name. No public source is wired.

      iex> Prismatic.OSINT.CzechLegal.Clients.Executors.search_debtor("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @spec search_debtor(String.t()) :: {:error, :not_implemented}
  def search_debtor(debtor_name) when is_binary(debtor_name), do: not_implemented()

  @doc """
  Details of one enforcement proceeding. No public source is wired.

      iex> Prismatic.OSINT.CzechLegal.Clients.Executors.get_proceeding_details("120 EX 1/24")
      {:error, :not_implemented}
  """
  @spec get_proceeding_details(String.t()) :: {:error, :not_implemented}
  def get_proceeding_details(case_number) when is_binary(case_number), do: not_implemented()

  @doc """
  Directory of executor offices. `www.exekuce.cz/exekutorske-urady` does not exist.

      iex> Prismatic.OSINT.CzechLegal.Clients.Executors.list_executor_offices()
      {:error, :not_implemented}
  """
  @spec list_executor_offices() :: {:error, :not_implemented}
  def list_executor_offices, do: not_implemented()

  @doc """
  Reports the client as unable to serve requests. A reachable host would not make it
  healthy: the client cannot answer any query.

      iex> Prismatic.OSINT.CzechLegal.Clients.Executors.health_check()
      {:error, :not_implemented}
  """
  @impl true
  @spec health_check() :: {:error, :not_implemented}
  def health_check, do: not_implemented()

  defp not_implemented, do: {:error, :not_implemented}
end
