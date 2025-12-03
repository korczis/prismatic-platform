defmodule Prismatic.Societies.IntegrationTestSociety do
  @moduledoc """
  Integration Test Society - 3 Agents with Different LLM Providers.

  This society demonstrates end-to-end multi-agent chat with real LLM integration:
  - Agent 1 (Strategy Analyst) - Uses OpenAI GPT-4
  - Agent 2 (Technical Expert) - Uses Anthropic Claude 3.5 Sonnet
  - Agent 3 (Creative Advisor) - Uses Ollama (Local LLM)

  Each agent has a distinct role and uses a different LLM provider for responses.
  """

  use GenServer
  require Logger

  alias Prismatic.Societies
  alias Prismatic.Repo

  @society_name "Integration Test Society"
  @society_description "3-agent society for testing multi-provider LLM integration"

  @agents [
    %{
      code_id: "strategy_analyst",
      name: "Strategy Analyst",
      description: "Strategic thinker focused on high-level planning and business strategy",
      llm_provider: :openai,
      llm_model: "gpt-4o-mini",
      role: :leader,
      personality: "analytical, strategic, forward-thinking"
    },
    %{
      code_id: "technical_expert",
      name: "Technical Expert",
      description: "Deep technical knowledge in software architecture and implementation",
      llm_provider: :anthropic,
      llm_model: "claude-3-5-sonnet-20240620",
      role: :specialist,
      personality: "precise, detail-oriented, technically rigorous"
    },
    %{
      code_id: "creative_advisor",
      name: "Creative Advisor",
      description: "Creative problem solver with innovative and unconventional approaches",
      llm_provider: :ollama,
      llm_model: "llama3.2:latest",
      role: :specialist,
      personality: "creative, unconventional, innovative"
    }
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ensures the Integration Test Society exists in the database.
  Creates it if missing, updates if changed.
  """
  @spec ensure_society() :: term()
  def ensure_society do
    GenServer.call(__MODULE__, :ensure_society, 30_000)
  end

  @doc """
  Gets the Integration Test Society from the database.
  """
  @spec get_society() :: {:ok, term()} | {:error, term()}
  def get_society do
    GenServer.call(__MODULE__, :get_society, 30_000)
  end

  @doc """
  Gets all agents in the society with their configurations.
  """
  @spec get_agents() :: {:ok, term()} | {:error, term()}
  def get_agents do
    GenServer.call(__MODULE__, :get_agents, 30_000)
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Schedule initialization after startup
    Process.send_after(self(), :init_society, 2000)

    {:ok, %{society: nil, agents: []}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:init_society, state) do
    Logger.info("[IntegrationTestSociety] Initializing Integration Test Society...")

    case create_or_update_society() do
      {:ok, society} ->
        agents = load_society_agents(society)
        Logger.info("[IntegrationTestSociety] Society initialized with #{length(agents)} agents")
        {:noreply, %{society: society, agents: agents}}

      {:error, reason} ->
        Logger.error("[IntegrationTestSociety] Failed to initialize society: #{inspect(reason)}")
        # Retry after 10 seconds
        Process.send_after(self(), :init_society, 10_000)
        {:noreply, state}
    end
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:ensure_society, _from, state) do
    case create_or_update_society() do
      {:ok, society} ->
        agents = load_society_agents(society)
        {:reply, {:ok, society}, %{society: society, agents: agents}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_society, _from, %{society: society} = state) do
    {:reply, {:ok, society}, state}
  end

  @impl true
  def handle_call(:get_agents, _from, %{agents: agents} = state) do
    {:reply, {:ok, agents}, state}
  end

  ## Private Functions

  defp create_or_update_society do
    # Find existing society by name
    case Societies.list_societies()
         |> Enum.find(&(&1.name == @society_name)) do
      nil ->
        # Create new society
        create_society()

      existing_society ->
        # Society exists, ensure agents are added
        add_agents_to_society(existing_society)
        {:ok, existing_society}
    end
  end

  defp create_society do
    attrs = %{
      name: @society_name,
      description: @society_description,
      type: :custom,
      status: :active,
      config: %{
        multi_llm: true,
        providers: [:openai, :anthropic, :ollama],
        purpose: "Integration testing and multi-provider demonstrations"
      },
      metadata: %{
        created_by: "system",
        auto_initialized: true,
        version: "1.0.0"
      }
    }

    case Societies.create_society(attrs) do
      {:ok, society} ->
        # Add agents to society
        add_agents_to_society(society)
        {:ok, society}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp add_agents_to_society(society) do
    Enum.each(@agents, fn agent_config ->
      # Use add_member which accepts society, agent_id, role
      # Then update the member with additional config
      case Societies.add_member(society, agent_config.code_id, agent_config.role) do
        {:ok, member} ->
          # Update member with LLM configuration
          update_attrs = %{
            configuration: %{
              llm_provider: agent_config.llm_provider,
              llm_model: agent_config.llm_model,
              personality: agent_config.personality,
              name: agent_config.name,
              description: agent_config.description
            }
          }

          case Repo.update(
                 Prismatic.Societies.Schema.SocietyMember.changeset(member, update_attrs)
               ) do
            {:ok, _updated} ->
              Logger.info(
                "[IntegrationTestSociety] Added agent: #{agent_config.name} (#{agent_config.llm_provider})"
              )

            {:error, reason} ->
              Logger.error(
                "[IntegrationTestSociety] Failed to update agent config: #{inspect(reason)}"
              )
          end

        {:error, reason} ->
          if is_binary(reason) and String.contains?(reason, "is already a member") do
            Logger.debug(
              "[IntegrationTestSociety] Agent #{agent_config.code_id} already registered (expected on restart)"
            )
          else
            Logger.error(
              "[IntegrationTestSociety] Failed to add agent #{agent_config.code_id}: #{inspect(reason)}"
            )
          end
      end
    end)
  end

  defp load_society_agents(society) do
    case Societies.list_members(society) do
      members when is_list(members) ->
        Enum.map(members, fn member ->
          @agents
          |> Enum.find(&(&1.code_id == member.agent_id))
          |> case do
            nil ->
              nil

            agent_config ->
              Map.merge(agent_config, %{member_id: member.id, society_id: society.id})
          end
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end
end
