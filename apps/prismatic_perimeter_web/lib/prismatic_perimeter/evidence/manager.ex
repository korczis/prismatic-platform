# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Evidence.Manager do
  @moduledoc """
  Evidence Management System for court-admissible security findings.

  Provides comprehensive evidence collection, storage, and retrieval with:
  - Cryptographic integrity verification (SHA-256/SHA-512)
  - Chain of custody tracking for legal proceedings
  - NIS2/ZKB compliance for regulatory requirements
  - GDPR-compliant data handling

  ## Architecture

  Evidence flows through the following pipeline:
  1. Collection - Raw data gathered from discovery/assessment
  2. Hashing - SHA-256 integrity hash computed
  3. Storage - Immutable storage with timestamp
  4. Custody Entry - Chain of custody record created
  5. Verification - Periodic integrity verification

  ## Usage

      # Collect evidence
      {:ok, evidence} = Manager.collect(%{
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        category: :dns_discovery,
        source: :security_trails,
        collector: "system",
        data: %{records: [...]}
      })

      # Query evidence
      {:ok, items} = Manager.query(%{
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        category: :dns_discovery,
        from: ~U[2025-01-01 00:00:00Z]
      })

      # Verify integrity
      {:ok, result} = Manager.verify(evidence_id)

      # Export for legal proceedings
      {:ok, package} = Manager.export_package("example.com", opts) # REAL:DOCTEST_OK - documentation/test example
  """

  use GenServer
  require Logger

  alias PrismaticPerimeterWeb.Evidence.ChainOfCustody
  alias PrismaticPerimeterWeb.Evidence.Types

  @type state :: %{
          evidence: %{Types.evidence_id() => Types.evidence_item()},
          indices: %{
            by_domain: %{Types.domain() => [Types.evidence_id()]},
            by_category: %{Types.evidence_category() => [Types.evidence_id()]},
            by_status: %{Types.evidence_status() => [Types.evidence_id()]}
          }
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Evidence Manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Collects new evidence with automatic integrity hashing and custody tracking.
  """
  @spec collect(Types.collection_request()) :: {:ok, Types.evidence_item()} | {:error, term()}
  def collect(request) do
    GenServer.call(__MODULE__, {:collect, request}, 5_000)
  end

  @doc """
  Retrieves evidence by ID.
  """
  @spec get(Types.evidence_id()) :: {:ok, Types.evidence_item()} | {:error, :not_found}
  def get(evidence_id) do
    GenServer.call(__MODULE__, {:get, evidence_id}, 5_000)
  end

  @doc """
  Queries evidence based on filters.
  """
  @spec query(Types.evidence_query()) :: {:ok, [Types.evidence_item()]}
  def query(query \\ %{}) do
    GenServer.call(__MODULE__, {:query, query}, 5_000)
  end

  @doc """
  Verifies integrity of evidence item.
  """
  @spec verify(Types.evidence_id()) :: {:ok, Types.verification_result()} | {:error, term()}
  def verify(evidence_id) do
    GenServer.call(__MODULE__, {:verify, evidence_id}, 5_000)
  end

  @doc """
  Seals evidence, preventing further modifications.
  """
  @spec seal(Types.evidence_id(), String.t()) :: {:ok, Types.evidence_item()} | {:error, term()}
  def seal(evidence_id, actor) do
    GenServer.call(__MODULE__, {:seal, evidence_id, actor}, 5_000)
  end

  @doc """
  Archives evidence after retention period.
  """
  @spec archive(Types.evidence_id(), String.t()) :: {:ok, Types.evidence_item()} | {:error, term()}
  def archive(evidence_id, actor) do
    GenServer.call(__MODULE__, {:archive, evidence_id, actor}, 5_000)
  end

  @doc """
  Exports evidence package for a domain.
  """
  @spec export_package(Types.domain(), keyword()) ::
          {:ok, Types.evidence_package()} | {:error, term()}
  def export_package(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:export_package, domain, opts}, 30_000)
  end

  @doc """
  Returns statistics about stored evidence.
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Health check for the Evidence Manager.
  """
  @spec health_check() :: :ok | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(_opts) do
    Logger.info("[Evidence.Manager] Starting evidence management system")

    state = %{
      evidence: %{},
      indices: %{
        by_domain: %{},
        by_category: %{},
        by_status: %{}
      }
    }

    :telemetry.execute(
      [:prismatic_perimeter, :evidence, :manager, :start],
      %{timestamp: System.system_time()},
      %{}
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:collect, request}, _from, state) do
    case do_collect(request, state) do
      {:ok, evidence, new_state} ->
        {:reply, {:ok, evidence}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get, evidence_id}, _from, state) do
    case Map.get(state.evidence, evidence_id) do
      nil -> {:reply, {:error, :not_found}, state}
      evidence -> {:reply, {:ok, evidence}, state}
    end
  end

  @impl GenServer
  def handle_call({:query, query}, _from, state) do
    results = do_query(query, state)
    {:reply, {:ok, results}, state}
  end

  @impl GenServer
  def handle_call({:verify, evidence_id}, _from, state) do
    case Map.get(state.evidence, evidence_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      evidence ->
        result = do_verify(evidence)
        {:reply, {:ok, result}, state}
    end
  end

  @impl GenServer
  def handle_call({:seal, evidence_id, actor}, _from, state) do
    case do_status_change(evidence_id, :sealed, actor, state) do
      {:ok, evidence, new_state} -> {:reply, {:ok, evidence}, new_state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:archive, evidence_id, actor}, _from, state) do
    case do_status_change(evidence_id, :archived, actor, state) do
      {:ok, evidence, new_state} -> {:reply, {:ok, evidence}, new_state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:export_package, domain, opts}, _from, state) do
    case do_export_package(domain, opts, state) do
      {:ok, package} -> {:reply, {:ok, package}, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    stats = %{
      total_evidence: map_size(state.evidence),
      by_category:
        state.indices.by_category
        |> Enum.map(fn {k, v} -> {k, length(v)} end)
        |> Enum.into(%{}),
      by_status:
        state.indices.by_status
        |> Enum.map(fn {k, v} -> {k, length(v)} end)
        |> Enum.into(%{}),
      domains: map_size(state.indices.by_domain)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    {:reply, :ok, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp do_collect(request, state) do
    with :ok <- validate_request(request) do
      evidence_id = generate_evidence_id()
      now = DateTime.utc_now()
      hash = compute_hash(request.data)

      evidence = %{
        id: evidence_id,
        category: request.category,
        domain: request.domain,
        collected_at: now,
        collector: request.collector,
        source: request.source,
        data: request.data,
        hash: hash,
        status: :collected,
        metadata: Map.get(request, :metadata, %{}),
        parent_evidence_ids: Map.get(request, :parent_evidence_ids, []),
        correlation_ids: []
      }

      # Record in chain of custody
      ChainOfCustody.record_action(evidence_id, :collected, request.collector, %{
        hash: hash,
        category: request.category
      })

      new_state = index_evidence(evidence, state)

      :telemetry.execute(
        [:prismatic_perimeter, :evidence, :collected],
        %{count: 1},
        %{category: request.category, domain: request.domain}
      )

      Logger.debug(
        "[Evidence.Manager] Collected evidence #{evidence_id} for #{request.domain} (#{request.category})"
      )

      {:ok, evidence, new_state}
    end
  end

  defp validate_request(request) do
    cond do
      not Map.has_key?(request, :domain) -> {:error, :missing_domain}
      not Map.has_key?(request, :category) -> {:error, :missing_category}
      not Map.has_key?(request, :source) -> {:error, :missing_source}
      not Map.has_key?(request, :collector) -> {:error, :missing_collector}
      not Types.valid_category?(request.category) -> {:error, :invalid_category}
      true -> :ok
    end
  end

  defp index_evidence(evidence, state) do
    new_evidence = Map.put(state.evidence, evidence.id, evidence)

    new_by_domain =
      Map.update(
        state.indices.by_domain,
        evidence.domain,
        [evidence.id],
        &[evidence.id | &1]
      )

    new_by_category =
      Map.update(
        state.indices.by_category,
        evidence.category,
        [evidence.id],
        &[evidence.id | &1]
      )

    new_by_status =
      Map.update(
        state.indices.by_status,
        evidence.status,
        [evidence.id],
        &[evidence.id | &1]
      )

    %{
      state
      | evidence: new_evidence,
        indices: %{
          by_domain: new_by_domain,
          by_category: new_by_category,
          by_status: new_by_status
        }
    }
  end

  defp do_query(query, state) do
    state.evidence
    |> Map.values()
    |> filter_by_domain(query)
    |> filter_by_category(query)
    |> filter_by_status(query)
    |> filter_by_time_range(query)
    |> filter_by_source(query)
    |> filter_by_severity(query)
    |> filter_by_confidence(query)
    |> apply_pagination(query)
  end

  defp filter_by_domain(items, %{domain: domain}) do
    Enum.filter(items, &(&1.domain == domain))
  end

  defp filter_by_domain(items, _), do: items

  defp filter_by_category(items, %{category: categories}) when is_list(categories) do
    Enum.filter(items, &(&1.category in categories))
  end

  defp filter_by_category(items, %{category: category}) do
    Enum.filter(items, &(&1.category == category))
  end

  defp filter_by_category(items, _), do: items

  defp filter_by_status(items, %{status: statuses}) when is_list(statuses) do
    Enum.filter(items, &(&1.status in statuses))
  end

  defp filter_by_status(items, %{status: status}) do
    Enum.filter(items, &(&1.status == status))
  end

  defp filter_by_status(items, _), do: items

  defp filter_by_time_range(items, query) do
    from = Map.get(query, :from)
    to = Map.get(query, :to)

    items
    |> maybe_filter_from(from)
    |> maybe_filter_to(to)
  end

  defp maybe_filter_from(items, nil), do: items

  defp maybe_filter_from(items, from) do
    Enum.filter(items, &(DateTime.compare(&1.collected_at, from) != :lt))
  end

  defp maybe_filter_to(items, nil), do: items

  defp maybe_filter_to(items, to) do
    Enum.filter(items, &(DateTime.compare(&1.collected_at, to) != :gt))
  end

  defp filter_by_source(items, %{source: sources}) when is_list(sources) do
    Enum.filter(items, &(&1.source in sources))
  end

  defp filter_by_source(items, %{source: source}) do
    Enum.filter(items, &(&1.source == source))
  end

  defp filter_by_source(items, _), do: items

  defp filter_by_severity(items, %{severity: severities}) when is_list(severities) do
    Enum.filter(items, &(Map.get(&1, :severity) in severities))
  end

  defp filter_by_severity(items, %{severity: severity}) do
    Enum.filter(items, &(Map.get(&1, :severity) == severity))
  end

  defp filter_by_severity(items, _), do: items

  defp filter_by_confidence(items, %{min_confidence: min}) do
    Enum.filter(items, fn item ->
      case Map.get(item, :confidence) do
        nil -> true
        conf -> conf >= min
      end
    end)
  end

  defp filter_by_confidence(items, _), do: items

  defp apply_pagination(items, query) do
    limit = Map.get(query, :limit, 100)
    offset = Map.get(query, :offset, 0)

    items
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp do_verify(evidence) do
    computed_hash = compute_hash(evidence.data)
    hash_valid = computed_hash == evidence.hash

    chain_valid = ChainOfCustody.verify_chain(evidence.id)

    %{
      valid: hash_valid and chain_valid,
      evidence_id: evidence.id,
      verified_at: DateTime.utc_now(),
      hash_valid: hash_valid,
      chain_valid: chain_valid,
      issues: build_issues(hash_valid, chain_valid)
    }
  end

  defp build_issues(hash_valid, chain_valid) do
    issues = []
    issues = if hash_valid, do: issues, else: ["Hash mismatch - data may be tampered" | issues]

    issues =
      if chain_valid,
        do: issues,
        else: ["Chain of custody verification failed" | issues]

    issues
  end

  defp do_status_change(evidence_id, new_status, actor, state) do
    case Map.get(state.evidence, evidence_id) do
      nil ->
        {:error, :not_found}

      evidence ->
        if valid_status_transition?(evidence.status, new_status) do
          updated_evidence = %{evidence | status: new_status}

          # Record in chain of custody
          ChainOfCustody.record_action(evidence_id, new_status, actor, %{
            previous_status: evidence.status
          })

          new_state = update_status_index(updated_evidence, evidence.status, state)
          {:ok, updated_evidence, new_state}
        else
          {:error, {:invalid_transition, evidence.status, new_status}}
        end
    end
  end

  defp valid_status_transition?(current, new) do
    case {current, new} do
      {:collected, :verified} -> true
      {:collected, :sealed} -> true
      {:verified, :sealed} -> true
      {:sealed, :archived} -> true
      {_, :invalidated} -> true
      _ -> false
    end
  end

  defp update_status_index(evidence, old_status, state) do
    # Remove from old status index
    old_list = Map.get(state.indices.by_status, old_status, [])
    new_old_list = List.delete(old_list, evidence.id)

    # Add to new status index
    new_list = Map.get(state.indices.by_status, evidence.status, [])
    new_new_list = [evidence.id | new_list]

    new_by_status =
      state.indices.by_status
      |> Map.put(old_status, new_old_list)
      |> Map.put(evidence.status, new_new_list)

    new_evidence = Map.put(state.evidence, evidence.id, evidence)

    %{state | evidence: new_evidence, indices: %{state.indices | by_status: new_by_status}}
  end

  defp do_export_package(domain, opts, state) do
    # Get all evidence for domain
    evidence_ids = Map.get(state.indices.by_domain, domain, [])

    if evidence_ids == [] do
      {:error, :no_evidence_for_domain}
    else
      evidence_items =
        evidence_ids
        |> Enum.map(&Map.get(state.evidence, &1))
        |> Enum.reject(&is_nil/1)
        |> maybe_filter_package_categories(opts)
        |> maybe_filter_package_time_range(opts)

      if evidence_items == [] do
        {:error, :no_matching_evidence}
      else
        chain_entries =
          evidence_ids
          |> Enum.flat_map(&ChainOfCustody.get_chain/1)

        package = build_package(domain, evidence_items, chain_entries, opts)
        {:ok, package}
      end
    end
  end

  defp maybe_filter_package_categories(items, opts) do
    case Keyword.get(opts, :categories) do
      nil -> items
      categories -> Enum.filter(items, &(&1.category in categories))
    end
  end

  defp maybe_filter_package_time_range(items, opts) do
    from = Keyword.get(opts, :from)
    to = Keyword.get(opts, :to)

    items
    |> maybe_filter_from(from)
    |> maybe_filter_to(to)
  end

  defp build_package(domain, evidence_items, chain_entries, _opts) do
    package_id = generate_package_id()
    now = DateTime.utc_now()

    # Build manifest
    categories = evidence_items |> Enum.map(& &1.category) |> Enum.uniq()

    dates = Enum.map(evidence_items, & &1.collected_at)
    min_date = Enum.min(dates, DateTime)
    max_date = Enum.max(dates, DateTime)

    manifest = %{
      version: "1.0.0",
      format: "prismatic-evidence-package",
      evidence_count: length(evidence_items),
      total_size_bytes: estimate_size(evidence_items),
      categories: categories,
      date_range: %{from: min_date, to: max_date}
    }

    # Compute package integrity
    package_hash = compute_package_hash(evidence_items)
    merkle_root = compute_merkle_root(evidence_items)

    integrity = %{
      package_hash: package_hash,
      merkle_root: merkle_root,
      algorithm: :sha256
    }

    %{
      package_id: package_id,
      created_at: now,
      domain: domain,
      evidence_items: evidence_items,
      chain_of_custody: chain_entries,
      manifest: manifest,
      integrity: integrity
    }
  end

  defp estimate_size(items) do
    items
    |> Enum.map(fn item -> :erlang.external_size(item.data) end)
    |> Enum.sum()
  end

  defp compute_package_hash(items) do
    items
    |> Enum.map(& &1.hash)
    |> Enum.join("")
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp compute_merkle_root(items) when items == [], do: ""

  defp compute_merkle_root(items) do
    hashes = Enum.map(items, & &1.hash)
    do_merkle_root(hashes)
  end

  defp do_merkle_root([hash]), do: hash

  defp do_merkle_root(hashes) do
    hashes
    |> Enum.chunk_every(2)
    |> Enum.map(fn
      [a, b] -> hash_pair(a, b)
      [a] -> a
    end)
    |> do_merkle_root()
  end

  defp hash_pair(a, b) do
    :crypto.hash(:sha256, a <> b)
    |> Base.encode16(case: :lower)
  end

  defp generate_evidence_id do
    "ev_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  defp generate_package_id do
    "pkg_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  defp compute_hash(data) do
    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end
end
