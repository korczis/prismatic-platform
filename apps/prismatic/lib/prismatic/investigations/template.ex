defmodule Prismatic.Investigations.Template do
  @moduledoc """
  Generic investigation template system for configurable intelligence operations.

  Templates define the structure, data sources, workflow, and report format
  for any type of investigation (M&A, background checks, compliance audits, etc.).

  ## Examples

      # Load M&A Quick Scan template from config
      iex> template = Template.load("ma_quick_scan")
      %Template{
        name: "M&A Quick Scan",
        category: "due_diligence",
        duration_hours: 48,
        data_sources: [...],
        report_sections: [...]
      }

      # Create investigation from template
      iex> Template.create_investigation(template, %{target: "Company XYZ"})
      {:ok, %Investigation{}}
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigation_templates" do
    field :name, :string
    field :slug, :string
    field :category, :string
    field :description, :string
    field :duration_hours, :integer

    # Data-driven configuration
    field :data_sources, {:array, :map}, default: []
    field :report_sections, {:array, :map}, default: []
    field :workflow_config, :map, default: %{}
    field :pricing_config, :map, default: %{}
    field :metadata, :map, default: %{}

    # Status
    field :active, :boolean, default: true
    field :version, :string

    # Note: Investigation schema uses :template (map) field, not :template_id foreign key
    # This association is commented out until Investigation schema is updated to use proper foreign key
    # has_many :investigations, Investigation, foreign_key: :template_id

    timestamps()
  end

  @doc """
  Changeset for creating/updating investigation templates.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(template, attrs) do
    template
    |> cast(attrs, [
      :name,
      :slug,
      :category,
      :description,
      :duration_hours,
      :data_sources,
      :report_sections,
      :workflow_config,
      :pricing_config,
      :metadata,
      :active,
      :version
    ])
    |> validate_required([:name, :slug, :category])
    |> validate_length(:name, min: 3, max: 255)
    |> validate_length(:slug, min: 3, max: 100)
    |> validate_number(:duration_hours, greater_than: 0)
    |> validate_data_sources()
    |> validate_report_sections()
    |> validate_workflow_config()
    |> validate_pricing_config()
    |> unique_constraint(:slug)
  end

  @doc """
  Load template from database by slug.

  ## Examples

      iex> Template.load("ma_quick_scan")
      %Template{name: "M&A Quick Scan", ...}

      iex> Template.load("nonexistent")
      {:error, :not_found}
  """
  @spec load(term()) :: term()
  def load(slug) when is_binary(slug) do
    case Repo.get_by(__MODULE__, slug: slug, active: true) do
      nil -> {:error, :not_found}
      template -> {:ok, template}
    end
  end

  @doc """
  Load template from YAML/JSON configuration file.

  ## Examples

      iex> Template.load_from_config("config/investigation_types/ma_quick_scan.yaml")
      {:ok, %Template{}}
  """
  @spec load_from_config(term()) :: term()
  def load_from_config(path) do
    with {:ok, content} <- File.read(path),
         {:ok, config} <- parse_config(path, content) do
      create_or_update_from_config(config)
    end
  end

  @doc """
  List all active templates, optionally filtered by category.

  ## Examples

      iex> Template.list()
      [%Template{}, ...]

      iex> Template.list(category: "due_diligence")
      [%Template{category: "due_diligence"}, ...]
  """
  @spec list(term()) :: term()
  def list(opts \\ []) do
    query = from t in __MODULE__, where: t.active == true

    query =
      if category = Map.get(opts, :category) do
        from t in query, where: t.category == ^category
      else
        query
      end

    query =
      if order_by = Map.get(opts, :order_by) do
        from t in query, order_by: ^order_by
      else
        from t in query, order_by: [asc: t.category, asc: t.name]
      end

    query |> limit(1000) |> Repo.all()
  end

  @doc """
  Create investigation from template.

  ## Examples

      iex> template = Template.load!("ma_quick_scan")
      iex> Template.create_investigation(template, %{
      ...>   target: %{name: "Company XYZ", ico: "12345678"},
      ...>   client: %{email: "client@example.com"}
      ...> })
      {:ok, %Investigation{}}
  """
  @spec create_investigation(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_investigation(%__MODULE__{} = template, params) do
    # Build investigation attrs from template and params
    attrs = %{
      title: Map.get(params, :title) || template.name,
      description: Map.get(params, :description) || template.description,
      target_type: Map.get(params, :target_type, :organization),
      target_value: Map.get(params, :target_value) || get_in(params, [:target, :name]) || "",
      template: %{
        template_id: template.id,
        template_name: template.name,
        template_slug: template.slug,
        params: params
      },
      metadata: Map.merge(template.metadata, Map.get(params, :metadata, %{})),
      priority: Map.get(params, :priority, :normal),
      status: :active,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Prismatic.Investigations.create_investigation(attrs)
  end

  # Validate data sources configuration.
  defp validate_data_sources(changeset) do
    validate_change(changeset, :data_sources, fn :data_sources, sources ->
      sources
      |> Enum.with_index()
      |> Enum.reduce([], fn {source, idx}, errors ->
        cond do
          not is_map(source) ->
            [{:data_sources, "Source at index #{idx} must be a map"} | errors]

          not Map.has_key?(source, "connector") ->
            [{:data_sources, "Source at index #{idx} missing 'connector' field"} | errors]

          not Map.has_key?(source, "priority") ->
            [{:data_sources, "Source at index #{idx} missing 'priority' field"} | errors]

          true ->
            errors
        end
      end)
    end)
  end

  # Validate report sections configuration.
  defp validate_report_sections(changeset) do
    validate_change(changeset, :report_sections, fn :report_sections, sections ->
      sections
      |> Enum.with_index()
      |> Enum.reduce([], fn {section, idx}, errors ->
        cond do
          not is_map(section) ->
            [{:report_sections, "Section at index #{idx} must be a map"} | errors]

          not Map.has_key?(section, "id") ->
            [{:report_sections, "Section at index #{idx} missing 'id' field"} | errors]

          not Map.has_key?(section, "title") ->
            [{:report_sections, "Section at index #{idx} missing 'title' field"} | errors]

          true ->
            errors
        end
      end)
    end)
  end

  # Validate workflow configuration.
  defp validate_workflow_config(changeset) do
    validate_change(changeset, :workflow_config, fn :workflow_config, config ->
      if is_map(config) and Map.has_key?(config, "stages") do
        []
      else
        [{:workflow_config, "Must contain 'stages' array"}]
      end
    end)
  end

  # Validate pricing configuration.
  defp validate_pricing_config(changeset) do
    validate_change(changeset, :pricing_config, fn :pricing_config, config ->
      required = ["base", "currency"]

      missing =
        required
        |> Enum.reject(&Map.has_key?(config, &1))

      if Enum.empty?(missing) do
        []
      else
        [{:pricing_config, "Missing required fields: #{Enum.join(missing, ", ")}"}]
      end
    end)
  end

  # Private helpers

  defp parse_config(path, content) do
    cond do
      String.ends_with?(path, ".yaml") or String.ends_with?(path, ".yml") ->
        YamlElixir.read_from_string(content)

      String.ends_with?(path, ".json") ->
        Jason.decode(content)

      true ->
        {:error, :unsupported_format}
    end
  end

  defp create_or_update_from_config(config) do
    name = Map.get(config, "name")
    slug = Map.get(config, "slug", slugify(name))

    attrs = %{
      name: name,
      slug: slug,
      category: Map.get(config, "category"),
      description: Map.get(config, "description"),
      duration_hours: Map.get(config, "duration_hours"),
      data_sources: Map.get(config, "data_sources", []),
      report_sections: Map.get(config, "report_sections", []),
      workflow_config: Map.get(config, "workflow", %{}),
      pricing_config: Map.get(config, "pricing", %{}),
      metadata: Map.get(config, "metadata", %{}),
      version: Map.get(config, "version", "1.0.0"),
      active: Map.get(config, "active", true)
    }

    case Repo.get_by(__MODULE__, slug: slug) do
      nil ->
        case %__MODULE__{}
             |> changeset(attrs)
             |> Repo.insert() do
          {:ok, template} ->
            {:ok, template}

          {:error,
           %Ecto.Changeset{errors: [slug: {_, [constraint: :unique, constraint_name: _]}]}} ->
            # Race condition: template was inserted between get_by and insert
            # Fetch it and update instead
            existing = Repo.get_by(__MODULE__, slug: slug)

            existing
            |> changeset(attrs)
            |> Repo.update()

          {:error, changeset} ->
            {:error, changeset}
        end

      existing ->
        existing
        |> changeset(attrs)
        |> Repo.update()
    end
  end

  defp slugify(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
  end
end
