defmodule Sparkline.Billing.PaymentIntent do
  @moduledoc """
  Payment intent system for deterministic billing flow.
  Single source of truth for all payment intentions, preventing double-crediting
  and ensuring workspace identification from auth context only.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query
  alias Sparkline.Repo
  alias __MODULE__

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_providers ["dodo", "stripe"]
  @valid_environments ["test", "production"]
  @valid_statuses ["pending", "credited", "failed", "cancelled"]

  schema "payment_intents" do
    field :provider, :string
    field :environment, :string
    field :payment_id, :string
    field :checkout_session_id, :string
    field :workspace_id, :binary_id
    field :product_id, :string
    field :credits, :integer
    field :status, :string, default: "pending"
    field :metadata, :map, default: %{}

    timestamps()
  end

  @doc """
  Creates a changeset for payment intent creation.
  """
  def changeset(intent, attrs) do
    intent
    |> cast(attrs, [
      :provider,
      :environment,
      :payment_id,
      :checkout_session_id,
      :workspace_id,
      :product_id,
      :credits,
      :status,
      :metadata
    ])
    |> validate_required([:provider, :environment, :workspace_id, :product_id, :credits])
    |> validate_inclusion(:provider, @valid_providers)
    |> validate_inclusion(:environment, @valid_environments)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:credits, greater_than: 0)
    |> unique_constraint(:payment_id,
      name: :idx_payment_intents_payment_id,
      message: "Payment ID already exists"
    )
    |> unique_constraint(:checkout_session_id,
      name: :idx_payment_intents_checkout_session,
      message: "Checkout session already exists"
    )
  end

  @doc """
  Creates a payment intent.
  """
  def create!(attrs) do
    %PaymentIntent{}
    |> changeset(attrs)
    |> Repo.insert!()
  end

  def create(attrs) do
    %PaymentIntent{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Finds a payment intent by payment_id and/or checkout_session_id.
  Returns nil if not found.

  Uses conditional logic to avoid PostgreSQL parameter type inference issues
  with complex OR queries involving nil guards.

  Includes enhanced logging for webhook debugging and recovery tracking.
  """
  def find_intent(nil, nil) do
    require Logger

    Logger.debug("PaymentIntent lookup with nil values",
      lookup_method: "lookup_failed_missing_both"
    )

    nil
  end

  def find_intent(payment_id, checkout_session_id) do
    require Logger

    # Use conditional logic instead of complex OR query to avoid PostgreSQL
    # parameter type inference errors (ERROR 42P18)
    case {payment_id, checkout_session_id} do
      {pid, _} when is_binary(pid) and pid != "" ->
        # Priority: Use payment_id if available
        Logger.debug("🔍 PaymentIntent lookup by payment_id",
          payment_id: pid,
          lookup_method: "payment_id"
        )

        result =
          Repo.one(
            from i in PaymentIntent,
              where: i.payment_id == ^pid
          )

        if result do
          Logger.debug("✅ PaymentIntent found",
            intent_id: result.id,
            status: result.status,
            lookup_method_used: "payment_id"
          )
        else
          Logger.debug("❌ PaymentIntent not found by payment_id",
            payment_id: pid
          )
        end

        result

      {_, sid} when is_binary(sid) and sid != "" ->
        # Fallback: Use checkout_session_id if payment_id not available
        Logger.debug("🔍 PaymentIntent lookup by checkout_session_id",
          checkout_session_id: sid,
          lookup_method: "checkout_session_id"
        )

        result =
          Repo.one(
            from i in PaymentIntent,
              where: i.checkout_session_id == ^sid
          )

        if result do
          Logger.debug("✅ PaymentIntent found",
            intent_id: result.id,
            status: result.status,
            lookup_method_used: "checkout_session_id"
          )
        else
          Logger.debug("❌ PaymentIntent not found by checkout_session_id",
            checkout_session_id: sid
          )
        end

        result

      _ ->
        # Both are nil or empty strings
        Logger.debug("PaymentIntent lookup failed - invalid parameters",
          payment_id: payment_id,
          checkout_session_id: checkout_session_id
        )

        nil
    end
  end

  @doc """
  Finds a payment intent by payment_id.
  """
  def find_by_payment_id(provider, environment, payment_id) when is_binary(payment_id) do
    Repo.one(
      from i in PaymentIntent,
        where:
          i.provider == ^provider and
            i.environment == ^environment and
            i.payment_id == ^payment_id
    )
  end

  @doc """
  Finds a payment intent by checkout_session_id.
  """
  def find_by_checkout_session_id(provider, environment, checkout_session_id)
      when is_binary(checkout_session_id) do
    Repo.one(
      from i in PaymentIntent,
        where:
          i.provider == ^provider and
            i.environment == ^environment and
            i.checkout_session_id == ^checkout_session_id
    )
  end

  @doc """
  Updates payment_id for an intent (when webhook provides it).
  """
  def update_payment_id(intent, payment_id) when is_binary(payment_id) do
    intent
    |> changeset(%{payment_id: payment_id})
    |> Repo.update()
  end

  @doc """
  Marks a payment intent as credited.
  """
  def mark_credited!(%PaymentIntent{} = intent) do
    intent
    |> changeset(%{status: "credited"})
    |> Repo.update!()
  end

  def mark_credited(%PaymentIntent{} = intent) do
    intent
    |> changeset(%{status: "credited"})
    |> Repo.update()
  end

  @doc """
  Marks a payment intent as failed with reason.
  """
  def mark_failed!(%PaymentIntent{} = intent, reason) do
    metadata = Map.merge(intent.metadata || %{}, %{"failure_reason" => to_string(reason)})

    intent
    |> changeset(%{status: "failed", metadata: metadata})
    |> Repo.update!()
  end

  def mark_failed(%PaymentIntent{} = intent, reason) do
    metadata = Map.merge(intent.metadata || %{}, %{"failure_reason" => to_string(reason)})

    intent
    |> changeset(%{status: "failed", metadata: metadata})
    |> Repo.update()
  end

  @doc """
  Gets all payment intents for a workspace.
  """
  def get_by_workspace(workspace_id) do
    Repo.all(
      from i in PaymentIntent,
        where: i.workspace_id == ^workspace_id,
        order_by: [desc: i.created_at]
    )
  end

  @doc """
  Gets the most recent pending intent for a workspace.
  """
  def get_pending_by_workspace(workspace_id) do
    Repo.one(
      from i in PaymentIntent,
        where: i.workspace_id == ^workspace_id and i.status == "pending",
        order_by: [desc: i.created_at],
        limit: 1
    )
  end

  @doc """
  Reloads a payment intent from database.
  """
  def reload(%PaymentIntent{id: id}) do
    Repo.get!(PaymentIntent, id)
  end

  @doc """
  Gets payment intent by ID.
  """
  def get!(id) do
    Repo.get!(PaymentIntent, id)
  end

  def get(id) do
    Repo.get(PaymentIntent, id)
  end

  @doc """
  Determines current environment based on application config.
  """
  def current_environment do
    if Application.get_env(:sparkline, :env) == :prod do
      "production"
    else
      "test"
    end
  end
end
