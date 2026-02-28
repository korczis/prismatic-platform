defmodule PrismaticWeb.CustomerDiscovery.CalendarService do
  @moduledoc """
  Calendar integration service for customer discovery interview scheduling.

  Provides production-ready Google Calendar and Calendly API integration with:
  - Calendar event creation with automatic meeting links
  - Email calendar invitations via existing EmailService
  - Time zone support with proper UTC conversion
  - Conflict detection and validation
  - OAuth2 authentication with token refresh
  - Comprehensive error handling and retry logic

  ## Supported Providers

  - **Google Calendar**: Full calendar API with Google Meet integration
  - **Calendly**: Self-service booking pages with webhook support

  ## Configuration

  Set these environment variables:

      # Google Calendar
      GOOGLE_CALENDAR_CLIENT_ID=xxxxx.apps.googleusercontent.com
      GOOGLE_CALENDAR_CLIENT_SECRET=xxxxx
      GOOGLE_CALENDAR_CALENDAR_ID=primary  # Or specific calendar ID
      GOOGLE_CALENDAR_REFRESH_TOKEN=xxxxx  # OAuth2 refresh token

      # Calendly
      CALENDLY_API_KEY=xxxxx
      CALENDLY_ORG_URI=https://api.calendly.com/organizations/xxxxx
      CALENDLY_EVENT_TYPE_UUID=xxxxx

      # Meeting Provider (optional - defaults to provider's native)
      MEETING_PROVIDER=google_meet  # or zoom, teams

  ## OAuth2 Setup (Google Calendar)

  1. Create project in Google Cloud Console
  2. Enable Google Calendar API
  3. Create OAuth 2.0 credentials (Web application)
  4. Set redirect URI: http://localhost:4000/auth/google/callback
  5. Get authorization code and exchange for refresh token
  6. Store refresh token in environment

  ## Examples

      # Create calendar event for interview
      iex> CalendarService.create_interview_event(prospect, interview_params)
      {:ok, %{
        event_id: "google_event_id_123",
        meeting_link: "https://meet.google.com/abc-defg-hij",
        calendar_invite_sent: true,
        ics_url: "https://calendar.google.com/event?eid=..."
      }}

      # Check for scheduling conflicts
      iex> CalendarService.check_conflicts(~U[2025-11-10 14:00:00Z], 30)
      {:ok, []}  # No conflicts

      # Cancel interview event
      iex> CalendarService.cancel_interview_event("google_event_id_123")
      {:ok, :cancelled}
  """

  alias PrismaticWeb.CustomerDiscovery.Calendar.CalendlyClient
  alias PrismaticWeb.CustomerDiscovery.Calendar.GoogleCalendarClient
  alias PrismaticWeb.CustomerDiscovery.EmailService
  alias PrismaticWeb.CustomerDiscovery.Prospect

  require Logger

  @type interview_params :: %{
          scheduled_at: DateTime.t(),
          duration: integer(),
          notes: String.t() | nil,
          interviewer_email: String.t() | nil,
          time_zone: String.t() | nil
        }

  @type calendar_event :: %{
          event_id: String.t(),
          meeting_link: String.t(),
          calendar_invite_sent: boolean(),
          ics_url: String.t(),
          provider: :google_calendar | :calendly
        }

  @default_duration 30
  @default_time_zone "America/New_York"
  @default_interviewer System.get_env("DEFAULT_INTERVIEWER_EMAIL") || "team@prismatic.com"

  @doc """
  Creates a calendar event for a customer discovery interview.

  Routes to appropriate provider (Google Calendar or Calendly) based on configuration.
  Automatically generates meeting links and sends calendar invitations.

  ## Parameters

    - `prospect` - %Prospect{} with interview details
    - `interview_params` - Map with scheduled_at, duration, notes, etc.

  ## Returns

    - `{:ok, calendar_event}` - Event created successfully
    - `{:error, reason}` - Failed to create event

  ## Examples

      iex> create_interview_event(prospect, %{
        scheduled_at: ~U[2025-11-10 14:00:00Z],
        duration: 30,
        notes: "Discuss law enforcement segment needs"
      })
      {:ok, %{event_id: "...", meeting_link: "https://meet.google.com/...", ...}}
  """
  @spec create_interview_event(Prospect.t(), interview_params()) ::
          {:ok, calendar_event()} | {:error, term()}
  @spec create_interview_event(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_interview_event(%Prospect{} = prospect, params) do
    Logger.info("Creating calendar event for interview",
      prospect_id: prospect.id,
      scheduled_at: Map.get(params, :scheduled_at)
    )

    with :ok <- validate_interview_params(params),
         :ok <- check_business_hours(Map.get(params, :scheduled_at)),
         {:ok, []} <- check_conflicts(Map.get(params, :scheduled_at), Map.get(params, :duration, @default_duration)),
         {:ok, event_data} <- build_event_data(prospect, params),
         {:ok, calendar_event} <- create_event_with_provider(event_data),
         {:ok, _invite} <- send_calendar_invitation(prospect, calendar_event, params) do
      Logger.info("Calendar event created successfully",
        prospect_id: prospect.id,
        event_id: calendar_event.event_id,
        meeting_link: calendar_event.meeting_link
      )

      # Broadcast event creation via PubSub
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "customer_discovery",
        {:calendar_event_created, prospect.id, calendar_event}
      )

      {:ok, calendar_event}
    else
      {:error, :conflicts_found, conflicts} ->
        Logger.warning("Scheduling conflicts detected",
          prospect_id: prospect.id,
          conflicts: inspect(conflicts)
        )

        {:error, {:conflicts_found, conflicts}}

      {:error, reason} = error ->
        Logger.error("Failed to create calendar event",
          prospect_id: prospect.id,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Checks for scheduling conflicts at the specified time.

  Queries calendar for existing events during the proposed time slot.

  ## Parameters

    - `scheduled_at` - DateTime in UTC
    - `duration` - Duration in minutes

  ## Returns

    - `{:ok, []}` - No conflicts
    - `{:ok, [conflicts]}` - List of conflicting events
    - `{:error, reason}` - Failed to check conflicts

  ## Examples

      iex> check_conflicts(~U[2025-11-10 14:00:00Z], 30)
      {:ok, []}

      iex> check_conflicts(~U[2025-11-10 14:00:00Z], 30)
      {:ok, [%{summary: "Existing Meeting", start: ~U[2025-11-10 14:15:00Z]}]}
  """
  @spec check_conflicts(DateTime.t(), integer()) ::
          {:ok, list()} | {:error, :conflicts_found, list()} | {:error, term()}
  @spec check_conflicts(term(), term()) :: term()
  def check_conflicts(scheduled_at, duration) when is_integer(duration) and duration > 0 do
    end_time = DateTime.add(scheduled_at, duration * 60, :second)

    case get_calendar_client().list_events(scheduled_at, end_time) do
      {:ok, []} ->
        {:ok, []}

      {:ok, events} ->
        conflicts = Enum.filter(events, &overlaps?(&1, scheduled_at, end_time))

        if conflicts == [] do
          {:ok, []}
        else
          {:error, :conflicts_found, conflicts}
        end

      {:error, reason} = error ->
        Logger.error("Failed to check conflicts", reason: inspect(reason))
        error
    end
  end

  @doc """
  Cancels a calendar event and notifies attendees.

  ## Parameters

    - `event_id` - Calendar event ID to cancel

  ## Returns

    - `{:ok, :cancelled}` - Event cancelled successfully
    - `{:error, reason}` - Failed to cancel event

  ## Examples

      iex> cancel_interview_event("google_event_id_123")
      {:ok, :cancelled}
  """
  @spec cancel_interview_event(String.t()) :: {:ok, :cancelled} | {:error, term()}
  def cancel_interview_event(event_id) when is_binary(event_id) do
    Logger.info("Cancelling calendar event", event_id: event_id)

    case get_calendar_client().cancel_event(event_id) do
      {:ok, _} ->
        Logger.info("Calendar event cancelled", event_id: event_id)

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "customer_discovery",
          {:calendar_event_cancelled, event_id}
        )

        {:ok, :cancelled}

      {:error, reason} = error ->
        Logger.error("Failed to cancel event", event_id: event_id, reason: inspect(reason))
        error
    end
  end

  @doc """
  Reschedules an existing calendar event to a new time.

  ## Parameters

    - `event_id` - Existing event ID
    - `new_scheduled_at` - New DateTime in UTC
    - `new_duration` - New duration in minutes (optional)

  ## Returns

    - `{:ok, updated_event}` - Event rescheduled successfully
    - `{:error, reason}` - Failed to reschedule

  ## Examples

      iex> reschedule_interview_event("event_123", ~U[2025-11-11 15:00:00Z])
      {:ok, %{event_id: "event_123", ...}}
  """
  @spec reschedule_interview_event(String.t(), DateTime.t(), integer() | nil) ::
          {:ok, calendar_event()} | {:error, term()}
  @spec reschedule_interview_event(term(), term(), term()) :: term()
  def reschedule_interview_event(event_id, new_scheduled_at, new_duration \\ nil) do
    Logger.info("Rescheduling calendar event",
      event_id: event_id,
      new_scheduled_at: new_scheduled_at
    )

    duration = new_duration || @default_duration

    with {:ok, []} <- check_conflicts(new_scheduled_at, duration),
         {:ok, updated_event} <-
           get_calendar_client().update_event(event_id, %{
             start: new_scheduled_at,
             duration: duration
           }) do
      Logger.info("Calendar event rescheduled", event_id: event_id)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "customer_discovery",
        {:calendar_event_rescheduled, event_id, updated_event}
      )

      {:ok, updated_event}
    else
      {:error, :conflicts_found, conflicts} ->
        {:error, {:conflicts_found, conflicts}}

      {:error, reason} = error ->
        Logger.error("Failed to reschedule event", event_id: event_id, reason: inspect(reason))
        error
    end
  end

  @doc """
  Gets available time slots for scheduling interviews.

  Queries calendar for free/busy information and returns available slots.

  ## Parameters

    - `start_date` - Start of search range
    - `end_date` - End of search range
    - `duration` - Required duration in minutes

  ## Returns

    - `{:ok, [available_slots]}` - List of available DateTime slots
    - `{:error, reason}` - Failed to get availability

  ## Examples

      iex> get_available_slots(~D[2025-11-10], ~D[2025-11-14], 30)
      {:ok, [~U[2025-11-10 14:00:00Z], ~U[2025-11-10 15:00:00Z], ...]}
  """
  @spec get_available_slots(Date.t(), Date.t(), integer()) ::
          {:ok, list(DateTime.t())} | {:error, term()}
  @spec get_available_slots(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_available_slots(start_date, end_date, duration) do
    start_datetime = DateTime.new!(start_date, ~T[09:00:00], "Etc/UTC")
    end_datetime = DateTime.new!(end_date, ~T[17:00:00], "Etc/UTC")

    case get_calendar_client().get_freebusy(start_datetime, end_datetime) do
      {:ok, free_slots} ->
        available = filter_available_slots(free_slots, duration)
        {:ok, available}

      {:error, reason} = error ->
        Logger.error("Failed to get available slots", reason: inspect(reason))
        error
    end
  end

  # Private Functions

  defp validate_interview_params(params) do
    cond do
      is_nil(Map.get(params, :scheduled_at)) ->
        {:error, :missing_scheduled_at}

      not is_struct(Map.get(params, :scheduled_at), DateTime) ->
        {:error, :invalid_scheduled_at}

      DateTime.before?(Map.get(params, :scheduled_at), DateTime.truncate(DateTime.utc_now(), :second)) ->
        {:error, :scheduled_at_in_past}

      true ->
        :ok
    end
  end

  defp check_business_hours(scheduled_at) do
    # Convert to Eastern Time for business hours check
    eastern_time = DateTime.shift_zone!(scheduled_at, @default_time_zone)
    hour = eastern_time.hour
    day_of_week = Date.day_of_week(eastern_time)

    cond do
      # Weekend
      day_of_week in [6, 7] ->
        {:error, :outside_business_hours}

      # Before 9 AM or after 5 PM ET
      hour < 9 or hour >= 17 ->
        {:error, :outside_business_hours}

      true ->
        :ok
    end
  rescue
    _ -> {:error, :invalid_time_zone}
  end

  defp build_event_data(%Prospect{} = prospect, params) do
    scheduled_at = Map.get(params, :scheduled_at)
    duration = Map.get(params, :duration) || @default_duration
    end_time = DateTime.add(scheduled_at, duration * 60, :second)
    interviewer_email = Map.get(params, :interviewer_email) || @default_interviewer
    time_zone = Map.get(params, :time_zone) || @default_time_zone

    event_data = %{
      summary: "Customer Discovery Interview - #{prospect.company}",
      description: build_event_description(prospect, params),
      start: scheduled_at,
      end: end_time,
      time_zone: time_zone,
      attendees: [
        %{email: prospect.email, name: prospect.name, required: true},
        %{email: interviewer_email, required: true}
      ],
      reminders: [
        %{method: "email", minutes: 24 * 60},
        %{method: "email", minutes: 60},
        %{method: "popup", minutes: 10}
      ],
      metadata: %{
        prospect_id: prospect.id,
        segment: prospect.segment,
        interview_type: "customer_discovery"
      }
    }

    {:ok, event_data}
  end

  defp build_event_description(prospect, params) do
    String.trim("""
    Customer Discovery Interview

    Prospect: #{prospect.name}
    Company: #{prospect.company}
    Segment: #{format_segment(prospect.segment)}

    Interview Details:
    - Duration: #{Map.get(params, :duration, @default_duration)} minutes
    - Type: Customer Discovery
    #{if Map.get(params, :notes), do: "- Notes: #{Map.get(params, :notes)}", else: ""}

    This interview is part of our customer discovery process to understand
    your needs and how Prismatic Platform can help your organization.

    Please join the meeting at the scheduled time using the link provided.
    """)
  end

  defp format_segment(segment) do
    segment
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp create_event_with_provider(event_data) do
    case get_calendar_provider() do
      :google_calendar ->
        GoogleCalendarClient.create_event(event_data)

      :calendly ->
        CalendlyClient.create_event(event_data)

      provider ->
        {:error, {:unsupported_provider, provider}}
    end
  end

  defp send_calendar_invitation(prospect, calendar_event, params) do
    # Generate professional email with calendar details
    email_template = build_invitation_email(prospect, calendar_event, params)

    case EmailService.send_email(prospect, email_template) do
      {:ok, _delivery_info} ->
        {:ok, :sent}

      {:error, reason} ->
        Logger.warning("Failed to send calendar invitation email",
          prospect_id: prospect.id,
          event_id: calendar_event.event_id,
          reason: inspect(reason)
        )

        # Don't fail event creation if email fails
        {:ok, :email_failed}
    end
  end

  defp build_invitation_email(prospect, calendar_event, params) do
    scheduled_at = Map.get(params, :scheduled_at)
    duration = Map.get(params, :duration) || @default_duration
    time_zone = Map.get(params, :time_zone) || @default_time_zone

    local_time = DateTime.shift_zone!(scheduled_at, time_zone)

    %{
      template_id: "calendar_invitation",
      subject: "Interview Scheduled - Prismatic Platform",
      html_body: """
      <h2>Interview Scheduled</h2>
      <p>Hi #{prospect.name},</p>
      <p>Your customer discovery interview has been scheduled:</p>
      <ul>
        <li><strong>Date:</strong> #{Calendar.strftime(local_time, "%A, %B %d, %Y")}</li>
        <li><strong>Time:</strong> #{Calendar.strftime(local_time, "%I:%M %p")} #{time_zone}</li>
        <li><strong>Duration:</strong> #{duration} minutes</li>
      </ul>
      <p><a href="#{calendar_event.meeting_link}" style="background: #3b82f6; color: white; padding: 12px 24px; text-decoration: none; border-radius: 6px; display: inline-block;">Join Meeting</a></p>
      <p>You can also <a href="#{calendar_event.ics_url}">add this to your calendar</a>.</p>
      <p>We look forward to speaking with you!</p>
      <p>Best regards,<br>The Prismatic Team</p>
      """,
      text_body: """
      Interview Scheduled

      Hi #{prospect.name},

      Your customer discovery interview has been scheduled:

      Date: #{Calendar.strftime(local_time, "%A, %B %d, %Y")}
      Time: #{Calendar.strftime(local_time, "%I:%M %p")} #{time_zone}
      Duration: #{duration} minutes

      Join Meeting: #{calendar_event.meeting_link}
      Add to Calendar: #{calendar_event.ics_url}

      We look forward to speaking with you!

      Best regards,
      The Prismatic Team
      """
    }
  end

  defp overlaps?(event, start_time, end_time) do
    event_start = Map.get(event, :start)
    event_end = Map.get(event, :end)

    # Events overlap if one starts before the other ends
    DateTime.before?(event_start, end_time) and
      DateTime.after?(event_end, start_time)
  end

  defp filter_available_slots(free_slots, duration) do
    duration_seconds = duration * 60

    Enum.flat_map(free_slots, fn {slot_start, slot_end} ->
      slot_duration = DateTime.diff(slot_end, slot_start)

      if slot_duration >= duration_seconds do
        generate_time_slots(slot_start, slot_end, duration_seconds)
      else
        []
      end
    end)
  end

  defp generate_time_slots(start_time, end_time, duration_seconds) do
    start_time
    |> Stream.unfold(fn current_time ->
      next_time = DateTime.add(current_time, duration_seconds, :second)

      if DateTime.after?(next_time, end_time) do
        nil
      else
        {current_time, next_time}
      end
    end)
    |> Enum.to_list()
  end

  defp get_calendar_provider do
    case System.get_env("CALENDAR_PROVIDER") do
      "calendly" -> :calendly
      "google_calendar" -> :google_calendar
      nil -> :google_calendar
      provider -> String.to_existing_atom(provider)
    end
  rescue
    ArgumentError -> :google_calendar
  end

  defp get_calendar_client do
    case get_calendar_provider() do
      :google_calendar -> GoogleCalendarClient
      :calendly -> CalendlyClient
    end
  end
end
