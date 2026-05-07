defmodule Sparkline.Workspace.Workspace do
  @moduledoc """
  Workspace schema for multi-tenant isolation.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "workspaces" do
    field :name, :string
    field :slug, :string
    field :owner_id, Ecto.UUID
    field :subscription_status, :string, default: "trial"
    field :subscription_plan, :string, default: "free"
    field :subscription_expires_at, :utc_datetime_usec
    field :trial_expires_at, :utc_datetime_usec
    field :settings, :map, default: %{}
    field :metadata, :map, default: %{}
    field :archived_at, :utc_datetime_usec

    # Usage limits
    field :max_users, :integer, default: 5
    field :max_analyses_per_month, :integer, default: 100
    field :max_api_calls_per_month, :integer, default: 10_000
    field :features, {:array, :string}, default: []

    # Relations
    has_many :memberships, Sparkline.Workspace.Membership
    has_many :users, through: [:memberships, :user]
    has_many :api_keys, Sparkline.Auth.ApiKey
    has_many :analyses, Sparkline.Analysis.Analysis
    has_many :usage_events, Sparkline.Billing.UsageEvent

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(workspace, attrs) do
    workspace
    |> cast(attrs, [
      :name,
      :slug,
      :owner_id,
      :subscription_status,
      :subscription_plan,
      :subscription_expires_at,
      :trial_expires_at,
      :settings,
      :metadata,
      :archived_at,
      :max_users,
      :max_analyses_per_month,
      :max_api_calls_per_month,
      :features
    ])
    |> validate_required([:name])
    |> validate_length(:name, min: 2, max: 100)
    |> maybe_generate_slug()
    |> unique_constraint(:slug)
    |> validate_inclusion(:subscription_plan, [
      "free",
      "basic",
      "standard",
      "pro",
      "team",
      "enterprise"
    ])
    |> validate_inclusion(:subscription_status, ["trial", "active", "suspended", "cancelled"])
  end

  defp maybe_generate_slug(changeset) do
    case get_change(changeset, :slug) do
      nil ->
        case get_change(changeset, :name) do
          nil -> changeset
          name -> put_change(changeset, :slug, slugify(name))
        end

      _ ->
        changeset
    end
  end

  defp slugify(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.slice(0, 50)
  end
end
