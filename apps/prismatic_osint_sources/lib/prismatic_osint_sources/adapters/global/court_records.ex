defmodule PrismaticOsintSources.Adapters.Global.CourtRecords do
  @moduledoc """
  Court records by party name or case number: **not implemented**. Every
  lookup returns `{:error, :not_implemented}` (Czech Republic, `"cz"`, the
  default, and the EU, `"eu"`) or `{:error, {:unsupported_jurisdiction, j}}`,
  and makes no request.

  ## Why (GitLab #2124)

    * **Czech Republic.** The adapter requested
      `https://infosoud.justice.cz/InfoSoud/public/search.do` (party name) and
      `/InfoSoud/public/searchVec.do` (case number) and read rows with a regex
      for `<tr class="vec">`. Captured on 2026-10-18
      (`apps/prismatic/test/fixtures/infosoud/README.md`), the host answers
      `301` to `https://infosoud.gov.cz/InfoSoud`, an Angular application
      shell with no result markup, so every party search returned
      `{:ok, []}`: "no court cases" for a source that was never read. A
      parser exception was also mapped to `{:ok, []}`. InfoSoud has no
      party-name search; it looks a proceeding up by court plus case number,
      through an internal, undocumented JSON endpoint that is not used here.
    * **EU (CURIA).** The response parser was `parse_curia_response(_, _) -> []`
      and every HTTP status or transport error was `{:ok, []}`, so the EU search
      returned "no cases" whatever CURIA answered, without reading it.
    * **Other jurisdictions** returned `{:ok, []}` without any lookup.

  ## Contract

  `{:error, :not_implemented}` is a source failure, not a clean result: callers
  must report court records as **not checked**. An implementation must parse
  what the source returns, verified against captured responses with a positive
  control, and return `{:ok, []}` only when the source states that nothing
  matched.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-court-records",
    name: "Court Records",
    description: "Global court records and legal case search (not implemented)",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Name or Entity",
        required: true,
        placeholder: "John Doe"
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["global", "court", "legal", "records", "cases"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  # Jurisdictions the adapter knows (in any letter case) but cannot search.
  @known_jurisdictions ["cz", "eu"]

  @typedoc "Why a lookup returned nothing."
  @type lookup_error :: :not_implemented | {:unsupported_jurisdiction, term()}

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @doc """
  Court cases by party name. Not implemented.

      iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search("ACME s.r.o.")
      {:error, :not_implemented}
  """
  @impl Source
  @spec search(term(), keyword()) :: {:error, lookup_error()}
  def search(query, opts \\ []) do
    search_by_party(query, jurisdiction: Keyword.get(opts, :jurisdiction, "cz"))
  end

  @doc """
  One case by `"jurisdiction/case number"`. Not implemented.
  """
  @impl Source
  @spec get_details(String.t() | integer(), keyword()) ::
          {:error, lookup_error() | :invalid_source_id}
  def get_details(source_id, _opts \\ [])

  def get_details(source_id, _opts) when is_binary(source_id) do
    case String.split(source_id, "/", parts: 2) do
      [jurisdiction, case_number] -> get_case(jurisdiction, case_number)
      _other -> {:error, :invalid_source_id}
    end
  end

  def get_details(_source_id, _opts), do: {:error, :invalid_source_id}

  @doc """
  Reports the adapter as unable to serve requests, without contacting a host: a
  reachable host would not make an adapter that cannot answer any query healthy.

      iex> PrismaticOsintSources.Adapters.Global.CourtRecords.health_check()
      {:error, :not_implemented}
  """
  @impl Source
  @spec health_check() :: {:error, :not_implemented}
  def health_check, do: {:error, :not_implemented}

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 500,
      remaining: 500,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Court cases by party name (`:jurisdiction`, default `"cz"`). Not implemented.

      iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party("ACME s.r.o.",
      ...>   jurisdiction: "eu"
      ...> )
      {:error, :not_implemented}

      iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party("ACME",
      ...>   jurisdiction: "us"
      ...> )
      {:error, {:unsupported_jurisdiction, "us"}}
  """
  @spec search_by_party(term(), keyword()) :: {:error, lookup_error()}
  def search_by_party(_party_name, opts \\ []) do
    opts |> Keyword.get(:jurisdiction, "cz") |> not_implemented()
  end

  @doc """
  One case by jurisdiction and case number. Not implemented.
  """
  @spec get_case(String.t(), String.t()) :: {:error, lookup_error()}
  def get_case(jurisdiction, _case_number), do: not_implemented(jurisdiction)

  @doc """
  One case by case number (`:jurisdiction`, default `"cz"`). Not implemented.
  """
  @spec search_by_case_number(String.t(), keyword()) :: {:error, lookup_error()}
  def search_by_case_number(case_number, opts \\ []) do
    get_case(Keyword.get(opts, :jurisdiction, "cz"), case_number)
  end

  @doc """
  Events of one case. Not implemented, because the case cannot be read.
  """
  @spec get_case_timeline(String.t(), String.t()) :: {:error, lookup_error()}
  def get_case_timeline(jurisdiction, case_number), do: get_case(jurisdiction, case_number)

  @doc """
  Legal history of an entity. Not implemented: it used to count the cases of a
  party search that was never read, so every entity had `total_cases: 0`.
  """
  @spec get_legal_history(String.t(), keyword()) :: {:error, lookup_error()}
  def get_legal_history(entity_identifier, opts \\ []) do
    search_by_party(entity_identifier, opts)
  end

  defp not_implemented(jurisdiction) when is_binary(jurisdiction) do
    if String.downcase(jurisdiction) in @known_jurisdictions do
      Logger.debug("Court records lookup (#{jurisdiction}) is not implemented; no request sent")
      {:error, :not_implemented}
    else
      {:error, {:unsupported_jurisdiction, jurisdiction}}
    end
  end

  defp not_implemented(jurisdiction), do: {:error, {:unsupported_jurisdiction, jurisdiction}}
end
