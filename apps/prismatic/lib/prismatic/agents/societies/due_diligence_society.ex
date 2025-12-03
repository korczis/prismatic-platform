defmodule Prismatic.Agents.Societies.DueDiligenceSociety do
  @moduledoc """
  Orchestrates due diligence investigations across multiple OSINT providers.

  This society coordinates parallel execution of OSINT providers, aggregates
  their findings, publishes progress to Blackboard, and generates investigation summaries.

  ## Architecture

  - **GenServer** - Maintains investigation state and provider coordination
  - **Provider Execution** - Parallel Task execution with timeout
  - **Blackboard Integration** - Publishes findings as they arrive
  - **Summary Generation** - Aggregates findings into final recommendation

  ## Usage

      # Start investigation
      {:ok, investigation_id} = DueDiligenceSociety.start("REDACTED s.r.o.")

      # Subscribe to investigation progress
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:" <> investigation_id)

      # Receive events:
      # - {:dd_finding, investigation_id, %Finding{}}
      # - {:dd_summary, investigation_id, %Summary{}}

      # Query investigation status
      {:ok, summary} = DueDiligenceSociety.get_status(investigation_id)

  ## Configuration

      config :prismatic, Prismatic.Agents.Societies.DueDiligenceSociety,
        providers: [Prismatic.OSINT.Providers.StubBasicProfile],
        max_concurrent: 5,
        provider_timeout: 30_000

  ## Telemetry Events

      [:prismatic, :dd, :investigation, :start]
      [:prismatic, :dd, :investigation, :complete]
      [:prismatic, :dd, :provider, :success]
      [:prismatic, :dd, :provider, :failure]
  """

  use GenServer

  require Logger

  alias Prismatic.OSINT.{Finding, Summary, Provider, DDInvestigation, DDFinding}
  alias Prismatic.OSINT.Providers.StubBasicProfile

  @type subject :: String.t() | map()
  @type investigation_id :: String.t()
  @type investigation_state :: %{
          investigation_id: investigation_id(),
          subject: subject(),
          providers_used: [atom()],
          findings: [Finding.t()],
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          status: :running | :completed | :failed,
          errors: [term()]
        }

  ## Client API

  @doc """
  Starts the society GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a new due diligence investigation.

  ## Arguments

  - `subject` - Entity to investigate (string or map)

  ## Returns

  - `{:ok, investigation_id}` - Investigation started successfully
  - `{:error, reason}` - Failed to start investigation

  ## Examples

      iex> DueDiligenceSociety.start("REDACTED s.r.o.")
      {:ok, "550e8400-e29b-41d4-a716-446655440000"}

      iex> DueDiligenceSociety.start(%{name: "REDACTED", ico: "24138819", country: "CZ"})
      {:ok, "550e8400-..."}
  """
  @spec start(subject()) :: {:ok, investigation_id()} | {:error, term()}
  @impl true
  def start(subject) do
    GenServer.call(__MODULE__, {:start_investigation, subject}, 30_000)
  end

  @doc """
  Returns list of configured OSINT providers.

  ## Examples

      iex> DueDiligenceSociety.providers()
      [:stub_basic_profile]
  """
  @spec providers() :: [atom()]
  def providers do
    GenServer.call(__MODULE__, :get_providers, 30_000)
  end

  @doc """
  Gets current status and summary of an investigation.

  ## Returns

  - `{:ok, %Summary{}}` - Investigation summary
  - `{:error, :not_found}` - Investigation doesn't exist
  - `{:error, :still_running}` - Investigation not yet completed

  ## Examples

      iex> DueDiligenceSociety.get_status(investigation_id)
      {:ok, %Summary{recommendation: :conditional_go, ...}}
  """
  @spec get_status(investigation_id()) :: {:ok, Summary.t()} | {:error, term()}
  def get_status(investigation_id) do
    GenServer.call(__MODULE__, {:get_status, investigation_id}, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    state = %{
      investigations: %{},
      # investigation_id => investigation_state
      providers: default_providers(),
      max_concurrent:
        Application.get_env(:prismatic, __MODULE__, [])
        |> Keyword.get(:max_concurrent, 5),
      provider_timeout:
        Application.get_env(:prismatic, __MODULE__, [])
        |> Keyword.get(:provider_timeout, 30_000)
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:start_investigation, subject}, _from, state) do
    investigation_id = Ecto.UUID.generate()

    investigation_state = %{
      investigation_id: investigation_id,
      subject: subject,
      providers_used: state.providers |> Enum.map(&provider_name/1),
      findings: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      completed_at: nil,
      status: :running,
      errors: []
    }

    # Store investigation in memory
    state = put_in(state, [:investigations, investigation_id], investigation_state)

    # Persist to database
    case DDInvestigation.create_investigation(investigation_id, subject) do
      {:ok, _db_investigation} ->
        Logger.info("Investigation #{investigation_id} persisted to database")

      {:error, reason} ->
        Logger.warning("Failed to persist investigation to database: #{inspect(reason)}")
    end

    # Spawn async providers
    Task.start(fn ->
      execute_investigation(investigation_id, subject, state.providers, state.provider_timeout)
    end)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :dd, :investigation, :start],
      %{},
      %{investigation_id: investigation_id, subject: inspect(subject)}
    )

    {:reply, {:ok, investigation_id}, state}
  end

  @impl true
  def handle_call(:get_providers, _from, state) do
    provider_names = Enum.map(state.providers, &provider_name/1)
    {:reply, provider_names, state}
  end

  @impl true
  def handle_call({:get_status, investigation_id}, _from, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{status: :running} ->
        {:reply, {:error, :still_running}, state}

      investigation ->
        summary = build_summary(investigation)
        {:reply, {:ok, summary}, state}
    end
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:finding, investigation_id, finding}, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        Logger.warning("Received finding for unknown investigation: #{investigation_id}")
        {:noreply, state}

      investigation ->
        # Add finding to investigation
        updated_investigation = update_in(investigation, [:findings], &[finding | &1])
        state = put_in(state, [:investigations, investigation_id], updated_investigation)

        # Publish to PubSub/Blackboard
        publish_finding(investigation_id, finding)

        # Persist finding to database
        case DDFinding.create_finding(investigation_id, finding) do
          {:ok, _db_finding} ->
            Logger.debug("Finding #{finding.id} persisted to database")

          {:error, reason} ->
            Logger.warning("Failed to persist finding to database: #{inspect(reason)}")
        end

        {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:complete, investigation_id, results}, state) do
    case Map.get(state.investigations, investigation_id) do
      nil ->
        Logger.warning("Received completion for unknown investigation: #{investigation_id}")
        {:noreply, state}

      investigation ->
        # Aggregate all findings
        all_findings = aggregate_results(results)

        # Update investigation
        updated_investigation =
          investigation
          |> Map.put(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
          |> Map.put(:status, :completed)
          |> Map.put(:findings, all_findings)

        state = put_in(state, [:investigations, investigation_id], updated_investigation)

        # Generate and publish summary
        summary = build_summary(updated_investigation)
        publish_summary(investigation_id, summary)

        # Persist completion to database
        case DDInvestigation.complete_investigation(investigation_id, summary) do
          {:ok, _db_investigation} ->
            Logger.info("Investigation #{investigation_id} completed and persisted to database")

          {:error, reason} ->
            Logger.warning(
              "Failed to persist investigation completion to database: #{inspect(reason)}"
            )
        end

        # Emit telemetry
        duration = DateTime.diff(summary.completed_at, summary.started_at, :second)

        :telemetry.execute(
          [:prismatic, :dd, :investigation, :complete],
          %{duration: duration, findings_count: length(all_findings)},
          %{
            investigation_id: investigation_id,
            recommendation: summary.recommendation,
            overall_risk: summary.overall_risk
          }
        )

        {:noreply, state}
    end
  end

  ## Private Functions

  defp default_providers do
    Application.get_env(:prismatic, __MODULE__, [])
    |> Keyword.get(:providers, [StubBasicProfile])
  end

  defp provider_name(module) when is_atom(module) do
    apply(module, :name, [])
  end

  defp execute_investigation(investigation_id, subject, providers, timeout) do
    # Initialize all providers
    provider_states =
      Enum.map(providers, fn provider_module ->
        {:ok, state} = provider_module.init([])
        {provider_module, state}
      end)

    # Execute providers in parallel with Task.async_stream
    results =
      provider_states
      |> Task.async_stream(
        fn {provider_module, provider_state} ->
          execute_provider(provider_module, provider_state, subject, investigation_id)
        end,
        max_concurrency: 5,
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Enum.to_list()

    # Send completion to GenServer
    GenServer.cast(__MODULE__, {:complete, investigation_id, results})
  end

  defp execute_provider(provider_module, provider_state, subject, investigation_id) do
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        provider_module.run(subject, provider_state)
      rescue
        e ->
          Logger.error("Provider #{provider_module} crashed: #{Exception.message(e)}")
          {:error, {:exception, e}}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, findings} ->
        # Stream findings to GenServer as they arrive
        Enum.each(findings, fn finding ->
          GenServer.cast(__MODULE__, {:finding, investigation_id, finding})
        end)

        # Emit success telemetry
        Provider.emit_telemetry(provider_name(provider_module), subject, result, duration)

        {:ok, provider_module, findings}

      {:error, reason} = error ->
        Logger.error("Provider #{provider_module} failed: #{inspect(reason)}")

        # Emit failure telemetry
        Provider.emit_telemetry(provider_name(provider_module), subject, error, duration)

        {:error, provider_module, reason}
    end
  end

  defp aggregate_results(results) do
    results
    |> Enum.flat_map(fn
      {:ok, {:ok, _provider_module, findings}} -> findings
      _ -> []
    end)
    |> Enum.uniq_by(& &1.id)
  end

  defp build_summary(investigation) do
    Summary.from_findings(
      investigation_id: investigation.investigation_id,
      subject: investigation.subject,
      findings: investigation.findings,
      providers: investigation.providers_used,
      started_at: investigation.started_at,
      completed_at: investigation.completed_at
    )
  end

  defp publish_finding(investigation_id, finding) do
    # Publish to Phoenix.PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "investigation:#{investigation_id}",
      {:dd_finding, investigation_id, finding}
    )

    # Optional: Write to Blackboard (if available)
    # Blackboard.write({:dd_finding, investigation_id, finding})
  end

  defp publish_summary(investigation_id, summary) do
    # Publish to Phoenix.PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "investigation:#{investigation_id}",
      {:dd_summary, investigation_id, summary}
    )

    # Optional: Write to Blackboard (if available)
    # Blackboard.write({:dd_summary, investigation_id, summary})

    Logger.info("Investigation #{investigation_id} completed",
      recommendation: summary.recommendation,
      findings_count: summary.findings_count,
      duration: summary.duration_seconds
    )
  end
end
