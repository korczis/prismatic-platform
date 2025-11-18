defmodule Prismatic.NGAGeonamesImportBatch do
  @moduledoc """
  Schema for tracking NGA GeoNames bulk import batches.

  Provides audit trail and performance metrics for data loading operations.

  ## Examples

      iex> create_batch(%{
      ...>   batch_name: "Initial Load",
      ...>   source_file: "allCountries.txt",
      ...>   total_records: 4_000_000
      ...> })
      {:ok, %NGAGeonamesImportBatch{status: "pending"}}
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id

  schema "nga_geonames_import_batches" do
    field :batch_name, :string
    field :source_file, :string
    field :total_records, :integer
    field :successful_records, :integer, default: 0
    field :failed_records, :integer, default: 0
    field :processing_time_ms, :integer
    field :status, :string, default: "pending"
    field :error_log, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(import_batch, attrs) do
    import_batch
    |> cast(attrs, [
      :id,
      :batch_name,
      :source_file,
      :total_records,
      :successful_records,
      :failed_records,
      :processing_time_ms,
      :status,
      :error_log,
      :metadata
    ])
    |> validate_required([:batch_name, :status])
    |> validate_inclusion(:status, ["pending", "processing", "completed", "failed"])
    |> validate_number(:total_records, greater_than_or_equal_to: 0)
    |> validate_number(:successful_records, greater_than_or_equal_to: 0)
    |> validate_number(:failed_records, greater_than_or_equal_to: 0)
  end
end
