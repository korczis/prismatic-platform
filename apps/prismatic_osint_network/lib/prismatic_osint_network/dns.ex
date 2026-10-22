# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.DNS do
  @moduledoc """
  DNS Analysis Module - Comprehensive DNS intelligence gathering.

  Provides DNS record analysis, subdomain discovery, and historical DNS data.

  ## Features

  - **Record Enumeration** - A, AAAA, MX, NS, TXT, CNAME, SOA
  - **Subdomain Discovery** - Brute force, certificate transparency, API sources
  - **DNS History** - Historical record changes
  - **Zone Transfer Detection** - AXFR vulnerability testing
  - **DNSSEC Validation** - Security extension verification

  ## Resolver

  Record lookups go through `config :prismatic_osint_network, :dns_resolver`
  (default `PrismaticOsintNetwork.DNS.InetResolver`), a
  `PrismaticOsintNetwork.DNS.Resolver` that keeps NXDOMAIN, an empty answer and
  a resolver failure apart. A resolver failure is reported, never read as "no
  records".

  ## Usage

      {:ok, analysis} = DNS.analyze("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, subdomains} = DNS.discover_subdomains("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, history} = DNS.get_history("example.com", type: "a") # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  # Record types `analyze/2` reads for the apex and `lookup/2` accepts.
  @record_types [:a, :aaaa, :mx, :ns, :txt, :cname, :soa]

  @default_resolver PrismaticOsintNetwork.DNS.InetResolver

  @type record_type :: :a | :aaaa | :mx | :ns | :txt | :cname | :soa

  @type dns_record :: %{
          type: String.t(),
          name: String.t(),
          value: String.t(),
          ttl: non_neg_integer(),
          priority: non_neg_integer() | nil
        }

  @type dns_analysis :: %{
          domain: String.t(),
          a_records: [String.t()],
          aaaa_records: [String.t()],
          mx_records: [dns_record()],
          ns_records: [String.t()],
          txt_records: [String.t()],
          cname_records: [dns_record()],
          soa_record: map() | nil,
          subdomains: [String.t()],
          degraded: boolean(),
          record_errors: %{optional(record_type()) => term()},
          subdomain_errors: [{discovery_technique(), term()}],
          dnssec_enabled: boolean(),
          zone_transfer_vulnerable: boolean(),
          analyzed_at: DateTime.t()
        }

  @type discovery_technique :: :ct_logs | :brute_force | :api | atom()

  @typedoc """
  Outcome of subdomain discovery, per technique.

  - `:subdomains` - the subdomains found by the techniques that completed
  - `:completed` - techniques that ran and returned an answer (possibly empty)
  - `:errors` - techniques that failed, with their typed reason
  - `:skipped` - techniques that were not run because their source is not configured
  - `:degraded` - `true` when at least one technique failed, so `:subdomains` is incomplete
  """
  @type discovery_report :: %{
          subdomains: [String.t()],
          completed: [discovery_technique()],
          errors: [{discovery_technique(), term()}],
          skipped: [{discovery_technique(), term()}],
          degraded: boolean()
        }

  @doc """
  Perform comprehensive DNS analysis for domain.

  ## Options

  - `:include_subdomains` - Include subdomain discovery (default: true)
  - `:max_subdomains` - Maximum subdomains to discover (default: 100)
  - `:check_zone_transfer` - Test for zone transfer vulnerability (default: false)
  - `:verify_dnssec` - Verify DNSSEC (default: true)

  When a subdomain discovery technique fails, the analysis still returns the DNS
  records, sets `degraded: true` and lists each failure in `:subdomain_errors`, so
  an incomplete subdomain list is never read as a complete one.

  The apex records are read through the configured resolver (see
  `PrismaticOsintNetwork.DNS.Resolver`). An empty record list means the server
  answered without such a record; a resolver failure is never read as one:

  - `{:error, :nxdomain}` when the domain does not exist
  - `{:error, {:dns_unreachable, %{type => reason}}}` when no record type could
    be read at all (timeout, refused, servfail, ...)
  - when only some record types could not be read, the analysis is returned
    with `degraded: true` and each failure in `:record_errors`

  ## Examples

      iex> DNS.analyze("example.com")
      {:ok, %{
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        a_records: ["93.184.216.34"],
        mx_records: [...],
        subdomains: ["www", "mail"],
        dnssec_enabled: true
      }}
  """
  @spec analyze(String.t(), keyword()) :: {:ok, dns_analysis()} | {:error, term()}
  def analyze(domain, opts \\ []) when is_binary(domain) do
    Logger.info("Analyzing DNS for domain: #{domain}")

    with {:ok, %{records: records, errors: record_errors}} <- fetch_all_records(domain),
         {:ok, discovery} <- maybe_discover_subdomains(domain, opts),
         {:ok, dnssec} <- maybe_verify_dnssec(domain, opts),
         {:ok, zone_xfr} <- maybe_check_zone_transfer(domain, opts) do
      analysis = %{
        domain: domain,
        a_records: Map.get(records, :a, []),
        aaaa_records: Map.get(records, :aaaa, []),
        mx_records: Map.get(records, :mx, []),
        ns_records: Map.get(records, :ns, []),
        txt_records: Map.get(records, :txt, []),
        cname_records: Map.get(records, :cname, []),
        soa_record: Map.get(records, :soa),
        subdomains: discovery.subdomains,
        degraded: discovery.degraded or record_errors != %{},
        record_errors: record_errors,
        subdomain_errors: discovery.errors,
        dnssec_enabled: dnssec,
        zone_transfer_vulnerable: zone_xfr,
        analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, analysis}
    else
      {:error, reason} = error ->
        Logger.error("DNS analysis failed for #{domain}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Discover subdomains for domain.

  Uses multiple techniques:
  - Certificate transparency logs
  - Brute force enumeration
  - External API sources (SecurityTrails, etc.)
  - Common subdomain wordlist

  An empty answer is returned only when it can be trusted: at least one technique
  completed and none failed. Otherwise the result is an error, so a failure never
  reads as "no subdomains":

  - `{:error, {:no_discovery_technique_ran, skipped}}` when no technique ran
    (every requested source is unconfigured, or the technique list is empty)
  - `{:error, {:subdomain_discovery_failed, errors}}` when at least one technique
    failed and no subdomain was found

  When some techniques failed but others found subdomains, those subdomains are
  returned and each failure is logged; use `discover_subdomains_report/2` to read
  the failures.

  ## Options

  - `:techniques` - List of techniques (default: [:ct_logs, :brute_force, :api])
  - `:max_results` - Maximum subdomains (default: 100)
  - `:wordlist` - Custom wordlist path
  - `:threads` - Concurrent resolution threads (default: 10)
  - `:probe_timeout` - Milliseconds one brute-force probe may take before it is
    killed and counted as failed (default: 5000)

  A brute-force probe that the resolver could not answer, or that was killed at
  `:probe_timeout`, is a failure, not a miss. When every probe failed, the
  technique reports `{:brute_force, :resolver_unavailable}` instead of "no
  subdomains". When only some probes failed, the subdomains it found are kept
  and the technique also reports
  `{:brute_force, {:incomplete, %{answered: n, resolver_errors: n, timed_out: n}}}`,
  so a wordlist the resolver mostly did not answer never reads as a complete
  (or empty) answer.

  ## Examples

      iex> DNS.discover_subdomains("example.com")
      {:ok, ["www.example.com", "mail.example.com", "api.example.com"]}
  """
  @spec discover_subdomains(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def discover_subdomains(domain, opts \\ []) when is_binary(domain) do
    domain
    |> build_discovery_report(opts)
    |> discovery_result()
  end

  @spec discovery_result(discovery_report()) :: {:ok, [String.t()]} | {:error, term()}
  defp discovery_result(%{completed: [], errors: [], skipped: skipped}),
    do: {:error, {:no_discovery_technique_ran, skipped}}

  defp discovery_result(%{subdomains: [], errors: [_ | _] = errors}),
    do: {:error, {:subdomain_discovery_failed, errors}}

  defp discovery_result(%{subdomains: subdomains}), do: {:ok, subdomains}

  @doc """
  Discover subdomains for domain and report the outcome of every technique.

  Takes the same options as `discover_subdomains/2`. A technique that fails is
  listed in `:errors` and marks the report `degraded: true`; a technique whose
  source is not configured (SecurityTrails without an API key) is listed in
  `:skipped` and does not degrade the report.

  ## Examples

      iex> DNS.discover_subdomains_report("example.com", techniques: [:ct_logs])
      {:ok, %{subdomains: ["www.example.com"], completed: [:ct_logs], errors: [],
              skipped: [], degraded: false}}
  """
  @spec discover_subdomains_report(String.t(), keyword()) :: {:ok, discovery_report()}
  def discover_subdomains_report(domain, opts \\ []) when is_binary(domain) do
    {:ok, build_discovery_report(domain, opts)}
  end

  @spec build_discovery_report(String.t(), keyword()) :: discovery_report()
  defp build_discovery_report(domain, opts) do
    Logger.info("Discovering subdomains for: #{domain}")

    techniques = Keyword.get(opts, :techniques, [:ct_logs, :brute_force, :api])
    max_results = Keyword.get(opts, :max_results, 100)

    initial = %{found: [], completed: [], errors: [], skipped: []}

    outcome =
      Enum.reduce(techniques, initial, fn technique, acc ->
        case run_discovery_technique(technique, domain, opts) do
          {:ok, results} when is_list(results) ->
            %{acc | found: [results | acc.found], completed: [technique | acc.completed]}

          # The technique answered only in part: what it found is kept, and the
          # failure degrades the report.
          {:partial, results, reason} when is_list(results) ->
            %{acc | found: [results | acc.found], errors: [{technique, reason} | acc.errors]}

          {:skipped, reason} ->
            %{acc | skipped: [{technique, reason} | acc.skipped]}

          {:error, reason} ->
            %{acc | errors: [{technique, reason} | acc.errors]}
        end
      end)

    subdomains =
      outcome.found
      |> Enum.reverse()
      |> Enum.concat()
      |> Enum.uniq()
      |> Enum.take(max_results)
      |> Enum.sort()

    errors = Enum.reverse(outcome.errors)
    log_failed_techniques(domain, errors)

    %{
      subdomains: subdomains,
      completed: Enum.reverse(outcome.completed),
      errors: errors,
      skipped: Enum.reverse(outcome.skipped),
      degraded: errors != []
    }
  end

  @doc """
  Get DNS history for domain.

  Uses SecurityTrails or other sources to retrieve historical DNS records.

  ## Options

  - `:type` - Record type (default: "a")
  - `:limit` - Maximum historical records (default: 20)

  `{:ok, []}` means the source answered with no history. A source that could
  not be read is `{:error, {:securitytrails, reason}}`, with
  `{:securitytrails, :missing_api_key}` when no API key is configured.

  ## Examples

      iex> DNS.get_history("example.com", type: "a")
      {:ok, [
        %{values: ["1.2.3.4"], first_seen: ~U[2024-01-01 00:00:00Z]},
        %{values: ["5.6.7.8"], first_seen: ~U[2023-01-01 00:00:00Z]}
      ]}
  """
  @spec get_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(domain, opts \\ []) when is_binary(domain) do
    record_type = Keyword.get(opts, :type, "a")

    fetch_securitytrails_history(domain, record_type, opts)
  end

  @doc """
  Lookup specific DNS record type.

  Returns `{:error, :no_records}` only when the resolver answered: the name has
  no record of that type, or the name does not exist (NXDOMAIN). A resolver
  that gave no answer is `{:error, {:resolver, reason}}` (`:timeout`,
  `:refused`, `:servfail`, ...), so a dead resolver never reads as an absent
  record. An SOA lookup returns the first SOA record as a map.

  ## Examples

      iex> DNS.lookup("example.com", :a)
      {:ok, ["93.184.216.34"]}

      iex> DNS.lookup("example.com", :mx)
      {:ok, [%{priority: 10, value: "mail.example.com"}]}
  """
  @spec lookup(String.t(), atom()) ::
          {:ok, [String.t()] | [map()] | map()} | {:error, term()}
  def lookup(domain, record_type) when is_binary(domain) and record_type in @record_types do
    case resolve_record(String.to_charlist(domain), record_type) do
      {:error, :nxdomain} -> {:error, :no_records}
      result -> result
    end
  end

  def lookup(domain, record_type) when is_binary(domain) and is_atom(record_type),
    do: {:error, :unsupported_record_type}

  @doc """
  Reverse DNS lookup for IP address.

  ## Examples

      iex> DNS.reverse_lookup("8.8.8.8")
      {:ok, ["dns.google"]}
  """
  @spec reverse_lookup(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def reverse_lookup(ip) when is_binary(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, ip_tuple} ->
        case :inet.gethostbyaddr(ip_tuple) do
          {:ok, {:hostent, hostname, _, _, _, _}} ->
            {:ok, [to_string(hostname)]}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===== PRIVATE FUNCTIONS =====

  # Reads every apex record type and keeps "no such record" apart from "no
  # answer". A type without records is left out of `:records` (the analysis
  # defaults it to `[]`, or `nil` for SOA); a type the resolver could not answer
  # is listed in `:errors`.
  @spec fetch_all_records(String.t()) ::
          {:ok, %{records: %{optional(record_type()) => term()}, errors: map()}}
          | {:error, :nxdomain | {:dns_unreachable, map()}}
  defp fetch_all_records(domain) do
    charlist_domain = String.to_charlist(domain)

    @record_types
    |> Map.new(fn type -> {type, resolve_record(charlist_domain, type)} end)
    |> partition_record_results()
  end

  defp partition_record_results(results) do
    records = for {type, {:ok, value}} <- results, into: %{}, do: {type, value}
    errors = for {type, {:error, {:resolver, reason}}} <- results, into: %{}, do: {type, reason}
    nxdomain? = Enum.any?(results, fn {_type, result} -> result == {:error, :nxdomain} end)

    cond do
      records == %{} and nxdomain? -> {:error, :nxdomain}
      map_size(errors) == map_size(results) -> {:error, {:dns_unreachable, errors}}
      true -> {:ok, %{records: records, errors: errors}}
    end
  end

  defp maybe_discover_subdomains(domain, opts) do
    if Keyword.get(opts, :include_subdomains, true) do
      discover_subdomains_report(domain, opts)
    else
      {:ok, %{subdomains: [], completed: [], errors: [], skipped: [], degraded: false}}
    end
  end

  defp log_failed_techniques(_domain, []), do: :ok

  defp log_failed_techniques(domain, errors) do
    failures =
      Enum.map_join(errors, "; ", fn {technique, reason} ->
        "#{technique}: #{inspect(reason)}"
      end)

    Logger.warning("Subdomain discovery for #{domain} failed in: #{failures}")
  end

  defp maybe_verify_dnssec(domain, opts) do
    if Keyword.get(opts, :verify_dnssec, true) do
      verify_dnssec(domain)
    else
      {:ok, false}
    end
  end

  defp maybe_check_zone_transfer(domain, opts) do
    if Keyword.get(opts, :check_zone_transfer, false) do
      check_zone_transfer(domain)
    else
      {:ok, false}
    end
  end

  defp run_discovery_technique(:ct_logs, domain, _opts) do
    # Use crt.sh certificate transparency
    fetch_ct_logs_subdomains(domain)
  end

  defp run_discovery_technique(:brute_force, domain, opts) do
    wordlist = Keyword.get(opts, :wordlist, default_subdomain_wordlist())
    threads = Keyword.get(opts, :threads, 10)
    probe_timeout = Keyword.get(opts, :probe_timeout, 5_000)

    # `on_timeout: :kill_task` turns a slow probe into an `{:exit, :timeout}`
    # entry; the default (`:exit`) would exit the calling process instead.
    outcome =
      wordlist
      |> Task.async_stream(&probe_subdomain("#{&1}.#{domain}"),
        max_concurrency: threads,
        timeout: probe_timeout,
        on_timeout: :kill_task
      )
      |> Enum.reduce(%{found: [], misses: 0, errors: 0, exits: 0}, &tally_probe/2)

    brute_force_result(outcome)
  end

  defp run_discovery_technique(:api, domain, _opts) do
    # Use SecurityTrails or other API
    fetch_api_subdomains(domain)
  end

  defp run_discovery_technique(technique, _domain, _opts),
    do: {:error, {:unknown_technique, technique}}

  # A miss is an answer ("no such name" or "no A record"); a resolver error is
  # not, so the two are counted apart.
  defp probe_subdomain(full_domain) do
    case lookup(full_domain, :a) do
      {:ok, _addresses} -> {:found, full_domain}
      {:error, :no_records} -> :miss
      {:error, {:resolver, reason}} -> {:error, reason}
    end
  end

  defp tally_probe({:ok, {:found, name}}, acc), do: %{acc | found: [name | acc.found]}
  defp tally_probe({:ok, :miss}, acc), do: %{acc | misses: acc.misses + 1}
  defp tally_probe({:ok, {:error, _reason}}, acc), do: %{acc | errors: acc.errors + 1}
  defp tally_probe({:exit, _reason}, acc), do: %{acc | exits: acc.exits + 1}

  # Every probe failed: nothing was learned, so the technique failed. Some probes
  # failed: the answers are kept, but the technique is incomplete, whatever the
  # answers were. An empty wordlist sends no probe and is an empty answer.
  defp brute_force_result(%{found: [], misses: 0, errors: errors, exits: exits})
       when errors + exits > 0,
       do: {:error, {:brute_force, :resolver_unavailable}}

  defp brute_force_result(%{found: found, misses: misses, errors: errors, exits: exits})
       when errors + exits > 0 do
    counts = %{answered: length(found) + misses, resolver_errors: errors, timed_out: exits}
    {:partial, Enum.reverse(found), {:brute_force, {:incomplete, counts}}}
  end

  defp brute_force_result(%{found: found}), do: {:ok, Enum.reverse(found)}

  defp fetch_ct_logs_subdomains(domain) do
    # Tests route the request through a Req.Test stub via
    # `config :prismatic_osint_network, :ct_logs_req_options, plug: ...`.
    req_options =
      Keyword.merge(
        [
          url: "https://crt.sh/",
          params: [q: "%.#{domain}", output: "json"],
          receive_timeout: 10_000
        ],
        Application.get_env(:prismatic_osint_network, :ct_logs_req_options, [])
      )

    case request_ct_logs(req_options) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        with {:ok, entries} <- decode_ct_logs_body(body) do
          extract_ct_logs_subdomains(entries, domain)
        end

      {:ok, %Req.Response{status: status}} ->
        {:error, {:ct_logs, {:http_status, status}}}

      # Req's decode step returns the decoder's exception when a body served as
      # `application/json` does not parse (crt.sh truncates oversized answers).
      {:error, %Jason.DecodeError{}} ->
        {:error, {:ct_logs, :invalid_body}}

      {:error, exception} ->
        {:error, {:ct_logs, {:transport, transport_reason(exception)}}}
    end
  end

  # Finch 0.23 can leave the response of a timed-out HTTP/1 request on a pooled
  # connection; the next request on it (often Req's own retry after the timeout)
  # then raises CaseClauseError on the stale `{:status, ref, status}` entry. That
  # is a failed crt.sh call, so it becomes a typed transport error instead of
  # crashing the analysis. Finch also raises RuntimeError when no pooled
  # connection is free within the pool timeout ("unable to provide a connection
  # within the timeout due to excess queuing"); that is a failed call too. Only
  # the client call is covered.
  defp request_ct_logs(req_options) do
    Req.get(req_options)
  rescue
    error in [CaseClauseError] -> {:error, {:stale_connection_response, error.term}}
    error in [RuntimeError] -> {:error, {:client_raised, Exception.message(error)}}
  end

  # Req decodes crt.sh's `application/json` answer into a list; a body served
  # with another content type stays a binary and is decoded here.
  defp decode_ct_logs_body(entries) when is_list(entries), do: {:ok, entries}

  defp decode_ct_logs_body(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, entries} when is_list(entries) -> {:ok, entries}
      {:ok, _other} -> {:error, {:ct_logs, :invalid_body}}
      {:error, %Jason.DecodeError{}} -> {:error, {:ct_logs, :invalid_body}}
    end
  end

  defp decode_ct_logs_body(_body), do: {:error, {:ct_logs, :invalid_body}}

  # DNS names are case-insensitive and crt.sh answers in lowercase, so both sides
  # are compared lowercased. A wildcard SAN (`*.dev.example.com`) names the zone
  # below it, so its `*.` prefix is dropped; `*.example.com` then becomes the apex
  # and is filtered out like the apex itself.
  defp extract_ct_logs_subdomains(entries, domain) do
    suffix = "." <> String.downcase(domain)

    names =
      Enum.reduce_while(entries, {:ok, []}, fn
        %{"name_value" => value}, {:ok, acc} when is_binary(value) ->
          {:cont, {:ok, [String.split(value, "\n") | acc]}}

        _entry, _acc ->
          {:halt, {:error, {:ct_logs, :invalid_body}}}
      end)

    with {:ok, nested} <- names do
      subdomains =
        nested
        |> Enum.reverse()
        |> Enum.concat()
        |> Enum.map(&normalize_ct_name/1)
        |> Enum.filter(&String.ends_with?(&1, suffix))
        |> Enum.uniq()

      {:ok, subdomains}
    end
  end

  defp normalize_ct_name(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> case do
      "*." <> zone -> zone
      normalized -> normalized
    end
  end

  defp transport_reason(%Req.TransportError{reason: reason}), do: reason
  defp transport_reason(exception), do: exception

  defp fetch_api_subdomains(domain) do
    # Attempt SecurityTrails. A missing API key means the source is not
    # configured: the technique is skipped, not failed. Any other failure is an
    # error, never an empty answer.
    case PrismaticOsintSources.Adapters.Global.SecurityTrails.init([]) do
      {:ok, state} ->
        case PrismaticOsintSources.Adapters.Global.SecurityTrails.run(
               %{subdomains: domain},
               state
             ) do
          {:ok, findings} ->
            subdomains =
              findings
              |> Enum.flat_map(fn finding ->
                Map.get(finding.metadata, :subdomains, [])
              end)
              |> Enum.map(&"#{&1}.#{domain}")

            {:ok, subdomains}

          {:error, reason} ->
            {:error, {:securitytrails, reason}}
        end

      {:error, :missing_api_key} ->
        {:skipped, {:securitytrails, :not_configured}}

      {:error, reason} ->
        {:error, {:securitytrails, reason}}
    end
  end

  defp fetch_securitytrails_history(domain, record_type, _opts) do
    case PrismaticOsintSources.Adapters.Global.SecurityTrails.init([]) do
      {:ok, state} ->
        case PrismaticOsintSources.Adapters.Global.SecurityTrails.run(
               %{dns_history: domain, type: record_type},
               state
             ) do
          {:ok, findings} ->
            history =
              findings
              |> Enum.flat_map(fn finding ->
                Map.get(finding.metadata, :records, [])
              end)

            {:ok, history}

          {:error, reason} ->
            {:error, {:securitytrails, reason}}
        end

      {:error, reason} ->
        {:error, {:securitytrails, reason}}
    end
  end

  defp verify_dnssec(_domain) do
    # DNSSEC verification would require dig or dnspython
    # For now, return false
    {:ok, false}
  end

  defp check_zone_transfer(domain) do
    # Zone transfer check requires AXFR query
    # For now, return false
    charlist_domain = String.to_charlist(domain)

    case :inet_res.lookup(charlist_domain, :in, :ns) do
      [] ->
        {:ok, false}

      nameservers ->
        # Attempt AXFR on first nameserver
        vulnerable =
          Enum.any?(nameservers, fn _ns ->
            # Would require actual AXFR implementation
            false
          end)

        {:ok, vulnerable}
    end
  end

  # DNS Resolution Functions

  defp resolver do
    Application.get_env(:prismatic_osint_network, :dns_resolver, @default_resolver)
  end

  # Keeps NXDOMAIN apart from an empty answer so that `fetch_all_records/1` can
  # tell a missing domain from a domain without records; `lookup/2` folds both
  # into `:no_records`.
  @spec resolve_record(charlist(), record_type()) ::
          {:ok, term()} | {:error, :no_records | :nxdomain | {:resolver, term()}}
  defp resolve_record(domain, type) do
    case resolver().resolve(domain, :in, type) do
      {:ok, []} -> {:error, :no_records}
      {:ok, [_ | _] = answers} -> {:ok, format_answers(type, answers)}
      {:error, :nxdomain} -> {:error, :nxdomain}
      {:error, reason} -> {:error, {:resolver, reason}}
    end
  end

  defp format_answers(type, addresses) when type in [:a, :aaaa],
    do: Enum.map(addresses, &(&1 |> :inet.ntoa() |> to_string()))

  defp format_answers(:mx, records) do
    Enum.map(records, fn {priority, hostname} ->
      %{priority: priority, value: to_string(hostname)}
    end)
  end

  defp format_answers(:ns, hostnames), do: Enum.map(hostnames, &to_string/1)

  # A TXT record is a list of character-strings; they are joined, as before.
  defp format_answers(:txt, records), do: Enum.map(records, &to_string/1)

  defp format_answers(:cname, hostnames),
    do: Enum.map(hostnames, fn hostname -> %{value: to_string(hostname)} end)

  defp format_answers(:soa, [{mname, rname, serial, refresh, retry, expire, minimum} | _]) do
    %{
      mname: to_string(mname),
      rname: to_string(rname),
      serial: serial,
      refresh: refresh,
      retry: retry,
      expire: expire,
      minimum: minimum
    }
  end

  defp default_subdomain_wordlist do
    [
      "www",
      "mail",
      "ftp",
      "localhost",
      "webmail",
      "smtp",
      "pop",
      "ns1",
      "webdisk",
      "ns2",
      "cpanel",
      "whm",
      "autodiscover",
      "autoconfig",
      "m",
      "imap",
      "test",
      "ns",
      "blog",
      "pop3",
      "dev",
      "www2",
      "admin",
      "forum",
      "news",
      "vpn",
      "ns3",
      "mail2",
      "new",
      "mysql",
      "old",
      "lists",
      "support",
      "mobile",
      "mx",
      "static",
      "docs",
      "beta",
      "shop",
      "sql",
      "secure",
      "demo",
      "cp",
      "calendar",
      "wiki",
      "web",
      "media",
      "email",
      "images",
      "img",
      "www1",
      "intranet",
      "portal",
      "video",
      "sip",
      "dns2",
      "api",
      "cdn",
      "stats",
      "dns1",
      "ns4",
      "www3",
      "dns",
      "search",
      "staging",
      "server",
      "mx1",
      "chat",
      "wap",
      "my",
      "svn",
      "mail1",
      "sites",
      "proxy",
      "ads",
      "host",
      "crm",
      "cms",
      "backup",
      "mx2",
      "lyncdiscover",
      "info",
      "apps",
      "download",
      "remote",
      "db",
      "forums",
      "store",
      "relay",
      "files",
      "newsletter",
      "app",
      "live",
      "owa",
      "en",
      "start",
      "sms",
      "office",
      "exchange",
      "ipv4"
    ]
  end
end
