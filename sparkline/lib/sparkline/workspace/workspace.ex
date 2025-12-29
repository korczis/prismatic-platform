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
    field :settings, :map, default: %{}
    field :subscription_plan, :string, default: "free"
    field :trial_ends_at, :utc_datetime
    field :is_active, :boolean, default: true
    field :metadata, :map, default: %{}

    # Usage limits
    field :api_calls_limit, :integer
    field :analyses_limit, :integer
    field :storage_limit_mb, :integer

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
      :settings,
      :subscription_plan,
      :trial_ends_at,
      :is_active,
      :metadata,
      :api_calls_limit,
      :analyses_limit,
      :storage_limit_mb
    ])
    |> validate_required([:name])
    |> validate_length(:name, min: 2, max: 100)
    |> maybe_generate_slug()
    |> unique_constraint(:slug)
    |> validate_inclusion(:subscription_plan, ["free", "starter", "professional", "enterprise"])
    |> set_default_limits()
  end

  defp maybe_generate_slug(changeset) do
    case get_change(changeset, :slug) do
      nil ->
        case get_change(changeset, :name) do
          nil -> changeset
          name -> put_change(changeset, :slug, slugify(name))
        end
      _ -> changeset
    end
  end

  defp slugify(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.slice(0, 50)
  end

  defp set_default_limits(changeset) do
    plan = get_field(changeset, :subscription_plan) || "free"

    limits = case plan do
      "free" -> %{api_calls_limit: 1000, analyses_limit: 100, storage_limit_mb: 100}
      "starter" -> %{api_calls_limit: 10000, analyses_limit: 1000, storage_limit_mb: 1000}
      "professional" -> %{api_calls_limit: 100000, analyses_limit: 10000, storage_limit_mb: 10000}
      "enterprise" -> %{api_calls_limit: nil, analyses_limit: nil, storage_limit_mb: nil}
      _ -> %{api_calls_limit: 1000, analyses_limit: 100, storage_limit_mb: 100}
    end

    changeset
    |> put_change(:api_calls_limit, get_change(changeset, :api_calls_limit) || limits.api_calls_limit)
    |> put_change(:analyses_limit, get_change(changeset, :analyses_limit) || limits.analyses_limit)
    |> put_change(:storage_limit_mb, get_change(changeset, :storage_limit_mb) || limits.storage_limit_mb)
  end
end