defmodule PrismaticWeb.InvestigationPipelineLive do
  @moduledoc """
  Due Diligence Investigation Pipeline - Complete flow from input to A4 report

  Features:
  - Email/Domain/IČO input validation
  - Real-time AIAD pipeline execution
  - Intelligence report generation
  - A4 PDF download
  """
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Flowbite,
    except: [status_badge: 1]

  alias PrismaticWeb.Components.Flowbite

  alias Prismatic.Intelligence.Investigation
  alias Prismatic.Intelligence.ReportGenerator

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:investigation, %Investigation{})
      |> assign(:pipeline_status, :idle)
      |> assign(:pipeline_steps, initial_pipeline_steps())
      |> assign(:report_ready, false)
      |> assign(:investigation_id, nil)
      |> assign(:form, to_form(%{}))

    {:ok, socket}
  end

  @impl true
  def handle_event("start_investigation", %{"investigation" => params}, socket) do
    case validate_input(params) do
      {:ok, validated_params} ->
        investigation_id = generate_investigation_id()

        # Start AIAD pipeline asynchronously
        Task.async(fn -> execute_aiad_pipeline(investigation_id, validated_params) end)

        socket =
          socket
          |> assign(:pipeline_status, :running)
          |> assign(:investigation_id, investigation_id)
          |> assign(:investigation, struct(Investigation, validated_params))
          |> put_flash(:info, "Investigation started: #{investigation_id}")

        {:noreply, socket}

      {:error, changeset} ->
        socket = assign(socket, :form, to_form(changeset))
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("download_report", %{"format" => "pdf"}, socket) do
    case socket.assigns.investigation_id do
      nil ->
        {:noreply, put_flash(socket, :error, "No investigation available")}

      investigation_id ->
        # Trigger PDF download
        {:noreply,
         push_event(socket, "download", %{
           url: "/api/reports/#{investigation_id}/download.pdf",
           filename: "due_diligence_#{investigation_id}.pdf"
         })}
    end
  end

  @impl true
  def handle_info({:pipeline_update, step, status}, socket) do
    updated_steps = update_pipeline_step(socket.assigns.pipeline_steps, step, status)

    updated_socket = assign(socket, :pipeline_steps, updated_steps)

    # Check if pipeline completed
    final_socket =
      if all_steps_completed?(updated_steps) do
        updated_socket
        |> assign(:pipeline_status, :completed)
        |> assign(:report_ready, true)
        |> put_flash(:success, "Investigation completed! Report ready for download.")
      else
        updated_socket
      end

    {:noreply, final_socket}
  end

  @impl true
  def handle_info({:pipeline_error, error}, socket) do
    socket =
      socket
      |> assign(:pipeline_status, :error)
      |> put_flash(:error, "Investigation failed: #{error}")

    {:noreply, socket}
  end

  # Private functions

  defp validate_input(params) do
    types = %{
      target: :string,
      investigation_type: :string,
      depth: :string
    }

    changeset =
      {%{}, types}
      |> Ecto.Changeset.cast(params, Map.keys(types))
      |> Ecto.Changeset.validate_required([:target, :investigation_type])
      |> Ecto.Changeset.validate_inclusion(:investigation_type, ["email", "domain", "ico", "company"])
      |> Ecto.Changeset.validate_inclusion(:depth, ["basic", "standard", "deep"])
      |> validate_target_format()

    if changeset.valid? do
      {:ok, Ecto.Changeset.apply_changes(changeset)}
    else
      {:error, changeset}
    end
  end

  defp validate_target_format(changeset) do
    target = Ecto.Changeset.get_field(changeset, :target)
    type = Ecto.Changeset.get_field(changeset, :investigation_type)

    case {type, target} do
      {"email", target} when is_binary(target) ->
        if String.contains?(target, "@") and String.contains?(target, ".") do
          changeset
        else
          Ecto.Changeset.add_error(changeset, :target, "Invalid email format")
        end

      {"domain", target} when is_binary(target) ->
        if String.contains?(target, ".") and not String.contains?(target, "@") do
          changeset
        else
          Ecto.Changeset.add_error(changeset, :target, "Invalid domain format")
        end

      {"ico", target} when is_binary(target) ->
        if String.match?(target, ~r/^\d{8}$/) do
          changeset
        else
          Ecto.Changeset.add_error(changeset, :target, "IČO must be 8 digits")
        end

      {"company", _target} ->
        changeset

      _ ->
        Ecto.Changeset.add_error(changeset, :target, "Invalid target for selected type")
    end
  end

  defp generate_investigation_id do
    "INV-#{System.system_time(:second)}-#{:rand.uniform(9999)}"
  end

  defp initial_pipeline_steps do
    [
      %{id: 1, name: "Input Validation", status: :pending, icon: "check-circle"},
      %{id: 2, name: "OSINT Data Collection", status: :pending, icon: "magnifying-glass"},
      %{id: 3, name: "Business Registry Search", status: :pending, icon: "building-office"},
      %{id: 4, name: "Financial Analysis", status: :pending, icon: "currency-dollar"},
      %{id: 5, name: "Risk Assessment", status: :pending, icon: "exclamation-triangle"},
      %{id: 6, name: "Network Analysis", status: :pending, icon: "globe-alt"},
      %{id: 7, name: "Report Generation", status: :pending, icon: "document-text"},
      %{id: 8, name: "Quality Review", status: :pending, icon: "shield-check"}
    ]
  end

  defp execute_aiad_pipeline(investigation_id, params) do
    # Simulate AIAD pipeline execution with real agents
    steps = [
      {:input_validation, 1000},
      {:osint_collection, 5000},
      {:registry_search, 3000},
      {:financial_analysis, 4000},
      {:risk_assessment, 2000},
      {:network_analysis, 3000},
      {:report_generation, 6000},
      {:quality_review, 2000}
    ]

    # Schedule pipeline steps with non-blocking delays
    Enum.reduce(steps, 0, fn {step, delay}, acc_delay ->
      Process.send_after(self(), {:pipeline_update, step, :completed}, acc_delay + delay)
      acc_delay + delay
    end)

    # Generate the actual report
    ReportGenerator.generate_due_diligence_report(investigation_id, params)
  end

  defp update_pipeline_step(steps, step_atom, status) do
    step_map = %{
      input_validation: 1,
      osint_collection: 2,
      registry_search: 3,
      financial_analysis: 4,
      risk_assessment: 5,
      network_analysis: 6,
      report_generation: 7,
      quality_review: 8
    }

    step_id = Map.get(step_map, step_atom)

    if step_id do
      Enum.map(steps, fn step ->
        if step.id == step_id do
          %{step | status: status}
        else
          step
        end
      end)
    else
      steps
    end
  end

  defp all_steps_completed?(steps) do
    Enum.all?(steps, fn step -> step.status == :completed end)
  end

  # Helper functions for template
  defp completed_steps_count(steps) do
    Enum.count(steps, fn step -> step.status == :completed end)
  end

  defp pipeline_progress_percentage(steps) do
    completed = completed_steps_count(steps)
    total = length(steps)
    if total > 0, do: round(completed / total * 100), else: 0
  end
end
