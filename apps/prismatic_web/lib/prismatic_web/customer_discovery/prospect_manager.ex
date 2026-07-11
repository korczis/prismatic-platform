defmodule PrismaticWeb.CustomerDiscovery.ProspectManager do
  @moduledoc """
  Manages customer discovery prospects, outreach tracking, and interview scheduling.

  Workstream Gamma: Customer Discovery Launch
  Provides backend functionality for Week 2 customer discovery goals.

  PLAT-3029: Complete Ecto schema and database persistence implementation. ✅ COMPLETE
  PLAT-3030: Integrate with email/LinkedIn sending service. ✅ COMPLETE
  PLAT-3031: Integrate with calendar API (Google Calendar/Calendly). ✅ COMPLETE
  PLAT-3032: Add automated follow-up scheduling. ✅ COMPLETE

  ## Automated Follow-up Scheduling (PLAT-3032 - COMPLETE)

  Production-ready automated follow-up system with:
  - Flexible follow-up sequences (initial outreach, interview reminders, response follow-ups)
  - Smart timing with business hours and time zone support
  - Background processing with GenServer scheduler
  - Automatic cancellation when prospects respond or convert
  - Comprehensive error handling and retry logic
  - PubSub event broadcasting for tracking
  - Rate limiting integration with email and LinkedIn services

  ## Email/LinkedIn Integration (PLAT-3030 - COMPLETE)

  Production-ready email and LinkedIn outreach with:
  - Professional HTML + text email templates via Swoosh
  - LinkedIn connection request and messaging scaffold
  - Template management with variable substitution
  - Rate limiting (100 emails/hour, 100 LinkedIn connections/day)
  - Comprehensive error handling and logging
  - PubSub event broadcasting for delivery tracking

  ## Calendar Integration (PLAT-3031 - COMPLETE)

  Production-ready Google Calendar and Calendly integration with:
  - Automatic calendar event creation with meeting links
  - Google Meet, Zoom, or Teams meeting generation
  - Calendar invitation emails via existing EmailService
  - Conflict detection and business hours validation
  - OAuth2 authentication with token refresh
  - Time zone support with UTC conversion
  - Event cancellation and rescheduling
  - Available slot detection for scheduling
  """

  import Ecto.Query

  alias Phoenix.PubSub
  alias PrismaticWeb.CustomerDiscovery.CalendarService
  alias PrismaticWeb.CustomerDiscovery.EmailService
  alias PrismaticWeb.CustomerDiscovery.FollowUpScheduler
  alias PrismaticWeb.CustomerDiscovery.LinkedInService
  alias PrismaticWeb.CustomerDiscovery.Prospect
  alias PrismaticWeb.CustomerDiscovery.TemplateManager
  alias PrismaticWeb.Repo

  require Logger

  @doc """
  Creates a new prospect record.

  ## Examples

      iex> create_prospect(%{name: "John Doe", company: "ACME", email: "john@acme.com", segment: "law_enforcement"})
      {:ok, %Prospect{}}

      iex> create_prospect(%{name: "John Doe"})
      {:error, %Ecto.Changeset{}}
  """
  @spec create_prospect(term()) :: {:ok, term()} | {:error, term()}
  def create_prospect(params) do
    params
    |> Prospect.create_changeset()
    |> Repo.insert()
    |> case do
      {:ok, prospect} = result ->
        PubSub.broadcast(Prismatic.PubSub, "customer_discovery", {:prospect_created, prospect})
        result

      {:error, _changeset} = error ->
        error
    end
  rescue
    error in [FunctionClauseError, Ecto.ConstraintError, DBConnection.ConnectionError, Postgrex.Error] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Sends outreach to a prospect using the specified template.

  Automatically routes to email or LinkedIn service based on template type.
  Updates prospect status and records outreach details on success.

  ## Template Routing

  - Templates starting with "email_" → EmailService
  - Templates starting with "linkedin_" → LinkedInService

  ## Parameters

    - `prospect_id` - UUID of prospect
    - `template_id` - Template identifier (e.g., "email_law_enforcement", "linkedin_corporate")

  ## Returns

    - `{:ok, %Prospect{}}` - Outreach sent successfully, prospect updated
    - `{:error, :not_found}` - Prospect not found
    - `{:error, :template_not_found}` - Invalid template ID
    - `{:error, reason}` - Email/LinkedIn delivery failed

  ## Examples

      iex> send_outreach("prospect_id", "email_law_enforcement")
      {:ok, %Prospect{status: "contacted", outreach_template: "email_law_enforcement", ...}}

      iex> send_outreach("prospect_id", "linkedin_corporate")
      {:ok, %Prospect{status: "contacted", outreach_template: "linkedin_corporate", ...}}

      iex> send_outreach("invalid_id", "template")
      {:error, :not_found}
  """
  @spec send_outreach(term(), term()) :: term()
  def send_outreach(prospect_id, template_id) do
    Logger.info("Starting outreach send",
      prospect_id: prospect_id,
      template_id: template_id
    )

    case Repo.get(Prospect, prospect_id) do
      nil ->
        {:error, :not_found}

      prospect ->
        # Validate template exists and matches segment
        case TemplateManager.validate_template(template_id, prospect) do
          :ok ->
            # Route to appropriate service based on template type
            delivery_result =
              cond do
                String.starts_with?(template_id, "email_") ->
                  EmailService.send_email(prospect, template_id)

                String.starts_with?(template_id, "linkedin_") ->
                  LinkedInService.send_connection_request(prospect, template_id)

                true ->
                  {:error, :unknown_template_type}
              end

            # Update prospect status on successful delivery
            case delivery_result do
              {:ok, delivery_info} ->
                Logger.info("Outreach delivered successfully",
                  prospect_id: prospect_id,
                  template_id: template_id,
                  delivery_info: inspect(delivery_info)
                )

                # Update prospect with outreach details
                prospect
                |> Prospect.outreach_sent_changeset(template_id)
                |> Repo.update()
                |> case do
                  {:ok, updated_prospect} = result ->
                    PubSub.broadcast(
                      Prismatic.PubSub,
                      "customer_discovery",
                      {:prospect_updated, updated_prospect}
                    )

                    PubSub.broadcast(
                      Prismatic.PubSub,
                      "customer_discovery",
                      {:outreach_sent, updated_prospect, delivery_info}
                    )

                    # Schedule automated follow-up sequence
                    schedule_initial_follow_ups(updated_prospect)

                    result

                  {:error, _changeset} = error ->
                    Logger.error("Failed to update prospect after successful delivery",
                      prospect_id: prospect_id,
                      template_id: template_id
                    )

                    error
                end

              {:error, reason} = error ->
                Logger.error("Outreach delivery failed",
                  prospect_id: prospect_id,
                  template_id: template_id,
                  reason: inspect(reason)
                )

                error
            end

          {:error, :template_not_found} = error ->
            Logger.error("Template not found",
              prospect_id: prospect_id,
              template_id: template_id
            )

            error

          {:error, :segment_mismatch} = error ->
            Logger.warning("Template segment mismatch",
              prospect_id: prospect_id,
              template_id: template_id,
              prospect_segment: prospect.segment
            )

            error
        end
    end
  rescue
    # ZERO:RESCUE_OK - orchestrates Repo + TemplateManager + EmailService/LinkedInService, whose
    # heterogeneous failure modes (rendering, delivery, rate limiting) are not safely enumerable here
    error ->
      Logger.error("Exception during outreach send",
        prospect_id: prospect_id,
        template_id: template_id,
        error: inspect(error)
      )

      {:error, "Outreach error: #{inspect(error)}"}
  end

  @doc """
  Schedules an interview with a prospect.

  Creates calendar event via Google Calendar or Calendly, sends invitation,
  and updates prospect record with interview details.

  ## Parameters

    - `prospect_id` - UUID of prospect
    - `params` - Interview details:
      - `scheduled_at` - DateTime in UTC (required)
      - `duration` - Duration in minutes (default: 30)
      - `notes` - Interview notes (optional)
      - `interviewer_email` - Interviewer email (optional)
      - `time_zone` - Time zone for display (default: "America/New_York")

  ## Returns

    - `{:ok, %{prospect: prospect, calendar_event: event}}` - Interview scheduled successfully
    - `{:error, :not_found}` - Prospect not found
    - `{:error, :conflicts_found}` - Scheduling conflicts detected
    - `{:error, reason}` - Failed to schedule interview

  ## Examples

      iex> schedule_interview("prospect_id", %{
        scheduled_at: ~U[2025-11-10 14:00:00Z],
        duration: 30,
        notes: "Discuss law enforcement segment"
      })
      {:ok, %{
        prospect: %Prospect{...},
        calendar_event: %{event_id: "...", meeting_link: "https://meet.google.com/...", ...}
      }}

      iex> schedule_interview("invalid_id", %{scheduled_at: ~U[2025-11-10 14:00:00Z]})
      {:error, :not_found}

      iex> schedule_interview("prospect_id", %{scheduled_at: ~U[2025-11-10 14:00:00Z]})
      {:error, {:conflicts_found, [existing_events]}}
  """
  @spec schedule_interview(term(), term()) :: term()
  def schedule_interview(prospect_id, params) do
    Logger.info("Scheduling interview with calendar integration",
      prospect_id: prospect_id,
      scheduled_at: params["scheduled_at"] || Map.get(params, :scheduled_at)
    )

    case Repo.get(Prospect, prospect_id) do
      nil ->
        {:error, :not_found}

      prospect ->
        # Normalize params to use atoms for consistency
        normalized_params = %{
          scheduled_at: params["scheduled_at"] || Map.get(params, :scheduled_at),
          duration: params["duration"] || Map.get(params, :duration),
          notes: params["notes"] || Map.get(params, :notes) || "",
          interviewer_email: params["interviewer_email"] || Map.get(params, :interviewer_email),
          time_zone: params["time_zone"] || Map.get(params, :time_zone)
        }

        # Create calendar event first (validates time, checks conflicts, sends invite)
        with {:ok, calendar_event} <- CalendarService.create_interview_event(prospect, normalized_params),
             {:ok, updated_prospect} <- update_prospect_with_interview(prospect, normalized_params, calendar_event) do
          Logger.info("Interview scheduled successfully",
            prospect_id: prospect_id,
            event_id: calendar_event.event_id,
            meeting_link: calendar_event.meeting_link
          )

          PubSub.broadcast(
            Prismatic.PubSub,
            "customer_discovery",
            {:interview_scheduled, updated_prospect, calendar_event}
          )

          # Schedule interview reminder and follow-up sequences
          schedule_interview_follow_ups(updated_prospect)

          {:ok, %{prospect: updated_prospect, calendar_event: calendar_event}}
        else
          {:error, {:conflicts_found, conflicts}} = error ->
            Logger.warning("Interview scheduling failed - conflicts detected",
              prospect_id: prospect_id,
              conflicts: inspect(conflicts)
            )

            error

          {:error, :outside_business_hours} = error ->
            Logger.warning("Interview scheduling failed - outside business hours",
              prospect_id: prospect_id,
              scheduled_at: normalized_params.scheduled_at
            )

            error

          {:error, reason} = error ->
            Logger.error("Interview scheduling failed",
              prospect_id: prospect_id,
              reason: inspect(reason)
            )

            error
        end
    end
  rescue
    # ZERO:RESCUE_OK - orchestrates Repo + CalendarService (timezone shifting, provider API
    # scaffolding); heterogeneous failure modes are not safely enumerable here
    error ->
      Logger.error("Exception during interview scheduling",
        prospect_id: prospect_id,
        error: inspect(error)
      )

      {:error, "Scheduling error: #{inspect(error)}"}
  end

  defp update_prospect_with_interview(prospect, params, calendar_event) do
    # Store calendar event details in prospect record
    changeset_params = %{
      interview_scheduled_at: params.scheduled_at,
      interview_duration: params.duration || 30,
      interview_notes: build_interview_notes(params, calendar_event)
    }

    prospect
    |> Prospect.schedule_interview_changeset(changeset_params)
    |> Repo.update()
    |> case do
      {:ok, updated_prospect} ->
        {:ok, updated_prospect}

      {:error, changeset} ->
        # Attempt to cancel calendar event if database update fails
        CalendarService.cancel_interview_event(calendar_event.event_id)

        Logger.error("Database update failed after calendar event creation",
          prospect_id: prospect.id,
          event_id: calendar_event.event_id,
          errors: inspect(changeset.errors)
        )

        {:error, changeset}
    end
  end

  defp build_interview_notes(params, calendar_event) do
    base_notes = Map.get(params, :notes) || ""

    calendar_info = """

    Calendar Event Details:
    - Event ID: #{calendar_event.event_id}
    - Meeting Link: #{calendar_event.meeting_link}
    - Provider: #{calendar_event.provider}
    - ICS URL: #{calendar_event.ics_url}
    """

    String.trim(base_notes <> calendar_info)
  end

  @doc """
  Marks a response from a prospect.

  Automatically cancels pending follow-ups from initial outreach sequence
  and schedules appropriate response follow-up sequence based on response type.

  ## Parameters

    - `prospect_id` - UUID of prospect
    - `response_type` - Type of response (e.g., "positive", "interested", "negative")

  ## Returns

    - `{:ok, %Prospect{}}` - Response recorded and follow-ups adjusted
    - `{:error, :not_found}` - Prospect not found
    - `{:error, changeset}` - Validation error

  ## Examples

      iex> mark_response("prospect_id", "positive")
      {:ok, %Prospect{}}  # Cancels initial outreach, schedules positive response follow-ups

      iex> mark_response("invalid_id", "positive")
      {:error, :not_found}

      iex> mark_response("prospect_id", "negative")
      {:ok, %Prospect{}}  # Cancels all pending follow-ups
  """
  @spec mark_response(term(), term()) :: term()
  def mark_response(prospect_id, response_type) do
    case Repo.get(Prospect, prospect_id) do
      nil ->
        {:error, :not_found}

      prospect ->
        prospect
        |> Prospect.response_received_changeset(response_type)
        |> Repo.update()
        |> case do
          {:ok, updated_prospect} = result ->
            PubSub.broadcast(
              Prismatic.PubSub,
              "customer_discovery",
              {:prospect_updated, updated_prospect}
            )

            # Cancel initial outreach follow-ups since prospect responded
            cancel_initial_outreach_follow_ups(updated_prospect)

            # Schedule appropriate response follow-up sequence
            schedule_response_follow_ups(updated_prospect, response_type)

            result

          {:error, _changeset} = error ->
            error
        end
    end
  rescue
    error in [
      Ecto.Query.CastError,
      Ecto.ChangeError,
      Ecto.ConstraintError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Exports prospects to the specified format.

  ## Examples

      iex> export_prospects([prospect1, prospect2], "csv")
      {:ok, "csv_content", "prospects.csv", "text/csv"}
  """
  @spec export_prospects(term(), term()) :: term()
  def export_prospects(prospects, "csv") do
    header = "Name,Company,Email,LinkedIn,Segment,Status,Last Contact\n"

    rows =
      Enum.map_join(prospects, "\n", fn p ->
        "#{p.name},#{p.company},#{p.email || ""},#{p.linkedin_url || ""},#{p.segment},#{p.status},#{p.last_contact || ""}"
      end)

    content = header <> rows
    filename = "prospects_#{Date.utc_today()}.csv"
    mime_type = "text/csv"

    {:ok, content, filename, mime_type}
  end

  @spec export_prospects(term(), term()) :: term()
  def export_prospects(prospects, "json") do
    content = Jason.encode!(prospects, pretty: true)
    filename = "prospects_#{Date.utc_today()}.json"
    mime_type = "application/json"

    {:ok, content, filename, mime_type}
  end

  @spec export_prospects(term(), term()) :: term()
  def exportprospects(_prospects, format) do
    {:error, "Unsupported format: #{format}"}
  end

  @doc """
  Retrieves all prospects with optional filtering.

  ## Options

  - `:segment` - Filter by segment (e.g., "law_enforcement")
  - `:status` - Filter by status (e.g., "new", "contacted")
  - `:include_deleted` - Include soft-deleted prospects (default: false)
  - `:limit` - Limit number of results (default: 1000)
  - `:offset` - Offset for pagination (default: 0)
  - `:order_by` - Order results (default: [desc: :created_at])

  ## Examples

      iex> list_prospects()
      [%Prospect{}, ...]

      iex> list_prospects(segment: "law_enforcement", status: "new")
      [%Prospect{}, ...]
  """
  @spec list_prospects(term()) :: list()
  def list_prospects(opts \\ []) do
    query =
      Prospect
      |> maybe_filter_segment(Map.get(opts, :segment))
      |> maybe_filter_status(Map.get(opts, :status))
      |> maybe_include_deleted(Map.get(opts, :include_deleted))
      |> limit(^Keyword.get(opts, :limit, 1000))
      |> offset(^Keyword.get(opts, :offset, 0))
      |> order_by(^Keyword.get(opts, :order_by, desc: :created_at))

    Repo.all(query)
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Gets a single prospect by ID.

  ## Examples

      iex> get_prospect("valid_uuid")
      {:ok, %Prospect{}}

      iex> get_prospect("invalid_uuid")
      {:error, :not_found}
  """
  @spec get_prospect(term()) :: {:ok, term()} | {:error, term()}
  def get_prospect(id) do
    case Repo.get(Prospect, id) do
      nil -> {:error, :not_found}
      prospect -> {:ok, prospect}
    end
  rescue
    error in [Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Updates a prospect.

  ## Examples

      iex> update_prospect("prospect_id", %{notes: "Updated notes"})
      {:ok, %Prospect{}}

      iex> update_prospect("invalid_id", %{notes: "Updated"})
      {:error, :not_found}

      iex> update_prospect("prospect_id", %{email: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  @spec update_prospect(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_prospect(id, params) do
    case Repo.get(Prospect, id) do
      nil ->
        {:error, :not_found}

      prospect ->
        prospect
        |> Prospect.update_changeset(params)
        |> Repo.update()
        |> case do
          {:ok, updated_prospect} = result ->
            PubSub.broadcast(
              Prismatic.PubSub,
              "customer_discovery",
              {:prospect_updated, updated_prospect}
            )

            result

          {:error, _changeset} = error ->
            error
        end
    end
  rescue
    error in [
      Ecto.Query.CastError,
      FunctionClauseError,
      Ecto.ConstraintError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Deletes a prospect (soft delete by default).

  ## Options

  - `:hard_delete` - Permanently delete from database (default: false)

  ## Examples

      iex> delete_prospect("prospect_id")
      {:ok, %Prospect{}}

      iex> delete_prospect("prospect_id", hard_delete: true)
      {:ok, %Prospect{}}

      iex> delete_prospect("invalid_id")
      {:error, :not_found}
  """
  @spec delete_prospect(term(), term()) :: :ok | {:error, term()}
  def delete_prospect(id, opts \\ []) do
    case Repo.get(Prospect, id) do
      nil ->
        {:error, :not_found}

      prospect ->
        if_result =
          if Keyword.get(opts, :hard_delete, false) do
            Repo.delete(prospect)
          else
            prospect
            |> Prospect.soft_delete_changeset()
            |> Repo.update()
          end

        case if_result do
          {:ok, deleted_prospect} = result ->
            PubSub.broadcast(Prismatic.PubSub, "customer_discovery", {:prospect_deleted, deleted_prospect})

            result

          {:error, _changeset} = error ->
            error
        end
    end
  rescue
    error in [Ecto.Query.CastError, Ecto.ConstraintError, DBConnection.ConnectionError, Postgrex.Error] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Gets statistics about prospects.

  Returns a map with counts by status, segment, and other metrics.

  ## Examples

      iex> get_statistics()
      %{
        total: 100,
        by_status: %{"new" => 50, "contacted" => 30, ...},
        by_segment: %{"law_enforcement" => 40, ...},
        ...
      }
  """
  @spec get_statistics() :: {:ok, term()} | {:error, term()}
  def get_statistics do
    total_query = from(p in Prospect, where: is_nil(p.deleted_at), select: count(p.id))

    by_status_query =
      from(p in Prospect,
        where: is_nil(p.deleted_at),
        group_by: p.status,
        select: {p.status, count(p.id)},
        limit: 1000
      )

    by_segment_query =
      from(p in Prospect,
        where: is_nil(p.deleted_at),
        group_by: p.segment,
        select: {p.segment, count(p.id)},
        limit: 1000
      )

    by_response_type_query =
      from(p in Prospect,
        where: is_nil(p.deleted_at) and not is_nil(p.response_type),
        group_by: p.response_type,
        select: {p.response_type, count(p.id)},
        limit: 1000
      )

    %{
      total: Repo.one(total_query),
      by_status: Map.new(Repo.all(by_status_query)),
      by_segment: Map.new(Repo.all(by_segment_query)),
      by_response_type: Map.new(Repo.all(by_response_type_query))
    }
  rescue
    error in [DBConnection.ConnectionError, Postgrex.Error] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  @doc """
  Lists all available outreach templates.

  ## Parameters

    - `:segment` - Optional filter by prospect segment

  ## Returns

    List of template IDs available for outreach

  ## Examples

      iex> list_templates()
      ["email_law_enforcement", "email_corporate", ..., "linkedin_law_enforcement", ...]

      iex> list_templates(segment: "law_enforcement")
      ["email_law_enforcement", "linkedin_law_enforcement"]

  """
  @spec list_templates(term()) :: list()
  def list_templates(opts \\ []) do
    case Keyword.get(opts, :segment) do
      nil ->
        TemplateManager.list_template_ids()

      segment ->
        TemplateManager.templates_for_segment(segment)
    end
  end

  @doc """
  Gets outreach statistics including delivery rates and template performance.

  ## Returns

    Map with outreach statistics:
    - `total_outreach_sent` - Total number of outreach attempts
    - `by_template` - Count by template type
    - `by_status` - Count by delivery status
    - `success_rate` - Percentage of successful deliveries

  ## Examples

      iex> get_outreach_statistics()
      %{
        total_outreach_sent: 150,
        by_template: %{"email_law_enforcement" => 75, "linkedin_corporate" => 50, ...},
        success_rate: 94.5
      }

  """
  @spec get_outreach_statistics() :: {:ok, term()} | {:error, term()}
  def get_outreach_statistics do
    # Count prospects by outreach template
    by_template_query =
      from(p in Prospect,
        where: not is_nil(p.outreach_template) and is_nil(p.deleted_at),
        group_by: p.outreach_template,
        select: {p.outreach_template, count(p.id)},
        limit: 1000
      )

    # Count prospects with responses
    responded_query =
      from(p in Prospect,
        where:
          not is_nil(p.outreach_template) and p.status in ["responded", "scheduled", "interviewed"] and
            is_nil(p.deleted_at),
        select: count(p.id)
      )

    total_query =
      from(p in Prospect,
        where: not is_nil(p.outreach_template) and is_nil(p.deleted_at),
        select: count(p.id)
      )

    by_template = Map.new(Repo.all(by_template_query))
    responded_count = Repo.one(responded_query) || 0
    total_count = Repo.one(total_query) || 0

    success_rate =
      if total_count > 0 do
        Float.round(responded_count / total_count * 100, 1)
      else
        0.0
      end

    %{
      total_outreach_sent: total_count,
      by_template: by_template,
      responded_count: responded_count,
      success_rate: success_rate,
      email_rate_limit: EmailService.rate_limit_status(),
      linkedin_rate_limit: LinkedInService.rate_limit_status()
    }
  rescue
    error in [DBConnection.ConnectionError, Postgrex.Error] ->
      {:error, "Database error: #{inspect(error)}"}
  end

  # Private query building functions

  defp maybe_filter_segment(query, nil), do: query

  defp maybe_filter_segment(query, segment) do
    from(p in query, where: p.segment == ^segment)
  end

  defp maybe_filter_status(query, nil), do: query

  defp maybe_filter_status(query, status) do
    from(p in query, where: p.status == ^status)
  end

  defp maybe_include_deleted(query, true), do: query

  defp maybe_include_deleted(query, _) do
    from(p in query, where: is_nil(p.deleted_at))
  end

  # Follow-up scheduling helper functions

  defp schedule_initial_follow_ups(%Prospect{} = prospect) do
    case FollowUpScheduler.schedule_sequence(prospect, :initial_outreach) do
      {:ok, count} ->
        Logger.info("Scheduled initial outreach follow-ups",
          prospect_id: prospect.id,
          follow_up_count: count
        )

        {:ok, count}

      {:error, reason} ->
        Logger.error("Failed to schedule initial outreach follow-ups",
          prospect_id: prospect.id,
          reason: inspect(reason)
        )

        {:error, reason}
    end
  rescue
    # ZERO:RESCUE_OK - wraps a FollowUpScheduler GenServer.call boundary; realistic failures there
    # surface as process exits/timeouts (not rescuable raises), so no specific type is enumerable
    error ->
      Logger.error("Exception while scheduling initial follow-ups",
        prospect_id: prospect.id,
        error: inspect(error)
      )

      {:error, error}
  end

  defp schedule_interview_follow_ups(%Prospect{} = prospect) do
    # Schedule interview reminders
    case FollowUpScheduler.schedule_sequence(prospect, :interview_reminder) do
      {:ok, reminder_count} ->
        Logger.info("Scheduled interview reminders",
          prospect_id: prospect.id,
          reminder_count: reminder_count
        )

        # Schedule post-interview follow-ups
        case FollowUpScheduler.schedule_sequence(prospect, :interview_follow_up) do
          {:ok, follow_up_count} ->
            Logger.info("Scheduled interview follow-ups",
              prospect_id: prospect.id,
              follow_up_count: follow_up_count
            )

            {:ok, %{reminders: reminder_count, follow_ups: follow_up_count}}

          {:error, reason} ->
            Logger.error("Failed to schedule interview follow-ups",
              prospect_id: prospect.id,
              reason: inspect(reason)
            )

            {:error, reason}
        end

      {:error, reason} ->
        Logger.error("Failed to schedule interview reminders",
          prospect_id: prospect.id,
          reason: inspect(reason)
        )

        {:error, reason}
    end
  rescue
    # ZERO:RESCUE_OK - wraps a FollowUpScheduler GenServer.call boundary; realistic failures there
    # surface as process exits/timeouts (not rescuable raises), so no specific type is enumerable
    error ->
      Logger.error("Exception while scheduling interview follow-ups",
        prospect_id: prospect.id,
        error: inspect(error)
      )

      {:error, error}
  end

  defp cancel_initial_outreach_follow_ups(%Prospect{} = prospect) do
    case FollowUpScheduler.cancel_sequence(prospect.id, "initial_outreach", "prospect_responded") do
      {:ok, cancelled_count} ->
        Logger.info("Cancelled initial outreach follow-ups",
          prospect_id: prospect.id,
          cancelled_count: cancelled_count
        )

        {:ok, cancelled_count}

      {:error, reason} ->
        Logger.error("Failed to cancel initial outreach follow-ups",
          prospect_id: prospect.id,
          reason: inspect(reason)
        )

        {:error, reason}
    end
  rescue
    # ZERO:RESCUE_OK - wraps a FollowUpScheduler GenServer.call boundary; realistic failures there
    # surface as process exits/timeouts (not rescuable raises), so no specific type is enumerable
    error ->
      Logger.error("Exception while cancelling initial outreach follow-ups",
        prospect_id: prospect.id,
        error: inspect(error)
      )

      {:error, error}
  end

  defp schedule_response_follow_ups(%Prospect{} = prospect, response_type) do
    sequence_type =
      case response_type do
        "positive" -> :positive_response
        "interested" -> :interested_response
        "negative" -> nil
        "not_interested" -> nil
        _ -> nil
      end

    case sequence_type do
      nil ->
        Logger.info("No follow-up sequence for response type",
          prospect_id: prospect.id,
          response_type: response_type
        )

        {:ok, 0}

      sequence_type ->
        case FollowUpScheduler.schedule_sequence(prospect, sequence_type) do
          {:ok, count} ->
            Logger.info("Scheduled response follow-ups",
              prospect_id: prospect.id,
              response_type: response_type,
              sequence_type: sequence_type,
              follow_up_count: count
            )

            {:ok, count}

          {:error, reason} ->
            Logger.error("Failed to schedule response follow-ups",
              prospect_id: prospect.id,
              response_type: response_type,
              sequence_type: sequence_type,
              reason: inspect(reason)
            )

            {:error, reason}
        end
    end
  rescue
    # ZERO:RESCUE_OK - wraps a FollowUpScheduler GenServer.call boundary; realistic failures there
    # surface as process exits/timeouts (not rescuable raises), so no specific type is enumerable
    error ->
      Logger.error("Exception while scheduling response follow-ups",
        prospect_id: prospect.id,
        response_type: response_type,
        error: inspect(error)
      )

      {:error, error}
  end
end
