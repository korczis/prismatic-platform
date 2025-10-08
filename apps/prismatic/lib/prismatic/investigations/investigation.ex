defmodule Prismatic.Investigations.Investigation do
  @moduledoc """
  Core investigation entity - generic, configurable intelligence operation.

  Investigations are created from templates and can represent any type of
  intelligence gathering: M&A due diligence, background checks, compliance audits, etc.

  ## Examples

      # Create M&A investigation
      iex> Investigation.create_from_template(ma_template, %{
      ...>   target: %{name: "Company XYZ", ico: "12345678"},
      ...>   client: %{email: "investor@example.com"}
      ...> })
      {:ok, %Investigation{status: "pending"}}

      # Execute investigation workflow
      iex> Investigation.execute(investigation)
      {:ok, %Investigation{status: "completed"}}
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Investigations.{Template, DataSourceResult}

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses ~w(pending in_progress completed failed cancelled)
  @priorities ~w(low normal high urgent)

  schema "investigations" do
    belongs_to :template, Template, type: :binary_id

    # Target information (flexible)
    field :target_data, :map

    # Client/requester information
    field :client_data, :map

    # Investigation-specific configuration (overrides template defaults)
    field :config, :map, default: %{}

    # Status and progress
    field :status, :string, default: "pending"
    field :priority, :string, default: "normal"
    field :progress_percentage, :integer, default: 0

    # Workflow tracking
    field :current_stage, :string
    field :workflow_state, :map, default: %{}

    # Results and deliverables
    field :findings, :map, default: %{}
    field :report_data, :map, default: %{}
    field :report_generated_at, :utc_datetime

    # Pricing and payment
    field :price, :decimal
    field :currency, :string
    field :payment_status, :string, default: "pending"
    field :paid_at, :utc_datetime

    # Metadata
    field :metadata, :map, default: %{}
    field :assigned_to, :string
    field :due_at, :utc_datetime
    field :completed_at, :utc_datetime

    has_many :data_source_results, DataSourceResult

    timestamps()
  end

  @doc """
  Changeset for creating/updating investigations.
  """
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :template_id,
      :target_data,
      :client_data,
      :config,
      :status,
      :priority,
      :progress_percentage,
      :current_stage,
      :workflow_state,
      :findings,
      :report_data,
      :report_generated_at,
      :price,
      :currency,
      :payment_status,
      :paid_at,
      :metadata,
      :assigned_to,
      :due_at,
      :completed_at
    ])
    |> validate_required([:template_id, :target_data])
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:priority, @priorities)
    |> validate_number(:progress_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> foreign_key_constraint(:template_id)
    |> calculate_due_date()
  end

  @doc """
  Create investigation from template.

  ## Examples

      iex> template = %Template{duration_hours: 48, pricing_config: %{"base" => 1500}}
      iex> Investigation.create_from_template(template, %{
      ...>   target: %{name: "Company XYZ"},
      ...>   client: %{email: "client@example.com"}
      ...> })
      {:ok, %Investigation{}}
  """
  def create_from_template(%Template{} = template, params) do
    attrs = %{
      template_id: template.id,
      target_data: params[:target] || params["target"],
      client_data: params[:client] || params["client"],
      config: Map.merge(template.metadata, params[:config] || params["config"] || %{}),
      price: get_in(template.pricing_config, ["base"]),
      currency: get_in(template.pricing_config, ["currency"]) || "EUR",
      current_stage: get_initial_stage(template),
      workflow_state: initialize_workflow_state(template)
    }

    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Execute investigation workflow.

  Runs through all configured stages, executing data source fetches,
  analysis steps, and generating final report.

  ## Examples

      iex> Investigation.execute(investigation)
      {:ok, %Investigation{status: "completed"}}
  """
  def execute(%__MODULE__{} = investigation) do
    with {:ok, investigation} <- load_with_template(investigation),
         {:ok, investigation} <- update_status(investigation, "in_progress"),
         {:ok, investigation} <- run_workflow_stages(investigation),
         {:ok, investigation} <- update_status(investigation, "completed") do
      {:ok, investigation}
    end
  end

  @doc """
  Update investigation status.
  """
  def update_status(%__MODULE__{} = investigation, new_status) when new_status in @statuses do
    attrs = %{status: new_status}

    attrs =
      if new_status == "completed" do
        Map.put(attrs, :completed_at, DateTime.utc_now())
      else
        attrs
      end

    investigation
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Update investigation progress.
  """
  def update_progress(%__MODULE__{} = investigation, percentage, stage \\ nil) do
    attrs = %{progress_percentage: percentage}

    attrs =
      if stage do
        Map.put(attrs, :current_stage, stage)
      else
        attrs
      end

    investigation
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Mark investigation as paid.
  """
  def mark_paid(%__MODULE__{} = investigation, payment_data \\ %{}) do
    investigation
    |> changeset(%{
      payment_status: "paid",
      paid_at: DateTime.utc_now(),
      metadata: Map.merge(investigation.metadata, %{"payment" => payment_data})
    })
    |> Repo.update()
  end

  @doc """
  Generate report for investigation.
  """
  def generate_report(%__MODULE__{} = investigation) do
    with {:ok, investigation} <- load_with_template(investigation),
         {:ok, report_data} <- compile_report_data(investigation),
         {:ok, pdf_path} <- Prismatic.Reports.Builder.generate(investigation, report_data) do
      investigation
      |> changeset(%{
        report_data: report_data,
        report_generated_at: DateTime.utc_now(),
        metadata: Map.put(investigation.metadata, "report_path", pdf_path)
      })
      |> Repo.update()
    end
  end

  @doc """
  Get investigation by ID.

  ## Examples

      iex> Investigation.get("uuid-here")
      %Investigation{}

      iex> Investigation.get("nonexistent")
      nil
  """
  def get(id) when is_binary(id) do
    Repo.get(__MODULE__, id)
  end

  @doc """
  List investigations with optional filters.

  ## Examples

      iex> Investigation.list(status: "completed", template_slug: "ma_quick_scan")
      [%Investigation{}, ...]
  """
  def list(opts \\ []) do
    query = from(i in __MODULE__)

    query =
      Enum.reduce(opts, query, fn
        {:status, status}, q ->
          from i in q, where: i.status == ^status

        {:priority, priority}, q ->
          from i in q, where: i.priority == ^priority

        {:template_slug, slug}, q ->
          from i in q,
            join: t in assoc(i, :template),
            where: t.slug == ^slug

        {:assigned_to, user}, q ->
          from i in q, where: i.assigned_to == ^user

        {:order_by, order}, q ->
          from i in q, order_by: ^order

        _, q ->
          q
      end)

    query =
      if !opts[:order_by] do
        from i in query, order_by: [desc: i.inserted_at]
      else
        query
      end

    Repo.all(query)
  end

  # Private helpers

  defp load_with_template(%__MODULE__{template: %Template{}} = investigation) do
    {:ok, investigation}
  end

  defp load_with_template(%__MODULE__{} = investigation) do
    investigation = Repo.preload(investigation, :template)
    {:ok, investigation}
  end

  defp get_initial_stage(%Template{workflow_config: %{"stages" => [first | _]}}) do
    first["id"] || first["stage"]
  end

  defp get_initial_stage(_), do: "intake"

  defp initialize_workflow_state(%Template{workflow_config: %{"stages" => stages}}) do
    stages
    |> Enum.map(fn stage ->
      {stage["id"] || stage["stage"], %{"status" => "pending", "started_at" => nil}}
    end)
    |> Enum.into(%{})
  end

  defp initialize_workflow_state(_), do: %{}

  defp calculate_due_date(changeset) do
    case get_change(changeset, :template_id) do
      nil ->
        changeset

      template_id ->
        template = Repo.get(Template, template_id)

        if template && template.duration_hours do
          due_at =
            DateTime.utc_now()
            |> DateTime.add(template.duration_hours * 3600, :second)
            |> DateTime.truncate(:second)

          put_change(changeset, :due_at, due_at)
        else
          changeset
        end
    end
  end

  defp run_workflow_stages(%__MODULE__{template: template} = investigation) do
    stages = get_in(template.workflow_config, ["stages"]) || []

    Enum.reduce_while(stages, {:ok, investigation}, fn stage, {:ok, inv} ->
      case execute_stage(inv, stage) do
        {:ok, updated_inv} -> {:cont, {:ok, updated_inv}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp execute_stage(investigation, stage) do
    stage_id = stage["id"] || stage["stage"]

    # Update workflow state
    {:ok, investigation} =
      investigation
      |> changeset(%{
        current_stage: stage_id,
        workflow_state:
          put_in(
            investigation.workflow_state,
            [stage_id],
            %{"status" => "in_progress", "started_at" => DateTime.utc_now()}
          )
      })
      |> Repo.update()

    # Execute stage actions
    result =
      case stage["automated"] do
        true -> execute_automated_stage(investigation, stage)
        false -> {:ok, investigation}
      end

    # Mark stage complete
    case result do
      {:ok, investigation} ->
        investigation
        |> changeset(%{
          workflow_state:
            put_in(
              investigation.workflow_state,
              [stage_id],
              %{"status" => "completed", "completed_at" => DateTime.utc_now()}
            )
        })
        |> Repo.update()

      error ->
        error
    end
  end

  defp execute_automated_stage(investigation, stage) do
    actions = stage["actions"] || []

    Enum.reduce_while(actions, {:ok, investigation}, fn action, {:ok, inv} ->
      case execute_action(inv, action) do
        {:ok, updated_inv} -> {:cont, {:ok, updated_inv}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp execute_action(investigation, "fetch_all_sources") do
    Prismatic.Investigations.DataCollector.fetch_all(investigation)
  end

  defp execute_action(investigation, "generate_pdf") do
    generate_report(investigation)
  end

  defp execute_action(investigation, _action) do
    {:ok, investigation}
  end

  defp compile_report_data(_investigation) do
    # This will be implemented by the report builder
    {:ok, %{}}
  end
end
