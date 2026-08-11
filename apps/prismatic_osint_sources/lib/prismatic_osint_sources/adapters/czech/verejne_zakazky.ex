defmodule PrismaticOsintSources.Adapters.Czech.VerejneZakazky do
  @moduledoc """
  Věstník veřejných zakázek - Czech Public Procurement Registry adapter.

  Official Czech government public procurement registry providing comprehensive information
  about public tenders, contracts, suppliers, and contract awards.

  ## What this answers, and what it does not

  The bulletin moved to `vvz.nipez.cz`; the host this adapter used to name no
  longer resolves. Its single-page application is backed by a public,
  unauthenticated JSON API, read here through
  `PrismaticOsintSources.Adapters.Czech.VestnikVz`.

  That API **silently ignores filters it does not support**: asking for one
  authority's tenders returns the same unfiltered page as asking for nothing,
  and that page mixes several authorities. So the searches this adapter used to
  advertise are refused rather than approximated — returning unfiltered data as
  a finding is the failure this adapter previously committed outright, by
  inventing tenders.

  | Question                                    | Answer |
  |---------------------------------------------|--------|
  | every form published under a tender number  | `search/2` with `Z2022-009997` |
  | one form by its number                      | `search/2` with `F2022-015377` |
  | recently published forms                    | `search/2` with `type: :recent` |
  | tenders of a supplier / authority / CPV / title | refused — the filter is ignored upstream |

  A refusal is `{:error, {:not_implemented, reason}}` naming the query that does
  work. `VestnikVz` carries the filter table and a live test that will notice if
  the upstream ever starts honouring them.

  ## Vocabulary

  A *tender* (`Z2022-009997`) accumulates several *forms* (`F2022-015377`) — the
  original notice, corrections, the award, a cancellation. Asking by tender
  number returns them all, which is what makes a procurement history legible.

  ## API

  - Base URL: https://api.vvz.nipez.cz/api/submissions/search
  - Public bulletin: https://vvz.nipez.cz/verejne-zakazky
  - No authentication required

  ## Examples

      # Every form published under a tender
      {:ok, results} = VerejneZakazky.search("Z2022-009997")

      # One form
      {:ok, form} = VerejneZakazky.get_by_id("F2022-015377")

      # Questions the bulletin's search cannot answer
      {:error, {:not_implemented, _}} =
        VerejneZakazky.search("Město Brno", type: :authority)

      # Health check
      :ok = VerejneZakazky.health_check()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for seamless integration with
  the investigation framework.

  **Phase 2A - ALPHA SQUAD**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-verejne-zakazky",
    name: "Czech Public Tenders",
    description: "Czech public procurement system with tender announcements and contract awards",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Contractor or Subject",
        placeholder: "Company name or tender subject",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "public-tenders", "procurement", "contracts", "government"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.VestnikVz

  @source_name "czech_verejne_zakazky"

  ## Source Behaviour Implementation

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ [])

  def search(query, _opts) when not is_binary(query), do: {:error, :invalid_query}

  def search(query, opts) do
    if String.valid?(query), do: do_search(query, opts), else: {:error, :invalid_query}
  end

  # `is_binary/1` lets through bytes that are not valid UTF-8 — the kind an
  # extraction or upload pipeline produces — and String.trim/1 raises on those
  # rather than returning the {:error, :invalid_query} the guard above implies.
  defp do_search(query, opts) do
    search_type = Keyword.get(opts, :type) || detect_search_type(query)
    limit = Keyword.get(opts, :limit, 100)

    # The rate-limit token is charged once, inside VestnikVz.fetch/2, which owns
    # every network path reachable from here. Charging again at this layer would
    # burn two tokens per request against the same "czech_verejne_zakazky"
    # bucket — halving the documented budget — and would spend one even on the
    # filters refused below before any request is made.
    case perform_search(query, search_type, opts) do
      {:ok, results} ->
        formatted_results =
          results
          |> Enum.take(limit)
          |> Enum.map(&format_as_search_result/1)

        {:ok, formatted_results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, _opts \\ []) do
    # source_id is a VVZ tender number ("Z2022-009997") or form number
    # ("F2022-015377"). get_by_id/1 reaches the bulletin through VestnikVz,
    # which charges the single rate-limit token for the request.
    get_by_id(source_id)
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Probes the bulletin this adapter actually reads. The previous check hit
    # vestnikverejnychzakazek.cz, which no longer resolves, so it could only
    # ever report the adapter as unwell.
    #
    # Deliberately not routed through the circuit breaker: a health check has
    # to be able to observe the service recovering, and a guarded probe would
    # only report the breaker's own state back to itself.
    case VestnikVz.recent() do
      {:ok, _forms} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec rate_limit_info() :: Source.RateLimitStatus.t()
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 60, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        # Default values if not initialized
        %Source.RateLimitStatus{
          limit: 5,
          remaining: 5,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public API (Věstník-specific functionality)

  @doc """
  Search for tenders by title or description.

  ## Examples

      iex> VerejneZakazky.search_by_title("dodávka software")
      {:error, {:not_implemented, "the VVZ search endpoint silently ignores..."}}
  """
  @spec search_by_title(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_title(title, opts \\ [])

  def search_by_title(title, _opts) when not is_binary(title), do: {:error, :invalid_query}

  def search_by_title(title, opts) do
    Logger.info("Searching Věstník by title: #{title}")
    perform_search(title, :title, opts)
  end

  @doc """
  Search for contracts by supplier IČO.

  ## Examples

      iex> VerejneZakazky.search_by_supplier("24138819")
      {:error, {:not_implemented, "the VVZ search endpoint silently ignores..."}}
  """
  @spec search_by_supplier(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_supplier(ico, opts \\ [])

  def search_by_supplier(ico, _opts) when not is_binary(ico), do: {:error, :invalid_query}

  def search_by_supplier(ico, opts) do
    Logger.info("Searching Věstník by supplier IČO: #{ico}")
    perform_search(ico, :supplier_ico, opts)
  end

  @doc """
  Search for contracts by contracting authority name.

  ## Examples

      iex> VerejneZakazky.search_by_authority("Město Brno")
      {:error, {:not_implemented, "the VVZ search endpoint silently ignores..."}}
  """
  @spec search_by_authority(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_authority(name, opts \\ [])

  def search_by_authority(name, _opts) when not is_binary(name), do: {:error, :invalid_query}

  def search_by_authority(name, opts) do
    Logger.info("Searching Věstník by authority: #{name}")
    perform_search(name, :authority, opts)
  end

  @doc """
  Search by CPV code (Common Procurement Vocabulary).

  ## Examples

      iex> VerejneZakazky.search_by_cpv("48000000")
      {:error, {:not_implemented, "the VVZ search endpoint silently ignores..."}}
  """
  @spec search_by_cpv(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_cpv(cpv_code, opts \\ [])

  def search_by_cpv(cpv_code, _opts) when not is_binary(cpv_code), do: {:error, :invalid_query}

  def search_by_cpv(cpv_code, opts) do
    Logger.info("Searching Věstník by CPV code: #{cpv_code}")
    perform_search(cpv_code, :cpv_code, opts)
  end

  @doc """
  Get detailed contract/tender information by ID.

  ## Examples

      iex> VerejneZakazky.get_by_id("F2022-015377")
      {:ok, %{form_number: "F2022-015377", tender_number: "Z2022-009997", ...}}
  """
  @spec get_by_id(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_id(form_id) when not is_binary(form_id), do: {:error, :invalid_query}

  def get_by_id(form_id) do
    cond do
      not String.valid?(form_id) ->
        {:error, :invalid_query}

      detect_search_type(form_id) == :tender_number ->
        # A tender accumulates several forms — notice, corrections, award,
        # cancellation. Handing back the first of them as "the" record would
        # drop the rest silently, and which one comes first is an accident of
        # ordering. search/2 answers this identifier in full, so say so rather
        # than quietly returning a fraction of the history.
        {:error,
         {:ambiguous_identifier,
          "#{form_id} is a tender number and names several forms; use search/2 for the " <>
            "whole history, or pass a form number (F2022-015377) for a single record"}}

      true ->
        case perform_search(form_id, detect_search_type(form_id), []) do
          {:ok, [form | _]} -> {:ok, form}
          {:ok, []} -> {:error, :not_found}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  ## Private Functions - Search Operations

  # A VVZ tender number looks like "Z2022-009997" and a form number like
  # "F2022-015377". Those are the two identifiers the bulletin's search endpoint
  # actually filters on, so a query shaped like one is treated as one.
  defp detect_search_type(query) do
    cond do
      Regex.match?(~r/^Z\d{4}-\d+$/i, String.trim(query)) -> :tender_number
      Regex.match?(~r/^F\d{4}-\d+$/i, String.trim(query)) -> :form_number
      true -> :title
    end
  end

  defp perform_search(query, search_type, opts) do
    case search_type do
      :tender_number -> guarded(fn -> VestnikVz.by_tender(String.trim(query), opts) end)
      :form_number -> guarded(fn -> VestnikVz.by_form_number(String.trim(query), opts) end)
      :public_id -> guarded(fn -> VestnikVz.by_public_id(String.trim(query), opts) end)
      :recent -> guarded(fn -> VestnikVz.recent(opts) end)
      type when type in [:title, :supplier_ico, :authority, :cpv_code] -> unsupported(type)
      _ -> {:error, :invalid_search_type}
    end
  end

  # Answers that are ordinary outcomes rather than signs the bulletin is
  # unwell: a tender that does not exist, a filter the endpoint refuses, and
  # our own throttle. Counting these as failures would open the shared breaker
  # and block valid lookups for everyone — the bulletin was never down.
  @business_outcomes [:not_found, :unsupported_filter, :rate_limited]

  # The breaker's own execution window defaults to 5 s, which would kill any
  # response the bulletin takes between 5 s and the 20 s the HTTP client is
  # configured to wait — recording a deliberate timeout as an upstream fault.
  # The two budgets have to be the same number.
  defp guarded(fun) do
    fn -> fun.() |> wrap_business_outcome() end
    |> with_circuit_breaker(
      timeout: VestnikVz.request_timeout(),
      fallback: fn -> {:error, :service_unavailable} end
    )
    |> unwrap_business_outcome()
  end

  defp wrap_business_outcome({:error, reason}) when reason in @business_outcomes do
    {:ok, {:no_bulletin_record, reason}}
  end

  defp wrap_business_outcome(result), do: result

  defp unwrap_business_outcome({:ok, {:no_bulletin_record, reason}}), do: {:error, reason}
  defp unwrap_business_outcome(result), do: result

  # The bulletin's search endpoint silently ignores filters it does not support:
  # asking for one authority's tenders returns the same unfiltered page as
  # asking for nothing, and that page mixes several authorities. Verified
  # against the live service; see `VestnikVz` for the table and the live test
  # that will notice if it ever changes.
  #
  # Offering these would mean returning unfiltered data dressed as a finding,
  # which is worse than saying the bulletin cannot answer them.
  defp unsupported(type) do
    {:error,
     {:not_implemented,
      "the VVZ search endpoint silently ignores a #{type} filter and would return " <>
        "unfiltered results; search by tender number (Z2022-009997) or form number " <>
        "(F2022-015377) instead"}}
  end

  ## Private Functions - HTTP Requests

  ## Private Functions - Caching

  ## Private Functions - Formatting

  @doc """
  Shapes one published form into a `Source.search_result`.

  Public so the mapping can be checked without network access; callers should
  use `search/2`.
  """
  @spec format_as_search_result(map()) :: map()
  def format_as_search_result(form) do
    %{
      source: :czech_verejne_zakazky,
      source_id: form.form_number || form.tender_number || "UNKNOWN",
      title: build_title(form),
      url: form.source_url,
      data: form,
      confidence: calculate_confidence(form),
      timestamp: form.retrieved_at,
      metadata: %{
        tender_number: form.tender_number,
        form_number: form.form_number,
        form_kind: form.form_kind,
        contracting_authorities: Enum.map(form.authorities, & &1.ico),
        cancelled: form.cancelled?,
        published_at: form.published_at
      }
    }
  end

  defp build_title(form) do
    authority =
      case form.authorities do
        [%{name: name} | _] when is_binary(name) -> name
        _ -> "unknown authority"
      end

    "#{form.title || "Untitled"} (#{form.form_kind || "?"}) - #{authority}"
  end

  # Reflects how much of the record came back, not how likely it is to be true.
  # The bulletin either published a form or it did not; there is nothing
  # probabilistic to score.
  defp calculate_confidence(form) do
    present =
      Enum.count(
        [form.tender_number, form.form_number, form.title, form.published_at],
        &(&1 != nil)
      )

    min(0.6 + present * 0.1, 1.0)
  end
end
