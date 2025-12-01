defmodule Prismatic.Apps.WhiteOps.ReconnaissanceApp do
  @moduledoc """
  Reconnaissance Application for White Ops Society.

  Performs ethical and legal reconnaissance using public sources,
  open databases, and legitimate information gathering techniques.
  """

  use Prismatic.Apps.Behaviour,
    app_id: "white_ops_recon",
    society: :white_ops

  @impl true
  def metadata do
    %{
      name: "Reconnaissance Scanner",
      description: "Legal reconnaissance and information gathering from public sources",
      category: :intelligence,
      icon: "hero-magnifying-glass",
      version: "1.0.0",
      author: "White Ops Society",
      tags: ["osint", "reconnaissance", "public_data", "ethical"]
    }
  end

  @impl true
  def list_prompts do
    [
      %{
        id: "basic_recon",
        name: "Basic Reconnaissance",
        description: "Perform basic reconnaissance on a target using public sources",
        template: """
        Conduct ethical reconnaissance on: <%= target %>

        Scope: <%= scope %>
        Depth: <%= depth %>

        Gather information from:
        - Public records
        - Social media profiles
        - Business registrations
        - News articles
        - Academic publications

        Compliance requirements:
        - Only use publicly available information
        - Respect privacy laws (GDPR, CCPA)
        - No unauthorized access attempts
        - Document all sources
        """,
        parameters: [
          %{
            name: "target",
            type: :string,
            required: true,
            default: nil,
            description: "The target entity (person, company, domain)",
            validation: %{min_length: 3, max_length: 200}
          },
          %{
            name: "scope",
            type: :string,
            required: true,
            default: "basic",
            description: "Scope of reconnaissance (basic, moderate, comprehensive)",
            validation: %{enum: ["basic", "moderate", "comprehensive"]}
          },
          %{
            name: "depth",
            type: :integer,
            required: false,
            default: 1,
            description: "Depth of information gathering (1-3)",
            validation: %{min: 1, max: 3}
          }
        ],
        examples: [
          %{
            target: "example.com",
            scope: "basic",
            depth: 1
          }
        ]
      },
      %{
        id: "domain_intel",
        name: "Domain Intelligence",
        description: "Gather intelligence about a domain using public DNS and web data",
        template: """
        Domain Intelligence Report for: <%= domain %>

        Information to gather:
        - DNS records (A, MX, TXT, NS)
        - WHOIS data (if public)
        - SSL certificate information
        - Web technologies detected
        - Subdomains (from public sources)
        - Historical data (archive.org)

        Include passive reconnaissance only.
        """,
        parameters: [
          %{
            name: "domain",
            type: :string,
            required: true,
            default: nil,
            description: "The domain to investigate",
            validation: %{pattern: ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/}
          }
        ],
        examples: [
          %{domain: "example.com"}
        ]
      },
      %{
        id: "social_footprint",
        name: "Social Media Footprint",
        description: "Map public social media presence of an entity",
        template: """
        Social Media Footprint Analysis for: <%= entity %>

        Platforms to check:
        <%= Enum.join(platforms, ", ") %>

        Information to gather:
        - Public profiles
        - Follower counts
        - Post frequency
        - Engagement metrics
        - Content themes
        - Network connections

        Privacy compliance:
        - Only access public information
        - Respect platform ToS
        - No scraping or automation
        """,
        parameters: [
          %{
            name: "entity",
            type: :string,
            required: true,
            default: nil,
            description: "The entity to analyze",
            validation: %{min_length: 2, max_length: 100}
          },
          %{
            name: "platforms",
            type: :list,
            required: false,
            default: ["LinkedIn", "Twitter", "Facebook", "Instagram"],
            description: "Social media platforms to check",
            validation: %{min_items: 1, max_items: 10}
          }
        ],
        examples: [
          %{
            entity: "John Doe",
            platforms: ["LinkedIn", "Twitter"]
          }
        ]
      }
    ]
  end

  @impl true
  def get_prompt(prompt_id) do
    prompt = Enum.find(list_prompts(), &(&1.id == prompt_id))

    if prompt do
      {:ok, prompt}
    else
      {:error, :not_found}
    end
  end

  @impl true
  def execute("basic_recon", params) do
    # Simulate reconnaissance execution
    target = params["target"]
    scope = params["scope"] || "basic"
    depth = params["depth"] || 1

    # In a real implementation, this would call actual OSINT tools
    result = %{
      target: target,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      findings: generate_recon_findings(target, scope, depth),
      sources_checked: calculate_sources(scope, depth),
      compliance_status: :compliant,
      risk_assessment: :low
    }

    {:ok, result}
  end

  def execute("domain_intel", params) do
    domain = params["domain"]

    # Simulated domain intelligence
    result = %{
      domain: domain,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      dns_records: generate_dns_records(domain),
      technologies: detect_technologies(domain),
      ssl_info: get_ssl_info(domain),
      subdomains: find_subdomains(domain),
      historical_snapshots: 42
    }

    {:ok, result}
  end

  def execute("social_footprint", params) do
    entity = params["entity"]
    platforms = params["platforms"] || ["LinkedIn", "Twitter", "Facebook", "Instagram"]

    # Simulated social media analysis
    result = %{
      entity: entity,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      platforms_analyzed: platforms,
      profiles_found: generate_social_profiles(entity, platforms),
      total_followers: :rand.uniform(50000),
      engagement_rate: :rand.uniform() * 5.0,
      activity_level: Enum.random([:high, :moderate, :low])
    }

    {:ok, result}
  end

  def execute(_prompt_id, _params) do
    {:error, :prompt_not_found}
  end

  @impl true
  def render_result(%{findings: _} = result) do
    %{
      type: :markdown,
      content: format_recon_report(result),
      metadata: %{
        format: "reconnaissance_report",
        exportable: true
      }
    }
  end

  def render_result(%{dns_records: _} = result) do
    %{
      type: :table,
      content: format_domain_intel_table(result),
      metadata: %{
        format: "domain_intelligence",
        columns: ["Type", "Value", "TTL"]
      }
    }
  end

  def render_result(%{profiles_found: _} = result) do
    %{
      type: :json,
      content: result,
      metadata: %{
        format: "social_footprint",
        visualization: "network_graph"
      }
    }
  end

  # Private helper functions

  defp generate_recon_findings(target, scope, depth) do
    base_findings = [
      %{
        type: :public_record,
        source: "Business Registry",
        data: "#{target} incorporated in 2020",
        confidence: 0.95
      },
      %{
        type: :web_presence,
        source: "Google Search",
        data: "Official website at https://#{target}",
        confidence: 0.99
      }
    ]

    case scope do
      "comprehensive" -> base_findings ++ generate_comprehensive_findings(target, depth)
      "moderate" -> base_findings ++ generate_moderate_findings(target)
      _ -> base_findings
    end
  end

  defp generate_comprehensive_findings(target, depth) do
    [
      %{
        type: :news_mention,
        source: "Reuters",
        data: "#{target} mentioned in tech news article",
        confidence: 0.90
      },
      %{
        type: :social_media,
        source: "LinkedIn",
        data: "Company page with #{500 * depth} employees",
        confidence: 0.85
      }
    ]
  end

  defp generate_moderate_findings(target) do
    [
      %{
        type: :directory_listing,
        source: "Industry Directory",
        data: "Listed in FinTech companies",
        confidence: 0.80
      }
    ]
  end

  defp calculate_sources(scope, depth) do
    base = 5
    scope_multiplier = case scope do
      "comprehensive" -> 3
      "moderate" -> 2
      _ -> 1
    end

    base * scope_multiplier * depth
  end

  defp generate_dns_records(domain) do
    [
      %{type: "A", value: "192.0.2.1", ttl: 3600},
      %{type: "MX", value: "10 mail.#{domain}", ttl: 3600},
      %{type: "TXT", value: "v=spf1 include:_spf.google.com ~all", ttl: 3600}
    ]
  end

  defp detect_technologies(_domain) do
    ["Elixir/Phoenix", "PostgreSQL", "Nginx", "Cloudflare"]
  end

  defp get_ssl_info(domain) do
    %{
      issuer: "Let's Encrypt",
      valid_until: Date.add(Date.utc_today(), 90),
      cipher_suite: "TLS_AES_256_GCM_SHA384",
      grade: "A+"
    }
  end

  defp find_subdomains(domain) do
    ["www.#{domain}", "api.#{domain}", "mail.#{domain}"]
  end

  defp generate_social_profiles(entity, platforms) do
    Enum.map(platforms, fn platform ->
      %{
        platform: platform,
        profile_url: "https://#{String.downcase(platform)}.com/#{slugify(entity)}",
        verified: :rand.uniform() > 0.3,
        followers: :rand.uniform(10000),
        last_active: Date.add(Date.utc_today(), -:rand.uniform(30))
      }
    end)
  end

  defp format_recon_report(result) do
    """
    # Reconnaissance Report

    **Target**: #{result.target}
    **Timestamp**: #{result.timestamp}
    **Compliance Status**: #{result.compliance_status}

    ## Findings

    #{Enum.map_join(result.findings, "\n", &format_finding/1)}

    ## Summary

    - Total sources checked: #{result.sources_checked}
    - Risk assessment: #{result.risk_assessment}
    - All information gathered from public sources
    """
  end

  defp format_finding(finding) do
    """
    ### #{finding.type}
    - **Source**: #{finding.source}
    - **Data**: #{finding.data}
    - **Confidence**: #{finding.confidence * 100}%
    """
  end

  defp format_domain_intel_table(result) do
    headers = ["Type", "Value", "TTL"]

    rows = Enum.map(result.dns_records, fn record ->
      [record.type, record.value, "#{record.ttl}s"]
    end)

    %{
      headers: headers,
      rows: rows,
      summary: %{
        domain: result.domain,
        technologies: result.technologies,
        ssl_grade: result.ssl_info.grade
      }
    }
  end

  defp slugify(string) do
    string
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
  end
end
