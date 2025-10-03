defmodule PrismaticWeb.Schemas.LlmPromptTests do
  @moduledoc """
  Schema for LLM Prompt A/B Testing and Validation.

  Tracks test cases for prompt templates to enable:
  - Automated regression testing of prompts
  - A/B testing different prompt versions
  - Performance comparison across providers/models
  - Quality assurance before production deployment

  Each test defines:
  - Test input (variables and context)
  - Expected output (what the prompt should achieve)
  - Provider/model configuration
  - Test execution results and metrics
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmPrompts

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t(),
          test_name: String.t(),
          test_input: map() | nil,
          expected_output: String.t() | nil,
          provider: String.t() | nil,
          model: String.t() | nil,
          temperature: Decimal.t(),
          max_tokens: integer() | nil,
          actual_output: String.t() | nil,
          passed: boolean() | nil,
          tokens_used: integer() | nil,
          cost: Decimal.t() | nil,
          response_time_ms: integer() | nil,
          created_by: String.t() | nil,
          last_run_at: DateTime.t() | nil,
          prompt: LlmPrompts.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :prompt]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_prompt_tests" do
    # Foreign key
    belongs_to(:prompt, LlmPrompts)

    # Test definition
    field(:test_name, :string)
    field(:test_input, :map)
    field(:expected_output, :string)

    # Test execution settings
    field(:provider, :string)
    field(:model, :string)
    field(:temperature, :decimal)
    field(:max_tokens, :integer)

    # Test results
    field(:actual_output, :string)
    field(:passed, :boolean)

    # Performance metrics
    field(:tokens_used, :integer)
    field(:cost, :decimal)
    field(:response_time_ms, :integer)

    # Test tracking
    field(:created_by, :string)
    field(:last_run_at, :utc_datetime)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a prompt test.

  Required fields: prompt_id, test_name
  Optional fields: test_input, expected_output, provider, model, temperature,
                   max_tokens, actual_output, passed, tokens_used, cost,
                   response_time_ms, created_by, last_run_at
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(test, attrs) do
    test
    |> cast(attrs, [
      :prompt_id,
      :test_name,
      :test_input,
      :expected_output,
      :provider,
      :model,
      :temperature,
      :max_tokens,
      :actual_output,
      :passed,
      :tokens_used,
      :cost,
      :response_time_ms,
      :created_by,
      :last_run_at
    ])
    |> validate_required([:prompt_id, :test_name])
    |> validate_length(:test_name, min: 1, max: 255)
    |> validate_length(:expected_output, max: 10_000)
    |> validate_length(:provider, max: 50)
    |> validate_length(:model, max: 100)
    |> validate_length(:actual_output, max: 10_000)
    |> validate_length(:created_by, max: 255)
    |> validate_number(:temperature, greater_than_or_equal_to: 0, less_than_or_equal_to: 2)
    |> validate_number(:max_tokens, greater_than_or_equal_to: 1)
    |> validate_number(:tokens_used, greater_than_or_equal_to: 0)
    |> validate_number(:cost, greater_than_or_equal_to: 0)
    |> validate_number(:response_time_ms, greater_than_or_equal_to: 0)
    |> validate_test_input()
    |> validate_provider_model_consistency()
    |> foreign_key_constraint(:prompt_id)
  end

  @doc """
  Creates a changeset for updating test results after execution.
  """
  @spec result_changeset(t(), map()) :: Ecto.Changeset.t()
  def result_changeset(test, attrs) do
    test
    |> cast(attrs, [
      :actual_output,
      :passed,
      :tokens_used,
      :cost,
      :response_time_ms,
      :last_run_at
    ])
    |> validate_length(:actual_output, max: 10_000)
    |> validate_number(:tokens_used, greater_than_or_equal_to: 0)
    |> validate_number(:cost, greater_than_or_equal_to: 0)
    |> validate_number(:response_time_ms, greater_than_or_equal_to: 0)
  end

  # Validate test_input is a map
  defp validate_test_input(changeset) do
    validate_change(changeset, :test_input, fn :test_input, test_input ->
      case test_input do
        nil -> []
        %{} -> []
        _ -> [test_input: "must be a map"]
      end
    end)
  end

  # Validate that if provider is set, model should also be set
  defp validate_provider_model_consistency(changeset) do
    provider = get_field(changeset, :provider)
    model = get_field(changeset, :model)

    case {provider, model} do
      {p, nil} when not is_nil(p) ->
        add_error(changeset, :model, "must be present when provider is set")

      {nil, m} when not is_nil(m) ->
        add_error(changeset, :provider, "must be present when model is set")

      _ ->
        changeset
    end
  end
end
