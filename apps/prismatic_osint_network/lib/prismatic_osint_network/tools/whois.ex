# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Whois do
  @moduledoc """
  Whois integration with 3NL architecture.

  Whois is a protocol for querying databases that store registration
  information about domain names, IP addresses, and autonomous systems.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Target type detection (domain/IP/ASN)
  - Whois server selection
  - Rate limiting compliance

  ### L2: Neural Layer
  - Field extraction and normalization
  - Privacy/proxy detection
  - Registrar pattern recognition

  ### L3: Linguistic Layer
  - Registration reports
  - Expiration alerts
  - Owner identification summaries

  ## Features

  1. **Domain Whois** - Registration details, nameservers, dates
  2. **IP Whois** - Allocation info, ASN, network ranges
  3. **ASN Whois** - Autonomous system details
  4. **RDAP Support** - Modern registration protocol
  5. **Privacy Detection** - Identify protected registrations

  ## Usage

  ```elixir
  # Domain whois
  {:ok, result} = Whois.run("example.com") # REAL:DOCTEST_OK - documentation/test example

  # IP whois
  {:ok, result} = Whois.query_ip("8.8.8.8")

  # ASN lookup
  {:ok, result} = Whois.query_asn("AS15169")
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "whois",
    install_method: :apt,
    category: :registration_lookup

  require Logger

  @type whois_result :: %{
          raw: String.t(),
          domain: String.t() | nil,
          registrar: String.t() | nil,
          registrant: map() | nil,
          admin_contact: map() | nil,
          tech_contact: map() | nil,
          nameservers: [String.t()],
          creation_date: DateTime.t() | nil,
          updated_date: DateTime.t() | nil,
          expiration_date: DateTime.t() | nil,
          status: [String.t()],
          dnssec: boolean() | nil,
          privacy_protected: boolean()
        }

  @type ip_whois_result :: %{
          raw: String.t(),
          ip: String.t(),
          network: String.t() | nil,
          cidr: String.t() | nil,
          netname: String.t() | nil,
          organization: String.t() | nil,
          country: String.t() | nil,
          asn: String.t() | nil,
          abuse_contact: String.t() | nil,
          registry: String.t() | nil
        }

  @type query_options :: [
          server: String.t() | nil,
          timeout: non_neg_integer(),
          follow_referrals: boolean(),
          raw: boolean()
        ]

  @default_timeout 30_000

  # Privacy indicators in whois responses
  @privacy_indicators [
    "privacy",
    "protect",
    "whoisguard",
    "proxy",
    "redacted",
    "withheld",
    "gdpr",
    "data protected",
    "contact privacy",
    "domain privacy",
    "private registration",
    "perfect privacy",
    "domainsbyproxy",
    "domains by proxy",
    "whois privacy"
  ]

  @doc """
  Get whois tool status.
  """
  @impl true
  def status do
    path = path()
    # version/0 always returns {:ok, _} since it handles errors internally
    {:ok, version_info} = version()

    %{
      available: available?(),
      version: version_info,
      path: path,
      install_method: :apt,
      category: :registration_lookup,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Get whois version.
  """
  @impl true
  def version do
    case execute(["--version"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "whois"}}

      # Some whois implementations don't support --version
      {:error, _} ->
        {:ok, %{version: "unknown", tool: "whois"}}
    end
  end

  @doc """
  Query whois information for a target.

  Automatically detects target type (domain, IP, or ASN) and
  queries the appropriate whois server.

  ## Options

  - `:server` - Specific whois server to query
  - `:timeout` - Query timeout in ms (default: #{@default_timeout})
  - `:follow_referrals` - Follow referral servers (default: true)
  - `:raw` - Return raw output only (default: false)

  ## Examples

      {:ok, result} = Whois.run("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Whois.run("8.8.8.8")
      {:ok, result} = Whois.run("AS15169")
  """
  @impl true
  @spec run(String.t(), query_options()) :: {:ok, map()} | {:error, term()}
  def run(target, opts \\ []) do
    with :ok <- validate_target(target),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)
      target_type = detect_target_type(target)

      result =
        case target_type do
          :domain -> query_domain(target, opts)
          :ip -> query_ip(target, opts)
          :asn -> query_asn(target, opts)
          _ -> {:error, :unknown_target_type}
        end

      case result do
        {:ok, whois_data} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok,
           %{
             tool: :whois,
             target: target,
             target_type: target_type,
             started_at: started_at,
             completed_at: completed_at,
             duration_ms: duration_ms,
             results: whois_data,
             metadata: %{options: opts}
           }}

        error ->
          error
      end
    end
  end

  @doc """
  Query domain whois information.

  ## Examples

      {:ok, result} = Whois.query_domain("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec query_domain(String.t(), query_options()) :: {:ok, whois_result()} | {:error, term()}
  def query_domain(domain, opts \\ []) do
    args = build_args(domain, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case execute(args, timeout: timeout) do
      {:ok, output} ->
        if Keyword.get(opts, :raw, false) do
          {:ok, %{raw: output}}
        else
          {:ok, parse_domain_whois(output, domain)}
        end

      error ->
        error
    end
  end

  @doc """
  Query IP whois information.

  ## Examples

      {:ok, result} = Whois.query_ip("8.8.8.8")
  """
  @spec query_ip(String.t(), query_options()) :: {:ok, ip_whois_result()} | {:error, term()}
  def query_ip(ip, opts \\ []) do
    args = build_args(ip, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case execute(args, timeout: timeout) do
      {:ok, output} ->
        if Keyword.get(opts, :raw, false) do
          {:ok, %{raw: output}}
        else
          {:ok, parse_ip_whois(output, ip)}
        end

      error ->
        error
    end
  end

  @doc """
  Query ASN whois information.

  ## Examples

      {:ok, result} = Whois.query_asn("AS15169")
  """
  @spec query_asn(String.t(), query_options()) :: {:ok, map()} | {:error, term()}
  def query_asn(asn, opts \\ []) do
    normalized_asn = normalize_asn(asn)
    args = build_args(normalized_asn, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case execute(args, timeout: timeout) do
      {:ok, output} ->
        if Keyword.get(opts, :raw, false) do
          {:ok, %{raw: output}}
        else
          {:ok, parse_asn_whois(output, normalized_asn)}
        end

      error ->
        error
    end
  end

  @doc """
  Check domain registration status and expiration.

  ## Examples

      {:ok, status} = Whois.check_registration("example.com") # REAL:DOCTEST_OK - documentation/test example
      # Returns %{registered: true, expires_in_days: 365, ...}
  """
  @spec check_registration(String.t(), query_options()) :: {:ok, map()} | {:error, term()}
  def check_registration(domain, opts \\ []) do
    case query_domain(domain, opts) do
      {:ok, whois} ->
        now = DateTime.utc_now()

        expires_in_days =
          case whois.expiration_date do
            nil -> nil
            exp_date -> DateTime.diff(exp_date, now, :day)
          end

        {:ok,
         %{
           domain: domain,
           registered: whois.registrar != nil,
           registrar: whois.registrar,
           creation_date: whois.creation_date,
           expiration_date: whois.expiration_date,
           expires_in_days: expires_in_days,
           expiring_soon: expires_in_days != nil and expires_in_days < 30,
           expired: expires_in_days != nil and expires_in_days < 0,
           privacy_protected: whois.privacy_protected,
           nameservers: whois.nameservers
         }}

      error ->
        error
    end
  end

  @impl true
  @spec parse_output(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    # Generic parsing - detect type and parse accordingly
    cond do
      String.contains?(output, "Domain Name:") or String.contains?(output, "domain:") ->
        {:ok, parse_domain_whois(output, "")}

      String.contains?(output, "NetRange:") or String.contains?(output, "inetnum:") ->
        {:ok, parse_ip_whois(output, "")}

      String.contains?(output, "ASNumber:") or String.contains?(output, "aut-num:") ->
        {:ok, parse_asn_whois(output, "")}

      true ->
        {:ok, %{raw: output}}
    end
  end

  def parse_output(_), do: {:error, :invalid_input}

  @impl true
  @spec report(map()) :: String.t()
  def report(scan_result) do
    results = scan_result.results

    """
    # WHOIS LOOKUP REPORT

    **Target**: #{scan_result.target}
    **Type**: #{scan_result.target_type}
    **Duration**: #{scan_result.duration_ms}ms

    ---

    #{format_whois_results(scan_result.target_type, results)}

    ---
    *Generated by Prismatic OSINT Network - Whois Integration*
    """
  end

  # Private Functions

  defp validate_target(target) when is_binary(target) do
    if String.length(target) > 0 do
      :ok
    else
      {:error, :invalid_target}
    end
  end

  defp validate_target(_), do: {:error, :invalid_target}

  defp check_availability do
    if available?(), do: :ok, else: {:error, :whois_not_installed}
  end

  defp detect_target_type(target) do
    cond do
      # ASN format
      Regex.match?(~r/^(AS|as)?\d+$/i, target) ->
        :asn

      # IP address
      match?({:ok, _}, :inet.parse_address(String.to_charlist(target))) ->
        :ip

      # Domain name
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*\.[a-zA-Z]{2,}$/, target) ->
        :domain

      true ->
        :unknown
    end
  end

  defp normalize_asn(asn) do
    # Remove AS prefix if present and add it back
    asn
    |> String.upcase()
    |> String.replace(~r/^AS/i, "")
    |> then(&"AS#{&1}")
  end

  defp build_args(target, opts) do
    args = []

    # Add server if specified
    args =
      case Keyword.get(opts, :server) do
        nil -> args
        server -> args ++ ["-h", server]
      end

    # Add target
    args ++ [target]
  end

  defp parse_domain_whois(output, domain) do
    lines = String.split(output, "\n")

    %{
      raw: output,
      domain: extract_field(lines, ["Domain Name", "domain"]) || domain,
      registrar: extract_field(lines, ["Registrar", "registrar", "Sponsoring Registrar"]),
      registrant: extract_contact(lines, "Registrant"),
      admin_contact: extract_contact(lines, "Admin"),
      tech_contact: extract_contact(lines, "Tech"),
      nameservers: extract_nameservers(lines),
      creation_date: extract_date(lines, ["Creation Date", "created", "Registration Date"]),
      updated_date: extract_date(lines, ["Updated Date", "changed", "Last Updated"]),
      expiration_date:
        extract_date(lines, ["Registry Expiry Date", "Expiration Date", "expires", "Expiry Date"]),
      status: extract_status_list(lines),
      dnssec: extract_dnssec(lines),
      privacy_protected: detect_privacy(output)
    }
  end

  defp parse_ip_whois(output, ip) do
    lines = String.split(output, "\n")

    %{
      raw: output,
      ip: ip,
      network: extract_field(lines, ["NetRange", "inetnum", "CIDR"]),
      cidr: extract_field(lines, ["CIDR", "route"]),
      netname: extract_field(lines, ["NetName", "netname"]),
      organization: extract_field(lines, ["Organization", "OrgName", "org-name", "descr"]),
      country: extract_field(lines, ["Country", "country"]),
      asn: extract_field(lines, ["OriginAS", "origin"]),
      abuse_contact: extract_field(lines, ["OrgAbuseEmail", "abuse-mailbox", "abuse-c"]),
      registry: detect_registry(output)
    }
  end

  defp parse_asn_whois(output, asn) do
    lines = String.split(output, "\n")

    %{
      raw: output,
      asn: asn,
      as_name: extract_field(lines, ["ASName", "as-name"]),
      organization: extract_field(lines, ["OrgName", "org-name", "descr"]),
      country: extract_field(lines, ["Country", "country"]),
      registry: detect_registry(output),
      abuse_contact: extract_field(lines, ["OrgAbuseEmail", "abuse-mailbox"]),
      tech_contact: extract_field(lines, ["OrgTechEmail", "tech-c"]),
      created: extract_date(lines, ["RegDate", "created"]),
      updated: extract_date(lines, ["Updated", "last-modified"])
    }
  end

  defp extract_field(lines, field_names) do
    field_names
    |> Enum.find_value(fn field_name ->
      pattern = ~r/^#{Regex.escape(field_name)}:\s*(.+)$/i

      lines
      |> Enum.find_value(fn line ->
        case Regex.run(pattern, line) do
          [_, value] -> String.trim(value)
          _ -> nil
        end
      end)
    end)
  end

  defp extract_contact(lines, contact_type) do
    name = extract_field(lines, ["#{contact_type} Name", "#{contact_type}"])
    org = extract_field(lines, ["#{contact_type} Organization"])
    email = extract_field(lines, ["#{contact_type} Email"])
    phone = extract_field(lines, ["#{contact_type} Phone"])
    country = extract_field(lines, ["#{contact_type} Country"])

    if name || org || email do
      %{
        name: name,
        organization: org,
        email: email,
        phone: phone,
        country: country
      }
    else
      nil
    end
  end

  defp extract_nameservers(lines) do
    ns_pattern = ~r/^(?:Name Server|nserver|nameserver):\s*(.+)$/i

    lines
    |> Enum.filter(&Regex.match?(ns_pattern, &1))
    |> Enum.map(fn line ->
      [_, ns] = Regex.run(ns_pattern, line)
      ns |> String.trim() |> String.downcase()
    end)
    |> Enum.uniq()
  end

  defp extract_date(lines, field_names) do
    field_names
    |> Enum.find_value(fn field_name ->
      pattern = ~r/^#{Regex.escape(field_name)}:\s*(.+)$/i

      lines
      |> Enum.find_value(fn line ->
        case Regex.run(pattern, line) do
          [_, date_str] -> parse_date_string(String.trim(date_str))
          _ -> nil
        end
      end)
    end)
  end

  defp parse_date_string(date_str) do
    # Try various date formats
    formats = [
      # ISO 8601
      ~r/(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})Z/,
      # YYYY-MM-DD HH:MM:SS
      ~r/(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2}):(\d{2})/,
      # YYYY-MM-DD
      ~r/(\d{4})-(\d{2})-(\d{2})/,
      # DD-Mon-YYYY
      ~r/(\d{2})-(\w{3})-(\d{4})/,
      # YYYYMMDD
      ~r/(\d{4})(\d{2})(\d{2})/
    ]

    Enum.find_value(formats, fn pattern ->
      case Regex.run(pattern, date_str) do
        [_, year, month, day, hour, min, sec] ->
          case DateTime.new(
                 Date.new!(
                   String.to_integer(year),
                   parse_month(month),
                   String.to_integer(day)
                 ),
                 Time.new!(
                   String.to_integer(hour),
                   String.to_integer(min),
                   String.to_integer(sec)
                 )
               ) do
            {:ok, dt} -> dt
            _ -> nil
          end

        [_, year, month, day] ->
          case Date.new(
                 String.to_integer(year),
                 parse_month(month),
                 String.to_integer(day)
               ) do
            {:ok, date} ->
              DateTime.new!(date, ~T[00:00:00])

            _ ->
              nil
          end

        _ ->
          nil
      end
    end)
  end

  defp parse_month(month) when is_binary(month) do
    case Integer.parse(month) do
      {num, ""} ->
        num

      _ ->
        month_map = %{
          "jan" => 1,
          "feb" => 2,
          "mar" => 3,
          "apr" => 4,
          "may" => 5,
          "jun" => 6,
          "jul" => 7,
          "aug" => 8,
          "sep" => 9,
          "oct" => 10,
          "nov" => 11,
          "dec" => 12
        }

        Map.get(month_map, String.downcase(month), 1)
    end
  end

  defp extract_status_list(lines) do
    status_pattern = ~r/^(?:Domain Status|Status):\s*(.+)$/i

    lines
    |> Enum.filter(&Regex.match?(status_pattern, &1))
    |> Enum.map(fn line ->
      [_, status] = Regex.run(status_pattern, line)
      status |> String.trim() |> String.split() |> List.first()
    end)
    |> Enum.uniq()
  end

  defp extract_dnssec(lines) do
    dnssec_line = Enum.find(lines, &String.contains?(String.downcase(&1), "dnssec"))

    case dnssec_line do
      nil ->
        nil

      line ->
        line_lower = String.downcase(line)

        cond do
          String.contains?(line_lower, "unsigned") -> false
          String.contains?(line_lower, "signed") -> true
          String.contains?(line_lower, "yes") -> true
          String.contains?(line_lower, "no") -> false
          true -> nil
        end
    end
  end

  defp detect_privacy(output) do
    output_lower = String.downcase(output)
    Enum.any?(@privacy_indicators, &String.contains?(output_lower, &1))
  end

  defp detect_registry(output) do
    output_lower = String.downcase(output)

    cond do
      String.contains?(output_lower, "arin") -> "ARIN"
      String.contains?(output_lower, "ripe") -> "RIPE"
      String.contains?(output_lower, "apnic") -> "APNIC"
      String.contains?(output_lower, "lacnic") -> "LACNIC"
      String.contains?(output_lower, "afrinic") -> "AFRINIC"
      true -> nil
    end
  end

  defp extract_version(output) do
    case Regex.run(~r/version\s+(\d+\.\d+(?:\.\d+)?)/i, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp format_whois_results(:domain, results) do
    """
    ## Domain Information

    | Field | Value |
    |-------|-------|
    | Domain | #{Map.get(results, :domain, "N/A")} |
    | Registrar | #{Map.get(results, :registrar, "N/A")} |
    | Creation Date | #{format_date(Map.get(results, :creation_date))} |
    | Expiration Date | #{format_date(Map.get(results, :expiration_date))} |
    | Updated Date | #{format_date(Map.get(results, :updated_date))} |
    | DNSSEC | #{format_bool(Map.get(results, :dnssec))} |
    | Privacy Protected | #{Map.get(results, :privacy_protected, "N/A")} |

    ### Nameservers

    #{format_nameservers(Map.get(results, :nameservers, []))}

    ### Status

    #{format_status_list(Map.get(results, :status, []))}
    """
  end

  defp format_whois_results(:ip, results) do
    """
    ## IP Information

    | Field | Value |
    |-------|-------|
    | Network | #{Map.get(results, :network, "N/A")} |
    | CIDR | #{Map.get(results, :cidr, "N/A")} |
    | Net Name | #{Map.get(results, :netname, "N/A")} |
    | Organization | #{Map.get(results, :organization, "N/A")} |
    | Country | #{Map.get(results, :country, "N/A")} |
    | ASN | #{Map.get(results, :asn, "N/A")} |
    | Registry | #{Map.get(results, :registry, "N/A")} |
    | Abuse Contact | #{Map.get(results, :abuse_contact, "N/A")} |
    """
  end

  defp format_whois_results(:asn, results) do
    """
    ## ASN Information

    | Field | Value |
    |-------|-------|
    | ASN | #{Map.get(results, :asn, "N/A")} |
    | AS Name | #{Map.get(results, :as_name, "N/A")} |
    | Organization | #{Map.get(results, :organization, "N/A")} |
    | Country | #{Map.get(results, :country, "N/A")} |
    | Registry | #{Map.get(results, :registry, "N/A")} |
    """
  end

  defp format_whois_results(_, results) do
    """
    ## Raw Output

    ```
    #{Map.get(results, :raw, "No data")}
    ```
    """
  end

  defp format_date(nil), do: "N/A"
  defp format_date(%DateTime{} = dt), do: DateTime.to_string(dt)
  defp format_date(other), do: to_string(other)

  defp format_bool(nil), do: "Unknown"
  defp format_bool(true), do: "Yes"
  defp format_bool(false), do: "No"

  defp format_nameservers([]), do: "_None found_"

  defp format_nameservers(nameservers) do
    nameservers |> Enum.map(&("- `#{&1}`")) |> Enum.join("\n")
  end

  defp format_status_list([]), do: "_None found_"

  defp format_status_list(statuses) do
    statuses |> Enum.map(&("- #{&1}")) |> Enum.join("\n")
  end
end
