defmodule PrismaticSupervisor.DomainSupervisor do
  @moduledoc """
  Groups umbrella apps into logical domains and supervises domain groups.

  Each domain is a conceptual grouping of related apps (e.g., all storage
  adapters, all web interfaces, all AI modules). DomainSupervisor manages
  starting, stopping, and monitoring these groups.

  ## Domains

  | Domain          | Description                        |
  |-----------------|------------------------------------|
  | `:core`         | Core platform modules              |
  | `:storage`      | Storage adapters and backends      |
  | `:web`          | Web interfaces and APIs            |
  | `:intelligence` | OSINT and intelligence modules     |
  | `:ai`           | AI/ML modules                      |
  | `:security`     | Authentication and compliance      |
  | `:social`       | Social media integration           |
  | `:platform`     | General platform utilities         |

  ## Supervision Strategy

  Each domain runs under a `:one_for_one` strategy by default.
  Domains themselves are supervised under `:one_for_one` in the
  main supervision tree, ensuring domain isolation.

  ## Usage

      # Start a domain
      {:ok, pid} = DomainSupervisor.start_domain(:storage, strategy: :one_for_one)

      # Get status
      {:ok, status} = DomainSupervisor.domain_status(:storage)

      # List all domains
      domains = DomainSupervisor.list_domains()
  """

  use GenServer

  alias PrismaticSupervisor.AutoDiscovery

  require Logger

  @type domain :: AutoDiscovery.domain()
  @type domain_state :: %{
          name: domain(),
          status: :running | :stopped | :starting | :failed,
          apps: [atom()],
          strategy: Supervisor.strategy(),
          started_at: DateTime.t() | nil,
          supervisor_pid: pid() | nil
        }

  @default_strategy :one_for_one
  @default_max_restarts 3
  @default_max_seconds 5

  # --- Client API ---

  @doc """
  Starts the DomainSupervisor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a domain's supervision group.

  Options:
  - `:strategy` - Supervisor strategy (default: `:one_for_one`)
  - `:max_restarts` - Max restarts (default: 3)
  - `:max_seconds` - Max seconds window (default: 5)

  Returns `{:ok, pid}` of the domain supervisor or `{:error, reason}`.
  """
  @spec start_domain(domain(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_domain(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:start_domain, domain, opts}, 15_000)
  end

  @doc """
  Stop a domain's supervision group.

  Gracefully shuts down all apps in the domain.
  """
  @spec stop_domain(domain()) :: :ok | {:error, term()}
  def stop_domain(domain) do
    GenServer.call(__MODULE__, {:stop_domain, domain}, 15_000)
  end

  @doc """
  Get the status of a specific domain.

  Returns `{:ok, domain_state}` or `{:error, :not_found}`.
  """
  @spec domain_status(domain()) :: {:ok, domain_state()} | {:error, :not_found}
  def domain_status(domain) do
    GenServer.call(__MODULE__, {:domain_status, domain}, 15_000)
  end

  @doc """
  List all known domains with their current status.

  Returns a list of `{domain, status}` tuples sorted by domain name.
  """
  @spec list_domains() :: [{domain(), :running | :stopped}]
  def list_domains do
    GenServer.call(__MODULE__, :list_domains, 15_000)
  end

  @doc """
  Get the recommended startup order for domains.

  Returns domains ordered so that dependencies are satisfied:
  core -> storage -> security -> platform -> intelligence -> ai -> web -> social
  """
  @spec startup_order() :: [domain()]
  def startup_order do
    [:core, :storage, :security, :platform, :intelligence, :ai, :social, :web]
  end

  @doc """
  Get apps belonging to a specific domain.

  Discovers apps via AutoDiscovery and filters by domain.
  """
  @spec apps_for_domain(domain()) :: {:ok, [atom()]} | {:error, term()}
  def apps_for_domain(domain) do
    case AutoDiscovery.discover() do
      {:ok, apps} ->
        domain_apps =
          apps
          |> Enum.filter(fn app -> app.domain == domain end)
          |> Enum.map(fn app -> app.name end)
          |> Enum.sort()

        {:ok, domain_apps}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # --- Server Callbacks ---

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    Logger.info("[DomainSupervisor] Initializing domain supervisor")

    state = %{
      domains: %{},
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:start_domain, domain, opts}, _from, state) do
    case Map.get(state.domains, domain) do
      %{status: :running} = existing ->
        {:reply, {:ok, existing.supervisor_pid}, state}

      _ ->
        case do_start_domain(domain, opts) do
          {:ok, pid, apps} ->
            domain_state = %{
              name: domain,
              status: :running,
              apps: apps,
              strategy: Keyword.get(opts, :strategy, @default_strategy),
              started_at: DateTime.utc_now(),
              supervisor_pid: pid
            }

            new_state = put_in(state, [:domains, domain], domain_state)
            Logger.info("[DomainSupervisor] Started domain #{domain} with #{length(apps)} apps")
            {:reply, {:ok, pid}, new_state}

          {:error, reason} ->
            domain_state = %{
              name: domain,
              status: :failed,
              apps: [],
              strategy: Keyword.get(opts, :strategy, @default_strategy),
              started_at: nil,
              supervisor_pid: nil
            }

            new_state = put_in(state, [:domains, domain], domain_state)
            {:reply, {:error, reason}, new_state}
        end
    end
  end

  def handle_call({:stop_domain, domain}, _from, state) do
    case Map.get(state.domains, domain) do
      %{status: :running, supervisor_pid: pid} when is_pid(pid) ->
        Supervisor.stop(pid, :normal)

        updated_domain = %{
          name: domain,
          status: :stopped,
          apps: [],
          strategy: @default_strategy,
          started_at: nil,
          supervisor_pid: nil
        }

        new_state = put_in(state, [:domains, domain], updated_domain)
        Logger.info("[DomainSupervisor] Stopped domain #{domain}")
        {:reply, :ok, new_state}

      %{status: :stopped} ->
        {:reply, :ok, state}

      nil ->
        {:reply, {:error, :not_found}, state}

      _other ->
        {:reply, {:error, :not_running}, state}
    end
  end

  def handle_call({:domain_status, domain}, _from, state) do
    case Map.get(state.domains, domain) do
      nil ->
        # Return a default status for known domains
        if domain in startup_order() do
          {:reply,
           {:ok,
            %{
              name: domain,
              status: :stopped,
              apps: [],
              strategy: @default_strategy,
              started_at: nil,
              supervisor_pid: nil
            }}, state}
        else
          {:reply, {:error, :not_found}, state}
        end

      domain_state ->
        {:reply, {:ok, domain_state}, state}
    end
  end

  def handle_call(:list_domains, _from, state) do
    # Include all known domains, not just started ones
    all_domains = startup_order()

    result =
      Enum.map(all_domains, fn domain ->
        status =
          case Map.get(state.domains, domain) do
            %{status: s} -> s
            nil -> :stopped
          end

        {domain, status}
      end)

    {:reply, result, state}
  end

  # --- Private ---

  @spec do_start_domain(domain(), keyword()) :: {:ok, pid(), [atom()]} | {:error, term()}
  defp do_start_domain(domain, opts) do
    case apps_for_domain(domain) do
      {:ok, apps} ->
        strategy = Keyword.get(opts, :strategy, @default_strategy)
        max_restarts = Keyword.get(opts, :max_restarts, @default_max_restarts)
        max_seconds = Keyword.get(opts, :max_seconds, @default_max_seconds)

        # Domain supervisor starts with no children initially.
        # Apps are tracked in the registry but managed by OTP's own application controller.
        # This supervisor serves as a coordination point and health boundary.
        sup_opts = [
          strategy: strategy,
          max_restarts: max_restarts,
          max_seconds: max_seconds,
          name: domain_supervisor_name(domain)
        ]

        case Supervisor.start_link([], sup_opts) do
          {:ok, pid} -> {:ok, pid, apps}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec domain_supervisor_name(domain()) :: atom()
  defp domain_supervisor_name(domain) do
    :"PrismaticSupervisor.Domain.#{domain}"
  end
end
