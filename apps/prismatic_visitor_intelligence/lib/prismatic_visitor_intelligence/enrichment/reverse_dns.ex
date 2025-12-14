defmodule PrismaticVisitorIntelligence.Enrichment.ReverseDNS do
  @moduledoc """
  Reverse DNS lookup for IP addresses.

  Performs PTR record lookups to identify hostnames associated with IP addresses.
  This is often the first step in company identification.

  ## Use Cases

  - Identify corporate networks (e.g., "mail.acme.com" → Acme Corp)
  - Detect ISP/hosting providers
  - Identify cloud infrastructure (AWS, GCP, Azure)
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @cache_table :visitor_enrichment_cache
  @cache_ttl :timer.hours(24)
  @lookup_timeout 5_000

  defstruct [:metrics]

  @type rdns_data :: %{
          ip: String.t(),
          hostname: String.t() | nil,
          is_corporate: boolean(),
          is_cloud: boolean(),
          is_isp: boolean(),
          cloud_provider: String.t() | nil,
          domain: String.t() | nil
        }

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform reverse DNS lookup.

  ## Examples

      {:ok, data} = ReverseDNS.lookup("203.0.113.42")
      data.hostname
      # => "mail.acme.com"

  """
  @spec lookup(String.t()) :: {:ok, rdns_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    cache_key = "rdns:#{ip_address}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, cached} ->
        {:ok, cached}

      {:error, :not_found} ->
        GenServer.call(__MODULE__, {:lookup, ip_address}, @lookup_timeout + 1_000)
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("[ReverseDNS] Starting...")

    state = %__MODULE__{
      metrics: %{
        total_lookups: 0,
        successful: 0,
        failed: 0
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:lookup, ip_address}, _from, state) do
    result = perform_lookup(ip_address)
    new_state = update_metrics(state, result)

    case result do
      {:ok, data} ->
        cache_key = "rdns:#{ip_address}"
        Cache.put(@cache_table, cache_key, data, ttl: @cache_ttl)
        {:reply, {:ok, data}, new_state}

      error ->
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  # Private functions

  defp perform_lookup(ip_address) do
    # Parse IP address
    case :inet.parse_address(String.to_charlist(ip_address)) do
      {:ok, ip_tuple} ->
        # Perform reverse DNS lookup
        case :inet.gethostbyaddr(ip_tuple) do
          {:ok, {:hostent, hostname, _, _, _, _}} ->
            hostname_string = List.to_string(hostname)

            data = %{
              ip: ip_address,
              hostname: hostname_string,
              is_corporate: is_corporate_hostname?(hostname_string),
              is_cloud: is_cloud_hostname?(hostname_string),
              is_isp: is_isp_hostname?(hostname_string),
              cloud_provider: detect_cloud_provider(hostname_string),
              domain: extract_domain(hostname_string)
            }

            {:ok, data}

          {:error, :nxdomain} ->
            # No PTR record - common for many IPs
            {:ok, %{
              ip: ip_address,
              hostname: nil,
              is_corporate: false,
              is_cloud: false,
              is_isp: false,
              cloud_provider: nil,
              domain: nil
            }}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, {:invalid_ip, reason}}
    end
  rescue
    error ->
      Logger.warning("[ReverseDNS] Lookup failed: #{inspect(error)}")
      {:error, :lookup_failed}
  end

  defp is_corporate_hostname?(hostname) do
    # Corporate hostnames typically have meaningful subdomains
    # and don't contain ISP/cloud patterns
    not is_isp_hostname?(hostname) and
      not is_cloud_hostname?(hostname) and
      not String.contains?(hostname, ["dyn", "pool", "dhcp", "cable", "dsl"])
  end

  defp is_cloud_hostname?(hostname) do
    cloud_patterns = [
      "amazonaws.com",
      "compute.googleapis.com",
      "cloudfront.net",
      "azure.com",
      "digitalocean.com",
      "linode.com",
      "vultr.com",
      "hetzner.cloud",
      "ovh.net",
      "scaleway.com"
    ]

    Enum.any?(cloud_patterns, &String.contains?(hostname, &1))
  end

  defp is_isp_hostname?(hostname) do
    isp_patterns = [
      "comcast",
      "verizon",
      "att.net",
      "spectrum",
      "cox.net",
      "charter",
      "cable",
      "dsl",
      "pool",
      "dynamic",
      "dhcp",
      "residential"
    ]

    Enum.any?(isp_patterns, &String.contains?(String.downcase(hostname), &1))
  end

  defp detect_cloud_provider(hostname) do
    cond do
      String.contains?(hostname, "amazonaws.com") -> "AWS"
      String.contains?(hostname, "compute.googleapis.com") -> "GCP"
      String.contains?(hostname, "azure.com") -> "Azure"
      String.contains?(hostname, "digitalocean.com") -> "DigitalOcean"
      String.contains?(hostname, "linode.com") -> "Linode"
      String.contains?(hostname, "vultr.com") -> "Vultr"
      String.contains?(hostname, "cloudfront.net") -> "AWS CloudFront"
      true -> nil
    end
  end

  defp extract_domain(hostname) do
    parts = String.split(hostname, ".")

    if length(parts) >= 2 do
      parts
      |> Enum.take(-2)
      |> Enum.join(".")
    else
      nil
    end
  end

  defp update_metrics(state, {:ok, _}) do
    new_metrics = %{state.metrics |
      total_lookups: state.metrics.total_lookups + 1,
      successful: state.metrics.successful + 1
    }

    %{state | metrics: new_metrics}
  end

  defp update_metrics(state, {:error, _}) do
    new_metrics = %{state.metrics |
      total_lookups: state.metrics.total_lookups + 1,
      failed: state.metrics.failed + 1
    }

    %{state | metrics: new_metrics}
  end
end
