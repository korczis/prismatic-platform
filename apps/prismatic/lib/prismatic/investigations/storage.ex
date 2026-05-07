defmodule Prismatic.Investigations.Storage do
  @moduledoc """
  Unified storage facade for investigations system.

  Provides high-level API for all investigation-related storage operations,
  coordinating between different storage contracts and handling cross-cutting
  concerns like transactions, caching, and real-time updates.

  ## Usage

      # Create case and start run
      {:ok, case} = Storage.create_case(%{
        identifier: "test@example.com",
        identifier_type: :email
      })

      {:ok, run} = Storage.start_epistemic_run(case.id)

      # Track progress and add results
      Storage.update_run_progress(run.id, :collecting, 50)

      Storage.add_ir_results(run.id, [
        %{agent_id: "osint-1", artifact_type: :osint_data, confidence: 0.9, data: %{...}}
      ])

      # Complete and generate report
      Storage.complete_run(run.id)
      {:ok, report} = Storage.generate_report(run.id, %{summary: "..."})
  """

  alias Prismatic.Repo

  alias Prismatic.Investigations.Storage.{
    CaseStorage,
    EpistemicReportStorage,
    EpistemicRunStorage,
    IRResultStorage
  }

  alias Prismatic.Investigations.{Case, EpistemicReport, EpistemicRun, IRResult}

  @type case_id :: Ecto.UUID.t()
  @type run_id :: Ecto.UUID.t()

  ## Case Operations

  @doc """
  Create new investigation case.

  ## Examples

      iex> Storage.create_case(%{identifier: "test@example.com", identifier_type: :email})
      {:ok, %Case{}}

      iex> Storage.create_case(%{identifier: "test@example.com", identifier_type: :email, title: "Email Investigation"})
      {:ok, %Case{}}
  """
  @spec create_case(map()) :: {:ok, Case.t()} | {:error, Ecto.Changeset.t()}
  defdelegate create_case(attrs), to: CaseStorage, as: :create

  @doc """
  Get case by ID.

  ## Examples

      iex> Storage.get_case(case_id)
      {:ok, %Case{}}

      iex> Storage.get_case("nonexistent")
      {:error, :not_found}
  """
  @spec get_case(case_id()) :: {:ok, Case.t()} | {:error, :not_found}
  defdelegate get_case(id), to: CaseStorage, as: :get

  @doc """
  Find case by identifier.

  ## Examples

      iex> Storage.find_case_by_identifier("test@example.com", :email)
      {:ok, %Case{}}
  """
  @spec find_case_by_identifier(String.t(), Case.identifier_type()) ::
          {:ok, Case.t()} | {:error, :not_found}
  defdelegate find_case_by_identifier(identifier, type), to: CaseStorage, as: :find_by_identifier

  @doc """
  Search cases by text query.

  ## Examples

      iex> Storage.search_cases("email investigation")
      [%Case{}, ...]
  """
  @spec search_cases(String.t(), keyword()) :: [Case.t()]
  defdelegate search_cases(query, opts \\ []), to: CaseStorage, as: :search

  ## Epistemic Run Operations

  @doc """
  Start new epistemic run for case.

  ## Examples

      iex> Storage.start_epistemic_run(case_id)
      {:ok, %EpistemicRun{status: :initializing}}

      iex> Storage.start_epistemic_run(case_id, %{metadata: %{priority: "high"}})
      {:ok, %EpistemicRun{}}
  """
  @spec start_epistemic_run(case_id(), map()) :: {:ok, EpistemicRun.t()} | {:error, term()}
  def start_epistemic_run(case_id, attrs \\ %{}) do
    attrs = Map.put(attrs, :case_id, case_id)

    Repo.transaction(fn ->
      # Create run
      {:ok, run} = EpistemicRunStorage.create(attrs)

      # Start immediately
      {:ok, started_run} = EpistemicRunStorage.start(run.id)

      started_run
    end)
  end

  @doc """
  Update run progress with real-time broadcasting.

  ## Examples

      iex> Storage.update_run_progress(run_id, :collecting, 50)
      {:ok, %EpistemicRun{}}

      iex> Storage.update_run_progress(run_id, :collecting, 50, %{agents_active: ["osint-1"]})
      {:ok, %EpistemicRun{}}
  """
  @spec update_run_progress(run_id(), EpistemicRun.phase(), integer(), map()) ::
          {:ok, EpistemicRun.t()} | {:error, term()}
  @spec update_run_progress(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_run_progress(run_id, phase, completion_pct, extra_progress \\ %{}) do
    EpistemicRunStorage.update_progress(run_id, phase, completion_pct, extra_progress)
  end

  @doc """
  Complete epistemic run.

  ## Examples

      iex> Storage.complete_run(run_id)
      {:ok, %EpistemicRun{status: :completed}}
  """
  @spec complete_run(run_id()) :: {:ok, EpistemicRun.t()} | {:error, term()}
  defdelegate complete_run(run_id), to: EpistemicRunStorage, as: :complete

  @doc """
  Get active run for case (if any).

  ## Examples

      iex> Storage.get_active_run_for_case(case_id)
      {:ok, %EpistemicRun{}}

      iex> Storage.get_active_run_for_case(case_id)
      {:error, :no_active_run}
  """
  @spec get_active_run_for_case(case_id()) :: {:ok, EpistemicRun.t()} | {:error, :no_active_run}
  defdelegate get_active_run_for_case(case_id), to: EpistemicRunStorage, as: :get_active_run

  ## IR Results Operations

  @doc """
  Add single IR result to run.

  ## Examples

      iex> Storage.add_ir_result(run_id, %{
      ...>   agent_id: "osint-1",
      ...>   artifact_type: :osint_data,
      ...>   confidence: 0.9,
      ...>   data: %{result: "value"}
      ...> })
      {:ok, %IRResult{}}
  """
  @spec add_ir_result(run_id(), map()) :: {:ok, IRResult.t()} | {:error, Ecto.Changeset.t()}
  def add_ir_result(run_id, result_attrs) do
    attrs = Map.put(result_attrs, :run_id, run_id)
    IRResultStorage.create(attrs)
  end

  @doc """
  Add multiple IR results efficiently.

  ## Examples

      iex> Storage.add_ir_results(run_id, [
      ...>   %{agent_id: "osint-1", artifact_type: :osint_data, confidence: 0.9, data: %{}},
      ...>   %{agent_id: "osint-2", artifact_type: :analysis, confidence: 0.8, data: %{}}
      ...> ])
      {:ok, 2}
  """
  @spec add_ir_results(run_id(), [map()]) :: {:ok, integer()} | {:error, [Ecto.Changeset.t()]}
  def add_ir_results(run_id, results_attrs) do
    results_with_run_id =
      Enum.map(results_attrs, fn attrs ->
        Map.put(attrs, :run_id, run_id)
      end)

    IRResultStorage.batch_create(results_with_run_id)
  end

  @doc """
  Get run statistics.

  ## Examples

      iex> Storage.get_run_statistics(run_id)
      %{total_artifacts: 42, avg_confidence: 0.85, agents_count: 5}
  """
  @spec get_run_statistics(run_id()) :: map()
  defdelegate get_run_statistics(run_id), to: IRResultStorage, as: :get_run_stats

  ## Report Operations

  @doc """
  Generate report for completed run.

  ## Examples

      iex> Storage.generate_report(run_id, %{
      ...>   summary: "Investigation completed successfully",
      ...>   sections: [%{title: "Findings", content: "...", confidence: 0.9}]
      ...> })
      {:ok, %EpistemicReport{}}
  """
  @spec generate_report(run_id(), map()) :: {:ok, EpistemicReport.t()} | {:error, term()}
  def generate_report(run_id, report_attrs) do
    with {:ok, run} <- EpistemicRunStorage.get(run_id) do
      attrs =
        Map.merge(report_attrs, %{
          case_id: run.case_id,
          run_id: run_id
        })

      EpistemicReportStorage.create(attrs)
    end
  end

  @doc """
  Export report in specified format.

  ## Examples

      iex> Storage.export_report(report_id, :markdown)
      {:ok, "# Epistemic OSINT Report\\n..."}

      iex> Storage.export_report(report_id, :json)
      {:ok, %{summary: "...", sections: [...]}}
  """
  @spec export_report(Ecto.UUID.t(), EpistemicReport.export_format()) ::
          {:ok, String.t() | binary() | map()} | {:error, term()}
  defdelegate export_report(report_id, format), to: EpistemicReportStorage, as: :export

  ## Composite Operations

  @doc """
  Find or create case by identifier.

  ## Examples

      iex> Storage.find_or_create_case("test@example.com", :email, %{title: "Investigation"})
      {:ok, %Case{}, :found | :created}
  """
  @spec find_or_create_case(String.t(), Case.identifier_type(), map()) ::
          {:ok, Case.t(), :found | :created} | {:error, Ecto.Changeset.t()}
  @spec find_or_create_case(term(), term(), term()) :: term() | nil
  def find_or_create_case(identifier, identifier_type, attrs \\ %{}) do
    case CaseStorage.find_by_identifier(identifier, identifier_type) do
      {:ok, existing_case} ->
        {:ok, existing_case, :found}

      {:error, :not_found} ->
        creation_attrs =
          Map.merge(attrs, %{
            identifier: identifier,
            identifier_type: identifier_type
          })

        case CaseStorage.create(creation_attrs) do
          {:ok, new_case} -> {:ok, new_case, :created}
          error -> error
        end
    end
  end

  @doc """
  Complete end-to-end investigation flow.

  Creates case (if needed), starts run, processes results, generates report.

  ## Examples

      iex> Storage.complete_investigation("test@example.com", :email, investigation_data)
      {:ok, %{case: %Case{}, run: %EpistemicRun{}, report: %EpistemicReport{}}}
  """
  @spec complete_investigation(String.t(), Case.identifier_type(), map()) ::
          {:ok, map()} | {:error, term()}
  @spec complete_investigation(term(), term(), term()) :: term()
  def complete_investigation(identifier, identifier_type, investigation_data) do
    Repo.transaction(fn ->
      # Find or create case
      {:ok, case, _status} =
        find_or_create_case(
          identifier,
          identifier_type,
          Map.get(investigation_data, :case_attrs, %{})
        )

      # Start run
      {:ok, run} =
        start_epistemic_run(
          case.id,
          Map.get(investigation_data, :run_attrs, %{})
        )

      # Add results if provided
      if results = Map.get(investigation_data, :results) do
        {:ok, _count} = add_ir_results(run.id, results)
      end

      # Complete run
      {:ok, completed_run} = complete_run(run.id)

      # Generate report
      {:ok, report} =
        generate_report(
          run.id,
          Map.get(investigation_data, :report_attrs) ||
            %{
              summary: "Investigation completed",
              sections: []
            }
        )

      %{
        case: case,
        run: completed_run,
        report: report
      }
    end)
  end

  ## Health and Monitoring

  @doc """
  Get system health statistics.

  ## Examples

      iex> Storage.health_check()
      %{
        total_cases: 1500,
        active_runs: 12,
        completed_runs_24h: 45,
        avg_run_duration_ms: 180_000
      }
  """
  @spec health_check() :: map()
  def health_check do
    import Ecto.Query

    # Total cases
    total_cases = Repo.aggregate(Case, :count)

    # Active runs
    # GOLF PHASE 3 FIX: Use atoms for Ecto.Enum, not strings
    active_runs =
      from(r in EpistemicRun,
        where:
          r.status in [
            :pending,
            :initializing,
            :collecting,
            :analyzing,
            :validating,
            :synthesizing
          ]
      )
      |> Repo.aggregate(:count)

    # Completed runs in last 24h
    twenty_four_hours_ago =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-24, :hour)

    completed_runs_24h =
      from(r in EpistemicRun,
        where: r.status == :completed and r.completed_at > ^twenty_four_hours_ago
      )
      |> Repo.aggregate(:count)

    # Average run duration
    avg_duration =
      from(r in EpistemicRun,
        where: not is_nil(r.duration_ms),
        select: avg(r.duration_ms)
      )
      |> Repo.one() || 0

    %{
      total_cases: total_cases,
      active_runs: active_runs,
      completed_runs_24h: completed_runs_24h,
      avg_run_duration_ms: round(avg_duration)
    }
  end
end
