defmodule PrismaticWeb.CustomerDiscovery.ProspectManager do
  @moduledoc """
  Manages customer discovery prospects, outreach tracking, and interview scheduling.

  Workstream Gamma: Customer Discovery Launch
  Provides backend functionality for Week 2 customer discovery goals.

  TODO(PLAT-3029): Implement Ecto schema and database persistence
  TODO(PLAT-3030): Integrate with email sending service (SendGrid/Postmark)
  TODO(PLAT-3031): Integrate with calendar API (Google Calendar/Calendly)
  TODO(PLAT-3032): Add automated follow-up scheduling
  """

  alias Phoenix.PubSub

  @doc """
  Creates a new prospect record.

  ## Examples

      iex> create_prospect(%{name: "John Doe", company: "ACME", email: "john@acme.com", segment: "law_enforcement"})
      {:ok, %{id: "...", name: "John Doe", ...}}
  """
  def create_prospect(params) do
    # TODO(PLAT-3029): Replace with Ecto changeset and database insert
    prospect = %{
      id: generate_id(),
      name: params["name"] || params[:name],
      company: params["company"] || params[:company],
      email: params["email"] || params[:email],
      linkedin_url: params["linkedin_url"] || params[:linkedin_url],
      segment: params["segment"] || params[:segment],
      status: "new",
      created_at: DateTime.utc_now(),
      last_contact: nil,
      notes: params["notes"] || params[:notes] || ""
    }

    PubSub.broadcast(Prismatic.PubSub, "customer_discovery", {:prospect_created, prospect})

    {:ok, prospect}
  end

  @doc """
  Sends outreach to a prospect using the specified template.

  ## Examples

      iex> send_outreach("prospect_id", "linkedin_law_enforcement")
      {:ok, %{...}}
  """
  def send_outreach(prospect_id, template_id) do
    # TODO(PLAT-3030): Implement email/LinkedIn sending via API
    # For now, just mark as contacted
    prospect = %{
      id: prospect_id,
      status: "contacted",
      last_contact: DateTime.utc_now(),
      outreach_template: template_id,
      outreach_sent_at: DateTime.utc_now()
    }

    PubSub.broadcast(Prismatic.PubSub, "customer_discovery", {:prospect_updated, prospect})

    {:ok, prospect}
  end

  @doc """
  Schedules an interview with a prospect.

  ## Examples

      iex> schedule_interview("prospect_id", %{scheduled_at: ~U[2025-11-10 14:00:00Z], duration: 30})
      {:ok, %{...}}
  """
  def schedule_interview(prospect_id, params) do
    # TODO(PLAT-3031): Integrate with calendar API (Google Calendar/Calendly)
    prospect = %{
      id: prospect_id,
      status: "scheduled",
      interview_scheduled_at: params["scheduled_at"] || params[:scheduled_at] || DateTime.utc_now(),
      interview_duration: params["duration"] || params[:duration] || 30,
      interview_notes: params["notes"] || params[:notes] || ""
    }

    PubSub.broadcast(Prismatic.PubSub, "customer_discovery", {:interview_scheduled, prospect})

    {:ok, prospect}
  end

  @doc """
  Marks a response from a prospect.

  ## Examples

      iex> mark_response("prospect_id", "positive")
      {:ok, %{...}}
  """
  def mark_response(prospect_id, response_type) do
    prospect = %{
      id: prospect_id,
      status: "responded",
      response_type: response_type,
      response_received_at: DateTime.utc_now()
    }

    PubSub.broadcast(Prismatic.PubSub, "customer_discovery", {:prospect_updated, prospect})

    {:ok, prospect}
  end

  @doc """
  Exports prospects to the specified format.

  ## Examples

      iex> export_prospects([prospect1, prospect2], "csv")
      {:ok, "csv_content", "prospects.csv", "text/csv"}
  """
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

  def export_prospects(prospects, "json") do
    content = Jason.encode!(prospects, pretty: true)
    filename = "prospects_#{Date.utc_today()}.json"
    mime_type = "application/json"

    {:ok, content, filename, mime_type}
  end

  def export_prospects(_prospects, format) do
    {:error, "Unsupported format: #{format}"}
  end

  @doc """
  Retrieves all prospects with optional filtering.
  """
  def list_prospects(_opts \\ []) do
    # TODO(PLAT-3029): Replace with database query
    # Mock data for now
    []
  end

  @doc """
  Gets a single prospect by ID.
  """
  def get_prospect(_id) do
    # TODO(PLAT-3029): Replace with database query
    {:error, :not_found}
  end

  @doc """
  Updates a prospect.
  """
  def update_prospect(_id, _params) do
    # TODO(PLAT-3029): Replace with Ecto update
    {:error, :not_implemented}
  end

  @doc """
  Deletes a prospect.
  """
  def delete_prospect(_id) do
    # TODO(PLAT-3029): Replace with Ecto delete
    {:error, :not_implemented}
  end

  # Private Functions

  defp generate_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
  end
end
