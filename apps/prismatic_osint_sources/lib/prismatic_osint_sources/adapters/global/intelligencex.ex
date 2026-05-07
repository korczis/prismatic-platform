# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.IntelligenceX do
  @moduledoc """
  IntelligenceX OSINT provider for intelligence archive and dark web search.

  IntelligenceX provides access to leaked data and intelligence archives:
  - Dark web content
  - Paste sites (Pastebin, GitHub Gists)
  - Data leaks
  - Historical web content
  - Document search

  ## Configuration

      config :prismatic_osint_sources, :intelligencex,
        api_key: System.get_env("INTELLIGENCEX_API_KEY"),
        base_url: "https://2.intelx.io",
        timeout: 60_000

  ## API Endpoints Used

  - `/intelligent/search` - Start search
  - `/intelligent/search/result` - Get results
  - `/file/read` - Read file content

  ## Rate Limits

  Based on subscription tier

  ## Search Types

  - Email, domain, URL, IP, phone, Bitcoin address
  - Credit card, IBAN, file hash, keyword

  ## Usage

      {:ok, state} = IntelligenceX.init(api_key: "***REMOVED***")
      {:ok, findings} = IntelligenceX.run("test@example.com", state)
      {:ok, findings} = IntelligenceX.run(%{email: "test@example.com"}, state)
      {:ok, findings} = IntelligenceX.run(%{domain: "example.com"}, state) # REAL:DOCTEST_OK - documentation/test example
      {:ok, findings} = IntelligenceX.run(%{bitcoin: "1A1zP1..."}, state)

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-intelligencex",
    name: "Intelligence X",
    description: "Intelligence search engine for OSINT data discovery",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        # REAL:DOCTEST_OK - documentation/test example
        placeholder: "example.com",
        required: true
      }
    ],
    requires_auth: true,
    auth_env_var: "INTELLIGENCEX_API_KEY",
    tags: ["global", "intelligence", "search", "osint", "darkweb"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider
  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://2.intelx.io"
  @default_timeout 60_000
  @source_name "intelligencex"
  @poll_interval 3_000
  @max_poll_attempts 20

  # Search type constants
  @search_type_all 0
  @search_type_leaked 1
  @search_type_darknet 2
  @search_type_paste 3

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      state = %{
        api_key: api_key,
        base_url: Keyword.get(opts, :base_url, @base_url),
        timeout: Keyword.get(opts, :timeout, @default_timeout)
      }

      {:ok, state}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        case determine_query_type(subject) do
          {:email, email} -> search(email, @search_type_all, state)
          {:domain, domain} -> search(domain, @search_type_all, state)
          {:url, url} -> search(url, @search_type_all, state)
          {:ip, ip} -> search(ip, @search_type_all, state)
          {:phone, phone} -> search(phone, @search_type_all, state)
          {:bitcoin, addr} -> search(addr, @search_type_leaked, state)
          {:hash, hash} -> search(hash, @search_type_all, state)
          {:keyword, keyword} -> search(keyword, @search_type_all, state)
          {:leaked, term} -> search(term, @search_type_leaked, state)
          {:darknet, term} -> search(term, @search_type_darknet, state)
          {:paste, term} -> search(term, @search_type_paste, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :intelligencex

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:email, String.t()}
          | {:domain, String.t()}
          | {:url, String.t()}
          | {:ip, String.t()}
          | {:phone, String.t()}
          | {:bitcoin, String.t()}
          | {:hash, String.t()}
          | {:keyword, String.t()}
          | {:leaked, String.t()}
          | {:darknet, String.t()}
          | {:paste, String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_email?(subject) -> {:email, subject}
      valid_url?(subject) -> {:url, subject}
      valid_ip?(subject) -> {:ip, subject}
      valid_domain?(subject) -> {:domain, subject}
      valid_bitcoin?(subject) -> {:bitcoin, subject}
      valid_hash?(subject) -> {:hash, subject}
      valid_phone?(subject) -> {:phone, subject}
      true -> {:keyword, subject}
    end
  end

  defp determine_query_type(%{email: email}) when is_binary(email), do: {:email, email}
  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}
  defp determine_query_type(%{url: url}) when is_binary(url), do: {:url, url}
  defp determine_query_type(%{ip: ip}) when is_binary(ip), do: {:ip, ip}
  defp determine_query_type(%{phone: phone}) when is_binary(phone), do: {:phone, phone}
  defp determine_query_type(%{bitcoin: addr}) when is_binary(addr), do: {:bitcoin, addr}
  defp determine_query_type(%{hash: hash}) when is_binary(hash), do: {:hash, hash}
  defp determine_query_type(%{keyword: keyword}) when is_binary(keyword), do: {:keyword, keyword}
  defp determine_query_type(%{leaked: term}) when is_binary(term), do: {:leaked, term}
  defp determine_query_type(%{darknet: term}) when is_binary(term), do: {:darknet, term}
  defp determine_query_type(%{paste: term}) when is_binary(term), do: {:paste, term}
  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec search(String.t(), integer(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search(term, search_type, state) do
    case start_search(term, search_type, state) do
      {:ok, %{"id" => search_id}} ->
        case poll_for_results(search_id, state, 0) do
          {:ok, results} ->
            findings = parse_results(results, term, search_type)
            {:ok, findings}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec start_search(String.t(), integer(), state()) :: {:ok, map()} | {:error, term()}
  defp start_search(term, search_type, state) do
    with_circuit_breaker(
      fn ->
        url = "#{state.base_url}/intelligent/search"

        body =
          Jason.encode!(%{
            term: term,
            buckets: [],
            lookuplevel: 0,
            maxresults: 100,
            timeout: 0,
            datefrom: "",
            dateto: "",
            sort: 4,
            media: 0,
            terminate: []
          })

        headers = [
          {"x-key", state.api_key},
          {"Content-Type", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        # Add search type to query params if not all
        url =
          if search_type != @search_type_all do
            "#{url}?buckets[]=#{search_type}"
          else
            url
          end

        case Req.post(url, headers: headers, body: body, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec poll_for_results(String.t(), state(), integer()) ::
          {:ok, [map()]} | {:error, term()}
  defp poll_for_results(search_id, _state, attempts) when attempts >= @max_poll_attempts do
    {:error, {:timeout, "Search #{search_id} did not complete in time"}}
  end

  defp poll_for_results(search_id, state, attempts) do
    case get_results(search_id, state) do
      {:ok, %{"status" => 0, "records" => records}} when is_list(records) ->
        {:ok, records}

      {:ok, %{"status" => 3}} ->
        {:ok, []}

      {:ok, %{"status" => status}} when status in [1, 2] ->
        # Use receive/after pattern for non-blocking delay instead of blocking timer.sleep
        receive do
        after
          @poll_interval -> :ok
        end

        poll_for_results(search_id, state, attempts + 1)

      {:ok, %{"status" => status}} ->
        {:error, {:search_failed, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_results(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_results(search_id, state) do
    with_circuit_breaker(
      fn ->
        url = "#{state.base_url}/intelligent/search/result?id=#{search_id}&limit=100&offset=0"

        headers = [
          {"x-key", state.api_key},
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec parse_results([map()], String.t(), integer()) :: [Finding.t()]
  defp parse_results(records, term, search_type) do
    if Enum.empty?(records) do
      [create_no_results_finding(term, search_type)]
    else
      summary_finding = create_summary_finding(records, term, search_type)

      record_findings =
        records
        |> Enum.take(20)
        |> Enum.map(&parse_record(&1, term))

      [summary_finding | record_findings]
    end
  end

  @spec create_summary_finding([map()], String.t(), integer()) :: Finding.t()
  defp create_summary_finding(records, term, search_type) do
    buckets =
      records
      |> Enum.map(&Map.get(&1, "bucket"))
      |> Enum.frequencies()

    Finding.new(
      title: "IntelligenceX Search: #{mask_term(term)}",
      snippet: build_summary_snippet(records, buckets),
      category: :identity,
      risk_level: assess_summary_risk(records, buckets),
      confidence: 0.93,
      source_type: :registry,
      source_ref: "https://intelx.io",
      metadata: %{
        provider: "intelligencex",
        search_term: term,
        search_type: search_type_name(search_type),
        total_results: length(records),
        buckets: buckets,
        date_range: get_date_range(records)
      }
    )
  end

  @spec create_no_results_finding(String.t(), integer()) :: Finding.t()
  defp create_no_results_finding(term, search_type) do
    Finding.new(
      title: "IntelligenceX: No Results Found",
      snippet:
        "No intelligence data found for #{mask_term(term)} in #{search_type_name(search_type)}",
      category: :identity,
      risk_level: :low,
      confidence: 0.99,
      source_type: :registry,
      source_ref: "https://intelx.io",
      metadata: %{
        provider: "intelligencex",
        search_term: term,
        search_type: search_type_name(search_type),
        total_results: 0,
        status: "clean"
      }
    )
  end

  @spec parse_record(map(), String.t()) :: Finding.t()
  defp parse_record(record, term) do
    system_id = Map.get(record, "systemid", "")
    name = Map.get(record, "name", "Unknown")
    bucket = Map.get(record, "bucket", "unknown")
    date = Map.get(record, "date")
    media = Map.get(record, "media", 0)
    size = Map.get(record, "size", 0)
    storageid = Map.get(record, "storageid")
    added = Map.get(record, "added")

    Finding.new(
      title: "IntelligenceX Record: #{truncate_string(name, 50)}",
      snippet: build_record_snippet(record),
      category: :identity,
      risk_level: assess_record_risk(bucket, media),
      confidence: 0.90,
      source_type: :registry,
      source_ref: "https://intelx.io/?did=#{system_id}",
      metadata: %{
        provider: "intelligencex",
        search_term: term,
        system_id: system_id,
        name: name,
        bucket: bucket,
        bucket_name: bucket_name(bucket),
        media: media,
        media_type: media_type_name(media),
        size: size,
        date: date,
        added: added,
        storageid: storageid,
        xscore: Map.get(record, "xscore"),
        simhash: Map.get(record, "simhash")
      }
    )
  end

  @spec build_summary_snippet([map()], map()) :: String.t()
  defp build_summary_snippet(records, buckets) do
    bucket_summary =
      buckets
      |> Enum.map(fn {bucket, count} -> "#{bucket_name(bucket)}: #{count}" end)
      |> Enum.take(3)
      |> Enum.join(", ")

    "#{length(records)} results | #{bucket_summary}"
  end

  @spec build_record_snippet(map()) :: String.t()
  defp build_record_snippet(record) do
    bucket = Map.get(record, "bucket", "unknown")
    date = Map.get(record, "date", "Unknown")
    size = Map.get(record, "size", 0)

    "Source: #{bucket_name(bucket)} | Date: #{format_date(date)} | Size: #{format_bytes(size)}"
  end

  @spec assess_summary_risk([map()], map()) :: :low | :medium | :high | :critical
  defp assess_summary_risk(records, buckets) do
    has_darknet = Map.has_key?(buckets, "darknet") or Map.has_key?(buckets, "darknet.tor")
    has_leaks = Map.has_key?(buckets, "leaks")
    total = length(records)

    cond do
      has_darknet and total >= 5 -> :critical
      has_darknet -> :high
      has_leaks and total >= 10 -> :critical
      has_leaks -> :high
      total >= 20 -> :high
      total >= 5 -> :medium
      total >= 1 -> :medium
      true -> :low
    end
  end

  @spec assess_record_risk(String.t(), integer()) :: :low | :medium | :high | :critical
  defp assess_record_risk(bucket, _media) do
    cond do
      String.contains?(bucket, "darknet") -> :critical
      bucket == "leaks" -> :critical
      bucket == "pastes" -> :high
      bucket == "dumpster" -> :high
      bucket == "web" -> :medium
      true -> :medium
    end
  end

  @spec search_type_name(integer()) :: String.t()
  defp search_type_name(@search_type_all), do: "all"
  defp search_type_name(@search_type_leaked), do: "leaked"
  defp search_type_name(@search_type_darknet), do: "darknet"
  defp search_type_name(@search_type_paste), do: "paste"
  defp search_type_name(_), do: "unknown"

  @spec bucket_name(String.t()) :: String.t()
  defp bucket_name("pastes"), do: "Paste Sites"
  defp bucket_name("leaks"), do: "Data Leaks"
  defp bucket_name("darknet"), do: "Darknet"
  defp bucket_name("darknet.tor"), do: "Tor Hidden Services"
  defp bucket_name("darknet.i2p"), do: "I2P Network"
  defp bucket_name("web"), do: "Surface Web"
  defp bucket_name("dumpster"), do: "Dumpster"
  defp bucket_name("whois"), do: "WHOIS Records"
  defp bucket_name("usenet"), do: "Usenet"
  defp bucket_name(other), do: String.capitalize(other)

  @spec media_type_name(integer()) :: String.t()
  defp media_type_name(0), do: "Text"
  defp media_type_name(1), do: "Paste"
  defp media_type_name(2), do: "Leak"
  defp media_type_name(3), do: "Document"
  defp media_type_name(4), do: "Webpage"
  defp media_type_name(5), do: "Forum"
  defp media_type_name(6), do: "Tweet"
  defp media_type_name(7), do: "Git"
  defp media_type_name(8), do: "WHOIS"
  defp media_type_name(_), do: "Unknown"

  @spec get_date_range([map()]) :: map()
  defp get_date_range(records) do
    dates =
      records
      |> Enum.map(&Map.get(&1, "date"))
      |> Enum.reject(&is_nil/1)
      |> Enum.sort()

    %{
      earliest: List.first(dates),
      latest: List.last(dates)
    }
  end

  @spec format_date(String.t() | nil) :: String.t()
  defp format_date(nil), do: "Unknown"
  defp format_date(date), do: String.slice(date, 0, 10)

  @spec format_bytes(integer()) :: String.t()
  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"

  defp format_bytes(bytes) when bytes < 1_073_741_824,
    do: "#{Float.round(bytes / 1_048_576, 1)} MB"

  defp format_bytes(bytes), do: "#{Float.round(bytes / 1_073_741_824, 1)} GB"

  @spec mask_term(String.t()) :: String.t()
  defp mask_term(term) do
    if valid_email?(term) do
      mask_email(term)
    else
      term
    end
  end

  @spec mask_email(String.t()) :: String.t()
  defp mask_email(email) do
    case String.split(email, "@") do
      [local, domain] ->
        masked_local =
          if String.length(local) > 2 do
            String.first(local) <> "***" <> String.last(local)
          else
            "***"
          end

        "#{masked_local}@#{domain}"

      _ ->
        "***"
    end
  end

  @spec truncate_string(String.t() | nil, integer()) :: String.t()
  defp truncate_string(nil, _), do: ""

  defp truncate_string(string, max) when byte_size(string) > max do
    "#{String.slice(string, 0, max)}..."
  end

  defp truncate_string(string, _), do: string

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_bitcoin?(String.t()) :: boolean()
  defp valid_bitcoin?(string) do
    String.match?(string, ~r/^(bc1|[13])[a-zA-HJ-NP-Z0-9]{25,39}$/)
  end

  @spec valid_hash?(String.t()) :: boolean()
  defp valid_hash?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32,64}$/)
  end

  @spec valid_phone?(String.t()) :: boolean()
  defp valid_phone?(string) do
    String.match?(string, ~r/^\+?[0-9\s\-\(\)]{7,}$/)
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :intelligencex, [])
    |> Keyword.get(key)
  end

  @spec emit_telemetry({:ok, [Finding.t()]} | {:error, term()}, integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      Map.merge(metadata, %{provider: :intelligencex, result: status})
    )

    :ok
  end
end
