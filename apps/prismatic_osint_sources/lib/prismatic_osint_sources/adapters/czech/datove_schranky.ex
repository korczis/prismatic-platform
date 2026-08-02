defmodule PrismaticOsintSources.Adapters.Czech.DatoveSchranky do
  @moduledoc """
  Datové schránky (Data Mailboxes) adapter.

  Official Czech government data mailbox registry. Data mailboxes are secure
  electronic communication channels used for official correspondence with
  government institutions and between legal entities in the Czech Republic.

  ## What this answers, and what it does not

  The question it answers is "which data box does this IČO hold". ISDS itself
  publishes its holder list as a periodic bulk file rather than a lookup
  service, so everything here comes from the subject's ROS record in ARES, which
  carries `datoveSchranky`.

  That source is keyed by IČO, which bounds what can be asked:

  | Question                                   | Answer |
  |--------------------------------------------|--------|
  | boxes held by an IČO                       | `search_by_ico/2`, `get_details/2` |
  | which subject holds identifier X           | refused — no public service resolves it |
  | boxes held by a named subject              | refused — resolve the name to an IČO first |

  A refusal is `{:error, {:not_implemented, reason}}` with the reason in it, so
  a caller learns why rather than receiving an empty or invented result.

  ## API

  - Base URL: https://ares.gov.cz/ekonomicke-subjekty-v-be/rest
  - Reader: `PrismaticOsintSources.Adapters.Czech.AresRos`
  - Requests are charged to the `czech_ares` bucket every ARES reader shares,
    and run under this module's circuit breaker

  ## What a record contains

  Only what the register publishes: the ISDS identifier, the box type as ARES's
  own `typDatoveSchranky` code, the IČO, the subject's registration status, a
  citable source URL and the retrieval time.

  The type is a numeric code ("20", "40", …) and is passed through rather than
  labelled. An earlier version mapped an older alphabetic vocabulary
  ("PO", "OVM"), which no real record matched, so every result read "Unknown".
  The ISDS codebook is not in this repository and a mapping invented from
  context would be indistinguishable from one taken from it.

  Owner names, addresses and effective dates are *not* available from this
  source, and are not synthesised.

  ## Examples

      # Boxes held by an IČO
      {:ok, [box | _]} = DatoveSchranky.search_by_ico("26185610")
      box.isds_id

      # Same, through the Source callback the tool dispatcher uses
      {:ok, results} = DatoveSchranky.search("26185610")

      # First box for an IČO
      {:ok, box} = DatoveSchranky.get_details("26185610")

      # A subject that exists but holds no box is not the same as one the
      # register has never heard of
      {:error, :no_data_box} = DatoveSchranky.get_details("...")
      {:error, :not_found} = DatoveSchranky.get_details("00000000")

      # Questions this source cannot answer
      {:error, {:not_implemented, _}} = DatoveSchranky.get_status("abc123xyz")
      {:error, {:not_implemented, _}} = DatoveSchranky.search_by_name("Jan Novák")

      # Health check
      :ok = DatoveSchranky.health_check()

  ## Integration with Source Behaviour

  This adapter implements the `PrismaticOsintCore.Behaviours.Source` behaviour,
  providing standardized OSINT source interface for investigating official
  communication channels and entity verification.

  **Phase 2A - ALPHA SQUAD**
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "czech-datove-schranky",
    name: "Czech Data Boxes (ISDS)",
    description:
      "Czech data box system for official electronic communication and entity verification",
    category: :czech,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Organization or IČO",
        placeholder: "Company name or 12345678",
        required: true
      },
      %{name: :limit, type: :text, label: "Result Limit", placeholder: "20", required: false}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["czech", "data-boxes", "isds", "communication", "verification"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  require Logger

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintSources.Adapters.Czech.AresRos

  @source_name "czech_datove_schranky"
  @health_check_ico "26185610"

  # Mailbox type codes

  ## Source Behaviour Implementation

  @impl Source
  @spec search(String.t(), keyword()) ::
          {:ok, [Source.search_result()]} | {:error, Source.error_reason()}
  def search(query, opts \\ [])

  def search(query, _opts) when not is_binary(query), do: {:error, :invalid_query}

  def search(query, opts) do
    limit = Keyword.get(opts, :limit, 100)

    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, results} <- search_mailbox(query, opts) do
      formatted_results =
        results
        |> Enum.take(limit)
        |> Enum.map(&format_as_search_result/1)

      {:ok, formatted_results}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @impl Source
  @spec get_details(String.t(), keyword()) ::
          {:ok, Source.details()} | {:error, Source.error_reason()}
  def get_details(source_id, opts \\ [])

  def get_details(source_id, _opts) when not is_binary(source_id),
    do: {:error, :invalid_query}

  def get_details(source_id, opts) do
    # `:not_found` means the register has no record of the subject;
    # `:no_data_box` means it does, and the subject holds none. A sole trader is
    # frequently not required to hold one, so the two are common and different.
    #
    # `source_id` is an IČO, as it is for every other Czech register adapter
    # here. It used to be an ISDS identifier, delegating to `get_by_id/1` —
    # which nothing can answer, since no public service resolves an identifier
    # back to its holder. Callers such as the visitor-intelligence source
    # coordinator would have got an error for every subject.
    with :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, boxes} <- search_by_ico(source_id, opts) do
      case boxes do
        [box | _] -> {:ok, box}
        [] -> {:error, :no_data_box}
      end
    end
  end

  @impl Source
  @spec health_check() :: :ok | {:error, Source.error_reason()}
  def health_check do
    # Probes the register this adapter actually reads. The previous check hit
    # mojedatovaschranka.cz expecting a JSON search API that does not exist, so
    # it could only ever report the adapter as unwell.
    #
    # `:not_found` counts as healthy: it means the register answered.
    case guarded(fn -> AresRos.fetch(@health_check_ico) end) do
      {:ok, _extract} -> :ok
      {:error, :not_found} -> :ok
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

  ## Public API (Data Mailbox-specific functionality)

  @doc """
  Search for data mailbox by various criteria.

  Automatically determines search type based on query format:
  - ISDS ID (7+ alphanumeric characters)
  - IČO (8 digits)
  - Name (anything else)

  ## Examples

      iex> DatoveSchranky.search_mailbox("abc123xyz")
      {:ok, [%{isds_id: "abc123xyz", ...}]}

      iex> DatoveSchranky.search_mailbox("12345678")
      {:ok, [%{ico: "12345678", ...}]}
  """
  @spec search_mailbox(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_mailbox(query, opts \\ [])

  def search_mailbox(query, _opts) when not is_binary(query), do: {:error, :invalid_query}

  def search_mailbox(query, opts) do
    Logger.info("Searching data mailboxes for: #{query}")

    cond do
      # IČO first: it is the more specific pattern, and eight digits also
      # satisfy the alphanumeric ISDS shape below. Tested the other way round,
      # every IČO was routed to the identifier branch — which nothing can
      # answer — and the ARES-backed lookup was unreachable through this
      # module's Source callback, the entry point the platform's tool
      # dispatcher actually calls.
      String.match?(query, ~r/^\d{8}$/) ->
        search_by_ico(query, opts)

      # ISDS identifier: 7 or more alphanumeric characters
      String.match?(query, ~r/^[a-zA-Z0-9]{7,}$/) ->
        search_by_id(query)

      true ->
        search_by_name(query, opts)
    end
  end

  @doc """
  Get data mailbox by ISDS ID.

  ## Examples

      iex> DatoveSchranky.get_by_id("abc123xyz")
      {:ok, %{isds_id: "abc123xyz", type: "PO", status: :active, ...}}
  """
  @spec get_by_id(String.t()) :: {:ok, map()} | {:error, Source.error_reason()}
  def get_by_id(isds_id) when not is_binary(isds_id), do: {:error, :invalid_query}

  def get_by_id(isds_id) do
    # The ARES record carrying a data-box identifier is keyed by IČO, and no
    # public service resolves the identifier back to its holder: ISDS publishes
    # its holder list as a periodic bulk file, which this adapter does not
    # ingest. Answering from an identifier alone would mean inventing the
    # subject, so it is refused with the reason instead.
    _ = isds_id

    {:error,
     {:not_implemented,
      "no public service resolves an ISDS identifier to its holder; look the subject up by ICO"}}
  end

  @doc """
  Search for data mailbox by name.

  ## Examples

      iex> DatoveSchranky.search_by_name("Jan Novák")
      {:ok, [%{name: "Jan Novák", isds_id: "xyz789", ...}]}
  """
  @spec search_by_name(String.t(), keyword()) ::
          {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_name(name, opts \\ [])

  def search_by_name(name, _opts) when not is_binary(name), do: {:error, :invalid_query}

  def search_by_name(_name, _opts) do
    # ISDS publishes its holder list as a periodic bulk file rather than a
    # lookup service, and the ARES record that does carry the identifier is
    # keyed by IČO. There is therefore no name→data-box lookup to make, and
    # inventing one by resolving the name and then fetching per match would
    # issue an unbounded number of requests behind a single call.
    #
    # Resolve the name to an IČO first — `Czech.Ares.search_by_name/2` does
    # that — then call `search_by_ico/2`.
    {:error,
     {:not_implemented,
      "ISDS has no name lookup; resolve the name to an ICO (Czech.Ares.search_by_name/2) " <>
        "and call search_by_ico/2"}}
  end

  @doc """
  Search by ISDS ID directly.
  """
  @spec search_by_id(String.t()) :: {:ok, [map()]} | {:error, Source.error_reason()}
  def search_by_id(isds_id) when not is_binary(isds_id), do: {:error, :invalid_query}

  def search_by_id(isds_id) do
    # The ARES record carrying a data-box identifier is keyed by IČO, and no
    # public service resolves the identifier back to its holder: ISDS publishes
    # its holder list as a periodic bulk file, which this adapter does not
    # ingest. Answering from an identifier alone would mean inventing the
    # subject, so it is refused with the reason instead.
    _ = isds_id

    {:error,
     {:not_implemented,
      "no public service resolves an ISDS identifier to its holder; look the subject up by ICO"}}
  end

  @doc """
  Get mailbox status.

  Returns current status of the mailbox (active, inactive, suspended).
  """
  @spec get_status(String.t()) :: {:ok, atom()} | {:error, Source.error_reason()}
  def get_status(isds_id) when not is_binary(isds_id), do: {:error, :invalid_query}

  def get_status(isds_id) do
    # The ARES record carrying a data-box identifier is keyed by IČO, and no
    # public service resolves the identifier back to its holder: ISDS publishes
    # its holder list as a periodic bulk file, which this adapter does not
    # ingest. Answering from an identifier alone would mean inventing the
    # subject, so it is refused with the reason instead.
    _ = isds_id

    {:error,
     {:not_implemented,
      "no public service resolves an ISDS identifier to its holder; look the subject up by ICO"}}
  end

  @doc """
  Data boxes held by the subject with the given IČO.

  ISDS publishes its holder list as a periodic bulk file, not as a lookup
  service; the identifier is however part of the subject's ROS record in ARES,
  which does answer per subject.
  """
  @spec search_by_ico(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_by_ico(ico, opts \\ [])

  def search_by_ico(ico, _opts) when not is_binary(ico), do: {:error, :invalid_query}

  def search_by_ico(ico, opts) do
    Logger.info("Data box lookup by IČO via ARES base register: #{ico}")

    case guarded(fn -> AresRos.fetch(ico, opts) end) do
      {:ok, extract} ->
        # An empty list here means the subject is in the register and holds no
        # box. `:not_found` below means the register has no record of it at all.
        # Collapsing the two would tell a caller that a sole trader — who is
        # frequently not required to hold a box — does not exist.
        {:ok, Enum.map(extract.data_boxes, &format_box(&1, extract))}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Every register read runs under this module's circuit breaker. AresRos
  # reaches the register through AresCommon, which takes its own token from the
  # shared bucket, so nothing is charged again here — charging twice would spend
  # two tokens per lookup while accounting for one.
  #
  # Business outcomes pass through the breaker as successes: a subject holding
  # no data box is an answer, and counting it as a failure would let healthy
  # lookups open a breaker shared with every other call this module makes.
  @business_outcomes [
    :not_found,
    :no_records,
    :invalid_ico,
    :rate_limited,
    :too_many_results,
    :empty_query
  ]

  defp guarded(fun) do
    fn -> fun.() |> wrap_business_outcome() end
    |> with_circuit_breaker(fallback: fn -> {:error, :service_unavailable} end)
    |> unwrap_business_outcome()
  end

  defp wrap_business_outcome({:error, reason}) when reason in @business_outcomes do
    {:ok, {:no_register_record, reason}}
  end

  defp wrap_business_outcome(result), do: result

  defp unwrap_business_outcome({:ok, {:no_register_record, reason}}), do: {:error, reason}
  defp unwrap_business_outcome(result), do: result

  @doc """
  Shapes one ARES data-box record into this adapter's mailbox shape.

  Public so the mapping can be exercised without network access; callers should
  use `search_by_ico/2`.
  """
  @spec format_box(map(), map()) :: map()
  def format_box(box, extract) do
    %{
      isds_id: box.id,
      box_type: box.type,
      ico: extract.ico,
      status: extract.status,
      source_url: extract.source_url,
      retrieved_at: extract.retrieved_at
    }
  end

  ## Private Functions - HTTP Requests

  ## Private Functions - Caching

  ## Private Functions - Formatting

  @doc """
  Shapes one data-box record into a `Source.search_result`.

  Public so the whole mapping chain — `format_box/2` into this — can be checked
  without network access. The two are written apart and read each other's keys;
  when they disagreed, `search/2` raised `KeyError` on every successful lookup
  and no test noticed, because they all called `search_by_ico/2` and skipped
  this step. Callers should use `search/2`.
  """
  @spec format_as_search_result(map()) :: map()
  def format_as_search_result(box) do
    %{
      source: :czech_datove_schranky,
      source_id: box.isds_id,
      title: build_title(box),
      url: box.source_url,
      data: box,
      confidence: calculate_confidence(box),
      timestamp: box.retrieved_at,
      metadata: %{
        mailbox_type: box.box_type,
        status: box.status,
        has_ico: box.ico != nil
      }
    }
  end

  defp build_title(box) do
    # The type is ARES's `typDatoveSchranky` code ("20", "40", …). It is shown
    # as given rather than mapped to a label: the map this used to consult held
    # the older alphabetic vocabulary ("PO", "OVM"), so every real record fell
    # through to "Unknown", and inventing a numeric mapping would produce labels
    # indistinguishable from ones taken from the ISDS codebook, which is not in
    # this repository.
    "#{box.isds_id || "Unknown"} (type #{box.box_type || "unknown"}) - #{box.ico || "no ICO"}"
  end

  # The register either records a box for the subject or it does not; there are
  # no partially-known boxes to score. Confidence reflects how much of the
  # record came back, not how likely it is to be true.
  defp calculate_confidence(box) do
    present = Enum.count([box.isds_id, box.box_type, box.ico], &(&1 != nil))
    min(0.7 + present * 0.1, 1.0)
  end
end
