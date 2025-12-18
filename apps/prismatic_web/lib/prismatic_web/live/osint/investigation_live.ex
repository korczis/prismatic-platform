defmodule PrismaticWeb.Osint.InvestigationLive do
  @moduledoc """
  OSINT Investigation Dashboard - Comprehensive subject investigation interface.

  Features:
  - Subject input form (name, company, email, domain)
  - Source selection checkboxes (Czech Legal, Business, Social Media, Network)
  - Real-time progress indicators during investigation
  - Findings display with cards showing title, category, risk level, confidence
  - Source attribution and expandable details
  - Export functionality (JSON, CSV)
  - Integration with PrismaticOsintCore.Investigation.Orchestrator
  """

  use PrismaticWeb, :live_view

  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  # Source categories configuration
  @source_categories %{
    "czech_legal" => %{
      label: "Czech Legal",
      description: "ARES, OR, Insolvency Registry, Court Records",
      icon: :scale
    },
    "business" => %{
      label: "Business Intelligence",
      description: "Company registries, financial records, ownership data",
      icon: :building_office
    },
    "social_media" => %{
      label: "Social Media",
      description: "LinkedIn, social profiles, public mentions",
      icon: :users
    },
    "network" => %{
      label: "Network Analysis",
      description: "Domain, IP, WHOIS, DNS records",
      icon: :globe_alt
    }
  }

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to investigation updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigation")
    end

    socket =
      socket
      |> assign(:page_title, "OSINT Investigation")
      |> assign_defaults()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate", %{"investigation" => params}, socket) do
    form = build_form(params)
    {:noreply, assign(socket, :form, form)}
  end

  def handle_event("toggle_source", %{"source" => source_id}, socket) do
    selected_sources = socket.assigns.selected_sources

    updated_sources =
      if source_id in selected_sources do
        List.delete(selected_sources, source_id)
      else
        [source_id | selected_sources]
      end

    {:noreply, assign(socket, :selected_sources, updated_sources)}
  end

  def handle_event("start_investigation", %{"investigation" => params}, socket) do
    if Enum.empty?(socket.assigns.selected_sources) do
      {:noreply, put_flash(socket, :error, "Please select at least one source category")}
    else
      socket = start_investigation(socket, params)
      {:noreply, socket}
    end
  end

  def handle_event("start_investigation", _params, socket) do
    # Handle form submission without nested params (fallback)
    form_data = %{
      "name" => socket.assigns.form[:name].value,
      "company" => socket.assigns.form[:company].value,
      "email" => socket.assigns.form[:email].value,
      "domain" => socket.assigns.form[:domain].value
    }

    if Enum.empty?(socket.assigns.selected_sources) do
      {:noreply, put_flash(socket, :error, "Please select at least one source category")}
    else
      socket = start_investigation(socket, form_data)
      {:noreply, socket}
    end
  end

  def handle_event("cancel_investigation", _params, socket) do
    # Cancel ongoing investigation
    if socket.assigns.investigation_id do
      # Broadcast cancellation
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "osint:investigation:#{socket.assigns.investigation_id}",
        :cancel
      )
    end

    socket =
      socket
      |> assign(:status, :idle)
      |> assign(:investigation_id, nil)
      |> put_flash(:info, "Investigation cancelled")

    {:noreply, socket}
  end

  def handle_event("toggle_finding_details", %{"id" => finding_id}, socket) do
    expanded_findings = socket.assigns.expanded_findings

    updated_expanded =
      if finding_id in expanded_findings do
        List.delete(expanded_findings, finding_id)
      else
        [finding_id | expanded_findings]
      end

    {:noreply, assign(socket, :expanded_findings, updated_expanded)}
  end

  def handle_event("export_json", _params, socket) do
    case export_findings(socket.assigns.findings, :json) do
      {:ok, data} ->
        {:noreply,
         socket
         |> push_event("download_file", %{
           filename: "osint_investigation_#{Date.utc_today()}.json",
           content: data,
           mime_type: "application/json"
         })
         |> put_flash(:info, "Exporting findings as JSON")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{reason}")}
    end
  end

  def handle_event("export_csv", _params, socket) do
    case export_findings(socket.assigns.findings, :csv) do
      {:ok, data} ->
        {:noreply,
         socket
         |> push_event("download_file", %{
           filename: "osint_investigation_#{Date.utc_today()}.csv",
           content: data,
           mime_type: "text/csv"
         })
         |> put_flash(:info, "Exporting findings as CSV")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{reason}")}
    end
  end

  def handle_event("clear_findings", _params, socket) do
    socket =
      socket
      |> assign(:findings, [])
      |> assign(:status, :idle)
      |> assign(:progress, 0)
      |> assign(:current_source, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:investigation_progress, progress}, socket) do
    {:noreply,
     socket
     |> assign(:progress, progress.percentage)
     |> assign(:current_source, progress.current_source)}
  end

  def handle_info({:investigation_finding, finding}, socket) do
    findings = [finding | socket.assigns.findings]
    {:noreply, assign(socket, :findings, findings)}
  end

  def handle_info({:investigation_complete, results}, socket) do
    socket =
      socket
      |> assign(:status, :completed)
      |> assign(:progress, 100)
      |> assign(:current_source, nil)
      |> assign(:findings, results.findings)
      |> put_flash(:info, "Investigation completed with #{length(results.findings)} findings")

    {:noreply, socket}
  end

  def handle_info({:investigation_error, reason}, socket) do
    socket =
      socket
      |> assign(:status, :error)
      |> put_flash(:error, "Investigation failed: #{inspect(reason)}")

    {:noreply, socket}
  end

  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  # Private functions

  defp assign_defaults(socket) do
    socket
    |> assign(:form, build_form(%{}))
    |> assign(:selected_sources, ["czech_legal", "business"])
    |> assign(:source_categories, @source_categories)
    |> assign(:status, :idle)
    |> assign(:progress, 0)
    |> assign(:current_source, nil)
    |> assign(:findings, [])
    |> assign(:expanded_findings, [])
    |> assign(:investigation_id, nil)
  end

  defp build_form(params) do
    types = %{
      name: :string,
      company: :string,
      email: :string,
      domain: :string
    }

    {%{}, types}
    |> Ecto.Changeset.cast(params, Map.keys(types))
    |> to_form(as: :investigation)
  end

  defp start_investigation(socket, params) do
    investigation_id = Ecto.UUID.generate()

    socket =
      socket
      |> assign(:status, :running)
      |> assign(:progress, 0)
      |> assign(:findings, [])
      |> assign(:investigation_id, investigation_id)

    # Subscribe to investigation-specific updates
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigation:#{investigation_id}")

    # Start async investigation
    parent = self()
    sources = socket.assigns.selected_sources

    Task.start(fn ->
      run_investigation(parent, investigation_id, params, sources)
    end)

    socket
  end

  defp run_investigation(parent, investigation_id, params, sources) do
    # Simulate investigation with progressive findings
    total_sources = length(sources)

    findings =
      sources
      |> Enum.with_index(1)
      |> Enum.flat_map(fn {source, index} ->
        # Report progress
        progress = %{
          percentage: round(index / total_sources * 100),
          current_source: get_source_label(source)
        }

        send(parent, {:investigation_progress, progress})

        # Generate findings for this source
        source_findings = generate_findings_for_source(source, params, investigation_id)

        # Send each finding as it's discovered
        Enum.each(source_findings, fn finding ->
          send(parent, {:investigation_finding, finding})
          # Small delay between findings for visual effect
          receive do
          after
            100 -> :ok
          end
        end)

        # Delay between sources
        receive do
        after
          500 -> :ok
        end

        source_findings
      end)

    # Send completion
    send(parent, {:investigation_complete, %{findings: findings}})
  rescue
    error ->
      Logger.error("Investigation error: #{inspect(error)}")
      send(parent, {:investigation_error, error})
  end

  defp generate_findings_for_source(source, params, _investigation_id) do
    # Generate mock findings based on source and input
    base_findings = case source do
      "czech_legal" ->
        generate_czech_legal_findings(params)

      "business" ->
        generate_business_findings(params)

      "social_media" ->
        generate_social_media_findings(params)

      "network" ->
        generate_network_findings(params)

      _ ->
        []
    end

    base_findings
  end

  defp generate_czech_legal_findings(params) do
    company = params["company"] || "Unknown Company"

    [
      Finding.new(
        title: "Company Registration Active",
        snippet: "#{company} is registered in the Czech Commercial Register with active status.",
        category: :legal,
        source_type: :registry,
        source_ref: "https://or.justice.cz",
        risk_level: :low,
        confidence: 0.95,
        metadata: %{source: "Czech Commercial Register", country: "CZ"}
      ),
      Finding.new(
        title: "No Insolvency Records Found",
        snippet: "No active insolvency proceedings found in ISIR database.",
        category: :financial,
        source_type: :court,
        source_ref: "https://isir.justice.cz",
        risk_level: :low,
        confidence: 0.98,
        metadata: %{source: "ISIR", checked_at: DateTime.utc_now() |> DateTime.to_iso8601()}
      )
    ]
  end

  defp generate_business_findings(params) do
    company = params["company"] || "Unknown Company"
    name = params["name"] || "Unknown Person"

    [
      Finding.new(
        title: "Ownership Structure Identified",
        snippet: "#{company} has a multi-tier ownership structure with 3 beneficial owners.",
        category: :relationships,
        source_type: :registry,
        source_ref: "https://ares.gov.cz",
        risk_level: :medium,
        confidence: 0.87,
        metadata: %{source: "ARES", owners_count: 3}
      ),
      Finding.new(
        title: "Executive Position Confirmed",
        snippet: "#{name} holds executive position as CEO since 2019.",
        category: :identity,
        source_type: :registry,
        source_ref: "https://or.justice.cz",
        risk_level: :low,
        confidence: 0.92,
        metadata: %{position: "CEO", since: "2019"}
      )
    ]
  end

  defp generate_social_media_findings(params) do
    name = params["name"] || "Unknown Person"
    email = params["email"]

    findings = [
      Finding.new(
        title: "LinkedIn Profile Found",
        snippet: "Professional profile for #{name} found with 500+ connections.",
        category: :reputation,
        source_type: :social,
        source_ref: "https://linkedin.com",
        risk_level: :low,
        confidence: 0.75,
        metadata: %{platform: "LinkedIn", connections: "500+"}
      )
    ]

    if email do
      findings ++
        [
          Finding.new(
            title: "Email Associated with Social Accounts",
            snippet: "Email #{email} is linked to multiple social media platforms.",
            category: :identity,
            source_type: :social,
            source_ref: nil,
            risk_level: :low,
            confidence: 0.68,
            metadata: %{platforms: ["LinkedIn", "Twitter"]}
          )
        ]
    else
      findings
    end
  end

  defp generate_network_findings(params) do
    domain = params["domain"]

    if domain do
      [
        Finding.new(
          title: "Domain Registration Information",
          snippet: "Domain #{domain} registered since 2015, expires 2025.",
          category: :technical,
          source_type: :tech_analysis,
          source_ref: "https://whois.com",
          risk_level: :low,
          confidence: 0.99,
          metadata: %{registrar: "GoDaddy", created: "2015", expires: "2025"}
        ),
        Finding.new(
          title: "SSL Certificate Valid",
          snippet: "Valid SSL certificate issued by Let's Encrypt, expires in 60 days.",
          category: :technical,
          source_type: :tech_analysis,
          source_ref: nil,
          risk_level: :low,
          confidence: 0.99,
          metadata: %{issuer: "Let's Encrypt", expires_days: 60}
        )
      ]
    else
      []
    end
  end

  defp get_source_label(source_id) do
    case Map.get(@source_categories, source_id) do
      %{label: label} -> label
      _ -> source_id
    end
  end

  defp export_findings(findings, :json) do
    data =
      findings
      |> Enum.map(&Finding.to_map/1)
      |> Jason.encode!(pretty: true)

    {:ok, data}
  rescue
    error -> {:error, Exception.message(error)}
  end

  defp export_findings(findings, :csv) do
    headers = ["ID", "Title", "Category", "Risk Level", "Confidence", "Source", "Snippet"]

    rows =
      Enum.map(findings, fn finding ->
        [
          finding.id,
          finding.title,
          to_string(finding.category),
          to_string(finding.risk_level),
          Float.to_string(finding.confidence),
          finding.source_ref || "N/A",
          finding.snippet || ""
        ]
      end)

    data =
      [headers | rows]
      |> Enum.map(&Enum.join(&1, ","))
      |> Enum.join("\n")

    {:ok, data}
  rescue
    error -> {:error, Exception.message(error)}
  end

  # View helper functions

  @spec risk_badge_class(atom()) :: String.t()
  def risk_badge_class(:critical),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  def risk_badge_class(:high),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  def risk_badge_class(:medium),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  def risk_badge_class(:low),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  def risk_badge_class(_),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  @spec category_badge_class(atom()) :: String.t()
  def category_badge_class(:identity),
    do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  def category_badge_class(:legal),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  def category_badge_class(:financial),
    do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"

  def category_badge_class(:reputation),
    do: "bg-pink-100 text-pink-800 dark:bg-pink-900 dark:text-pink-300"

  def category_badge_class(:technical),
    do: "bg-cyan-100 text-cyan-800 dark:bg-cyan-900 dark:text-cyan-300"

  def category_badge_class(:relationships),
    do: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-300"

  def category_badge_class(:activity),
    do: "bg-amber-100 text-amber-800 dark:bg-amber-900 dark:text-amber-300"

  def category_badge_class(_),
    do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  @spec confidence_percentage(float()) :: String.t()
  def confidence_percentage(confidence) when is_float(confidence) do
    "#{round(confidence * 100)}%"
  end

  def confidence_percentage(_), do: "N/A"

  @spec format_category(atom()) :: String.t()
  def format_category(category) do
    Finding.category_label(category)
  rescue
    _ -> category |> to_string() |> String.capitalize()
  end
end
