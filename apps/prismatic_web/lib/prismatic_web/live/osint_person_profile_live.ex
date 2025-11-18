defmodule PrismaticWeb.OsintPersonProfileLive do
  @moduledoc """
  Comprehensive person profile view for OSINT investigations.

  Displays:
  - Basic person information and photos
  - Political affiliations and party history
  - Business connections and corporate roles
  - Property ownership and financial interests
  - Legal proceedings and court cases
  - Media mentions and social media activity
  - Timeline of all activities
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.OSINT.PersonProfile
  alias Prismatic.Repo

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => profile_id}, _session, socket) do
    case load_investigation_data(profile_id) do
      {:ok, profile} ->
        if connected?(socket) do
          # Subscribe to investigation updates
          PubSub.subscribe(Prismatic.PubSub, "investigations")
          PubSub.subscribe(Prismatic.PubSub, "person:investigation:#{profile.id}")
        end

        person_data = extract_person_data(profile)

        {:ok,
         socket
         |> assign(:page_title, "Person Profile: #{profile.full_name}")
         |> assign(:profile, profile)
         |> assign(:person_data, person_data)
         |> assign(:active_tab, "overview")
         |> assign(:loading, false)}

      {:error, _} ->
        {:ok,
         socket
         |> put_flash(:error, "Person profile not found")
         |> push_navigate(to: ~p"/osint/investigate")}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    # Reload profile from database
    case load_investigation_data(socket.assigns.profile.id) do
      {:ok, profile} ->
        person_data = extract_person_data(profile)

        {:noreply,
         socket
         |> assign(:profile, profile)
         |> assign(:person_data, person_data)
         |> put_flash(:info, "Data refreshed")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to refresh data")}
    end
  end

  @impl true
  def handle_info({:investigation_progress, profile_id, progress}, socket) do
    if socket.assigns.profile.id == profile_id do
      # Update progress indicator
      {:noreply, assign(socket, :progress, progress)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:investigation_completed, profile_id, _metadata}, socket) do
    if socket.assigns.profile.id == profile_id do
      # Reload profile with completed data
      case load_investigation_data(profile_id) do
        {:ok, profile} ->
          person_data = extract_person_data(profile)

          {:noreply,
           socket
           |> assign(:profile, profile)
           |> assign(:person_data, person_data)
           |> put_flash(:info, "Investigation completed")}

        {:error, _} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  # Private Functions

  defp load_investigation_data(profile_id) when is_binary(profile_id) do
    case Repo.get(PersonProfile, profile_id) do
      nil ->
        {:error, :not_found}

      profile ->
        # Preload all associations
        loaded_profile =
          Repo.preload(profile, [
            :business_connections,
            :property_ownerships,
            :court_involvements,
            :media_mentions,
            :political_activities,
            :financial_declarations,
            :timeline_events,
            :evidence,
            :related_persons,
            :alerts
          ])

        {:ok, loaded_profile}
    end
  end

  defp extract_person_data(%PersonProfile{} = profile) do
    %{
      basic_info: %{
        name: profile.full_name,
        first_name: profile.first_name,
        last_name: profile.last_name,
        birth_name: profile.birth_name,
        birth_date: profile.date_of_birth,
        birth_place: profile.birth_place,
        nationality: profile.nationality || [],
        rodne_cislo: profile.rodne_cislo,
        occupation: profile.occupation,
        employer: profile.employer,
        education: profile.education || [],
        bio_summary: profile.bio_summary,
        public_profile_url: profile.public_profile_url,
        social_media_links: profile.social_media_links || %{}
      },
      political: %{
        party: profile.political_party,
        position: profile.political_position,
        parliamentary_status: profile.parliamentary_status,
        elected_date: profile.elected_date,
        activities: profile.political_activities || []
      },
      business: %{
        connections: profile.business_connections || [],
        total_count: length(profile.business_connections || [])
      },
      legal: %{
        court_cases: profile.court_involvements || [],
        total_count: length(profile.court_involvements || [])
      },
      property: %{
        ownerships: profile.property_ownerships || [],
        total_count: length(profile.property_ownerships || [])
      },
      media: %{
        mentions: profile.media_mentions || [],
        total_count: length(profile.media_mentions || [])
      },
      financial: %{
        declarations: profile.financial_declarations || [],
        total_count: length(profile.financial_declarations || [])
      },
      timeline: %{
        events: profile.timeline_events || [],
        total_count: length(profile.timeline_events || [])
      },
      evidence: %{
        items: profile.evidence || [],
        total_count: length(profile.evidence || [])
      },
      relationships: %{
        related_persons: profile.related_persons || [],
        total_count: length(profile.related_persons || [])
      },
      alerts: %{
        items: profile.alerts || [],
        total_count: length(profile.alerts || [])
      },
      investigation: %{
        status: profile.investigation_status,
        risk_score: profile.risk_score,
        confidence_score: profile.confidence_score
      }
    }
  end

  # Template Helper Functions

  defp format_date(nil), do: "Unknown"
  defp format_date(%Date{} = date), do: Calendar.strftime(date, "%d.%m.%Y")
  defp format_date(date) when is_binary(date), do: date

  defp tab_active_class(tab, active_tab) when tab == active_tab do
    "inline-flex items-center px-4 py-3 text-blue-600 bg-blue-50 dark:bg-blue-900/50 dark:text-blue-400 border-b-2 border-blue-600"
  end

  defp tab_active_class(_tab, _active_tab) do
    "inline-flex items-center px-4 py-3 text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white border-b-2 border-transparent hover:border-gray-300"
  end
end
