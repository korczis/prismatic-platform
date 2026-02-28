defmodule Sparkline.Analysis.Analysis do
  @moduledoc """
  Schema for content analysis with epistemic framework.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(pending processing completed failed cancelled)
  @valid_analysis_types ~w(auto lite core pro)
  @valid_input_types ~w(text image url combined)

  schema "analyses" do
    field :workspace_id, :binary_id
    field :user_id, :binary_id
    field :api_key_id, :binary_id
    field :external_id, :string
    field :title, :string
    field :description, :string
    field :input_type, :string, default: "text"
    field :input_content, :string
    field :input_metadata, :map, default: %{}
    field :analysis_type, :string, default: "auto"
    field :status, :string, default: "pending"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :failed_at, :utc_datetime_usec
    field :error_message, :string
    field :error_details, :map
    field :retry_count, :integer, default: 0
    field :processing_time_ms, :integer
    field :result_summary, :string
    field :result_data, :map, default: %{}
    field :result_scores, :map, default: %{}
    field :result_categories, {:array, :string}, default: []
    field :result_entities, {:array, :map}, default: []
    field :result_keywords, {:array, :string}, default: []
    field :confidence_score, :float
    field :language, :string
    field :word_count, :integer
    field :character_count, :integer
    field :metadata, :map, default: %{}
    field :tags, {:array, :string}, default: []
    field :archived_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(analysis, attrs) do
    analysis
    |> cast(attrs, [
      :workspace_id,
      :user_id,
      :api_key_id,
      :external_id,
      :title,
      :description,
      :input_type,
      :input_content,
      :input_metadata,
      :analysis_type,
      :status,
      :started_at,
      :completed_at,
      :failed_at,
      :error_message,
      :error_details,
      :retry_count,
      :processing_time_ms,
      :result_summary,
      :result_data,
      :result_scores,
      :result_categories,
      :result_entities,
      :result_keywords,
      :confidence_score,
      :language,
      :word_count,
      :character_count,
      :metadata,
      :tags,
      :archived_at
    ])
    |> validate_required([:workspace_id, :input_type])
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:analysis_type, @valid_analysis_types)
    |> validate_inclusion(:input_type, @valid_input_types)
    |> validate_content()
    |> calculate_counts()
  end

  defp validate_content(changeset) do
    case get_field(changeset, :input_type) do
      "text" ->
        validate_required(changeset, [:input_content])

      "image" ->
        # Image URL will be in input_metadata
        validate_required(changeset, [:input_metadata])

      "url" ->
        validate_format(changeset, :input_content, ~r/^https?:\/\//)

      "combined" ->
        # Both text and image are present
        changeset
        |> validate_required([:input_content, :input_metadata])

      _ ->
        changeset
    end
  end

  defp calculate_counts(changeset) do
    case get_change(changeset, :input_content) do
      nil ->
        changeset

      content ->
        changeset
        |> put_change(:character_count, String.length(content))
        |> put_change(:word_count, Enum.count(String.split(content)))
    end
  end
end
