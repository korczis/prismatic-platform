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
    }
  }

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticPerimeter.Remediation.Recommender.start_link(arg_1)
    result

    iex> PrismaticPerimeter.Remediation.Recommender.start_link(arg_2)
    result

    iex> PrismaticPerimeter.Remediation.Recommender.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec recommend(domain(), recommendation_opts()) :: {:ok, remediation_result()} | {:error, term()}
  @doc """
  Executes recommend.

    iex> PrismaticPerimeter.Remediation.Recommender.recommend(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Remediation.Recommender.recommend(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Remediation.Recommender.recommend(arg_3, arg_3)
    result
  """
  def recommend(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:recommend, domain, opts}, :timer.minutes(2))
  end

  @spec get_recommendations(domain()) :: {:ok, [recommendation()]} | {:error, term()}
  @doc """
  Gets recommendations given domain.

    iex> PrismaticPerimeter.Remediation.Recommender.get_recommendations(arg_1)
    {:ok, result}

    iex> PrismaticPerimeter.Remediation.Recommender.get_recommendations(arg_2)
    {:ok, result}

    iex> PrismaticPerimeter.Remediation.Recommender.get_recommendations(arg_3)
    {:ok, result}
  """
  def get_recommendations(domain) do
    GenServer.call(__MODULE__, {:get_recommendations, domain}, :timer.seconds(30))
  end

  @spec prioritize(domain()) :: {:ok, [recommendation()]} | {:error, term()}
  @doc """
  Executes prioritize.

    iex> PrismaticPerimeter.Remediation.Recommender.prioritize(arg_1)
    result

    iex> PrismaticPerimeter.Remediation.Recommender.prioritize(arg_2)
    result

    iex> PrismaticPerimeter.Remediation.Recommender.prioritize(arg_3)
    result
  """
  def prioritize(domain) do
    GenServer.call(__MODULE__, {:prioritize, domain}, :timer.seconds(30))
  end

  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @spec list_rules() :: [map()]
  def list_rules do
    @recommendation_templates
    |> Enum.map(fn {key, template} ->
      Map.put(template, :id, key)
    end)
  end

  @spec get_rule(atom()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets rule given rule id.

    iex> PrismaticPerimeter.Remediation.Recommender.get_rule("id_1")
    {:ok, result}

    iex> PrismaticPerimeter.Remediation.Recommender.get_rule("id_2")
    {:ok, result}

    iex> PrismaticPerimeter.Remediation.Recommender.get_rule("id_3")
    {:ok, result}
  """
  def get_rule(rule_id) do
    case Map.get(@recommendation_templates, rule_id) do
      nil -> {:error, :not_found}
      template -> {:ok, Map.put(template, :id, rule_id)}
    end
  end

  # GenServer Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticPerimeter.Remediation.Recommender.init([])
    result

    iex> PrismaticPerimeter.Remediation.Recommender.init([])
    result

    iex> PrismaticPerimeter.Remediation.Recommender.init([])
    result
  """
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
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PrismaticPerimeter.Remediation.Recommender.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PrismaticPerimeter.Remediation.Recommender.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PrismaticPerimeter.Remediation.Recommender.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:status, _from, state) do
    status = %{
      workspace_id: state.workspace_id,
      template_count: map_size(@recommendation_templates),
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
