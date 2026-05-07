defmodule PrismaticPresales.CaseManager do
  @moduledoc """
  Presales case management system.

  Handles creation, tracking, and management of presales cases
  with structured directory organization and metadata management.

  ## Case Structure

      cases/YYYY/QX/{case-slug}/
      ├── README.md              # Case overview
      ├── _metadata.yaml         # Structured metadata
      ├── _links.yaml            # Cross-references
      ├── 01-inputs/             # Original documents
      ├── 02-analysis/           # Assessment files
      ├── 03-research/           # Competitive intel
      ├── 04-pricing/            # Pricing strategy
      ├── 05-proposals/          # Client deliverables
      ├── 06-communications/     # Email/meeting notes
      ├── 07-contracts/          # Legal documents
      └── 08-outcome/            # Win/loss analysis
  """

  use GenServer

  require Logger

  # ENFORCED: All presales cases MUST be saved to data/ folder
  # This ensures persistent storage and separation from code
  @data_root "data/presales"
  @cases_dir "data/presales/cases"
  @investigations_dir "data/presales/investigations"
  @subdirs [
    "01-inputs",
    "02-analysis",
    "03-research",
    "04-pricing",
    "05-proposals",
    "06-communications",
    "07-contracts",
    "08-outcome"
  ]

  defstruct [:cases_index, :active_case]

  @type t :: %__MODULE__{
          cases_index: map() | nil,
          active_case: String.t() | nil
        }

  # Client API

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new presales case.

  ## Options

  - `:client` - Client name
  - `:industry` - Industry sector
  - `:budget_range` - Budget range
  - `:timeline` - Timeline in weeks

  ## Returns

  `{:ok, case_path}` on success
  """
  @spec create(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def create(name, opts \\ []) do
    GenServer.call(__MODULE__, {:create, name, opts}, 5_000)
  end

  @doc """
  List all cases with optional filters.

  ## Options

  - `:status` - Filter by status (:active, :closed, :won, :lost)
  - `:year` - Filter by year
  - `:quarter` - Filter by quarter
  """
  @spec list(keyword()) :: {:ok, list(map())} | {:error, term()}
  def list(opts \\ []) do
    GenServer.call(__MODULE__, {:list, opts}, 5_000)
  end

  @doc """
  Get case status and progress.
  """
  @spec status(String.t()) :: {:ok, map()} | {:error, term()}
  def status(case_id) do
    GenServer.call(__MODULE__, {:status, case_id}, 5_000)
  end

  @doc """
  Run full analysis on a case.

  ## Options

  - `:depth` - :full or :quick
  - `:focus` - :technical, :competitive, :pricing, :all
  """
  @spec analyze(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(case_id, opts \\ []) do
    GenServer.call(__MODULE__, {:analyze, case_id, opts}, 300_000)
  end

  @doc """
  Update case metadata.
  """
  @spec update(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def update(case_id, updates) do
    GenServer.call(__MODULE__, {:update, case_id, updates}, 5_000)
  end

  @doc """
  Close a case with outcome.

  ## Options

  - `:outcome` - :won, :lost, :no_decision
  - `:value` - Actual value (if won)
  - `:notes` - Closing notes
  """
  @spec close(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def close(case_id, opts \\ []) do
    GenServer.call(__MODULE__, {:close, case_id, opts}, 5_000)
  end

  @doc """
  Save an investigation/due diligence report to the data folder.

  ENFORCED: All investigations are saved to data/presales/investigations/

  ## Parameters

  - `target` - Investigation target name (e.g., "rb2b", "company-name")
  - `report` - The report content (string or map)
  - `opts` - Options:
    - `:type` - :due_diligence, :competitive, :market_research (default: :due_diligence)
    - `:format` - :markdown, :json, :yaml (default: :markdown)

  ## Returns

  `{:ok, file_path}` on success
  """
  @spec save_investigation(String.t(), String.t() | map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def save_investigation(target, report, opts \\ []) do
    GenServer.call(__MODULE__, {:save_investigation, target, report, opts}, 5_000)
  end

  @doc """
  List all saved investigations.
  """
  @spec list_investigations(keyword()) :: {:ok, list(map())} | {:error, term()}
  def list_investigations(opts \\ []) do
    GenServer.call(__MODULE__, {:list_investigations, opts}, 5_000)
  end

  @doc """
  Get the data directory path (for external use).
  """
  @spec get_data_path() :: String.t()
  def get_data_path, do: @data_root

  @doc """
  Get the investigations directory path.
  """
  @spec get_investigations_path() :: String.t()
  def get_investigations_path, do: @investigations_dir

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Presales Case Manager")

    # ENFORCED: Ensure data directories exist
    ensure_data_directories!()

    state = %__MODULE__{
      cases_index: %{},
      active_case: nil
    }

    # Load existing cases index
    state = load_cases_index(state)

    {:ok, state}
  end

  # ENFORCED: Data directory initialization
  defp ensure_data_directories! do
    Logger.info("Ensuring presales data directories exist at: #{@data_root}")

    # Create all required directories
    [@data_root, @cases_dir, @investigations_dir]
    |> Enum.each(fn dir ->
      case File.mkdir_p(dir) do
        :ok ->
          Logger.debug("Directory ensured: #{dir}")

        {:error, reason} ->
          Logger.error("Failed to create directory #{dir}: #{inspect(reason)}")
          raise "Cannot create required data directory: #{dir}"
      end
    end)

    # Write .gitkeep files to ensure directories are tracked
    [@cases_dir, @investigations_dir]
    |> Enum.each(fn dir ->
      gitkeep = Path.join(dir, ".gitkeep")

      if !File.exists?(gitkeep) do
        File.write!(gitkeep, "# Keep this directory in git\n")
      end
    end)

    :ok
  end

  @impl true
  def handle_call({:create, name, opts}, _from, state) do
    case do_create_case(name, opts) do
      {:ok, case_path, metadata} ->
        # Update index
        new_index = Map.put(state.cases_index, metadata.case_id, metadata)
        new_state = %{state | cases_index: new_index}
        {:reply, {:ok, case_path}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:list, opts}, _from, state) do
    cases =
      state.cases_index
      |> Map.values()
      |> filter_cases(opts)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, {:ok, cases}, state}
  end

  @impl true
  def handle_call({:status, case_id}, _from, state) do
    case Map.get(state.cases_index, case_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      metadata ->
        progress = calculate_progress(metadata)
        status = Map.put(metadata, :progress, progress)
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:analyze, case_id, opts}, _from, state) do
    case Map.get(state.cases_index, case_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      metadata ->
        result = do_analyze(metadata, opts)
        # Update metadata with analysis results
        updated_metadata =
          Map.merge(metadata, %{
            status: "analysis_complete",
            opportunity_score: result.opportunity_score,
            updated_at: DateTime.utc_now()
          })

        new_index = Map.put(state.cases_index, case_id, updated_metadata)
        {:reply, {:ok, result}, %{state | cases_index: new_index}}
    end
  end

  @impl true
  def handle_call({:update, case_id, updates}, _from, state) do
    case Map.get(state.cases_index, case_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      metadata ->
        updated_metadata =
          Map.merge(metadata, updates)
          |> Map.put(:updated_at, DateTime.utc_now())

        new_index = Map.put(state.cases_index, case_id, updated_metadata)
        {:reply, {:ok, updated_metadata}, %{state | cases_index: new_index}}
    end
  end

  @impl true
  def handle_call({:close, case_id, opts}, _from, state) do
    case Map.get(state.cases_index, case_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      metadata ->
        outcome = Keyword.get(opts, :outcome, :no_decision)
        value = Keyword.get(opts, :value)
        notes = Keyword.get(opts, :notes, "")

        updated_metadata =
          Map.merge(metadata, %{
            status: "closed",
            outcome: outcome,
            actual_value: value,
            closing_notes: notes,
            closed_at: DateTime.utc_now(),
            updated_at: DateTime.utc_now()
          })

        new_index = Map.put(state.cases_index, case_id, updated_metadata)
        {:reply, {:ok, updated_metadata}, %{state | cases_index: new_index}}
    end
  end

  @impl true
  def handle_call({:save_investigation, target, report, opts}, _from, state) do
    case do_save_investigation(target, report, opts) do
      {:ok, file_path} ->
        Logger.info("Investigation saved: #{file_path}")
        {:reply, {:ok, file_path}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:list_investigations, _opts}, _from, state) do
    case File.ls(@investigations_dir) do
      {:ok, files} ->
        investigations =
          files
          |> Enum.filter(&(not String.starts_with?(&1, ".")))
          |> Enum.map(fn file ->
            path = Path.join(@investigations_dir, file)
            stat = File.stat!(path)

            %{
              name: file,
              path: path,
              size: stat.size,
              modified_at: stat.mtime
            }
          end)
          |> Enum.sort_by(& &1.modified_at, {:desc, NaiveDateTime})

        {:reply, {:ok, investigations}, state}

      {:error, :enoent} ->
        {:reply, {:ok, []}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  # Private functions

  defp do_create_case(name, opts) do
    case_slug = slugify(name)
    {year, quarter} = get_current_quarter()
    case_path = Path.join([@cases_dir, year, quarter, case_slug])

    # Create directory structure
    with :ok <- create_directories(case_path),
         metadata = build_metadata(case_slug, name, opts),
         :ok <- write_readme(case_path, metadata),
         :ok <- write_metadata(case_path, metadata) do
      {:ok, case_path, metadata}
    end
  end

  defp create_directories(case_path) do
    # Create main directory
    File.mkdir_p!(case_path)

    # Create subdirectories
    Enum.each(@subdirs, fn subdir ->
      File.mkdir_p!(Path.join(case_path, subdir))
    end)

    :ok
  rescue
    e -> {:error, e}
  end

  defp build_metadata(case_slug, name, opts) do
    %{
      case_id: case_slug,
      case_name: name,
      client: Keyword.get(opts, :client, "Unknown"),
      industry: Keyword.get(opts, :industry, :other),
      budget_range: Keyword.get(opts, :budget_range),
      timeline_weeks: Keyword.get(opts, :timeline),
      status: "analyzing",
      owner: "presales-coordinator",
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      opportunity_score: nil,
      confidence_score: nil,
      estimated_value: nil
    }
  end

  defp write_readme(case_path, metadata) do
    content = """
    # #{metadata.case_name}

    **Case ID**: #{metadata.case_id}
    **Client**: #{metadata.client}
    **Industry**: #{metadata.industry}
    **Created**: #{DateTime.to_date(metadata.created_at)}
    **Status**: #{metadata.status}
    **Owner**: #{metadata.owner}

    ## Overview

    [Add case overview here]

    ## Quick Links

    - [Initial Assessment](02-analysis/initial-assessment.md)
    - [Technical Fit](02-analysis/technical-fit.md)
    - [Competitive Landscape](03-research/competitive-landscape.md)
    - [Pricing Options](04-pricing/pricing-options.md)
    - [Proposal Draft](05-proposals/proposal-draft.md)

    ## Progress

    - [ ] Initial Assessment
    - [ ] Technical Assessment
    - [ ] Competitive Research
    - [ ] Pricing Strategy
    - [ ] Proposal Draft

    ---
    *Created by Prismatic Presales*
    """

    File.write(Path.join(case_path, "README.md"), content)
  end

  defp write_metadata(case_path, metadata) do
    yaml_content = """
    case_id: "#{metadata.case_id}"
    case_name: "#{metadata.case_name}"
    client: "#{metadata.client}"
    industry: "#{metadata.industry}"
    status: "#{metadata.status}"
    owner: "#{metadata.owner}"
    created_at: "#{DateTime.to_iso8601(metadata.created_at)}"
    updated_at: "#{DateTime.to_iso8601(metadata.updated_at)}"
    opportunity_score: null
    confidence_score: null
    estimated_value: null
    """

    File.write(Path.join(case_path, "_metadata.yaml"), yaml_content)
  end

  defp load_cases_index(state) do
    # In production, would scan cases directory
    # For now, return empty index
    state
  end

  defp filter_cases(cases, opts) do
    cases
    |> filter_by_status(Keyword.get(opts, :status))
    |> filter_by_year(Keyword.get(opts, :year))
  end

  defp filter_by_status(cases, nil), do: cases
  defp filter_by_status(cases, status), do: Enum.filter(cases, &(&1.status == status))

  defp filter_by_year(cases, nil), do: cases

  defp filter_by_year(cases, year) do
    Enum.filter(cases, fn c ->
      c.created_at.year == year
    end)
  end

  defp calculate_progress(metadata) do
    # Calculate progress based on completed phases
    phases = [
      :initial_assessment,
      :technical_assessment,
      :competitive_research,
      :pricing_strategy,
      :proposal_draft
    ]

    completed =
      Enum.count(phases, fn phase ->
        Map.get(metadata, phase) != nil
      end)

    %{
      completed: completed,
      total: length(phases),
      percentage: round(completed / length(phases) * 100)
    }
  end

  defp do_analyze(metadata, opts) do
    depth = Keyword.get(opts, :depth, :full)

    # Get opportunity score
    {:ok, score_result} =
      PrismaticPresales.OpportunityScorer.predict_score(%{
        client_size: :sme,
        industry: metadata.industry,
        budget_range: metadata.budget_range || 100_000,
        timeline_weeks: metadata.timeline_weeks || 24,
        technology_stack: [],
        requirements_complexity: 5,
        competition_level: 3,
        relationship_strength: 3,
        strategic_value: 3
      })

    # Get competitive intelligence
    {:ok, competitive_result} =
      PrismaticPresales.CompetitiveIntelligence.research(
        metadata.case_name,
        depth: depth
      )

    %{
      case_id: metadata.case_id,
      depth: depth,
      opportunity_score: score_result.opportunity_score,
      recommendation: score_result.recommendation,
      risk_factors: score_result.risk_factors,
      competitive_analysis: competitive_result,
      analyzed_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp slugify(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
  end

  defp get_current_quarter do
    now = Date.utc_today()
    year = Integer.to_string(now.year)
    quarter = "Q#{div(now.month - 1, 3) + 1}"
    {year, quarter}
  end

  # ENFORCED: Save investigation to data/presales/investigations/
  defp do_save_investigation(target, report, opts) do
    type = Keyword.get(opts, :type, :due_diligence)
    format = Keyword.get(opts, :format, :markdown)

    # Generate filename with timestamp
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601(:basic) |> String.replace(~r/[:\-]/, "")
    slug = slugify(target)
    type_prefix = type |> Atom.to_string() |> String.replace("_", "-")

    extension =
      case format do
        :markdown -> "md"
        :json -> "json"
        :yaml -> "yaml"
        _ -> "md"
      end

    filename = "#{timestamp}-#{type_prefix}-#{slug}.#{extension}"
    file_path = Path.join(@investigations_dir, filename)

    # Convert report to string if needed
    content =
      case {report, format} do
        {report, :json} when is_map(report) ->
          Jason.encode!(report, pretty: true)

        {report, :yaml} when is_map(report) ->
          # Simple YAML serialization
          report
          |> Enum.map_join("\n", fn {k, v} -> "#{k}: #{inspect(v)}" end)

        {report, _} when is_binary(report) ->
          report

        {report, _} when is_map(report) ->
          # Convert map to markdown
          """
          # Investigation Report: #{target}

          **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
          **Type**: #{type}

          #{map_to_markdown(report)}
          """

        _ ->
          inspect(report)
      end

    # Write the file
    case File.write(file_path, content) do
      :ok ->
        Logger.info("ENFORCED: Investigation saved to data folder: #{file_path}")
        {:ok, file_path}

      {:error, reason} ->
        Logger.error("Failed to save investigation: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp map_to_markdown(map) when is_map(map) do
    map
    |> Enum.map_join("\n\n", fn {k, v} ->
      key = k |> to_string() |> String.replace("_", " ") |> String.capitalize()

      case v do
        v when is_map(v) ->
          "## #{key}\n\n#{map_to_markdown(v)}"

        v when is_list(v) ->
          items = Enum.map(v, &"- #{inspect(&1)}") |> Enum.join("\n")
          "## #{key}\n\n#{items}"

        _ ->
          "**#{key}**: #{inspect(v)}"
      end
    end)
  end
end
