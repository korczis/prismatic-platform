defmodule PrismaticOsintSources.Test.Fixtures.TestData do
  @moduledoc """
  Test data fixtures for OSINT adapter testing.

  Provides realistic but safe test data for all adapter categories.

  ## Usage

      # Get Czech test data
      TestData.czech_company()

      # Get UK test data
      TestData.uk_company()

      # Get email test data
      TestData.email()

      # Get IP address test data
      TestData.ip_address(:public)
  """

  # Czech Test Data
  @czech_companies [
    %{
      name: "Navigara AI s.r.o.",
      ico: "21893641",
      dic: "CZ21893641",
      address: "Koliště 1912/13, Brno, 602 00"
    },
    %{
      name: "Seznam.cz, a.s.",
      ico: "26168685",
      dic: "CZ26168685",
      address: "Radlická 3294/10, Praha 5"
    },
    %{
      name: "Avast Software s.r.o.",
      ico: "25085514",
      dic: "CZ25085514",
      address: "Pikrtova 1737/1a, Praha 4"
    }
  ]

  # UK Test Data
  @uk_companies [
    %{
      name: "BBC Studios Distribution Limited",
      company_number: "01420028",
      address: "1 Television Centre, London"
    },
    %{
      name: "Tesco PLC",
      company_number: "00445790",
      address: "Tesco House, Shire Park, Welwyn Garden City"
    }
  ]

  # US Test Data
  @us_companies [
    %{
      name: "Apple Inc.",
      cik: "0000320193",
      ticker: "AAPL",
      address: "One Apple Park Way, Cupertino, CA"
    },
    %{
      name: "Microsoft Corporation",
      cik: "0000789019",
      ticker: "MSFT",
      address: "One Microsoft Way, Redmond, WA"
    }
  ]

  # Email Test Data
  @test_emails [
    "test@example.com",
    "user@test.org",
    "admin@demo.net"
  ]

  # IP Address Test Data
  @public_ips [
    "8.8.8.8",
    "1.1.1.1",
    "208.67.222.222"
  ]

  @private_ips [
    "192.168.1.1",
    "10.0.0.1",
    "172.16.0.1"
  ]

  # Domain Test Data
  @test_domains [
    "example.com",
    "test.org",
    "demo.net"
  ]

  # Person Names (fictional for testing)
  @test_persons [
    %{name: "Jan Novak", country: "CZ"},
    %{name: "John Smith", country: "UK"},
    %{name: "Jane Doe", country: "US"}
  ]

  # Public API Functions

  @doc """
  Get a Czech company for testing.
  """
  def czech_company(index \\ 0) do
    Enum.at(@czech_companies, rem(index, length(@czech_companies)))
  end

  @doc """
  Get all Czech test companies.
  """
  def czech_companies, do: @czech_companies

  @doc """
  Get a UK company for testing.
  """
  def uk_company(index \\ 0) do
    Enum.at(@uk_companies, rem(index, length(@uk_companies)))
  end

  @doc """
  Get all UK test companies.
  """
  def uk_companies, do: @uk_companies

  @doc """
  Get a US company for testing.
  """
  def us_company(index \\ 0) do
    Enum.at(@us_companies, rem(index, length(@us_companies)))
  end

  @doc """
  Get all US test companies.
  """
  def us_companies, do: @us_companies

  @doc """
  Get a test email address.
  """
  def email(index \\ 0) do
    Enum.at(@test_emails, rem(index, length(@test_emails)))
  end

  @doc """
  Get all test emails.
  """
  def emails, do: @test_emails

  @doc """
  Get a test IP address.
  """
  def ip_address(type \\ :public, index \\ 0)
  def ip_address(:public, index), do: Enum.at(@public_ips, rem(index, length(@public_ips)))
  def ip_address(:private, index), do: Enum.at(@private_ips, rem(index, length(@private_ips)))

  @doc """
  Get all public test IPs.
  """
  def public_ips, do: @public_ips

  @doc """
  Get a test domain.
  """
  def domain(index \\ 0) do
    Enum.at(@test_domains, rem(index, length(@test_domains)))
  end

  @doc """
  Get all test domains.
  """
  def domains, do: @test_domains

  @doc """
  Get a test person.
  """
  def person(index \\ 0) do
    Enum.at(@test_persons, rem(index, length(@test_persons)))
  end

  @doc """
  Get a random Czech ICO.
  """
  def random_ico do
    Enum.random(@czech_companies).ico
  end

  @doc """
  Generate mock ARES API response.
  """
  def mock_ares_response(ico) do
    %{
      "ico" => ico,
      "obchodniJmeno" => "Test Company s.r.o.",
      "sidlo" => %{
        "nazevObce" => "Praha",
        "psc" => "110 00"
      },
      "pravniForma" => %{
        "kod" => "112",
        "nazev" => "Spolecnost s rucenim omezenym"
      },
      "datumVzniku" => "2020-01-15",
      "platceDph" => true
    }
  end

  @doc """
  Generate mock HIBP API response.
  """
  def mock_hibp_response(_email) do
    [
      %{
        "Name" => "TestBreach",
        "Title" => "Test Breach",
        "Domain" => "test.com",
        "BreachDate" => "2020-01-01",
        "AddedDate" => "2020-01-15T00:00:00Z",
        "ModifiedDate" => "2020-01-15T00:00:00Z",
        "PwnCount" => 100_000,
        "Description" => "Test breach description",
        "DataClasses" => ["Email addresses", "Passwords"],
        "IsVerified" => true,
        "IsFabricated" => false,
        "IsSensitive" => false,
        "IsRetired" => false,
        "IsSpamList" => false,
        "LogoPath" => "https://example.com/logo.png"
      }
    ]
  end

  @doc """
  Generate mock Shodan API response.
  """
  def mock_shodan_response(ip) do
    %{
      "ip_str" => ip,
      "ports" => [80, 443, 22],
      "hostnames" => ["test.example.com"],
      "org" => "Test Organization",
      "asn" => "AS12345",
      "isp" => "Test ISP",
      "country_code" => "US",
      "city" => "Test City",
      "data" => [
        %{
          "port" => 80,
          "transport" => "tcp",
          "product" => "nginx",
          "version" => "1.19.0"
        }
      ]
    }
  end

  @doc """
  Generate mock VirusTotal API response.
  """
  def mock_virustotal_response(resource) do
    %{
      "data" => %{
        "id" => resource,
        "type" => "ip_address",
        "attributes" => %{
          "last_analysis_stats" => %{
            "harmless" => 70,
            "malicious" => 0,
            "suspicious" => 2,
            "undetected" => 18
          },
          "last_analysis_date" => 1_704_067_200,
          "reputation" => 0
        }
      }
    }
  end

  @doc """
  Generate mock UK Companies House response.
  """
  def mock_companies_house_response(company_number) do
    %{
      "company_number" => company_number,
      "company_name" => "TEST COMPANY LIMITED",
      "company_status" => "active",
      "type" => "ltd",
      "date_of_creation" => "2015-01-15",
      "registered_office_address" => %{
        "address_line_1" => "123 Test Street",
        "locality" => "London",
        "postal_code" => "EC1A 1AA"
      },
      "sic_codes" => ["62012"]
    }
  end

  @doc """
  Generate mock SEC EDGAR response.
  """
  def mock_sec_edgar_response(cik) do
    %{
      "cik" => cik,
      "entityType" => "operating",
      "name" => "Test Corporation",
      "tickers" => ["TEST"],
      "exchanges" => ["NASDAQ"],
      "filings" => %{
        "recent" => %{
          "accessionNumber" => ["0001234567-21-000001"],
          "form" => ["10-K"],
          "filingDate" => ["2021-02-28"]
        }
      }
    }
  end
end
