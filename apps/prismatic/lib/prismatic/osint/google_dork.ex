defmodule Prismatic.OSINT.GoogleDork do
  @moduledoc """
  Ecto schema for Google Dorks - advanced Google search queries for OSINT operations.

  A Google Dork represents a specialized search query pattern with:
  - Query template with variables
  - Category and difficulty classification
  - Tags for organization
  - Metadata for tracking usage and effectiveness
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "google_dorks" do
    field :name, :string
    field :description, :string
    field :category, :string
    field :subcategory, :string
    field :query_template, :string
    field :variables, {:array, :map}, default: []
    field :tags, {:array, :string}, default: []
    field :difficulty, :string
    field :risk_level, :string
    field :legal_status, :string
    field :use_cases, {:array, :string}, default: []
    field :target_types, {:array, :string}, default: []
    field :effectiveness, :string
    field :false_positive_rate, :string
    field :intelligence_value, :string
    field :data_sensitivity, :string
    field :collection_method, :string
    field :attribution_risk, :string
    field :ethical_considerations, {:array, :string}, default: []
    field :legal_notes, :string
    field :privacy_impact, :string
    field :author, :string
    field :source_url, :string
    field :popularity_score, :integer, default: 0
    field :success_rate, :float
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a Google Dork.

  ## Examples

      iex> changeset(%GoogleDork{}, %{name: "Find PDFs", query_template: "filetype:pdf"})
      %Ecto.Changeset{valid?: true}

  """
  @spec changeset(term(), term()) :: term()
  def changeset(google_dork, attrs) do
    google_dork
    |> cast(attrs, [
      :name,
      :description,
      :category,
      :subcategory,
      :query_template,
      :variables,
      :tags,
      :difficulty,
      :risk_level,
      :legal_status,
      :use_cases,
      :target_types,
      :effectiveness,
      :false_positive_rate,
      :intelligence_value,
      :data_sensitivity,
      :collection_method,
      :attribution_risk,
      :ethical_considerations,
      :legal_notes,
      :privacy_impact,
      :author,
      :source_url,
      :popularity_score,
      :success_rate,
      :metadata
    ])
    |> validate_required([:name, :query_template])
    |> validate_length(:name, min: 3, max: 255)
    |> validate_length(:query_template, min: 1)
    |> validate_inclusion(:difficulty, ["beginner", "intermediate", "advanced", "expert"],
      message: "must be beginner, intermediate, advanced, or expert"
    )
    |> validate_number(:popularity_score, greater_than_or_equal_to: 0)
  end

  @doc """
  Builds a URL-friendly slug from the Google Dork name.

  ## Examples

      iex> slug_from_name("Find PDF Files")
      "find-pdf-files"

  """
  @spec slug_from_name(term()) :: term()
  def slug_from_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.trim("-")
  end

  @doc """
  Builds the actual Google search query by replacing variables in the template.

  ## Examples

      iex> build_query("site:{{domain}} filetype:{{extension}}", %{"domain" => "example.com", "extension" => "pdf"})
      "site:example.com filetype:pdf"

  """
  @spec build_query(term(), term()) :: term()
  def build_query(query_template, variable_values) do
    Enum.reduce(variable_values, query_template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
  end

  @doc """
  Extracts variable names from a query template.

  ## Examples

      iex> extract_variables("site:{{domain}} filetype:{{extension}}")
      ["domain", "extension"]

  """
  @spec extract_variables(term()) :: term()
  def extract_variables(query_template) do
    ~r/\{\{([^}]+)\}\}/
    |> Regex.scan(query_template, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
  end
end
