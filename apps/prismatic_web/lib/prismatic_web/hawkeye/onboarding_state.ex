defmodule PrismaticWeb.Hawkeye.OnboardingState do
  @moduledoc """
  Schema for HAWKEYE onboarding state tracking.

  Tracks user progress through the 5-step onboarding wizard:
  1. Company Details
  2. Website & Tracking Script
  3. Notification Preferences
  4. Integration Setup
  5. Review & Confirm
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @company_sizes ["1-10", "11-50", "51-200", "201-500", "500+"]

  schema "hawkeye_onboarding_states" do
    belongs_to :user, PrismaticWeb.Accounts.User

    # Step tracking
    field :current_step, :integer, default: 1
    field :completed_steps, {:array, :integer}, default: []

    # Step 1: Company Details
    field :company_name, :string
    field :company_website, :string
    field :company_size, :string
    field :industry, :string

    # Step 2: Website & Tracking Script
    field :website_url, :string
    field :tracking_script_installed, :boolean, default: false

    # Step 3: Notification Preferences
    field :notification_preferences, :map

    # Step 4: Integration Setup
    field :integrations, :map

    # Completion tracking
    field :completed_at, :utc_datetime
    field :skipped_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for Step 1: Company Details
  """
  def step1_changeset(onboarding_state, attrs) do
    onboarding_state
    |> cast(attrs, [:company_name, :company_website, :company_size, :industry])
    |> validate_required([:company_name])
    |> validate_length(:company_name, min: 2, max: 255)
    |> validate_inclusion(:company_size, @company_sizes)
    |> validate_format(:company_website, ~r/^https?:\/\//,
      message: "must be a valid URL starting with http:// or https://"
    )
    |> update_step_progress(1)
  end

  @doc """
  Changeset for Step 2: Website & Tracking Script
  """
  def step2_changeset(onboarding_state, attrs) do
    onboarding_state
    |> cast(attrs, [:website_url, :tracking_script_installed])
    |> validate_required([:website_url])
    |> validate_format(:website_url, ~r/^https?:\/\//,
      message: "must be a valid URL starting with http:// or https://"
    )
    |> update_step_progress(2)
  end

  @doc """
  Changeset for Step 3: Notification Preferences
  """
  def step3_changeset(onboarding_state, attrs) do
    onboarding_state
    |> cast(attrs, [:notification_preferences])
    |> validate_notification_preferences()
    |> update_step_progress(3)
  end

  @doc """
  Changeset for Step 4: Integration Setup
  """
  def step4_changeset(onboarding_state, attrs) do
    onboarding_state
    |> cast(attrs, [:integrations])
    |> update_step_progress(4)
  end

  @doc """
  Changeset for Step 5: Review & Confirm (completion)
  """
  def step5_changeset(onboarding_state, attrs) do
    onboarding_state
    |> cast(attrs, [:completed_at])
    |> put_change(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
    |> put_change(:current_step, 6)  # Mark as beyond last step
    |> add_to_completed_steps(5)
  end

  @doc """
  Changeset for skipping onboarding
  """
  def skip_changeset(onboarding_state) do
    onboarding_state
    |> change()
    |> put_change(:skipped_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Navigation changeset for moving to a specific step
  """
  def navigate_to_step_changeset(onboarding_state, step) when step in 1..5 do
    onboarding_state
    |> change()
    |> put_change(:current_step, step)
  end

  # Private functions

  defp validate_notification_preferences(changeset) do
    case get_field(changeset, :notification_preferences) do
      nil ->
        changeset

      prefs when is_map(prefs) ->
        # Validate structure
        required_keys = [:email, :slack, :webhook]

        if Enum.all?(required_keys, &Map.has_key?(prefs, &1)) do
          changeset
        else
          add_error(changeset, :notification_preferences,
            "must contain keys: email, slack, webhook"
          )
        end

      _ ->
        add_error(changeset, :notification_preferences, "must be a map")
    end
  end

  defp update_step_progress(changeset, step_number) do
    changeset
    |> put_change(:current_step, step_number + 1)
    |> add_to_completed_steps(step_number)
  end

  defp add_to_completed_steps(changeset, step_number) do
    current_completed = get_field(changeset, :completed_steps, [])

    if step_number in current_completed do
      changeset
    else
      new_completed = Enum.sort([step_number | current_completed])
      put_change(changeset, :completed_steps, new_completed)
    end
  end
end
