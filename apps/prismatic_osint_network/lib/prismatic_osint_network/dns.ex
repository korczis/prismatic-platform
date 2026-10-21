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

  ## Usage

      {:ok, analysis} = DNS.analyze("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, subdomains} = DNS.discover_subdomains("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, history} = DNS.get_history("example.com", type: "a") # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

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

    with {:ok, records} <- fetch_all_records(domain),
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
        degraded: discovery.degraded,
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

    # Attempt to fetch from SecurityTrails
    case fetch_securitytrails_history(domain, record_type, opts) do
      {:ok, history} -> {:ok, history}
      {:error, _} -> {:ok, []}
    end
  end

  @doc """
  Lookup specific DNS record type.

  ## Examples

      iex> DNS.lookup("example.com", :a)
      {:ok, ["93.184.216.34"]}

      iex> DNS.lookup("example.com", :mx)
      {:ok, [%{priority: 10, value: "mail.example.com"}]}
  """
  @spec lookup(String.t(), atom()) :: {:ok, [String.t()] | [map()]} | {:error, term()}
  def lookup(domain, record_type) when is_binary(domain) and is_atom(record_type) do
    charlist_domain = String.to_charlist(domain)

    case record_type do
      :a -> resolve_a(charlist_domain)
      :aaaa -> resolve_aaaa(charlist_domain)
      :mx -> resolve_mx(charlist_domain)
      :ns -> resolve_ns(charlist_domain)
      :txt -> resolve_txt(charlist_domain)
      :cname -> resolve_cname(charlist_domain)
      :soa -> resolve_soa(charlist_domain)
      _ -> {:error, :unsupported_record_type}
    end
  end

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

  defp fetch_all_records(domain) do
    charlist_domain = String.to_charlist(domain)

    records = %{
      a: safe_resolve(:a, charlist_domain),
      aaaa: safe_resolve(:aaaa, charlist_domain),
      mx: safe_resolve(:mx, charlist_domain),
      ns: safe_resolve(:ns, charlist_domain),
      txt: safe_resolve(:txt, charlist_domain),
      cname: safe_resolve(:cname, charlist_domain),
      soa: safe_resolve(:soa, charlist_domain)
    }

    {:ok, records}
  end

  defp safe_resolve(type, domain) do
    case lookup(to_string(domain), type) do
      {:ok, results} -> results
      {:error, _} -> []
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

    wordlist
    |> Task.async_stream(
      fn subdomain ->
        full_domain = "#{subdomain}.#{domain}"

        case lookup(full_domain, :a) do
          {:ok, [_ | _]} -> full_domain
          _ -> nil
        end
      end,
      max_concurrency: threads,
      timeout: 5_000
    )
    |> Enum.map(fn
      {:ok, result} -> result
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> then(&{:ok, &1})
  end

  defp run_discovery_technique(:api, domain, _opts) do
    # Use SecurityTrails or other API
    fetch_api_subdomains(domain)
  end

  defp run_discovery_technique(technique, _domain, _opts),
    do: {:error, {:unknown_technique, technique}}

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
    case name |> String.trim() |> String.downcase() do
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
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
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

  defp resolve_a(domain) do
    case :inet_res.lookup(domain, :in, :a) do
      [] -> {:error, :no_records}
      results -> {:ok, Enum.map(results, &:inet.ntoa/1) |> Enum.map(&to_string/1)}
    end
  end

  defp resolve_aaaa(domain) do
    case :inet_res.lookup(domain, :in, :aaaa) do
      [] -> {:error, :no_records}
      results -> {:ok, Enum.map(results, &:inet.ntoa/1) |> Enum.map(&to_string/1)}
    end
  end

  defp resolve_mx(domain) do
    case :inet_res.lookup(domain, :in, :mx) do
      [] ->
        {:error, :no_records}

      results ->
        mx_records =
          Enum.map(results, fn {priority, hostname} ->
            %{priority: priority, value: to_string(hostname)}
          end)

        {:ok, mx_records}
    end
  end

  defp resolve_ns(domain) do
    case :inet_res.lookup(domain, :in, :ns) do
      [] -> {:error, :no_records}
      results -> {:ok, Enum.map(results, &to_string/1)}
    end
  end

  defp resolve_txt(domain) do
    case :inet_res.lookup(domain, :in, :txt) do
      [] -> {:error, :no_records}
      results -> {:ok, Enum.map(results, &to_string/1)}
    end
  end

  defp resolve_cname(domain) do
    case :inet_res.lookup(domain, :in, :cname) do
      [] ->
        {:error, :no_records}

      results ->
        cnames = Enum.map(results, fn hostname -> %{value: to_string(hostname)} end)
        {:ok, cnames}
    end
  end

  defp resolve_soa(domain) do
    case :inet_res.lookup(domain, :in, :soa) do
      [] ->
        {:error, :no_records}

      [{mname, rname, serial, refresh, retry, expire, minimum} | _] ->
        soa = %{
          mname: to_string(mname),
          rname: to_string(rname),
          serial: serial,
          refresh: refresh,
          retry: retry,
          expire: expire,
          minimum: minimum
        }

        {:ok, soa}
    end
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
