defmodule PrismaticVisitorIntelligence.Enrichment.DomainIntelligence do
  @moduledoc """
  Domain intelligence - WHOIS, DNS records, technology detection.
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :visitor_enrichment_cache
  @cache_ttl :timer.hours(24)

  defstruct [:metrics]

  @type domain_data :: %{
          domain: String.t(),
          registrar: String.t() | nil,
          created_date: Date.t() | nil,
          updated_date: Date.t() | nil,
          expires_date: Date.t() | nil,
          nameservers: [String.t()],
          mx_records: [String.t()],
          dns_provider: String.t() | nil,
          email_provider: String.t() | nil,
          has_ssl: boolean()
        }

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec lookup(String.t()) :: {:ok, domain_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    # For IP addresses, we don't have domain data directly
    # This would be called after ReverseDNS provides a domain
    {:ok, %{
      domain: nil,
      registrar: nil,
      created_date: nil,
      updated_date: nil,
      expires_date: nil,
      nameservers: [],
      mx_records: [],
      dns_provider: nil,
      email_provider: nil,
      has_ssl: false
    }}
  end

  @spec lookup_domain(String.t()) :: {:ok, domain_data()} | {:error, term()}
  def lookup_domain(domain) when is_binary(domain) do
    cache_key = "domain:#{domain}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:lookup_domain, domain}, 10_000)
    end
  end

  def lookup_domain(_), do: {:error, :invalid_domain}

  @impl true
  def init(_opts) do
    Logger.info("[DomainIntelligence] Starting...")

    state = %__MODULE__{
      metrics: %{total_lookups: 0, successful: 0, failed: 0}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup_domain, domain}, _from, state) do
    result = perform_domain_lookup(domain)

    case result do
      {:ok, data} ->
        cache_key = "domain:#{domain}"
        Cache.put(@cache_table, cache_key, data, ttl: @cache_ttl)

        new_metrics = %{state.metrics |
          total_lookups: state.metrics.total_lookups + 1,
          successful: state.metrics.successful + 1
        }

        {:reply, {:ok, data}, %{state | metrics: new_metrics}}

      error ->
        new_metrics = %{state.metrics |
          total_lookups: state.metrics.total_lookups + 1,
          failed: state.metrics.failed + 1
        }

        {:reply, error, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  defp perform_domain_lookup(domain) do
    # Perform DNS lookups
    nameservers = lookup_ns_records(domain)
    mx_records = lookup_mx_records(domain)

    data = %{
      domain: domain,
      registrar: nil,
      created_date: nil,
      updated_date: nil,
      expires_date: nil,
      nameservers: nameservers,
      mx_records: mx_records,
      dns_provider: detect_dns_provider(nameservers),
      email_provider: detect_email_provider(mx_records),
      has_ssl: check_ssl(domain)
    }

    {:ok, data}
  rescue
    error ->
      Logger.warning("[DomainIntelligence] Lookup failed: #{inspect(error)}")
      {:error, :lookup_failed}
  end

  defp lookup_ns_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      records when is_list(records) ->
        Enum.map(records, &List.to_string/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp lookup_mx_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
      records when is_list(records) ->
        records
        |> Enum.map(fn {priority, host} -> "#{priority} #{List.to_string(host)}" end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  defp detect_dns_provider(nameservers) do
    ns_string = Enum.join(nameservers, " ") |> String.downcase()

    cond do
      String.contains?(ns_string, "cloudflare") -> "Cloudflare"
      String.contains?(ns_string, "awsdns") -> "AWS Route53"
      String.contains?(ns_string, "google") -> "Google Cloud DNS"
      String.contains?(ns_string, "azure") -> "Azure DNS"
      String.contains?(ns_string, "ns1.") or String.contains?(ns_string, "ns2.") -> "Self-hosted"
      true -> nil
    end
  end

  defp detect_email_provider(mx_records) do
    mx_string = Enum.join(mx_records, " ") |> String.downcase()

    cond do
      String.contains?(mx_string, "google") or String.contains?(mx_string, "gmail") -> "Google Workspace"
      String.contains?(mx_string, "outlook") or String.contains?(mx_string, "microsoft") -> "Microsoft 365"
      String.contains?(mx_string, "zoho") -> "Zoho Mail"
      String.contains?(mx_string, "protonmail") -> "ProtonMail"
      String.contains?(mx_string, "mailgun") -> "Mailgun"
      String.contains?(mx_string, "sendgrid") -> "SendGrid"
      true -> nil
    end
  end

  defp check_ssl(domain) do
    # Simple SSL check - in production would verify certificate
    case :ssl.connect(String.to_charlist(domain), 443, [], 3_000) do
      {:ok, socket} ->
        :ssl.close(socket)
        true

      _ ->
        false
    end
  rescue
    _ -> false
  end
end
