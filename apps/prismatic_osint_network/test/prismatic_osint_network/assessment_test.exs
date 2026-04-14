defmodule PrismaticOsintNetwork.AssessmentTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintNetwork.Assessment

  describe "calculate_domain_risk/3" do
    test "calculates risk for healthy domain" do
      dns_info = %{
        dnssec_enabled: true,
        zone_transfer_vulnerable: false,
        subdomains: ["www", "mail"]
      }

      cert_info = [
        %{
          is_expired: false,
          days_until_expiry: 60
        }
      ]

      external_data = %{}

      risk = Assessment.calculate_domain_risk(dns_info, cert_info, external_data)

      assert is_float(risk)
      assert risk >= 0.0 and risk <= 1.0
      assert risk < 0.3
    end

    test "calculates high risk for vulnerable domain" do
      dns_info = %{
        dnssec_enabled: false,
        zone_transfer_vulnerable: true,
        subdomains: Enum.map(1..150, &"subdomain#{&1}")
      }

      cert_info = [
        %{
          is_expired: true,
          days_until_expiry: -10
        }
      ]

      external_data = %{}

      risk = Assessment.calculate_domain_risk(dns_info, cert_info, external_data)

      assert risk > 0.5
    end

    test "handles missing certificate" do
      dns_info = %{dnssec_enabled: true, zone_transfer_vulnerable: false, subdomains: []}
      cert_info = []
      external_data = %{}

      risk = Assessment.calculate_domain_risk(dns_info, cert_info, external_data)

      assert risk >= 0.3
    end
  end

  describe "calculate_ip_risk/2" do
    test "calculates risk for clean IP" do
      ip_info = %{
        reputation: %{
          score: 0.95,
          blacklists: [],
          threat_categories: []
        },
        is_proxy: false,
        is_tor: false
      }

      external_data = %{}

      risk = Assessment.calculate_ip_risk(ip_info, external_data)

      assert is_float(risk)
      assert risk >= 0.0 and risk <= 1.0
      assert risk < 0.2
    end

    test "calculates high risk for blacklisted IP" do
      ip_info = %{
        reputation: %{
          score: 0.2,
          blacklists: ["Spamhaus", "SORBS", "SpamCop"],
          threat_categories: ["spam", "malware"]
        },
        is_proxy: true,
        is_tor: true
      }

      external_data = %{
        vulnerabilities: [%{cve: "CVE-2024-1234"}]
      }

      risk = Assessment.calculate_ip_risk(ip_info, external_data)

      assert risk > 0.7
    end
  end

  describe "comprehensive_risk/3" do
    test "calculates comprehensive risk assessment" do
      domain_analysis = %{risk_score: 0.35}

      ip_analyses = [
        %{risk_score: 0.40},
        %{risk_score: 0.50}
      ]

      graph = %{
        statistics: %{
          average_degree: 3.5,
          density: 0.4
        }
      }

      assessment = Assessment.comprehensive_risk(domain_analysis, ip_analyses, graph)

      assert is_map(assessment)
      assert Map.has_key?(assessment, :overall_score)
      assert Map.has_key?(assessment, :level)
      assert Map.has_key?(assessment, :factors)
      assert Map.has_key?(assessment, :breakdown)

      assert is_float(assessment.overall_score)
      assert assessment.level in [:minimal, :low, :medium, :high, :critical]
      assert is_list(assessment.factors)
      assert length(assessment.factors) == 3
    end
  end

  describe "generate_recommendations/2" do
    test "generates recommendations for domain with issues" do
      domain_analysis = %{
        dns: %{
          dnssec_enabled: false,
          zone_transfer_vulnerable: true,
          subdomains: Enum.map(1..150, &"sub#{&1}")
        },
        certificates: [
          %{
            is_expired: false,
            days_until_expiry: 15
          }
        ]
      }

      ip_analyses = [
        %{
          ip: "1.2.3.4",
          reputation: %{
            blacklists: ["Spamhaus"]
          },
          ports: Enum.map(1..15, & &1)
        }
      ]

      recommendations = Assessment.generate_recommendations(domain_analysis, ip_analyses)

      assert is_list(recommendations)
      refute Enum.empty?(recommendations)

      # Should include DNSSEC recommendation
      assert Enum.any?(recommendations, &String.contains?(&1, "DNSSEC"))

      # Should include zone transfer warning
      assert Enum.any?(recommendations, &String.contains?(&1, "zone transfer"))

      # Should include certificate expiry warning
      assert Enum.any?(recommendations, &String.contains?(&1, "expires"))
    end

    test "generates recommendations for healthy domain" do
      domain_analysis = %{
        dns: %{
          dnssec_enabled: true,
          zone_transfer_vulnerable: false,
          subdomains: ["www", "mail"]
        },
        certificates: [
          %{
            is_expired: false,
            days_until_expiry: 60
          }
        ]
      }

      ip_analyses = [
        %{
          ip: "1.2.3.4",
          reputation: %{blacklists: []},
          ports: [80, 443]
        }
      ]

      recommendations = Assessment.generate_recommendations(domain_analysis, ip_analyses)

      assert is_list(recommendations)
      # Healthy domain should have fewer recommendations
    end
  end

  describe "generate_ip_recommendations/1" do
    test "generates recommendations for risky IP" do
      ip_analysis = %{
        ip: "1.2.3.4",
        reputation: %{
          blacklists: ["Spamhaus", "SORBS"],
          risk_level: :high
        },
        vulnerabilities: [
          %{cve: "CVE-2024-1234"},
          %{cve: "CVE-2024-5678"}
        ],
        is_tor: true,
        is_proxy: false
      }

      recommendations = Assessment.generate_ip_recommendations(ip_analysis)

      assert is_list(recommendations)
      refute Enum.empty?(recommendations)

      # Should include blacklist warning
      assert Enum.any?(recommendations, &String.contains?(&1, "blacklisted"))

      # Should include vulnerability warning
      assert Enum.any?(recommendations, &String.contains?(&1, "vulnerabilities"))

      # Should include TOR warning
      assert Enum.any?(recommendations, &String.contains?(&1, "TOR"))
    end
  end

  describe "extract_ip_risk_factors/1" do
    test "extracts risk factors from IP analysis" do
      ip_analysis = %{
        reputation: %{
          score: 0.4,
          risk_level: :medium,
          blacklists: ["Spamhaus"]
        },
        geolocation: %{
          country_code: "CN"
        }
      }

      factors = Assessment.extract_ip_risk_factors(ip_analysis)

      assert is_list(factors)
      refute Enum.empty?(factors)

      Enum.each(factors, fn factor ->
        assert Map.has_key?(factor, :category)
        assert Map.has_key?(factor, :score)
        assert Map.has_key?(factor, :description)
        assert Map.has_key?(factor, :severity)

        assert is_atom(factor.category)
        assert is_float(factor.score)
        assert is_binary(factor.description)
        assert factor.severity in [:low, :medium, :high, :critical]
      end)
    end
  end
end
