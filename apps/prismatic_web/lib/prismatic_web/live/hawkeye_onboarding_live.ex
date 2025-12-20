defmodule PrismaticWeb.HawkeyeOnboardingLive do
  @moduledoc """
  Multi-step onboarding wizard for HAWKEYE (Issues #284-#288).

  5-step wizard: Company Details → Website → Notifications → Integrations → Confirm
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.Hawkeye.OnboardingState
  alias PrismaticWeb.Repo

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    # Get or create onboarding state
    onboarding =
      case Repo.get_by(OnboardingState, user_id: user.id) do
        nil ->
          %OnboardingState{}
          |> Ecto.Changeset.change(user_id: user.id)
          |> Repo.insert!()

        existing ->
          existing
      end

    {:ok,
     socket
     |> assign(:page_title, "Onboarding")
     |> assign(:active_tab, :onboarding)
     |> assign(:onboarding, onboarding)
     |> assign(:current_step, onboarding.current_step)
     |> assign_form()}
  end

  @impl true
  def handle_event("next_step", params, socket) do
    step = socket.assigns.current_step
    onboarding = socket.assigns.onboarding

    changeset =
      case step do
        1 -> OnboardingState.step1_changeset(onboarding, params)
        2 -> OnboardingState.step2_changeset(onboarding, params)
        3 -> OnboardingState.step3_changeset(onboarding, params)
        4 -> OnboardingState.step4_changeset(onboarding, params)
        5 -> OnboardingState.step5_changeset(onboarding, params)
      end

    case Repo.update(changeset) do
      {:ok, updated} ->
        if step == 5 do
          {:noreply, push_navigate(socket, to: ~p"/hawkeye/dashboard")}
        else
          {:noreply,
           socket
           |> assign(:onboarding, updated)
           |> assign(:current_step, updated.current_step)
           |> assign_form()}
        end

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  def handle_event("back_step", _params, socket) do
    step = max(1, socket.assigns.current_step - 1)
    {:noreply, assign(socket, :current_step, step)}
  end

  def handle_event("skip", _params, socket) do
    onboarding = socket.assigns.onboarding
    changeset = OnboardingState.skip_changeset(onboarding)
    Repo.update!(changeset)
    {:noreply, push_navigate(socket, to: ~p"/hawkeye/dashboard")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-8">
        <.progress_indicator current_step={@current_step} total_steps={5} />

        <.form for={@form} phx-submit="next_step" class="mt-8">
          <%= case @current_step do %>
            <% 1 -> %>
              <.step1_content form={@form} />
            <% 2 -> %>
              <.step2_content form={@form} />
            <% 3 -> %>
              <.step3_content form={@form} />
            <% 4 -> %>
              <.step4_content form={@form} />
            <% 5 -> %>
              <.step5_content onboarding={@onboarding} />
          <% end %>

          <div class="flex justify-between mt-8">
            <button
              :if={@current_step > 1}
              type="button"
              phx-click="back_step"
              class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
            >
              Back
            </button>

            <button
              type="button"
              phx-click="skip"
              class="px-4 py-2 text-sm font-medium text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
            >
              Skip for now
            </button>

            <button
              type="submit"
              class="px-6 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 dark:bg-blue-500 dark:hover:bg-blue-600"
            >
              {if @current_step == 5, do: "Complete Setup", else: "Continue"}
            </button>
          </div>
        </.form>
      </div>
    </div>
    """
  end

  # Progress Indicator Component
  defp progress_indicator(assigns) do
    ~H"""
    <div class="mb-8">
      <div class="flex items-center justify-between mb-2">
        <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
          Step {@current_step} of {@total_steps}
        </span>
        <span class="text-sm text-gray-500 dark:text-gray-400">
          {round(@current_step / @total_steps * 100)}% Complete
        </span>
      </div>

      <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-700">
        <div
          class="bg-blue-600 h-2 rounded-full dark:bg-blue-500 transition-all duration-300"
          style={"width: #{@current_step / @total_steps * 100}%"}
        >
        </div>
      </div>

      <div class="flex justify-between mt-4">
        <%= for step <- 1..@total_steps do %>
          <div class="flex flex-col items-center">
            <div class={[
              "w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium transition-colors",
              if(step < @current_step, do: "bg-green-500 text-white", else: ""),
              if(step == @current_step, do: "bg-blue-600 text-white", else: ""),
              if(step > @current_step, do: "bg-gray-200 text-gray-600 dark:bg-gray-700 dark:text-gray-400", else: "")
            ]}>
              <%= if step < @current_step do %>
                <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                    clip-rule="evenodd"
                  >
                  </path>
                </svg>
              <% else %>
                {step}
              <% end %>
            </div>
            <span class="mt-2 text-xs text-gray-600 dark:text-gray-400">
              {step_name(step)}
            </span>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Step 1: Company Details
  defp step1_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <h2 class="text-2xl font-bold text-gray-900 dark:text-white">Company Details</h2>
      <p class="text-gray-600 dark:text-gray-400">Tell us about your company</p>

      <div>
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Company Name <span class="text-red-500">*</span>
        </label>
        <.input field={@form[:company_name]} type="text" required />
      </div>

      <div>
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Company Website
        </label>
        <.input field={@form[:company_website]} type="url" placeholder="https://example.com" />
      </div>

      <div>
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Company Size
        </label>
        <.input
          field={@form[:company_size]}
          type="select"
          options={[
            {"Select size", ""},
            {"1-10 employees", "1-10"},
            {"11-50 employees", "11-50"},
            {"51-200 employees", "51-200"},
            {"201-500 employees", "201-500"},
            {"500+ employees", "500+"}
          ]}
        />
      </div>

      <div>
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Industry
        </label>
        <.input field={@form[:industry]} type="text" />
      </div>
    </div>
    """
  end

  # Step 2: Website & Tracking
  defp step2_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <h2 class="text-2xl font-bold text-gray-900 dark:text-white">Website & Tracking</h2>
      <p class="text-gray-600 dark:text-gray-400">Configure your visitor tracking</p>

      <div>
        <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
          Website URL <span class="text-red-500">*</span>
        </label>
        <.input field={@form[:website_url]} type="url" placeholder="https://yoursite.com" required />
      </div>

      <div class="bg-gray-50 dark:bg-gray-700 p-4 rounded-lg">
        <h3 class="font-medium text-gray-900 dark:text-white mb-2">Tracking Script</h3>
        <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
          Add this script to your website to start tracking visitors:
        </p>
        <code class="block bg-gray-900 text-green-400 p-4 rounded text-xs overflow-x-auto">
          &lt;script src="https://hawkeye.example.com/track.js" data-site-id="your-site-id"&gt;&lt;/script&gt;
        </code>
      </div>

      <div class="flex items-center">
        <.input field={@form[:tracking_script_installed]} type="checkbox" />
        <label class="ml-2 text-sm text-gray-700 dark:text-gray-300">
          I've installed the tracking script
        </label>
      </div>
    </div>
    """
  end

  # Step 3: Notifications
  defp step3_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <h2 class="text-2xl font-bold text-gray-900 dark:text-white">Notification Preferences</h2>
      <p class="text-gray-600 dark:text-gray-400">How would you like to be notified?</p>

      <div class="space-y-4">
        <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
          <div>
            <h4 class="font-medium text-gray-900 dark:text-white">Email Notifications</h4>
            <p class="text-sm text-gray-600 dark:text-gray-400">Receive alerts via email</p>
          </div>
          <.input field={@form[:notification_preferences][:email]} type="checkbox" value="true" />
        </div>

        <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
          <div>
            <h4 class="font-medium text-gray-900 dark:text-white">Slack Integration</h4>
            <p class="text-sm text-gray-600 dark:text-gray-400">Send alerts to Slack</p>
          </div>
          <.input field={@form[:notification_preferences][:slack]} type="checkbox" />
        </div>

        <div class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
          <div>
            <h4 class="font-medium text-gray-900 dark:text-white">Webhook</h4>
            <p class="text-sm text-gray-600 dark:text-gray-400">Custom webhook integration</p>
          </div>
          <.input field={@form[:notification_preferences][:webhook]} type="text" placeholder="https://..." />
        </div>
      </div>
    </div>
    """
  end

  # Step 4: Integrations
  defp step4_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <h2 class="text-2xl font-bold text-gray-900 dark:text-white">Integration Setup</h2>
      <p class="text-gray-600 dark:text-gray-400">Connect your tools (optional)</p>

      <div class="grid gap-4">
        <div class="p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
          <h4 class="font-medium text-gray-900 dark:text-white mb-2">Salesforce</h4>
          <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">Sync leads to Salesforce automatically</p>
          <button type="button" class="text-sm text-blue-600 hover:text-blue-700 dark:text-blue-400">
            Configure →
          </button>
        </div>

        <div class="p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
          <h4 class="font-medium text-gray-900 dark:text-white mb-2">HubSpot</h4>
          <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">Integrate with HubSpot CRM</p>
          <button type="button" class="text-sm text-blue-600 hover:text-blue-700 dark:text-blue-400">
            Configure →
          </button>
        </div>

        <div class="p-4 border border-gray-200 dark:border-gray-700 rounded-lg">
          <h4 class="font-medium text-gray-900 dark:text-white mb-2">Zapier</h4>
          <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">Connect to 3000+ apps via Zapier</p>
          <button type="button" class="text-sm text-blue-600 hover:text-blue-700 dark:text-blue-400">
            Configure →
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Step 5: Review & Confirm
  defp step5_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <h2 class="text-2xl font-bold text-gray-900 dark:text-white">Review & Confirm</h2>
      <p class="text-gray-600 dark:text-gray-400">Verify your setup before we get started</p>

      <div class="space-y-4">
        <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
          <h4 class="font-medium text-gray-900 dark:text-white mb-2">Company</h4>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            {@onboarding.company_name || "Not provided"}
            {if @onboarding.company_size, do: " • #{@onboarding.company_size}"}
          </p>
        </div>

        <div class="p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
          <h4 class="font-medium text-gray-900 dark:text-white mb-2">Website</h4>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            {@onboarding.website_url || "Not provided"}
          </p>
          <p class="text-sm text-gray-500 dark:text-gray-500 mt-1">
            Tracking script: {if @onboarding.tracking_script_installed, do: "✓ Installed", else: "Not installed"}
          </p>
        </div>

        <div class="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 p-4 rounded-lg">
          <p class="text-sm text-blue-800 dark:text-blue-200">
            <strong>🎉 You're all set!</strong> Click "Complete Setup" to start using HAWKEYE.
          </p>
        </div>
      </div>
    </div>
    """
  end

  defp step_name(1), do: "Company"
  defp step_name(2), do: "Website"
  defp step_name(3), do: "Notify"
  defp step_name(4), do: "Integrate"
  defp step_name(5), do: "Confirm"

  defp assign_form(socket) do
    onboarding = socket.assigns.onboarding
    form = to_form(Ecto.Changeset.change(onboarding))
    assign(socket, :form, form)
  end
end
