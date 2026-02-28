defmodule Prismatic.Perimeter.SecurityRating do
  @moduledoc """
  Ecto schema for security ratings.

  Stores calculated security ratings for domains based on discovery data.
  Ratings are DETERMINISTIC - same discovery always produces same rating.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @grades ~w(A B C D F)

  schema "perimeter_security_ratings" do
    field(:domain, :string)
    field(:discovery_id, :string)
    # 0-100
    field(:score, :integer)
    # A, B, C, D, F
    field(:grade, :string)
    # JSON breakdown of scoring factors
    field(:factors, :map)
    field(:calculated_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:domain, :discovery_id, :score, :grade, :factors, :calculated_at]
  @optional_fields []

  @doc """
  Changeset for creating/updating a security rating record.
  """
  def changeset(rating, attrs) do
    rating
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:grade, @grades)
    |> validate_number(:score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_length(:domain, min: 3, max: 255)
    |> validate_length(:discovery_id, min: 10, max: 50)
  end
end
