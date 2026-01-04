defmodule SparklineWeb.App.HomeLive do
  use SparklineWeb, :live_view
  alias Sparkline.Image.Security

  @impl true
  def mount(_params, session, socket) do
    # Get image limits from Security module
    limits = Security.get_limits()

    # Check if we have analysis results from a form submission
    analysis_result = Map.get(session, "analysis_result")

    socket =
      socket
      |> assign(:active_tab, :home)
      |> assign(:page_title, "Content Analysis - Sparkline")
      |> assign(:content_text, "")
      |> assign(:image_url, "")
      |> assign(:analyzing?, false)
      |> assign(:analysis_result, analysis_result)
      |> assign(:error_message, nil)
      |> assign(:validation_errors, %{})
      |> assign(:image_limits, limits)
      |> assign(:selected_platform, "x")
      |> assign(:csrf_token, Phoenix.Controller.get_csrf_token())

    # Clear the session result after loading it
    socket = if analysis_result do
      socket
      |> push_event("clear_session", %{})
    else
      socket
    end

    {:ok, socket, layout: {SparklineWeb.Layouts, :app}}
  end

  @impl true
  def handle_event("validate", params, socket) do
    content = Map.get(params, "content", "")
    platform = Map.get(params, "platform", "x")
    image_url = Map.get(params, "image_url", "")

    socket =
      socket
      |> assign(:content_text, content)
      |> assign(:selected_platform, platform)
      |> assign(:image_url, image_url)
      |> clear_errors()
      |> validate_form()

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_result", _params, socket) do
    socket =
      socket
      |> assign(:analysis_result, nil)
      |> assign(:error_message, nil)
      |> assign(:content_text, "")
      |> assign(:image_url, "")

    {:noreply, socket}
  end

  defp validate_form(socket) do
    errors = %{}

    # Validate text content (required)
    errors = if String.trim(socket.assigns.content_text) == "" do
      Map.put(errors, :content, "Content is required")
    else
      if String.length(socket.assigns.content_text) > 10_000 do
        Map.put(errors, :content, "Content must be 10,000 characters or less")
      else
        errors
      end
    end

    # Validate image URL if present (optional but must be valid if provided)
    errors = if socket.assigns.image_url && socket.assigns.image_url != "" do
      case URI.parse(socket.assigns.image_url) do
        %URI{scheme: scheme} when scheme in ["http", "https"] ->
          errors
        _ ->
          Map.put(errors, :image_url, "Please enter a valid HTTP/HTTPS URL")
      end
    else
      errors
    end

    assign(socket, :validation_errors, errors)
  end

  defp clear_errors(socket) do
    socket
    |> assign(:error_message, nil)
    |> assign(:validation_errors, %{})
  end


  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="flex justify-between items-center">
        <h1 class="text-3xl font-bold">Content Analysis</h1>
      </div>

      <%= if @analysis_result do %>
        <!-- Analysis Result -->
        <div class="card">
          <div class="card-body">
            <div class="flex justify-between items-start">
              <h2 class="card-title mb-4">Analysis Result</h2>
              <button phx-click="clear_result" class="btn btn-ghost btn-sm">
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"></path>
                </svg>
              </button>
            </div>

            <div class="space-y-4">
              <!-- Verdict -->
              <div>
                <h3 class="font-semibold mb-2">Verdict</h3>
                <div class="alert alert-info">
                  <span><%= @analysis_result.verdict %></span>
                </div>
              </div>

              <!-- Explanation -->
              <div>
                <h3 class="font-semibold mb-2">Analysis</h3>
                <p class="text-sm"><%= @analysis_result.explanation %></p>
              </div>

              <!-- Metrics -->
              <div class="stats stats-vertical lg:stats-horizontal">
                <div class="stat">
                  <div class="stat-title">Confidence</div>
                  <div class="stat-value text-primary"><%= Float.round(@analysis_result.confidence * 100, 0) %>%</div>
                </div>
                <div class="stat">
                  <div class="stat-title">Viral Potential</div>
                  <div class="stat-value text-secondary"><%= Float.round(@analysis_result.viral_potential * 100, 0) %>%</div>
                </div>
              </div>

              <!-- Recommendations -->
              <%= if length(@analysis_result.recommendations) > 0 do %>
                <div>
                  <h3 class="font-semibold mb-2">Recommendations</h3>
                  <ul class="list-disc list-inside space-y-1">
                    <%= for rec <- @analysis_result.recommendations do %>
                      <li class="text-sm"><%= rec %></li>
                    <% end %>
                  </ul>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% else %>
        <!-- Analysis Form -->
        <form id="analysis-form" phx-submit="analyze" phx-change="validate">
          <div class="card">
            <div class="card-body">
              <h2 class="card-title mb-4">Analyze Content</h2>

              <!-- Content Text (Required) -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text">Content Text <span class="text-error">*</span></span>
                  <span class="label-text-alt"><%= String.length(@content_text) %>/10,000</span>
                </label>
                <textarea
                  name="content"
                  class={"textarea textarea-bordered h-32 #{if @validation_errors[:content], do: "textarea-error"}"}
                  placeholder="Enter your content here..."
                  required
                ><%= @content_text %></textarea>
                <%= if @validation_errors[:content] do %>
                  <label class="label">
                    <span class="label-text-alt text-error"><%= @validation_errors[:content] %></span>
                  </label>
                <% end %>
              </div>

              <!-- Platform Selection -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text">Target Platform</span>
                </label>
                <select name="platform" class="select select-bordered">
                  <option value="x" selected={@selected_platform == "x"}>X (Twitter)</option>
                  <option value="linkedin" selected={@selected_platform == "linkedin"}>LinkedIn</option>
                  <option value="instagram" selected={@selected_platform == "instagram"}>Instagram</option>
                  <option value="tiktok" selected={@selected_platform == "tiktok"}>TikTok</option>
                  <option value="threads" selected={@selected_platform == "threads"}>Threads</option>
                </select>
              </div>

              <!-- Image URL (Optional) -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text">Image URL (Optional)</span>
                </label>
                <input type="url"
                       name="image_url"
                       value={@image_url}
                       placeholder="https://example.com/image.jpg"
                       class={"input input-bordered #{if @validation_errors[:image_url], do: "input-error"}"}
                />
                <label class="label">
                  <span class="label-text-alt">PNG, JPEG, WebP • Max <%= Float.round(@image_limits.max_image_bytes / 1_048_576, 1) %>MB</span>
                </label>
                <%= if @validation_errors[:image_url] do %>
                  <label class="label">
                    <span class="label-text-alt text-error"><%= @validation_errors[:image_url] %></span>
                  </label>
                <% end %>
              </div>

              <!-- Error Message -->
              <%= if @error_message do %>
                <div class="alert alert-error">
                  <svg xmlns="http://www.w3.org/2000/svg" class="stroke-current shrink-0 h-6 w-6" fill="none" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z" />
                  </svg>
                  <span><%= @error_message %></span>
                </div>
              <% end %>

              <!-- Submit Button -->
              <div class="card-actions justify-end">
                <button type="submit"
                        class="btn btn-primary"
                        disabled={@analyzing? || @validation_errors != %{}}>
                  <%= if @analyzing? do %>
                    <span class="loading loading-spinner"></span>
                    Analyzing...
                  <% else %>
                    Analyze Content
                  <% end %>
                </button>
              </div>
            </div>
          </div>
        </form>
      <% end %>
    </div>
    """
  end
end