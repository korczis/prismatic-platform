defmodule HawkeyeTest.Generators.IPSimulator do
  @moduledoc """
  Generates realistic IP addresses and mocks IP enrichment API responses.

  Simulates different IP types:
  - **Corporate office** - Company's real IP ranges from ASN data
  - **Home office** - Residential ISP in same city as company
  - **Mobile** - Mobile carrier IP
  - **VPN** - VPN exit node (should reduce confidence)
  - **Datacenter** - Cloud/hosting IP (suspicious)

  Also provides mock responses for IPInfo, MaxMind, and other IP enrichment APIs.

  ## Usage

      # Generate corporate IP for Avast
      ip = IPSimulator.generate_ip(company, location_type: :corporate_office)
      # => "185.225.18.45"

      # Mock IP enrichment response
      enrichment = IPSimulator.mock_enrichment(ip, company)
      # => %{ip: "185.225.18.45", city: "Prague", company: %{name: "Avast"}, ...}
  """

  alias HawkeyeTest.Types.IPRange

  @doc """
  Generate IP address for specific location type.

  ## Options

  - `:location_type` - :corporate_office | :home_office | :mobile | :vpn | :datacenter
  """
  def generate_ip(company, opts \\ []) do
    location_type = Keyword.get(opts, :location_type, :corporate_office)

    case location_type do
      :corporate_office ->
        generate_corporate_ip(company)

      :home_office ->
        generate_residential_ip(company)

      :mobile ->
        generate_mobile_ip(company)

      :vpn ->
        generate_vpn_ip()

      :datacenter ->
        generate_datacenter_ip()
    end
  end

  @doc """
  Mock IP enrichment response (IPInfo/MaxMind style).

  Returns comprehensive IP data including:
  - Geolocation (city, country, coordinates)
  - Network info (ASN, ISP, hostname)
  - Company data (if corporate IP)
  - Privacy detection (VPN, proxy, Tor)
  """
  def mock_enrichment(ip_address, company, opts \\ []) do
    location_type = Keyword.get(opts, :location_type, :corporate_office)

    %{
      # IP Info
      ip: ip_address,
      hostname: hostname_for_ip(ip_address, company, location_type),

      # Geolocation
      city: company.city,
      region: region_for_city(company.city, company.country_code),
      country: company.country_code,
      loc: "#{company.latitude},#{company.longitude}",
      postal: postal_code_for_city(company.city),
      timezone: company.timezone,

      # Network Info
      asn: asn_for_location_type(company, location_type),
      org: org_for_location_type(company, location_type),

      # Company Data (IPInfo Company API)
      company: company_data_for_location_type(company, location_type),

      # Privacy Detection
      privacy: privacy_data_for_location_type(location_type),

      # Carrier Info (for mobile)
      carrier: carrier_for_location_type(company.country_code, location_type),

      # Abuse Contact
      abuse: abuse_contact_for_ip(ip_address)
    }
  end

  # ============================================================================
  # IP GENERATION - Location Type Specific
  # ============================================================================

  defp generate_corporate_ip(company) do
    # Get company's real IP ranges from region provider
    ip_ranges = company_ip_ranges(company)

    if Enum.empty?(ip_ranges) do
      # Fallback to generated IP in Czech IP space
      generate_czech_corporate_ip()
    else
      # Pick random IP from company's ranges
      range = Enum.random(ip_ranges)
      random_ip_from_cidr(range.cidr)
    end
  end

  defp generate_residential_ip(company) do
    # Get residential ISP for company's country
    case company.country_code do
      "CZ" ->
        # O2 Czech Republic, T-Mobile CZ, etc.
        Enum.random([
          "#{78 + :rand.uniform(10)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}",
          "#{89 + :rand.uniform(5)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
        ])

      "SK" ->
        "#{80 + :rand.uniform(10)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"

      _ ->
        "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
    end
  end

  defp generate_mobile_ip(company) do
    case company.country_code do
      "CZ" ->
        # T-Mobile CZ, Vodafone CZ
        "#{188 + :rand.uniform(5)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"

      "SK" ->
        "#{195 + :rand.uniform(5)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"

      _ ->
        "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
    end
  end

  defp generate_vpn_ip do
    # Common VPN providers (CloudFlare, NordVPN, ExpressVPN ranges)
    Enum.random([
      "104.28.#{:rand.uniform(255)}.#{:rand.uniform(255)}",
      # CloudFlare
      "185.156.#{:rand.uniform(255)}.#{:rand.uniform(255)}",
      # NordVPN
      "169.150.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
      # ExpressVPN
    ])
  end

  defp generate_datacenter_ip do
    # AWS, Google Cloud, DigitalOcean ranges
    Enum.random([
      "3.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}",
      # AWS
      "34.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}",
      # GCP
      "104.248.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
      # DigitalOcean
    ])
  end

  # ============================================================================
  # MOCK ENRICHMENT DATA
  # ============================================================================

  defp hostname_for_ip(_ip, company, :corporate_office) do
    # e.g., "corp-gateway-12.avast.com"
    domain = company.domain
    "corp-gateway-#{:rand.uniform(99)}.#{domain}"
  end

  defp hostname_for_ip(_ip, _company, :home_office) do
    # ISP hostname
    "ppp-#{:rand.uniform(9)}-#{:rand.uniform(255)}-#{:rand.uniform(255)}-#{:rand.uniform(255)}.o2.cz"
  end

  defp hostname_for_ip(_ip, _company, :mobile) do
    nil
    # Mobile IPs usually don't have reverse DNS
  end

  defp hostname_for_ip(_ip, _company, :vpn) do
    "vpn-exit-#{:rand.uniform(999)}.nordvpn.com"
  end

  defp hostname_for_ip(_ip, _company, :datacenter) do
    "ec2-#{:rand.uniform(255)}-#{:rand.uniform(255)}-#{:rand.uniform(255)}-#{:rand.uniform(255)}.compute-1.amazonaws.com"
  end

  defp asn_for_location_type(company, :corporate_office) do
    # Real ASN for company (simplified)
    case company.name do
      "Avast Software" -> %{asn: "AS43541", name: "Avast Software s.r.o."}
      "Productboard" -> %{asn: "AS29134", name: "Productboard, Inc."}
      _ -> %{asn: "AS#{:rand.uniform(60000)}", name: company.name}
    end
  end

  defp asn_for_location_type(_company, :home_office) do
    %{asn: "AS5610", name: "O2 Czech Republic, a.s."}
  end

  defp asn_for_location_type(_company, :mobile) do
    %{asn: "AS13092", name: "T-Mobile Czech Republic a.s."}
  end

  defp asn_for_location_type(_company, :vpn) do
    %{asn: "AS13335", name: "Cloudflare, Inc."}
  end

  defp asn_for_location_type(_company, :datacenter) do
    %{asn: "AS16509", name: "Amazon.com, Inc."}
  end

  defp org_for_location_type(company, :corporate_office) do
    "AS#{asn_for_location_type(company, :corporate_office).asn} #{company.name}"
  end

  defp org_for_location_type(_company, location_type) do
    asn = asn_for_location_type(nil, location_type)
    "AS#{asn.asn} #{asn.name}"
  end

  defp company_data_for_location_type(company, :corporate_office) do
    %{
      name: company.name,
      domain: company.domain,
      type: "business",
      country: company.country_code
    }
  end

  defp company_data_for_location_type(_company, _location_type) do
    nil
    # No company data for non-corporate IPs
  end

  defp privacy_data_for_location_type(:vpn) do
    %{
      vpn: true,
      proxy: false,
      tor: false,
      relay: false,
      hosting: false
    }
  end

  defp privacy_data_for_location_type(:datacenter) do
    %{
      vpn: false,
      proxy: false,
      tor: false,
      relay: false,
      hosting: true
    }
  end

  defp privacy_data_for_location_type(_) do
    %{
      vpn: false,
      proxy: false,
      tor: false,
      relay: false,
      hosting: false
    }
  end

  defp carrier_for_location_type("CZ", :mobile) do
    %{
      name: "T-Mobile Czech Republic",
      mcc: "230",
      # Czech Republic
      mnc: "01"
      # T-Mobile
    }
  end

  defp carrier_for_location_type("SK", :mobile) do
    %{
      name: "Orange Slovensko",
      mcc: "231",
      # Slovakia
      mnc: "01"
      # Orange
    }
  end

  defp carrier_for_location_type(_, _), do: nil

  defp abuse_contact_for_ip(ip) do
    %{
      address: "abuse@example.com",
      country: "CZ",
      email: "abuse@example.com",
      name: "Abuse Contact",
      network: "#{ip}/24",
      phone: "+420123456789"
    }
  end

  # ============================================================================
  # HELPERS
  # ============================================================================

  defp company_ip_ranges(company) do
    # This would call the region provider's get_ip_ranges/1
    # For now, mock it based on company name
    case company.name do
      "Avast Software" ->
        [
          %IPRange{cidr: "185.225.16.0/22", asn: "AS43541", org: "Avast Software"},
          %IPRange{cidr: "217.75.64.0/20", asn: "AS43541", org: "Avast Software"}
        ]

      "Productboard" ->
        [%IPRange{cidr: "46.234.96.0/21", asn: "AS29134", org: "Productboard"}]

      _ ->
        []
    end
  end

  defp random_ip_from_cidr(cidr) do
    # Parse CIDR (e.g., "185.225.16.0/22")
    [base_ip, _prefix] = String.split(cidr, "/")
    [a, b, c, _d] = String.split(base_ip, ".") |> Enum.map(&String.to_integer/1)

    # Generate random IP in same /24 block
    "#{a}.#{b}.#{c}.#{:rand.uniform(254)}"
  end

  defp generate_czech_corporate_ip do
    # Generic Czech corporate IP space
    "#{185 + :rand.uniform(10)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  defp region_for_city("Prague", "CZ"), do: "Prague"
  defp region_for_city("Brno", "CZ"), do: "South Moravian"
  defp region_for_city("Bratislava", "SK"), do: "Bratislava"
  defp region_for_city(city, _), do: city

  defp postal_code_for_city("Prague"), do: "110 00"
  defp postal_code_for_city("Brno"), do: "602 00"
  defp postal_code_for_city("Bratislava"), do: "811 01"
  defp postal_code_for_city(_), do: nil
end
