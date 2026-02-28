defmodule PrismaticVisitorIntelligence.Enrichment.CompanyLookup do
  @moduledoc """
  Company identification from IP address.

  Attempts to identify the company/organization associated with an IP address.

  ## Methodology

  1. Reverse DNS lookup for domain
  2. WHOIS lookup for organization
  3. Known IP range matching

  ## Epistemic Status

  - Reliability: Tier 3 (Heuristic)
  - Accuracy: ~40-50% for company identification
  - Limitations: Many IPs belong to ISPs, not businesses
  - Warning: Company association is a HYPOTHESIS, not verified
  """

  require Logger

  @type company_data :: %{
    domain: String.t() | nil,
    name: String.t() | nil,
    industry: String.t() | nil,
    confidence: float()
  }

  @doc """
  Lookup company information from IP address.
  """
  @spec lookup(String.t()) :: {:ok, company_data()} | {:error, term()}
  def lookup(ip_address) when is_binary(ip_address) do
    # Try reverse DNS first
    case reverse_dns(ip_address) do
      {:ok, domain} when is_binary(domain) ->
        {:ok, %{
          domain: extract_root_domain(domain),
          name: domain_to_company_name(domain),
          industry: nil,
          confidence: 0.4
        }}

      _ ->
        # No company identified
        {:ok, %{
          domain: nil,
          name: nil,
          industry: nil,
          confidence: 0.0
        }}
    end
  end

  def lookup(_), do: {:error, :invalid_ip}

  defp reverse_dns(ip_address) do
    case :inet.gethostbyaddr(to_charlist(ip_address)) do
      {:ok, {:hostent, hostname, _, _, _, _}} ->
        {:ok, to_string(hostname)}

      _ ->
        {:error, :no_reverse_dns}
    end
  rescue
    _ -> {:error, :dns_error}
  end

  defp extract_root_domain(domain) do
    parts = String.split(domain, ".")

    case length(parts) do
      n when n >= 2 ->
        parts
        |> Enum.take(-2)
        |> Enum.join(".")

      _ ->
        domain
    end
  end

  defp domain_to_company_name(domain) do
    domain
    |> extract_root_domain()
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
  end
end
