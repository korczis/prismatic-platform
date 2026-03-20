# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTrinityNexus.Investigation do
  @moduledoc """
  Investigation entity and state management for real-time intelligence operations.

  An Investigation represents a coordinated intelligence gathering operation
  involving multiple agents, OSINT sources, and AI analysis systems working
  together to build a comprehensive understanding of a target.
  """

  @type investigation_type :: :comprehensive | :email | :domain | :person | :business
  @type priority :: :low | :normal | :high | :urgent
  @type status :: :initializing | :active | :analyzing | :correlating | :completed | :stopped | :failed

  @type t :: %__MODULE__{
    id: String.t(),
    target: String.t(),
    type: investigation_type(),
    priority: priority(),
    status: status(),
    created_at: DateTime.t(),
    started_at: DateTime.t() | nil,
    completed_at: DateTime.t() | nil,
    metadata: map(),
    config: config()
  }

  @type config :: %{
    sources: [String.t()],
    ai_models: [atom()],
    agents: [String.t()],
    options: keyword()
  }

  defstruct [
    :id,
    :target,
    :type,
    :priority,
    :status,
    :created_at,
    :started_at,
    :completed_at,
    :metadata,
    :config
  ]

  alias PrismaticTrinityNexus.Investigation

  @doc """
  Creates a new investigation.

  ## Parameters

  - `target` - The investigation target
  - `opts` - Investigation configuration options

  ## Options

  - `:type` - Investigation type (default: `:comprehensive`)
  - `:priority` - Priority level (default: `:normal`)
  - `:sources` - OSINT sources to use (default: auto-select)
  - `:ai_models` - AI models for analysis (default: [:claude_sonnet, :gpt4])
  - `:agents` - Specific agents to deploy (default: auto-select)
  - `:metadata` - Additional metadata (default: %{})

  ## Examples

      {:ok, investigation} = Investigation.create("target@example.com")

      {:ok, investigation} = Investigation.create("example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :domain,
        priority: :high,
        sources: ["whois", "dns", "certificate_transparency"],
        ai_models: [:claude_opus, :gpt4_turbo]
      )
  """
  @spec create(String.t(), keyword()) :: {:ok, t()} | {:error, term()}
  def create(target, opts \\ []) do
    investigation_type = Keyword.get(opts, :type, detect_type(target))
    priority = Keyword.get(opts, :priority, :normal)
    sources = Keyword.get(opts, :sources, select_sources(investigation_type))
    ai_models = Keyword.get(opts, :ai_models, [:claude_sonnet, :gpt4])
    agents = Keyword.get(opts, :agents, select_agents(investigation_type))
    metadata = Keyword.get(opts, :metadata, %{})

    investigation = %Investigation{
      id: generate_id(),
      target: target,
      type: investigation_type,
      priority: priority,
      status: :initializing,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata,
      config: %{
        sources: sources,
        ai_models: ai_models,
        agents: agents,
        options: Keyword.drop(opts, [:type, :priority, :sources, :ai_models, :agents, :metadata])
      }
    }

    case persist_investigation(investigation) do
      :ok -> {:ok, investigation}
      error -> error
    end
  end

  @doc """
  Gets an investigation by ID.
  """
  @spec get!(String.t()) :: t()
  def get!(id) do
    case load_investigation(id) do
      {:ok, investigation} -> investigation
      {:error, :not_found} -> raise "Investigation not found: #{id}"
    end
  end

  @doc """
  Lists all active investigations.
  """
  @spec list_active() :: [t()]
  def list_active do
    # In a real implementation, this would query the storage system
    # For now, we'll use the investigation registry
    Registry.select(PrismaticTrinityNexus.InvestigationRegistry, [
      {{:"$1", :"$2", :"$3"}, [], [:"$2"]}
    ])
  end

  @doc """
  Updates investigation status.
  """
  @spec update_status(t(), status()) :: {:ok, t()} | {:error, term()}
  def update_status(%Investigation{} = investigation, new_status) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_investigation =
      investigation
      |> Map.put(:status, new_status)
      |> maybe_set_started_at(new_status, now)
      |> maybe_set_completed_at(new_status, now)

    case persist_investigation(updated_investigation) do
      :ok -> {:ok, updated_investigation}
      error -> error
    end
  end

  # Private helper functions

  defp generate_id do
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
    |> String.slice(0, 12)
  end

  defp detect_type(target) do
    cond do
      String.contains?(target, "@") -> :email
      String.contains?(target, ".") and not String.contains?(target, " ") -> :domain
      String.match?(target, ~r/^\d{8}$/) -> :business  # Czech IČO
      true -> :person
    end
  end

  defp select_sources(:email) do
    [
      "haveibeenpwned",
      "dehashed",
      "hunter_io",
      "clearbit",
      "fullcontact",
      "pipl",
      "social_searcher",
      "google_dorking"
    ]
  end

  defp select_sources(:domain) do
    [
      "whois",
      "dns_records",
      "certificate_transparency",
      "shodan",
      "censys",
      "virustotal",
      "urlvoid",
      "google_dorking",
      "wayback_machine"
    ]
  end

  defp select_sources(:business) do
    [
      "ares_cz",
      "justice_cz",
      "isir_cz",
      "crif_cz",
      "dun_bradstreet",
      "companies_house"
    ]
  end

  defp select_sources(:person) do
    [
      "pipl",
      "spokeo",
      "whitepages",
      "social_searcher",
      "linkedin",
      "facebook_graph",
      "google_dorking",
      "public_records"
    ]
  end

  defp select_sources(:comprehensive) do
    [:email, :domain, :business, :person]
    |> Enum.flat_map(&select_sources/1)
    |> Enum.uniq()
  end

  defp select_agents(:email) do
    [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "social-media-intelligence-commander",
      "digital-footprint-analyst"
    ]
  end

  defp select_agents(:domain) do
    [
      "network-intelligence-commander",
      "technical-infrastructure-specialist",
      "dns-analysis-expert",
      "certificate-intelligence-specialist"
    ]
  end

  defp select_agents(:business) do
    [
      "czech-business-intelligence-specialist",
      "corporate-intelligence-commander",
      "financial-intelligence-analyst",
      "legal-intelligence-specialist"
    ]
  end

  defp select_agents(:person) do
    [
      "identity-intelligence-commander",
      "social-media-intelligence-commander",
      "background-investigation-specialist",
      "biographical-intelligence-analyst"
    ]
  end

  defp select_agents(:comprehensive) do
    [
      "archer-supreme",
      "strategic-command",
      "osint-intelligence-operative",
      "network-intelligence-commander",
      "asset-intelligence-commander"
    ]
  end

  defp persist_investigation(investigation) do
    # Register the investigation for tracking
    Registry.register(
      PrismaticTrinityNexus.InvestigationRegistry,
      investigation.id,
      investigation
    )

    # In a real implementation, we'd also persist to database
    :ok
  end

  defp load_investigation(id) do
    case Registry.lookup(PrismaticTrinityNexus.InvestigationRegistry, id) do
      [{_pid, investigation}] -> {:ok, investigation}
      [] -> {:error, :not_found}
    end
  end

  defp maybe_set_started_at(investigation, :active, now) do
    Map.put(investigation, :started_at, now)
  end

  defp maybe_set_started_at(investigation, _status, _now), do: investigation

  defp maybe_set_completed_at(investigation, status, now)
      when status in [:completed, :stopped, :failed] do
    Map.put(investigation, :completed_at, now)
  end

  defp maybe_set_completed_at(investigation, _status, _now), do: investigation
end
