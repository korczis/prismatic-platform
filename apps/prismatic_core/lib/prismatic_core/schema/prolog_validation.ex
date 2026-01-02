defmodule PrismaticCore.Schema.PrologValidation do
  @moduledoc """
  Ecto schema for Prolog-specific validation data.

  Stores detailed Prolog logical inference results including facts, rules,
  queries, and logical consistency analysis.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.ValidationResult

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prolog_validations" do
    field(:facts_loaded, :map)
    field(:rules_loaded, :map)
    field(:queries_executed, :map)
    field(:logical_consistency, :boolean)
    field(:contradictions, :map, default: %{})
    field(:inferred_facts, :map, default: %{})
    field(:inference_chain, :map, default: %{})
    field(:prolog_session_id, :string)
    field(:query_count, :integer, default: 0)
    field(:inference_steps, :integer, default: 0)

    belongs_to(:result, ValidationResult)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.PrologValidation.changeset("id_1", %{})
    result

    iex> PrismaticCore.Schema.PrologValidation.changeset("id_2", %{})
    result

    iex> PrismaticCore.Schema.PrologValidation.changeset("id_3", %{})
    result
  """
  def changeset(prolog_validation, attrs) do
    prolog_validation
    |> cast(attrs, [
      :result_id,
      :facts_loaded,
      :rules_loaded,
      :queries_executed,
      :logical_consistency,
      :contradictions,
      :inferred_facts,
      :inference_chain,
      :prolog_session_id,
      :query_count,
      :inference_steps
    ])
    |> validate_required([:facts_loaded, :rules_loaded, :queries_executed, :logical_consistency])
    |> validate_number(:query_count, greater_than_or_equal_to: 0)
    |> validate_number(:inference_steps, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:result_id)
    |> validate_prolog_data_structure()
  end

  @doc """
  Creates a changeset for a new Prolog validation.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Creates changeset given attrs.

    iex> PrismaticCore.Schema.PrologValidation.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.PrologValidation.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.PrologValidation.create_changeset(%{})
    {:ok, struct}
  """
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("contradictions", %{})
      |> Map.put_new("inferred_facts", %{})
      |> Map.put_new("inference_chain", %{})
      |> Map.put_new("query_count", 0)
      |> Map.put_new("inference_steps", 0)

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Creates a changeset for successful Prolog validation.
  """
  @spec success_changeset(term(), term(), term(), term(), term(), term()) :: term()
  @doc """
  Executes success changeset.

    iex> PrismaticCore.Schema.PrologValidation.success_changeset("id_1", arg_1, arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.PrologValidation.success_changeset("id_2", arg_2, arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.PrologValidation.success_changeset("id_3", arg_3, arg_3, arg_3, arg_3, arg_3)
    result
  """
  def success_changeset(result_id, facts, rules, queries, logical_consistency, opts \\ []) do
    attrs = %{
      result_id: result_id,
      facts_loaded: facts,
      rules_loaded: rules,
      queries_executed: queries,
      logical_consistency: logical_consistency,
      contradictions: Keyword.get(opts, :contradictions, %{}),
      inferred_facts: Keyword.get(opts, :inferred_facts, %{}),
      inference_chain: Keyword.get(opts, :inference_chain, %{}),
      prolog_session_id: Keyword.get(opts, :prolog_session_id),
      query_count: Keyword.get(opts, :query_count, 0),
      inference_steps: Keyword.get(opts, :inference_steps, 0)
    }

    create_changeset(attrs)
  end

  # Private helper functions

  defp validate_prolog_data_structure(changeset) do
    changeset
    |> validate_facts_structure()
    |> validate_rules_structure()
    |> validate_queries_structure()
  end

  defp validate_facts_structure(changeset) do
    case get_field(changeset, :facts_loaded) do
      nil ->
        changeset

      facts when is_map(facts) ->
        if Map.has_key?(facts, "facts") and is_list(facts["facts"]) do
          changeset
        else
          add_error(changeset, :facts_loaded, "must contain 'facts' key with list of fact statements")
        end

      _ ->
        add_error(changeset, :facts_loaded, "must be a valid map structure")
    end
  end

  defp validate_rules_structure(changeset) do
    case get_field(changeset, :rules_loaded) do
      nil ->
        changeset

      rules when is_map(rules) ->
        if Map.has_key?(rules, "rules") and is_list(rules["rules"]) do
          changeset
        else
          add_error(changeset, :rules_loaded, "must contain 'rules' key with list of rule statements")
        end

      _ ->
        add_error(changeset, :rules_loaded, "must be a valid map structure")
    end
  end

  defp validate_queries_structure(changeset) do
    case get_field(changeset, :queries_executed) do
      nil ->
        changeset

      queries when is_map(queries) ->
        if Map.has_key?(queries, "queries") and is_list(queries["queries"]) do
          changeset
        else
          add_error(changeset, :queries_executed, "must contain 'queries' key with list of query statements")
        end

      _ ->
        add_error(changeset, :queries_executed, "must be a valid map structure")
    end
  end
end
