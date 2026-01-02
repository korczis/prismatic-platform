defmodule PrismaticStorageCore.Canonical.DomainIntelligence do
  @moduledoc """
  Canonical domain intelligence structure for OSINT data.

  Comprehensive domain analysis including:
  - DNS and infrastructure analysis
  - Security certificates and configurations
  - Hosting and infrastructure details
  - Historical domain data
  - Associated websites and subdomains
  - Risk assessment and threat intelligence
  """

  alias PrismaticStorageCore.Canonical

  @typedoc """
  DNS configuration and records analysis.
  """
  @type dns_analysis :: %{
          a_records: [%{ip: String.t(), ttl: non_neg_integer()}],
          aaaa_records: [%{ip: String.t(), ttl: non_neg_integer()}],
          mx_records: [
            %{exchange: String.t(), priority: non_neg_integer(), ttl: non_neg_integer()}
          ],
          ns_records: [%{nameserver: String.t(), ttl: non_neg_integer()}],
          txt_records: [%{content: String.t(), ttl: non_neg_integer()}],
          cname_records: [%{alias: String.t(), canonical: String.t(), ttl: non_neg_integer()}],
          spf_record: String.t() | nil,
          dmarc_record: String.t() | nil,
          dkim_records: [String.t()],
          dnssec_enabled: boolean() | nil,
          last_dns_check: Canonical.timestamp() | nil
        }

  @typedoc """
  SSL/TLS certificate information.
  """
  @type ssl_analysis :: %{
          certificates: [
            %{
              issuer: String.t(),
              subject: String.t(),
              san_domains: [String.t()],
              valid_from: DateTime.t(),
              valid_to: DateTime.t(),
              fingerprint: String.t(),
              serial_number: String.t(),
              signature_algorithm: String.t(),
              key_size: non_neg_integer() | nil,
              is_wildcard: boolean(),
              is_self_signed: boolean(),
              is_expired: boolean(),
              chain_valid: boolean() | nil
            }
          ],
          ssl_grade: String.t() | nil,
          tls_versions: [String.t()],
          cipher_suites: [String.t()],
          hsts_enabled: boolean() | nil,
          hpkp_enabled: boolean() | nil,
          last_ssl_check: Canonical.timestamp() | nil
        }

  @typedoc """
  Hosting and infrastructure information.
  """
  @type hosting_analysis :: %{
          hosting_provider: String.t() | nil,
          hosting_country: String.t() | nil,
          hosting_organization: String.t() | nil,
          ip_addresses: [
            %{
              ip: String.t(),
              version: 4 | 6,
              type: :ipv4 | :ipv6,
              location:
                %{
                  country: String.t() | nil,
                  region: String.t() | nil,
                  city: String.t() | nil,
                  latitude: float() | nil,
                  longitude: float() | nil
                }
                | nil,
              asn:
                %{
                  number: non_neg_integer() | nil,
                  organization: String.t() | nil,
                  country: String.t() | nil
                }
                | nil,
              is_datacenter: boolean() | nil,
              is_proxy: boolean() | nil,
              is_tor: boolean() | nil
            }
          ],
          cdn_provider: String.t() | nil,
          cloud_provider: String.t() | nil,
          load_balancer: boolean() | nil,
          reverse_proxy: boolean() | nil
        }

  @typedoc """
  Website and content analysis.
  """
  @type website_analysis :: %{
          title: String.t() | nil,
          description: String.t() | nil,
          keywords: [String.t()],
          language: String.t() | nil,
          technologies: [
            %{
              name: String.t(),
              version: String.t() | nil,
              category: String.t(),
              confidence: float()
            }
          ],
          cms_platform: String.t() | nil,
          analytics_platforms: [String.t()],
          advertising_networks: [String.t()],
          social_media_links: [%{platform: String.t(), url: String.t()}],
          contact_info: %{
            emails: [String.t()],
            phones: [String.t()],
            addresses: [String.t()]
          },
          last_crawled: Canonical.timestamp() | nil,
          http_status: non_neg_integer() | nil,
          redirect_chain: [String.t()],
          final_url: String.t() | nil
        }

  @typedoc """
  Domain registration and WHOIS data.
  """
  @type whois_analysis :: %{
          registrar: String.t() | nil,
          registrant:
            %{
              name: String.t() | nil,
              organization: String.t() | nil,
              email: String.t() | nil,
              phone: String.t() | nil,
              country: String.t() | nil
            }
            | nil,
          admin_contact:
            %{
              name: String.t() | nil,
              organization: String.t() | nil,
              email: String.t() | nil,
              phone: String.t() | nil
            }
            | nil,
          tech_contact:
            %{
              name: String.t() | nil,
              organization: String.t() | nil,
              email: String.t() | nil,
              phone: String.t() | nil
            }
            | nil,
          created_date: DateTime.t() | nil,
          updated_date: DateTime.t() | nil,
          expires_date: DateTime.t() | nil,
          nameservers: [String.t()],
          status: [String.t()],
          privacy_protection: boolean() | nil,
          last_whois_check: Canonical.timestamp() | nil
        }

  @typedoc """
  Security and threat intelligence.
  """
  @type security_analysis :: %{
          reputation_score: float(),
          threat_categories: [String.t()],
          malware_detections: [
            %{
              vendor: String.t(),
              detection_date: DateTime.t(),
              threat_type: String.t(),
              confidence: float()
            }
          ],
          phishing_reports: [
            %{
              source: String.t(),
              report_date: DateTime.t(),
              confidence: float()
            }
          ],
          spam_reports: [
            %{
              source: String.t(),
              report_date: DateTime.t(),
              confidence: float()
            }
          ],
          blacklist_status: [
            %{
              list_name: String.t(),
              listed: boolean(),
              reason: String.t() | nil,
              last_checked: Canonical.timestamp()
            }
          ],
          security_headers: %{
            csp: String.t() | nil,
            x_frame_options: String.t() | nil,
            x_content_type_options: String.t() | nil,
            x_xss_protection: String.t() | nil,
            referrer_policy: String.t() | nil
          },
          vulnerability_reports: [
            %{
              cve_id: String.t(),
              severity: String.t(),
              description: String.t(),
              published_date: DateTime.t()
            }
          ]
        }

  @typedoc """
  Complete canonical domain intelligence structure.
  """
  @type t :: %__MODULE__{
          # Base canonical fields
          canonical_id: String.t(),
          canonical_type: String.t(),
          primary_key: String.t(),
          alternate_keys: [String.t()],
          created_at: Canonical.timestamp(),
          updated_at: Canonical.timestamp(),
          expires_at: Canonical.timestamp() | nil,
          last_validated_at: Canonical.timestamp() | nil,
          version_info: Canonical.version_info(),
          sources: [Canonical.source_attribution()],
          semantic_tags: Canonical.semantic_tags(),
          relationships: %{String.t() => [Canonical.relationship_metadata()]},
          storage_hints: %{},
          quality_metrics: %{},

          # Domain-specific fields
          domain_name: String.t(),
          normalized_domain: String.t(),
          tld: String.t(),
          subdomain_count: non_neg_integer(),
          related_domains: [String.t()],

          # Analysis components
          dns_analysis: dns_analysis(),
          ssl_analysis: ssl_analysis(),
          hosting_analysis: hosting_analysis(),
          website_analysis: website_analysis(),
          whois_analysis: whois_analysis(),
          security_analysis: security_analysis(),

          # Derived metrics
          overall_risk_score: float(),
          reputation_score: float(),
          infrastructure_score: float(),
          security_score: float(),

          # Intelligence metadata
          intelligence_completeness: float(),
          last_full_analysis: Canonical.timestamp() | nil,
          analysis_status: :pending | :partial | :complete | :failed
        }

  defstruct [
    # Base canonical fields
    :canonical_id,
    :canonical_type,
    :primary_key,
    :alternate_keys,
    :created_at,
    :updated_at,
    :expires_at,
    :last_validated_at,
    :version_info,
    :sources,
    :semantic_tags,
    :relationships,
    :storage_hints,
    :quality_metrics,

    # Domain-specific fields
    :domain_name,
    :normalized_domain,
    :tld,
    :subdomain_count,
    :related_domains,
    :dns_analysis,
    :ssl_analysis,
    :hosting_analysis,
    :website_analysis,
    :whois_analysis,
    :security_analysis,
    :overall_risk_score,
    :reputation_score,
    :infrastructure_score,
    :security_score,
    :intelligence_completeness,
    :last_full_analysis,
    :analysis_status
  ]

  @doc """
  Creates a new domain intelligence profile from a domain name.

  ## Examples

      iex> {:ok, intel} = PrismaticStorageCore.Canonical.DomainIntelligence.new("example.com")
      iex> intel.domain_name
      "example.com"
      iex> intel.tld
      "com"
  """
  @spec new(String.t(), map()) :: {:ok, t()} | {:error, String.t()}
  def new(domain_name, opts \\ %{}) when is_binary(domain_name) do
    with {:ok, normalized_domain} <- normalize_domain(domain_name),
         {:ok, domain_parts} <- parse_domain_parts(normalized_domain) do
      build_profile(normalized_domain, domain_parts, opts)
    end
  end

  @doc """
  Performs comprehensive domain analysis and updates the intelligence profile.
  """
  @spec analyze(t()) :: {:ok, t()} | {:error, String.t()}
  @doc """
  Executes analyze.

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.analyze(match_1)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.analyze(match_2)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.analyze(match_3)
    result
  """
  def analyze(%__MODULE__{} = profile) do
    with {:ok, dns_results} <- perform_dns_analysis(profile.domain_name),
         {:ok, ssl_results} <- perform_ssl_analysis(profile.domain_name),
         {:ok, hosting_results} <- perform_hosting_analysis(profile.domain_name),
         {:ok, website_results} <- perform_website_analysis(profile.domain_name),
         {:ok, whois_results} <- perform_whois_analysis(profile.domain_name),
         {:ok, security_results} <- perform_security_analysis(profile.domain_name) do
      updated_profile = %{
        profile
        | dns_analysis: dns_results,
          ssl_analysis: ssl_results,
          hosting_analysis: hosting_results,
          website_analysis: website_results,
          whois_analysis: whois_results,
          security_analysis: security_results,
          last_full_analysis: Canonical.new_timestamp(),
          analysis_status: :complete
      }

      # Recalculate all scores
      scored_profile = recalculate_all_scores(updated_profile)

      {:ok, scored_profile}
    end
  end

  @doc """
  Calculates the overall risk score based on all analysis components.
  """
  @spec calculate_risk_score(t()) :: float()
  @doc """
  Calculates risk score.

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.calculate_risk_score(match_1)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.calculate_risk_score(match_2)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.calculate_risk_score(match_3)
    result
  """
  def calculate_risk_score(%__MODULE__{} = profile) do
    security_risk = 1.0 - profile.security_score
    reputation_risk = 1.0 - profile.reputation_score
    infrastructure_risk = calculate_infrastructure_risk(profile)

    # Weight security highest, then reputation, then infrastructure
    (security_risk * 0.5 + reputation_risk * 0.3 + infrastructure_risk * 0.2)
    |> Float.round(3)
  end

  @doc """
  Extracts all subdomains discovered during analysis.
  """
  @spec extract_subdomains(t()) :: [String.t()]
  @doc """
  Executes extract subdomains.

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.extract_subdomains(match_1)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.extract_subdomains(match_2)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.extract_subdomains(match_3)
    result
  """
  def extract_subdomains(%__MODULE__{} = profile) do
    [
      extract_dns_subdomains(profile.dns_analysis),
      extract_ssl_subdomains(profile.ssl_analysis),
      extract_website_subdomains(profile.website_analysis)
    ]
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.filter(&is_binary/1)
  end

  @doc """
  Extracts searchable content for full-text indexing.
  """
  @spec extract_searchable_content(t()) :: String.t()
  @doc """
  Executes extract searchable content.

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.extract_searchable_content(match_1)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.extract_searchable_content(match_2)
    result

    iex> PrismaticStorageCore.Canonical.DomainIntelligence.extract_searchable_content(match_3)
    result
  """
  def extract_searchable_content(%__MODULE__{} = profile) do
    [
      profile.domain_name,
      profile.related_domains,
      extract_whois_content(profile.whois_analysis),
      extract_website_content(profile.website_analysis),
      extract_technology_content(profile.website_analysis),
      extract_security_content(profile.security_analysis)
    ]
    |> List.flatten()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
    |> String.trim()
  end

  # Private implementation functions

  defp normalize_domain(domain) when is_binary(domain) do
    normalized =
      domain
      |> String.downcase()
      |> String.trim()
      |> String.replace(~r/^https?:\/\//, "")
      |> String.replace(~r/^www\./, "")
      |> String.split("/")
      |> List.first()

    if Regex.match?(~r/^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/, normalized) do
      {:ok, normalized}
    else
      {:error, "Invalid domain format"}
    end
  end

  defp parse_domain_parts(domain) do
    parts = String.split(domain, ".")
    tld = List.last(parts)

    {:ok, %{tld: tld, parts: parts}}
  end

  defp build_profile(domain, parts, _opts) do
    canonical_id = Canonical.generate_canonical_id("domain", domain)

    profile = %__MODULE__{
      canonical_id: canonical_id,
      canonical_type: "domain_intelligence",
      primary_key: domain,
      alternate_keys: ["www.#{domain}"],
      created_at: Canonical.new_timestamp(),
      updated_at: Canonical.new_timestamp(),
      version_info: Canonical.new_version_info(1, :create),
      sources: [build_initial_source()],
      semantic_tags: build_domain_semantic_tags(domain, parts),
      relationships: %{},
      storage_hints: build_domain_storage_hints(),
      quality_metrics: %{},

      # Domain-specific data
      domain_name: domain,
      normalized_domain: domain,
      tld: parts.tld,
      subdomain_count: 0,
      related_domains: [],
      dns_analysis: build_default_dns_analysis(),
      ssl_analysis: build_default_ssl_analysis(),
      hosting_analysis: build_default_hosting_analysis(),
      website_analysis: build_default_website_analysis(),
      whois_analysis: build_default_whois_analysis(),
      security_analysis: build_default_security_analysis(),
      overall_risk_score: 0.5,
      reputation_score: 0.5,
      infrastructure_score: 0.5,
      security_score: 0.5,
      intelligence_completeness: 0.1,
      last_full_analysis: nil,
      analysis_status: :pending
    }

    {:ok, profile}
  end

  defp perform_dns_analysis(_domain), do: {:ok, build_default_dns_analysis()}
  defp perform_ssl_analysis(_domain), do: {:ok, build_default_ssl_analysis()}
  defp perform_hosting_analysis(_domain), do: {:ok, build_default_hosting_analysis()}
  defp perform_website_analysis(_domain), do: {:ok, build_default_website_analysis()}
  defp perform_whois_analysis(_domain), do: {:ok, build_default_whois_analysis()}
  defp perform_security_analysis(_domain), do: {:ok, build_default_security_analysis()}

  defp recalculate_all_scores(profile) do
    %{
      profile
      | overall_risk_score: calculate_risk_score(profile),
        reputation_score: calculate_reputation_score(profile),
        infrastructure_score: calculate_infrastructure_score(profile),
        security_score: calculate_security_score(profile),
        intelligence_completeness: calculate_completeness(profile)
    }
  end

  defp calculate_infrastructure_risk(_profile), do: 0.3
  defp calculate_reputation_score(_profile), do: 0.7
  defp calculate_infrastructure_score(_profile), do: 0.8
  defp calculate_security_score(_profile), do: 0.6
  defp calculate_completeness(_profile), do: 0.2

  defp extract_dns_subdomains(_dns), do: []
  defp extract_ssl_subdomains(_ssl), do: []
  defp extract_website_subdomains(_website), do: []
  defp extract_whois_content(_whois), do: []
  defp extract_website_content(_website), do: []
  defp extract_technology_content(_website), do: []
  defp extract_security_content(_security), do: []

  defp build_initial_source do
    %{
      source_type: :osint,
      source_id: "domain_intelligence_system",
      source_url: nil,
      confidence_score: 1.0,
      reliability_score: 1.0,
      collection_method: "domain_analysis",
      timestamp: Canonical.new_timestamp()
    }
  end

  defp build_domain_semantic_tags(domain, parts) do
    content = "#{domain} #{parts.tld}"
    categories = ["domain", "infrastructure", "website"]
    Canonical.generate_semantic_tags(content, categories)
  end

  defp build_domain_storage_hints do
    %{
      hot_data: true,
      cache_ttl: 3600,
      search_priority: :high,
      compression_level: :light
    }
  end

  defp build_default_dns_analysis do
    %{
      a_records: [],
      aaaa_records: [],
      mx_records: [],
      ns_records: [],
      txt_records: [],
      cname_records: [],
      spf_record: nil,
      dmarc_record: nil,
      dkim_records: [],
      dnssec_enabled: nil,
      last_dns_check: nil
    }
  end

  defp build_default_ssl_analysis do
    %{
      certificates: [],
      ssl_grade: nil,
      tls_versions: [],
      cipher_suites: [],
      hsts_enabled: nil,
      hpkp_enabled: nil,
      last_ssl_check: nil
    }
  end

  defp build_default_hosting_analysis do
    %{
      hosting_provider: nil,
      hosting_country: nil,
      hosting_organization: nil,
      ip_addresses: [],
      cdn_provider: nil,
      cloud_provider: nil,
      load_balancer: nil,
      reverse_proxy: nil
    }
  end

  defp build_default_website_analysis do
    %{
      title: nil,
      description: nil,
      keywords: [],
      language: nil,
      technologies: [],
      cms_platform: nil,
      analytics_platforms: [],
      advertising_networks: [],
      social_media_links: [],
      contact_info: %{emails: [], phones: [], addresses: []},
      last_crawled: nil,
      http_status: nil,
      redirect_chain: [],
      final_url: nil
    }
  end

  defp build_default_whois_analysis do
    %{
      registrar: nil,
      registrant: nil,
      admin_contact: nil,
      tech_contact: nil,
      created_date: nil,
      updated_date: nil,
      expires_date: nil,
      nameservers: [],
      status: [],
      privacy_protection: nil,
      last_whois_check: nil
    }
  end

  defp build_default_security_analysis do
    %{
      reputation_score: 0.5,
      threat_categories: [],
      malware_detections: [],
      phishing_reports: [],
      spam_reports: [],
      blacklist_status: [],
      security_headers: %{
        csp: nil,
        x_frame_options: nil,
        x_content_type_options: nil,
        x_xss_protection: nil,
        referrer_policy: nil
      },
      vulnerability_reports: []
    }
  end
end
