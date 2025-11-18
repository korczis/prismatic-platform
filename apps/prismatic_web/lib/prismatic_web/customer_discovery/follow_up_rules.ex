defmodule PrismaticWeb.CustomerDiscovery.FollowUpRules do
  @moduledoc """
  Business rules for automated follow-up scheduling.

  Defines follow-up sequences, timing rules, and smart scheduling logic
  for different prospect segments and scenarios.

  PLAT-3032: Automated follow-up scheduling system.

  ## Follow-up Sequences

  ### Initial Outreach Sequence
  - Day 3: Gentle email follow-up if no response
  - Day 7: LinkedIn follow-up if no response
  - Day 14: Final email follow-up
  - Day 21: Mark as "no_response" and stop

  ### Interview Reminder Sequence
  - 1 day before: Reminder email with meeting link
  - 1 hour before: Final reminder email

  ### Interview Follow-up Sequence
  - 1 day after: Thank you email + next steps
  - 1 week after: Check-in email for feedback

  ### Response Follow-up Sequence (Positive)
  - Immediate: Send relevant materials
  - 2 days: Schedule demo/deeper conversation

  ### Response Follow-up Sequence (Interested)
  - Immediate: Send detailed information
  - 3 days: Follow up on interest level
  - 7 days: Final engagement attempt

  ## Smart Timing Rules

  - Business hours: 9 AM - 5 PM in prospect's time zone
  - Avoid weekends for professional segments
  - Segment-specific timing optimization
  - Blackout periods (holidays, weekends)
  """

  alias PrismaticWeb.CustomerDiscovery.Prospect

  @type follow_up_step :: %{
          delay_days: integer(),
          follow_up_type: String.t(),
          template_id: String.t()
        }

  @type follow_up_sequence :: [follow_up_step()]

  @default_time_zone "America/New_York"

  @doc """
  Returns the follow-up sequence for initial outreach based on prospect segment.

  ## Parameters

    - `segment` - Prospect segment (e.g., "law_enforcement", "corporate")

  ## Returns

    List of follow-up steps with delay, type, and template information

  ## Examples

      iex> get_initial_outreach_sequence("law_enforcement")
      [
        %{delay_days: 3, follow_up_type: "email", template_id: "follow_up_gentle_law_enforcement"},
        %{delay_days: 7, follow_up_type: "linkedin", template_id: "follow_up_linkedin_law_enforcement"},
        %{delay_days: 14, follow_up_type: "email", template_id: "follow_up_final_law_enforcement"}
      ]

  """
  @spec get_initial_outreach_sequence(String.t()) :: follow_up_sequence()
  def get_initial_outreach_sequence(segment) do
    case segment do
      "law_enforcement" ->
        [
          %{delay_days: 3, follow_up_type: "email", template_id: "follow_up_gentle_law_enforcement"},
          %{delay_days: 7, follow_up_type: "linkedin", template_id: "follow_up_linkedin_law_enforcement"},
          %{delay_days: 14, follow_up_type: "email", template_id: "follow_up_final_law_enforcement"}
        ]

      "legal_professionals" ->
        [
          %{delay_days: 3, follow_up_type: "email", template_id: "follow_up_gentle_legal_professionals"},
          %{delay_days: 7, follow_up_type: "linkedin", template_id: "follow_up_linkedin_legal_professionals"},
          %{delay_days: 14, follow_up_type: "email", template_id: "follow_up_final_legal_professionals"}
        ]

      "journalists" ->
        [
          %{delay_days: 2, follow_up_type: "email", template_id: "follow_up_gentle_journalists"},
          %{delay_days: 5, follow_up_type: "linkedin", template_id: "follow_up_linkedin_journalists"},
          %{delay_days: 10, follow_up_type: "email", template_id: "follow_up_final_journalists"}
        ]

      "investigators" ->
        [
          %{delay_days: 3, follow_up_type: "email", template_id: "follow_up_gentle_investigators"},
          %{delay_days: 7, follow_up_type: "linkedin", template_id: "follow_up_linkedin_investigators"},
          %{delay_days: 14, follow_up_type: "email", template_id: "follow_up_final_investigators"}
        ]

      _ ->
        # Generic sequence for other segments
        [
          %{delay_days: 3, follow_up_type: "email", template_id: "follow_up_gentle_generic"},
          %{delay_days: 7, follow_up_type: "email", template_id: "follow_up_final_generic"}
        ]
    end
  end

  @doc """
  Returns the follow-up sequence for interview reminders.

  ## Returns

    List of follow-up steps for interview reminders

  ## Examples

      iex> get_interview_reminder_sequence()
      [
        %{delay_days: -1, follow_up_type: "email", template_id: "interview_reminder_1_day"},
        %{delay_hours: -1, follow_up_type: "email", template_id: "interview_reminder_1_hour"}
      ]

  """
  @spec get_interview_reminder_sequence() :: follow_up_sequence()
  def get_interview_reminder_sequence do
    [
      %{delay_days: -1, follow_up_type: "email", template_id: "interview_reminder_1_day"},
      %{delay_hours: -1, follow_up_type: "email", template_id: "interview_reminder_1_hour"}
    ]
  end

  @doc """
  Returns the follow-up sequence after an interview is completed.

  ## Returns

    List of follow-up steps for post-interview engagement

  ## Examples

      iex> get_interview_follow_up_sequence()
      [
        %{delay_days: 1, follow_up_type: "email", template_id: "interview_thank_you"},
        %{delay_days: 7, follow_up_type: "email", template_id: "interview_feedback_request"}
      ]

  """
  @spec get_interview_follow_up_sequence() :: follow_up_sequence()
  def get_interview_follow_up_sequence do
    [
      %{delay_days: 1, follow_up_type: "email", template_id: "interview_thank_you"},
      %{delay_days: 7, follow_up_type: "email", template_id: "interview_feedback_request"}
    ]
  end

  @doc """
  Returns the follow-up sequence for positive responses.

  ## Returns

    List of follow-up steps for positive engagement

  ## Examples

      iex> get_positive_response_sequence()
      [
        %{delay_hours: 0, follow_up_type: "email", template_id: "response_positive_materials"},
        %{delay_days: 2, follow_up_type: "email", template_id: "response_positive_demo_scheduling"}
      ]

  """
  @spec get_positive_response_sequence() :: follow_up_sequence()
  def get_positive_response_sequence do
    [
      %{delay_hours: 0, follow_up_type: "email", template_id: "response_positive_materials"},
      %{delay_days: 2, follow_up_type: "email", template_id: "response_positive_demo_scheduling"}
    ]
  end

  @doc """
  Returns the follow-up sequence for interested responses.

  ## Returns

    List of follow-up steps for interested engagement

  ## Examples

      iex> get_interested_response_sequence()
      [
        %{delay_hours: 0, follow_up_type: "email", template_id: "response_interested_information"},
        %{delay_days: 3, follow_up_type: "email", template_id: "response_interested_check_in"},
        %{delay_days: 7, follow_up_type: "email", template_id: "response_interested_final"}
      ]

  """
  @spec get_interested_response_sequence() :: follow_up_sequence()
  def get_interested_response_sequence do
    [
      %{delay_hours: 0, follow_up_type: "email", template_id: "response_interested_information"},
      %{delay_days: 3, follow_up_type: "email", template_id: "response_interested_check_in"},
      %{delay_days: 7, follow_up_type: "email", template_id: "response_interested_final"}
    ]
  end

  @doc """
  Calculates the scheduled time for a follow-up step, considering business hours
  and time zone preferences.

  ## Parameters

    - `base_time` - Base DateTime to calculate from (usually now or prospect's last contact)
    - `step` - Follow-up step with delay information
    - `prospect` - Prospect record (optional, for segment-specific timing)

  ## Returns

    DateTime in UTC when the follow-up should be scheduled

  ## Examples

      iex> calculate_scheduled_time(~U[2025-11-07 10:00:00Z], %{delay_days: 3}, prospect)
      ~U[2025-11-10 14:00:00Z]  # Adjusted to business hours

  """
  @spec calculate_scheduled_time(DateTime.t(), map(), Prospect.t() | nil) :: DateTime.t()
  def calculate_scheduled_time(base_time, step, prospect \\ nil)

  @spec calculate_scheduled_time(term(), term(), term()) :: term()
  def calculate_scheduled_time(base_time, %{delay_hours: hours}, prospect) do
    scheduled_time = DateTime.add(base_time, hours * 3600, :second)
    adjust_to_business_hours(scheduled_time, prospect)
  end

  @spec calculate_scheduled_time(term(), term(), term()) :: term()
  def calculate_scheduled_time(base_time, %{delay_days: days}, prospect) do
    scheduled_time = DateTime.add(base_time, days * 24 * 3600, :second)
    adjusted_time = adjust_to_business_hours(scheduled_time, prospect)
    skip_weekends(adjusted_time, prospect)
  end

  @doc """
  Adjusts a DateTime to business hours (9 AM - 5 PM) in the appropriate time zone.

  ## Parameters

    - `datetime` - DateTime to adjust (in UTC)
    - `prospect` - Prospect record (optional, for segment-specific rules)

  ## Returns

    Adjusted DateTime in UTC, shifted to business hours if needed

  """
  @spec adjust_to_business_hours(DateTime.t(), Prospect.t() | nil) :: DateTime.t()
  def adjust_to_business_hours(datetime, prospect \\ nil) do
    time_zone = get_time_zone_for_prospect(prospect)

    # Convert to local time zone
    local_time = DateTime.shift_zone!(datetime, time_zone)
    hour = local_time.hour

    adjusted_local =
      cond do
        # Before 9 AM -> shift to 9 AM same day
        hour < 9 ->
          %{local_time | hour: 9, minute: 0, second: 0}

        # After 5 PM -> shift to 9 AM next day
        hour >= 17 ->
          next_day = DateTime.add(local_time, 24 * 3600, :second)
          %{next_day | hour: 9, minute: 0, second: 0}

        # Within business hours -> keep as is
        true ->
          local_time
      end

    # Convert back to UTC
    DateTime.shift_zone!(adjusted_local, "Etc/UTC")
  rescue
    _ -> datetime
  end

  @doc """
  Skips weekends by moving scheduled time to next Monday at 9 AM.

  ## Parameters

    - `datetime` - DateTime to check (in UTC)
    - `prospect` - Prospect record (optional, for segment-specific rules)

  ## Returns

    Adjusted DateTime in UTC, moved to Monday if on weekend

  """
  @spec skip_weekends(DateTime.t(), Prospect.t() | nil) :: DateTime.t()
  def skip_weekends(datetime, prospect \\ nil) do
    time_zone = get_time_zone_for_prospect(prospect)
    local_time = DateTime.shift_zone!(datetime, time_zone)
    day_of_week = Date.day_of_week(local_time)

    adjusted_local =
      cond do
        # Saturday -> move to Monday 9 AM
        day_of_week == 6 ->
          monday = DateTime.add(local_time, 2 * 24 * 3600, :second)
          %{monday | hour: 9, minute: 0, second: 0}

        # Sunday -> move to Monday 9 AM
        day_of_week == 7 ->
          monday = DateTime.add(local_time, 1 * 24 * 3600, :second)
          %{monday | hour: 9, minute: 0, second: 0}

        # Weekday -> keep as is
        true ->
          local_time
      end

    # Convert back to UTC
    DateTime.shift_zone!(adjusted_local, "Etc/UTC")
  rescue
    _ -> datetime
  end

  @doc """
  Determines if a follow-up should be cancelled based on prospect status.

  ## Parameters

    - `prospect` - Prospect record with current status

  ## Returns

    - `{:cancel, reason}` - Should be cancelled with reason
    - `:continue` - Should continue as planned

  ## Examples

      iex> should_cancel_follow_ups?(%Prospect{status: "converted"})
      {:cancel, "prospect_converted"}

      iex> should_cancel_follow_ups?(%Prospect{status: "contacted"})
      :continue

  """
  @spec should_cancel_follow_ups?(Prospect.t()) :: {:cancel, String.t()} | :continue
  def should_cancel_follow_ups?(%Prospect{status: status}) do
    case status do
      "converted" -> {:cancel, "prospect_converted"}
      "declined" -> {:cancel, "prospect_declined"}
      "inactive" -> {:cancel, "prospect_inactive"}
      "responded" -> {:cancel, "prospect_responded"}
      _ -> :continue
    end
  end

  # Private helper functions

  defp get_time_zone_for_prospect(nil), do: @default_time_zone

  defp get_time_zone_for_prospect(%Prospect{segment: segment}) do
    case segment do
      "law_enforcement" -> "America/New_York"
      "legal_professionals" -> "America/New_York"
      "journalists" -> "America/Chicago"
      _ -> @default_time_zone
    end
  end
end
