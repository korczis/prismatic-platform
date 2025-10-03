defmodule Prismatic.OSINT.CaseManagement do
  @moduledoc """
  Business logic context for managing OSINT investigation cases.

  This module provides the primary API for creating, updating, and querying
  investigations in the Prismatic Platform. All operations automatically trigger
  Meilisearch synchronization via PostgreSQL triggers.

  ## Key Features

  - **Auto-case creation** from URL visits
  - **Duplicate detection** prevents redundant investigations
  - **Status lifecycle** management with validation
  - **Case correlation** links related investigations
  - **Search integration** via Meilisearch
  - **Audit trail** via investigation_events

  ## Examples

      # Create email investigation
      {:ok, investigation} = CaseManagement.create_email_investigation(
        "korczis@gmail.com",
        priority: :high,
        created_by: user_id
      )

      # Search investigations
      {:ok, results} = CaseManagement.search("korczis", limit: 20)

      # Get investigation with relations
      {:ok, investigation} = CaseManagement.get_investigation_with_relations(id)
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias Prismatic.OSINT.{Investigation, InvestigationEvent, InvestigationRelation}
  alias Prismatic.OSINT.MeilisearchConfig

  require Logger

  ## Investigation CRUD Operations

  @doc """
  Creates a new investigation.

  ## Parameters

  - `attrs` - Investigation attributes (target_type, target_value, etc.)

  ## Returns

  - `{:ok, investigation}` - Successfully created
  - `{:error, changeset}` - Validation failed

  ## Example

      iex> create_investigation(%{
      ...>   target_type: :email,
      ...>   target_value: "korczis@gmail.com",
      ...>   priority: :high
      ...> })
      {:ok, %Investigation{case_number: "CASE-2025-000123", ...}}
  """
  def create_investigation(attrs \\ %{}) do
    %Investigation{}
    |> Investigation.changeset(attrs)
    |> Repo.insert()
    |> tap(&log_investigation_event(&1, :created))
  end

  @doc """
  Creates a new email investigation with auto-duplicate detection.

  ## Parameters

  - `email` - Email address to investigate
  - `opts` - Optional parameters:
    - `:priority` - Investigation priority (default: :normal)
    - `:operation_profile` - Operation depth (default: :standard)
    - `:created_by` - User ID who created investigation
    - `:organization_id` - Organization ID

  ## Returns

  - `{:ok, investigation}` - New or existing investigation
  - `{:error, reason}` - Creation failed

  ## Example

      iex> create_email_investigation("korczis@gmail.com", priority: :high)
      {:ok, %Investigation{target_type: :email, ...}}
  """
  def create_email_investigation(email, opts \\ []) do
    # Check for existing investigation
    case get_investigation_by_target(:email, email) do
      {:ok, existing} ->
        Logger.info("Found existing email investigation: #{existing.case_number}")
        {:ok, existing}

      {:error, :not_found} ->
        create_investigation(%{
          target_type: :email,
          target_value: String.trim(email),
          priority: Keyword.get(opts, :priority, :normal),
          operation_profile: Keyword.get(opts, :operation_profile, :standard),
          classification: Keyword.get(opts, :classification, :internal),
          created_by: Keyword.get(opts, :created_by),
          organization_id: Keyword.get(opts, :organization_id),
          tags: ["email", "osint"] ++ Keyword.get(opts, :tags, [])
        })
    end
  end

  @doc """
  Creates domain investigation with auto-duplicate detection.
  """
  def create_domain_investigation(domain, opts \\ []) do
    case get_investigation_by_target(:domain, domain) do
      {:ok, existing} ->
        Logger.info("Found existing domain investigation: #{existing.case_number}")
        {:ok, existing}

      {:error, :not_found} ->
        create_investigation(%{
          target_type: :domain,
          target_value: String.trim(domain),
          priority: Keyword.get(opts, :priority, :normal),
          operation_profile: Keyword.get(opts, :operation_profile, :standard),
          classification: Keyword.get(opts, :classification, :internal),
          created_by: Keyword.get(opts, :created_by),
          organization_id: Keyword.get(opts, :organization_id),
          tags: ["domain", "osint"] ++ Keyword.get(opts, :tags, [])
        })
    end
  end

  @doc """
  Creates company investigation with auto-duplicate detection.
  """
  def create_company_investigation(company_name, opts \\ []) do
    case get_investigation_by_target(:company, company_name) do
      {:ok, existing} ->
        Logger.info("Found existing company investigation: #{existing.case_number}")
        {:ok, existing}

      {:error, :not_found} ->
        create_investigation(%{
          target_type: :company,
          target_value: String.trim(company_name),
          priority: Keyword.get(opts, :priority, :normal),
          operation_profile: Keyword.get(opts, :operation_profile, :standard),
          classification: Keyword.get(opts, :classification, :internal),
          created_by: Keyword.get(opts, :created_by),
          organization_id: Keyword.get(opts, :organization_id),
          tags: ["company", "business", "osint"] ++ Keyword.get(opts, :tags, [])
        })
    end
  end

  @doc """
  Gets an investigation by ID.

  ## Returns

  - `{:ok, investigation}` - Found
  - `{:error, :not_found}` - Not found
  """
  def get_investigation(id) do
    case Repo.get(Investigation, id) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  Gets an investigation by case number.

  ## Example

      iex> get_investigation_by_case_number("CASE-2025-000123")
      {:ok, %Investigation{...}}
  """
  def get_investigation_by_case_number(case_number) do
    case Repo.get_by(Investigation, case_number: case_number) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  Gets an investigation by target type and value.

  Useful for duplicate detection.

  ## Example

      iex> get_investigation_by_target(:email, "korczis@gmail.com")
      {:ok, %Investigation{...}}
  """
  def get_investigation_by_target(target_type, target_value) do
    normalized_value = String.trim(target_value)

    query =
      from i in Investigation,
        where: i.target_type == ^target_type and i.target_value == ^normalized_value,
        order_by: [desc: i.inserted_at],
        limit: 1

    case Repo.one(query) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  Gets an investigation with all related investigations.

  Returns investigation with preloaded outgoing and incoming relations.

  ## Example

      iex> get_investigation_with_relations(id)
      {:ok, %Investigation{
        outgoing_relations: [...],
        incoming_relations: [...]
      }}
  """
  def get_investigation_with_relations(id) do
    query =
      from i in Investigation,
        where: i.id == ^id,
        preload: [:outgoing_relations, :incoming_relations]

    case Repo.one(query) do
      nil -> {:error, :not_found}
      investigation -> {:ok, investigation}
    end
  end

  @doc """
  Lists all investigations with optional filters.

  ## Parameters

  - `opts` - Filter options:
    - `:target_type` - Filter by target type
    - `:status` - Filter by status
    - `:priority` - Filter by priority
    - `:created_by` - Filter by creator
    - `:organization_id` - Filter by organization
    - `:limit` - Max results (default: 100)
    - `:offset` - Pagination offset (default: 0)

  ## Example

      iex> list_investigations(target_type: :email, status: :completed, limit: 50)
      [%Investigation{...}, ...]
  """
  def list_investigations(opts \\ []) do
    query = from(i in Investigation)

    query
    |> maybe_filter_target_type(Keyword.get(opts, :target_type))
    |> maybe_filter_status(Keyword.get(opts, :status))
    |> maybe_filter_priority(Keyword.get(opts, :priority))
    |> maybe_filter_created_by(Keyword.get(opts, :created_by))
    |> maybe_filter_organization(Keyword.get(opts, :organization_id))
    |> limit(^Keyword.get(opts, :limit, 100))
    |> offset(^Keyword.get(opts, :offset, 0))
    |> order_by([i], desc: i.inserted_at)
    |> Repo.all()
  end

  @doc """
  Updates an investigation.

  ## Example

      iex> update_investigation(investigation, %{status: :in_progress})
      {:ok, %Investigation{status: :in_progress, ...}}
  """
  def update_investigation(%Investigation{} = investigation, attrs) do
    investigation
    |> Investigation.update_changeset(attrs)
    |> Repo.update()
    |> tap(&log_investigation_event(&1, :updated))
  end

  @doc """
  Starts an investigation (sets status to :in_progress).

  ## Example

      iex> start_investigation(investigation)
      {:ok, %Investigation{status: :in_progress, started_at: ~U[...]}}
  """
  def start_investigation(%Investigation{} = investigation) do
    investigation
    |> Investigation.start_changeset()
    |> Repo.update()
    |> tap(&log_investigation_event(&1, :started))
  end

  @doc """
  Completes an investigation with results.

  ## Example

      iex> complete_investigation(investigation, %{findings: "..."})
      {:ok, %Investigation{status: :completed, ...}}
  """
  def complete_investigation(%Investigation{} = investigation, results \\ %{}) do
    investigation
    |> Investigation.complete_changeset(results)
    |> Repo.update()
    |> tap(&log_investigation_event(&1, :completed))
  end

  @doc """
  Marks an investigation as failed.

  ## Example

      iex> fail_investigation(investigation, %{error: "Connection timeout"})
      {:ok, %Investigation{status: :failed, ...}}
  """
  def fail_investigation(%Investigation{} = investigation, error_info \\ %{}) do
    investigation
    |> Investigation.fail_changeset(error_info)
    |> Repo.update()
    |> tap(&log_investigation_event(&1, :failed))
  end

  @doc """
  Deletes an investigation.

  **Warning**: This will cascade delete all related events and relations.

  ## Example

      iex> delete_investigation(investigation)
      {:ok, %Investigation{...}}
  """
  def delete_investigation(%Investigation{} = investigation) do
    Repo.delete(investigation)
  end

  ## Investigation Relations

  @doc """
  Creates a relation between two investigations.

  ## Parameters

  - `source_id` - Source investigation ID
  - `target_id` - Target investigation ID
  - `relation_type` - Type of relation (e.g., "email_to_domain", "domain_to_company")
  - `opts` - Optional parameters:
    - `:confidence` - Confidence score 0-100 (default: 100)
    - `:metadata` - Additional relation metadata

  ## Example

      iex> create_investigation_relation(
      ...>   email_investigation.id,
      ...>   domain_investigation.id,
      ...>   "email_to_domain",
      ...>   confidence: 95
      ...> )
      {:ok, %InvestigationRelation{...}}
  """
  def create_investigation_relation(source_id, target_id, relation_type, opts \\ []) do
    %InvestigationRelation{}
    |> InvestigationRelation.changeset(%{
      source_investigation_id: source_id,
      target_investigation_id: target_id,
      relation_type: relation_type,
      confidence: Keyword.get(opts, :confidence, 100),
      relation_metadata: Keyword.get(opts, :metadata, %{})
    })
    |> Repo.insert()
  end

  @doc """
  Auto-correlates investigations based on targets.

  Creates automatic relations between related investigations:
  - Email → Domain (from email address)
  - Domain → Company (from whois/registry)
  - IP → Domain (from DNS records)

  ## Example

      iex> correlate_investigation(email_investigation)
      {:ok, [%InvestigationRelation{...}, ...]}
  """
  def correlate_investigation(%Investigation{} = investigation) do
    case investigation.target_type do
      :email ->
        correlate_email_investigation(investigation)

      :domain ->
        correlate_domain_investigation(investigation)

      :ip ->
        correlate_ip_investigation(investigation)

      _ ->
        {:ok, []}
    end
  end

  ## Search Operations

  @doc """
  Searches investigations using Meilisearch.

  ## Parameters

  - `query` - Search query string
  - `opts` - Search options (see MeilisearchConfig.search/2)

  ## Returns

  - `{:ok, results}` - Search successful
  - `{:error, reason}` - Search failed

  ## Example

      iex> search("korczis@gmail.com", filter: "target_type = 'email'")
      {:ok, %{
        "hits" => [...],
        "estimatedTotalHits" => 1,
        "processingTimeMs" => 12
      }}
  """
  def search(query, opts \\ []) do
    MeilisearchConfig.search(query, opts)
  end

  @doc """
  Gets investigation statistics.

  ## Returns

  ```elixir
  %{
    total: 1234,
    by_status: %{completed: 800, in_progress: 200, ...},
    by_type: %{email: 500, domain: 300, ...},
    by_priority: %{high: 100, normal: 1000, ...}
  }
  ```
  """
  def get_statistics do
    total = Repo.aggregate(Investigation, :count, :id)

    by_status =
      from(i in Investigation,
        group_by: i.status,
        select: {i.status, count(i.id)}
      )
      |> Repo.all()
      |> Enum.into(%{})

    by_type =
      from(i in Investigation,
        group_by: i.target_type,
        select: {i.target_type, count(i.id)}
      )
      |> Repo.all()
      |> Enum.into(%{})

    by_priority =
      from(i in Investigation,
        group_by: i.priority,
        select: {i.priority, count(i.id)}
      )
      |> Repo.all()
      |> Enum.into(%{})

    %{
      total: total,
      by_status: by_status,
      by_type: by_type,
      by_priority: by_priority
    }
  end

  ## Private Functions

  defp maybe_filter_target_type(query, nil), do: query

  defp maybe_filter_target_type(query, target_type) do
    from i in query, where: i.target_type == ^target_type
  end

  defp maybe_filter_status(query, nil), do: query

  defp maybe_filter_status(query, status) do
    from i in query, where: i.status == ^status
  end

  defp maybe_filter_priority(query, nil), do: query

  defp maybe_filter_priority(query, priority) do
    from i in query, where: i.priority == ^priority
  end

  defp maybe_filter_created_by(query, nil), do: query

  defp maybe_filter_created_by(query, created_by) do
    from i in query, where: i.created_by == ^created_by
  end

  defp maybe_filter_organization(query, nil), do: query

  defp maybe_filter_organization(query, organization_id) do
    from i in query, where: i.organization_id == ^organization_id
  end

  defp log_investigation_event({:ok, investigation}, event_type) do
    # Could create InvestigationEvent record here
    Logger.info("Investigation #{investigation.case_number}: #{event_type}")
    {:ok, investigation}
  end

  defp log_investigation_event(error, _event_type), do: error

  defp correlate_email_investigation(investigation) do
    # Extract domain from email
    case String.split(investigation.target_value, "@") do
      [_local, domain] ->
        # Look for domain investigation
        case get_investigation_by_target(:domain, domain) do
          {:ok, domain_investigation} ->
            create_investigation_relation(
              investigation.id,
              domain_investigation.id,
              "email_to_domain",
              confidence: 100
            )
            |> then(&{:ok, [elem(&1, 1)]})

          {:error, :not_found} ->
            {:ok, []}
        end

      _ ->
        {:ok, []}
    end
  end

  defp correlate_domain_investigation(_investigation) do
    # TODO: Implement domain → company correlation via whois/registry
    {:ok, []}
  end

  defp correlate_ip_investigation(_investigation) do
    # TODO: Implement IP → domain correlation via DNS
    {:ok, []}
  end
end
