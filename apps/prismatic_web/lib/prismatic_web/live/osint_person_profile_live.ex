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
  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.Investigations

  @impl true
  def mount(%{"id" => investigation_id}, _session, socket) do
    case Investigations.get_investigation(investigation_id) do
      {:ok, investigation} ->
        if connected?(socket) do
          # Subscribe to investigation updates
          PubSub.subscribe(Prismatic.PubSub, "osint:investigations")
          PubSub.subscribe(Prismatic.PubSub, "osint:investigation:#{investigation.investigation_id}")
        end

        person_data = extract_person_data(investigation)

        {:ok,
         socket
         |> assign(:page_title, "Person Profile: #{investigation.target_name}")
         |> assign(:investigation, investigation)
         |> assign(:person_data, person_data)
         |> assign(:active_tab, "overview")
         |> assign(:loading, false)}

      {:error, _} ->
        {:ok,
         socket
         |> put_flash(:error, "Investigation not found")
         |> push_navigate(to: ~p"/osint/investigate")}
    end
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  def handle_event("refresh_data", _params, socket) do
    # Refresh person data
    person_data = extract_person_data(socket.assigns.investigation)

    {:noreply,
     socket
     |> assign(:person_data, person_data)
     |> put_flash(:info, "Data refreshed")}
  end

  @impl true
  def handle_info({:investigation_updated, investigation_id}, socket) do
    if socket.assigns.investigation.investigation_id == investigation_id do
      case Investigations.get_investigation_by_investigation_id(investigation_id) do
        {:ok, updated_investigation} ->
          person_data = extract_person_data(updated_investigation)

          {:noreply,
           socket
           |> assign(:investigation, updated_investigation)
           |> assign(:person_data, person_data)}

        {:error, _} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_info({:person_data_updated, investigation_id, data_type}, socket) do
    if socket.assigns.investigation.investigation_id == investigation_id do
      # Update specific data section
      updated_person_data =
        Map.update!(socket.assigns.person_data, data_type, fn existing ->
          Map.put(existing, :updated_at, DateTime.utc_now())
        end)

      {:noreply,
       socket
       |> assign(:person_data, updated_person_data)
       |> push_event("data_updated", %{type: data_type})}
    else
      {:noreply, socket}
    end
  end

  # Private Functions

  defp extract_person_data(%Investigation{} = investigation) do
    results = get_in(investigation.metadata, ["results"]) || %{}

    %{
      basic_info: extract_basic_info(investigation, results),
      political: extract_political_data(results),
      business: extract_business_data(results),
      legal: extract_legal_data(results),
      property: extract_property_data(results),
      media: extract_media_data(results),
      social: extract_social_data(results),
      relationships: extract_relationships(results)
    }
  end

  defp extract_basic_info(investigation, results) do
    %{
      name: investigation.target_name,
      aliases: get_in(results, ["aliases"]) || [],
      birth_date: get_in(results, ["birth_date"]),
      location: investigation.target_location,
      photos: get_in(results, ["photos"]) || [],
      occupation: get_in(results, ["occupation"]),
      education: get_in(results, ["education"]) || []
    }
  end

  defp extract_political_data(results) do
    %{
      party: get_in(results, ["political", "party"]),
      party_history: get_in(results, ["political", "party_history"]) || [],
      positions: get_in(results, ["political", "positions"]) || [],
      elections: get_in(results, ["political", "elections"]) || [],
      voting_record: get_in(results, ["political", "voting_record"]) || []
    }
  end

  defp extract_business_data(results) do
    %{
      companies: get_in(results, ["business", "companies"]) || [],
      roles: get_in(results, ["business", "roles"]) || [],
      ownership: get_in(results, ["business", "ownership"]) || [],
      board_memberships: get_in(results, ["business", "board_memberships"]) || [],
      financial_interests: get_in(results, ["business", "financial_interests"]) || []
    }
  end

  defp extract_legal_data(results) do
    %{
      court_cases: get_in(results, ["legal", "court_cases"]) || [],
      isir_proceedings: get_in(results, ["legal", "isir_proceedings"]) || [],
      enforcement: get_in(results, ["legal", "enforcement"]) || [],
      judgments: get_in(results, ["legal", "judgments"]) || []
    }
  end

  defp extract_property_data(results) do
    %{
      real_estate: get_in(results, ["property", "real_estate"]) || [],
      vehicles: get_in(results, ["property", "vehicles"]) || [],
      assets: get_in(results, ["property", "assets"]) || []
    }
  end

  defp extract_media_data(results) do
    %{
      news_mentions: get_in(results, ["media", "news"]) || [],
      interviews: get_in(results, ["media", "interviews"]) || [],
      press_releases: get_in(results, ["media", "press_releases"]) || [],
      publications: get_in(results, ["media", "publications"]) || []
    }
  end

  defp extract_social_data(results) do
    %{
      profiles: get_in(results, ["social", "profiles"]) || [],
      posts: get_in(results, ["social", "posts"]) || [],
      connections: get_in(results, ["social", "connections"]) || []
    }
  end

  defp extract_relationships(results) do
    get_in(results, ["relationships"]) || []
  end

  # Template Helper Functions

  defp format_date(nil), do: "Unknown"
  defp format_date(%Date{} = date), do: Calendar.strftime(date, "%d.%m.%Y")
  defp format_date(date) when is_binary(date), do: date

  defp _format_currency(nil), do: "N/A"

  defp _format_currency(amount) when is_number(amount) do
    "#{Number.Delimit.number_to_delimited(amount, precision: 0)} Kč"
  end

  defp _format_currency(amount), do: amount

  defp tab_active_class(tab, active_tab) when tab == active_tab do
    "inline-flex items-center px-4 py-3 text-blue-600 bg-blue-50 dark:bg-blue-900/50 dark:text-blue-400 border-b-2 border-blue-600"
  end

  defp tab_active_class(_tab, _active_tab) do
    "inline-flex items-center px-4 py-3 text-gray-600 dark:text-gray-400 hover:text-gray-900 dark:hover:text-white border-b-2 border-transparent hover:border-gray-300"
  end
end
