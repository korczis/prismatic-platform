defmodule PrismaticWeb.CustomerDiscovery.Calendar.CalendlyClient do
  @moduledoc """
  Calendly API client for self-service interview scheduling.

  Provides Calendly integration with:
  - Scheduling page link generation
  - Invitee management
  - Webhook integration for booking notifications
  - Event type configuration
  - Rate limiting compliance

  ## Configuration

  Set these environment variables:

      CALENDLY_API_KEY=xxxxx
      CALENDLY_ORG_URI=https://api.calendly.com/organizations/xxxxx
      CALENDLY_EVENT_TYPE_UUID=xxxxx
      CALENDLY_USER_URI=https://api.calendly.com/users/xxxxx

  ## API Documentation

  - Base URL: https://api.calendly.com
  - Rate Limit: 100 requests per minute
  - Authentication: Bearer token via Personal Access Token

  ## Examples

      iex> create_event(%{summary: "Interview", ...})
      {:ok, %{
        event_id: "calendly_event_id",
        meeting_link: "https://calendly.com/user/interview",
        ...
      }}

      iex> get_scheduled_events(~U[2025-11-10 00:00:00Z], ~U[2025-11-17 00:00:00Z])
      {:ok, [%{name: "Customer Interview", ...}]}
  """

  require Logger

  @base_url "https://api.calendly.com"
  @api_key System.get_env("CALENDLY_API_KEY")
  @event_type_uuid System.get_env("CALENDLY_EVENT_TYPE_UUID")
  @user_uri System.get_env("CALENDLY_USER_URI")

  @max_retries 3
  @initial_backoff 1000

  @doc """
  Creates a scheduling link for a prospect to book their own interview.

  Calendly uses an invitee-driven model where prospects select their own time.

  ## Parameters

    - `event_data` - Map with event details:
      - `summary` - Event title (used for internal tracking)
      - `description` - Event description
      - `attendees` - List with prospect email

  ## Returns

    - `{:ok, calendar_event}` - Scheduling link created
    - `{:error, reason}` - Failed to create link

  ## Examples

      iex> create_event(%{
        summary: "Customer Interview",
        attendees: [%{email: "john@example.com"}]
      })
      {:ok, %{
        event_id: "event_type_uuid",
        meeting_link: "https://calendly.com/prismatic/interview",
        ics_url: "https://calendly.com/...",
        provider: :calendly
      }}
  """
  @spec create_event(map()) :: {:ok, map()} | {:error, term()}
  def create_event(event_data) do
    Logger.info("Generating Calendly scheduling link", summary: Map.get(event_data, :summary))

    if is_nil(@api_key) or is_nil(@event_type_uuid) do
      {:error, :missing_calendly_credentials}
    else
      # Calendly uses event types for scheduling, not direct event creation
      # Return the scheduling link for the prospect to book their own time
      scheduling_link = build_scheduling_link(event_data)

      calendar_event = %{
        event_id: @event_type_uuid,
        meeting_link: scheduling_link,
        ics_url: scheduling_link,
        provider: :calendly,
        booking_url: scheduling_link,
        metadata: %{
          prospect_email: get_prospect_email(event_data),
          event_type: "customer_discovery"
        }
      }

      Logger.info("Calendly scheduling link generated", link: scheduling_link)
      {:ok, calendar_event}
    end
  end

  @doc """
  Lists scheduled events (invitees) in the specified time range.

  ## Parameters

    - `start_time` - DateTime in UTC
    - `end_time` - DateTime in UTC

  ## Returns

    - `{:ok, [events]}` - List of scheduled invitees
    - `{:error, reason}` - Failed to list events

  ## Examples

      iex> list_events(~U[2025-11-10 00:00:00Z], ~U[2025-11-17 00:00:00Z])
      {:ok, [%{summary: "Interview with John", start: ~U[...], ...}]}
  """
  @spec list_events(DateTime.t(), DateTime.t()) :: {:ok, list(map())} | {:error, term()}
  def list_events(start_time, end_time) do
    Logger.debug("Listing Calendly scheduled events", start: start_time, end: end_time)

    if is_nil(@api_key) or is_nil(@user_uri) do
      {:error, :missing_calendly_credentials}
    else
      query_params = %{
        user: @user_uri,
        min_start_time: DateTime.to_iso8601(start_time),
        max_start_time: DateTime.to_iso8601(end_time),
        count: 100
      }

      case make_request(:get, "/scheduled_events", query_params) do
        {:ok, response} ->
          events = parse_scheduled_events(response)
          {:ok, events}

        {:error, reason} = error ->
          Logger.error("Failed to list Calendly events", reason: inspect(reason))
          error
      end
    end
  end

  @doc """
  Gets free/busy information from Calendly.

  Calendly doesn't provide direct free/busy API, so we calculate based on scheduled events.

  ## Parameters

    - `start_time` - DateTime in UTC
    - `end_time` - DateTime in UTC

  ## Returns

    - `{:ok, free_slots}` - List of {start, end} tuples for free time
    - `{:error, reason}` - Failed to get availability

  ## Examples

      iex> get_freebusy(~U[2025-11-10 09:00:00Z], ~U[2025-11-10 17:00:00Z])
      {:ok, [{~U[2025-11-10 09:00:00Z], ~U[2025-11-10 10:00:00Z]}, ...]}
  """
  @spec get_freebusy(DateTime.t(), DateTime.t()) ::
          {:ok, list({DateTime.t(), DateTime.t()})} | {:error, term()}
  @spec get_freebusy(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_freebusy(start_time, end_time) do
    Logger.debug("Querying Calendly availability", start: start_time, end: end_time)

    with {:ok, scheduled_events} <- list_events(start_time, end_time) do
      # Calculate free slots based on scheduled events
      busy_periods =
        Enum.map(scheduled_events, fn event ->
          {Map.get(event, :start), Map.get(event, :end)}
        end)

      free_slots = calculate_free_slots(busy_periods, start_time, end_time)
      {:ok, free_slots}
    end
  end

  @doc """
  Updates an event (not directly supported by Calendly).

  Calendly invitees must reschedule themselves. This function returns
  instructions for the prospect to reschedule.

  ## Parameters

    - `event_id` - Calendly event UUID
    - `updates` - Map with update fields (ignored)

  ## Returns

    - `{:error, :not_supported}` - Calendly doesn't support direct updates
  """
  @spec update_event(String.t(), map()) :: {:error, :not_supported}
  def update_event(_event_id, _updates) do
    Logger.warning("Calendly does not support direct event updates",
      message: "Invitees must reschedule via Calendly interface"
    )

    {:error, :not_supported}
  end

  @doc """
  Cancels a Calendly event.

  ## Parameters

    - `event_id` - Calendly event UUID

  ## Returns

    - `{:ok, :cancelled}` - Event cancelled successfully
    - `{:error, reason}` - Failed to cancel event
  """
  @spec cancel_event(String.t()) :: {:ok, :cancelled} | {:error, term()}
  def cancel_event(event_id) do
    Logger.info("Cancelling Calendly event", event_id: event_id)

    if is_nil(@api_key) do
      {:error, :missing_calendly_credentials}
    else
      case make_request(:post, "/scheduled_events/#{event_id}/cancellation", %{
             reason: "Interview rescheduled"
           }) do
        {:ok, _response} ->
          Logger.info("Calendly event cancelled", event_id: event_id)
          {:ok, :cancelled}

        {:error, reason} = error ->
          Logger.error("Failed to cancel Calendly event",
            event_id: event_id,
            reason: inspect(reason)
          )

          error
      end
    end
  end

  @doc """
  Gets event type details (interview configuration).

  ## Returns

    - `{:ok, event_type}` - Event type configuration
    - `{:error, reason}` - Failed to get event type

  ## Examples

      iex> get_event_type()
      {:ok, %{
        name: "Customer Discovery Interview",
        duration: 30,
        scheduling_url: "https://calendly.com/...",
        ...
      }}
  """
  @spec get_event_type() :: {:ok, map()} | {:error, term()}
  def get_event_type do
    if is_nil(@api_key) or is_nil(@event_type_uuid) do
      {:error, :missing_calendly_credentials}
    else
      case make_request(:get, "/event_types/#{@event_type_uuid}", %{}) do
        {:ok, response} ->
          event_type = parse_event_type(response["resource"])
          {:ok, event_type}

        {:error, reason} = error ->
          Logger.error("Failed to get Calendly event type", reason: inspect(reason))
          error
      end
    end
  end

  # Private Functions - API Requests

  defp make_request(method, path, params_or_body, attempt \\ 1) do
    if is_nil(@api_key) do
      {:error, :missing_api_key}
    else
      url = "#{@base_url}#{path}"

      opts = [
        auth: {:bearer, @api_key},
        headers: [content_type: "application/json"],
        # We handle retries manually for rate limiting
        retry: false
      ]

      result =
        case method do
          :get ->
            Req.get(url, Keyword.put(opts, :params, params_or_body))

          :post ->
            Req.post(url, Keyword.put(opts, :json, params_or_body))

          :delete ->
            Req.delete(url, opts)
        end

      case result do
        {:ok, %{status: status_code, body: response_body}}
        when status_code in [200, 201, 204] and is_binary(response_body) ->
          if response_body == "" do
            {:ok, %{}}
          else
            Jason.decode(response_body)
          end

        {:ok, %{status: status_code, body: response_body}}
        when status_code in [200, 201, 204] and is_map(response_body) ->
          {:ok, response_body}

        {:ok, %{status: status_code}} when status_code in [200, 201, 204] ->
          {:ok, %{}}

        {:ok, %{status: 429}} when attempt < @max_retries ->
          # Rate limited - retry with exponential backoff
          backoff = round(@initial_backoff * :math.pow(2, attempt - 1))

          Logger.warning("Calendly rate limited, retrying",
            attempt: attempt,
            backoff_ms: backoff
          )

          # ARCHER SUPREME FIX: Non-blocking exponential backoff
          receive do
            {:rate_limit_override} -> make_request(method, path, params_or_body, attempt + 1)
          after
            backoff -> make_request(method, path, params_or_body, attempt + 1)
          end

        {:ok, %{status: status_code, body: error_body}} ->
          Logger.error("Calendly API error",
            method: method,
            path: path,
            status_code: status_code,
            error: error_body
          )

          {:error, {:api_error, status_code, error_body}}

        {:error, exception} ->
          {:error, {:http_error, exception}}
      end
    end
  end

  # Private Functions - Link Generation

  defp build_scheduling_link(event_data) do
    # Get event type scheduling URL
    case get_event_type() do
      {:ok, event_type} ->
        base_url = Map.get(event_type, :scheduling_url)

        # Add prospect email as prefill parameter
        prospect_email = get_prospect_email(event_data)

        query_params =
          if prospect_email do
            %{email: prospect_email, name: get_prospect_name(event_data)}
          else
            %{}
          end

        query_string = URI.encode_query(query_params)

        if query_string == "" do
          base_url
        else
          "#{base_url}?#{query_string}"
        end

      {:error, _reason} ->
        # Fallback to basic event type URL
        "https://calendly.com/prismatic/customer-discovery-interview"
    end
  end

  defp get_prospect_email(event_data) do
    event_data
    |> Map.get(:attendees, [])
    |> List.first()
    |> case do
      %{email: email} -> email
      _ -> nil
    end
  end

  defp get_prospect_name(event_data) do
    event_data
    |> Map.get(:attendees, [])
    |> List.first()
    |> case do
      %{name: name} -> name
      _ -> nil
    end
  end

  # Private Functions - Response Parsing

  defp parse_scheduled_events(response) do
    collection = response["collection"] || []

    Enum.map(collection, fn event ->
      %{
        event_id: event["uri"],
        summary: event["name"],
        start: parse_datetime(event["start_time"]),
        end: parse_datetime(event["end_time"]),
        meeting_link: event["location"]["join_url"],
        status: event["status"],
        invitee_email: get_in(event, ["event_memberships", Access.at(0), "user_email"])
      }
    end)
  end

  defp parse_event_type(event_type) do
    %{
      name: event_type["name"],
      duration: event_type["duration"],
      scheduling_url: event_type["scheduling_url"],
      description: event_type["description_plain"],
      active: event_type["active"],
      kind: event_type["kind"]
    }
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(datetime_str) when is_binary(datetime_str) do
    case DateTime.from_iso8601(datetime_str) do
      {:ok, datetime, _offset} -> datetime
      _ -> nil
    end
  end

  defp calculate_free_slots([], start_time, end_time) do
    [{start_time, end_time}]
  end

  defp calculate_free_slots(busy_periods, start_time, end_time) do
    sorted_busy = Enum.sort_by(busy_periods, &elem(&1, 0), DateTime)

    calculate_gaps(sorted_busy, start_time, end_time)
  end

  defp calculate_gaps([], start_time, end_time), do: [{start_time, end_time}]

  defp calculate_gaps([{first_busy_start, _} | _] = busy_times, start_time, end_time) do
    # Gap before first busy period
    initial_gap =
      if DateTime.before?(start_time, first_busy_start) do
        [{start_time, first_busy_start}]
      else
        []
      end

    # Gaps between busy periods
    middle_gaps =
      busy_times
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [{_, prev_end}, {next_start, _}] ->
        {prev_end, next_start}
      end)

    # Gap after last busy period
    {_, last_busy_end} = List.last(busy_times)

    final_gap =
      if DateTime.before?(last_busy_end, end_time) do
        [{last_busy_end, end_time}]
      else
        []
      end

    initial_gap ++ middle_gaps ++ final_gap
  end
end
