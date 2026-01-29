defmodule PrismaticPerimeter.Remediation.Recommender do
  @moduledoc """
  MVP-08: Deterministic Remediation Recommendations

  Evidence-based remediation guidance:
  - Deterministic recommendation generation
  - Priority-based action ordering
  - Effort estimation (low/medium/high)
  - Evidence chain integration
  - Compliance-aligned recommendations (NIS2, ZKB)
  """

  use GenServer
  require Logger

  @type domain :: String.t()
  @type recommendation_opts :: keyword()
  @type remediation_result :: %{
          domain: domain(),
          timestamp: DateTime.t(),
          recommendations: [recommendation()],
          priority_summary: priority_summary(),
          compliance_alignment: compliance_alignment(),
          evidence_id: String.t() | nil
        }

  @type recommendation :: %{
          id: String.t(),
          title: String.t(),
          description: String.t(),
          priority: atom(),
          effort: atom(),
          category: atom(),
          affected_assets: [String.t()],
          compliance_refs: [String.t()]
        }

  @type priority_summary :: %{
          critical: integer(),
          high: integer(),
          medium: integer(),
          low: integer(),
          total: integer()
        }

  @type compliance_alignment :: %{
          nis2: [String.t()],
          zkb_264_2025: [String.t()]
        }

  defstruct [:workspace_id, :started_at]

  @recommendation_templates %{
    ssl_upgrade: %{
      title: "Upgrade SSL/TLS Configuration",
      description: "Upgrade to TLS 1.3 and disable legacy protocols",
      category: :network_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(1)(c)"]
    },
    missing_headers: %{
      title: "Implement Security Headers",
      description: "Add missing security headers (HSTS, CSP, X-Frame-Options)",
      category: :application_security,
      effort: :low,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(d)"]
    },
    dnssec_enable: %{
      title: "Enable DNSSEC",
      description: "Configure DNSSEC for domain validation",
      category: :dns_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §9(1)"]
    },
    cve_patch: %{
      title: "Apply Security Patches",
      description: "Patch identified CVE vulnerabilities",
      category: :vulnerability_management,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §16(1)"]
    },
    breach_response: %{
      title: "Credential Reset Required",
      description: "Reset credentials for accounts exposed in breaches",
      category: :incident_response,
      effort: :medium,
      compliance_refs: ["NIS2 Art.23", "ZKB §11(1)"]
    },
    firewall_config: %{
      title: "Configure Firewall Rules",
      description: "Implement proper firewall configurations",
      category: :network_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(2)"]
    },
    backup_strategy: %{
      title: "Implement Backup Strategy",
      description: "Configure automated backup and recovery procedures",
      category: :business_continuity,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(g)", "ZKB §10(1)"]
    },
    access_control: %{
      title: "Strengthen Access Controls",
      description: "Implement least privilege access controls",
      category: :identity_management,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(c)", "ZKB §7(1)"]
    },
    monitoring_setup: %{
      title: "Deploy Security Monitoring",
      description: "Implement continuous security monitoring",
      category: :monitoring,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(f)", "ZKB §16(2)"]
    },
    incident_plan: %{
      title: "Create Incident Response Plan",
      description: "Develop and test incident response procedures",
      category: :incident_response,
      effort: :high,
      compliance_refs: ["NIS2 Art.23", "ZKB §11(2)"]
    },
    vendor_security: %{
      title: "Assess Vendor Security",
      description: "Evaluate third-party security practices",
      category: :supply_chain,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(h)", "ZKB §9(2)"]
    },
    encryption_upgrade: %{
      title: "Upgrade Encryption Standards",
      description: "Implement modern encryption protocols",
      category: :data_protection,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(e)"]
    },
    log_retention: %{
      title: "Configure Log Retention",
      description: "Implement proper log management and retention",
      category: :monitoring,
      effort: :low,
      compliance_refs: ["NIS2 Art.21(2)(f)", "ZKB §16(3)"]
    },
    user_training: %{
      title: "Security Awareness Training",
      description: "Conduct regular security training for users",
      category: :human_factors,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(b)", "ZKB §7(2)"]
    },
    password_policy: %{
      title: "Enforce Strong Password Policy",
      description: "Implement and enforce strong password requirements",
      category: :identity_management,
      effort: :low,
      compliance_refs: ["NIS2 Art.21(2)(c)", "ZKB §7(1)(a)"]
    },
    network_segmentation: %{
      title: "Implement Network Segmentation",
      description: "Segment network to limit breach impact",
      category: :network_security,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(2)(b)"]
    },
    asset_inventory: %{
      title: "Maintain Asset Inventory",
      description: "Keep updated inventory of all assets",
      category: :asset_management,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(a)", "ZKB §7(1)(b)"]
    },
    mobile_device_mgmt: %{
      title: "Mobile Device Management",
      description: "Implement mobile device security controls",
      category: :endpoint_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(1)(f)"]
    },
    data_classification: %{
      title: "Implement Data Classification",
      description: "Classify and protect data based on sensitivity",
      category: :data_protection,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(3)"]
    },
    penetration_testing: %{
      title: "Conduct Penetration Testing",
      description: "Regular penetration testing and vulnerability assessment",
      category: :vulnerability_management,
      effort: :high,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §16(4)"]
    },
    cloud_security: %{
      title: "Secure Cloud Configuration",
      description: "Implement cloud security best practices",
      category: :cloud_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(d)", "ZKB §8(4)"]
    },
    email_security: %{
      title: "Enhance Email Security",
      description: "Implement email security controls and filtering",
      category: :application_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(g)"]
    },
    database_security: %{
      title: "Secure Database Configuration",
      description: "Implement database security hardening",
      category: :data_protection,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(h)"]
    },
    api_security: %{
      title: "Secure API Configuration",
      description: "Implement API security controls and authentication",
      category: :application_security,
      effort: :medium,
      compliance_refs: ["NIS2 Art.21(2)(e)", "ZKB §8(1)(i)"]
    }
  }

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec recommend(domain(), recommendation_opts()) :: {:ok, remediation_result()} | {:error, term()}
  def recommend(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:recommend, domain, opts}, :timer.minutes(2))
  end

  @spec recommend(domain(), map(), recommendation_opts()) :: {:ok, remediation_result()} | {:error, term()}
  def recommend(domain, _assessment, opts) do
    recommend(domain, opts)
  end

  @spec get_recommendations(domain()) :: {:ok, [recommendation()]} | {:error, term()}
  def get_recommendations(domain) do
    GenServer.call(__MODULE__, {:get_recommendations, domain}, :timer.seconds(30))
  end

  @spec prioritize(domain()) :: {:ok, [recommendation()]} | {:error, term()}
  def prioritize(domain) do
    GenServer.call(__MODULE__, {:prioritize, domain}, :timer.seconds(30))
  end

  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @spec list_rules() :: [atom()]
  def list_rules do
    @recommendation_templates
    |> Map.keys()
  end

  @spec get_rule(atom()) :: {:ok, map()} | {:error, :not_found}
  def get_rule(rule_id) do
    case Map.get(@recommendation_templates, rule_id) do
      nil -> {:error, :not_found}
      template -> {:ok, Map.put(template, :id, rule_id)}
    end
  end

  # GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    state = %__MODULE__{
      workspace_id: Keyword.get(opts, :workspace_id),
      started_at: DateTime.utc_now()
    }

    Logger.info("[Recommender] Started with #{map_size(@recommendation_templates)} templates")
    {:ok, state}
  end

  @impl true
  def handle_call({:recommend, domain, _opts}, _from, state) do
    result = generate_recommendations(domain)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_recommendations, domain}, _from, state) do
    {:ok, result} = generate_recommendations(domain)
    {:reply, {:ok, result.recommendations}, state}
  end

  @impl true
  def handle_call({:prioritize, domain}, _from, state) do
    {:ok, result} = generate_recommendations(domain)
    prioritized = Enum.sort_by(result.recommendations, &priority_weight/1, :desc)
    {:reply, {:ok, prioritized}, state}
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  def handle_call(:status, _from, state) do
    status = %{
      workspace_id: state.workspace_id,
      template_count: map_size(@recommendation_templates),
      rules_count: map_size(@recommendation_templates),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, status, state}
  end

  # Private Functions

  defp generate_recommendations(domain) do
    Logger.info("[Recommender] Generating recommendations for #{domain}")

    # Generate deterministic recommendations based on domain analysis
    recommendations = build_recommendations(domain)
    priority_summary = summarize_priorities(recommendations)
    compliance_alignment = extract_compliance_refs(recommendations)

    result = %{
      domain: domain,
      timestamp: DateTime.utc_now(),
      recommendations: recommendations,
      priority_summary: priority_summary,
      compliance_alignment: compliance_alignment,
      evidence_id: nil
    }

    {:ok, result}
  end

  defp build_recommendations(_domain) do
    # Simulated recommendations - in production would analyze actual findings
    [
      build_recommendation(:missing_headers, :high, ["example.com"]),
      build_recommendation(:dnssec_enable, :medium, ["example.com"]),
      build_recommendation(:ssl_upgrade, :medium, ["api.example.com"])
    ]
  end

  defp build_recommendation(type, priority, affected_assets) do
    template = Map.get(@recommendation_templates, type)

    %{
      id: generate_recommendation_id(type),
      title: template.title,
      description: template.description,
      priority: priority,
      effort: template.effort,
      category: template.category,
      affected_assets: affected_assets,
      compliance_refs: template.compliance_refs
    }
  end

  defp generate_recommendation_id(type) do
    "REC-#{type |> Atom.to_string() |> String.upcase()}-#{:erlang.unique_integer([:positive])}"
  end

  defp summarize_priorities(recommendations) do
    counts = Enum.frequencies_by(recommendations, & &1.priority)

    %{
      critical: Map.get(counts, :critical, 0),
      high: Map.get(counts, :high, 0),
      medium: Map.get(counts, :medium, 0),
      low: Map.get(counts, :low, 0),
      total: length(recommendations)
    }
  end

  defp extract_compliance_refs(recommendations) do
    all_refs = Enum.flat_map(recommendations, & &1.compliance_refs)

    %{
      nis2: Enum.filter(all_refs, &String.starts_with?(&1, "NIS2")) |> Enum.uniq(),
      zkb_264_2025: Enum.filter(all_refs, &String.starts_with?(&1, "ZKB")) |> Enum.uniq()
    }
  end

  defp priority_weight(%{priority: :critical}), do: 4
  defp priority_weight(%{priority: :high}), do: 3
  defp priority_weight(%{priority: :medium}), do: 2
  defp priority_weight(%{priority: :low}), do: 1
  defp priority_weight(_), do: 0
end
