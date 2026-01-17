defmodule SparklineWeb.App.HomeLiveSimple do
  @moduledoc """
  Simplified version of HomeLive that demonstrates the analysis flow
  without complex async processing. For production, use HomeLive.
  """
  use SparklineWeb, :live_view
  alias Sparkline.Image.Security

  @impl true
  def mount(_params, _session, socket) do
    limits = Security.get_limits()

    socket =
      socket
      |> assign(:active_tab, :home)
      |> assign(:page_title, "Content Analysis - Sparkline")
      |> assign(:content_text, "")
      |> assign(:analyzing?, false)
      |> assign(:analysis_result, nil)
      |> assign(:error_message, nil)
      |> assign(:validation_errors, %{})
      |> assign(:image_limits, limits)
      |> assign(:selected_platform, "x")
      |> allow_upload(:image,
        accept: ~w(.jpg .jpeg .png .webp),
        max_entries: 1,
        max_file_size: limits.max_image_bytes,
        auto_upload: false
      )

    {:ok, socket, layout: {SparklineWeb.Layouts, :app}}
  end

  @impl true
  def handle_event("validate", %{"content" => content, "platform" => platform}, socket) do
    socket =
      socket
      |> assign(:content_text, content)
      |> assign(:selected_platform, platform)
      |> clear_errors()
      |> validate_form()

    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :image, ref)}
  end

  @impl true
  def handle_event("analyze", %{"content" => content, "platform" => platform}, socket) do
    socket =
      socket
      |> assign(:content_text, content)
      |> assign(:selected_platform, platform)
      |> clear_errors()
      |> validate_form()

    if socket.assigns.validation_errors == %{} do
      # For simplified version, use mock analysis
      socket = perform_mock_analysis(socket)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("clear_result", _params, socket) do
    socket =
      socket
      |> assign(:analysis_result, nil)
      |> assign(:error_message, nil)
      |> assign(:content_text, "")
      |> clear_uploads()

    {:noreply, socket}
  end

  defp validate_form(socket) do
    errors = %{}

    # Validate text content (required)
    errors =
      cond do
        String.trim(socket.assigns.content_text) == "" ->
          Map.put(errors, :content, "Content is required")

        String.length(socket.assigns.content_text) > 10_000 ->
          Map.put(errors, :content, "Content must be 10,000 characters or less")

        true ->
          errors
      end

    # Validate image upload if present
    errors =
      case socket.assigns.uploads.image.entries do
        [] ->
          errors

        [entry | _] ->
          errors
          |> validate_image_size(entry)
          |> validate_image_type(entry)
      end

    assign(socket, :validation_errors, errors)
  end

  defp validate_image_size(errors, entry) do
    limits = Security.get_limits()

    if entry.client_size > limits.max_image_bytes do
      max_mb = Float.round(limits.max_image_bytes / 1_048_576, 1)
      Map.put(errors, :image, "Image must be #{max_mb}MB or smaller")
    else
      errors
    end
  end

  defp validate_image_type(errors, entry) do
    allowed_types = ~w(image/jpeg image/png image/webp)

    if entry.client_type not in allowed_types do
      Map.put(errors, :image, "Only PNG, JPEG, and WebP images are supported")
    else
      errors
    end
  end

  defp perform_mock_analysis(socket) do
    # Simulate analysis with mock data
    # In production, this would call the actual Analyzer

    # Simulate processing time with non-blocking delay
    receive do
    after
      500 -> :ok
    end

    # Generate mock results based on content length
    content_length = String.length(socket.assigns.content_text)

    mock_result = %{
      verdict: get_mock_verdict(content_length),
      explanation:
        "Analysis shows #{:rand.uniform(100)}% viral probability based on content structure and platform alignment.",
      recommendations: get_mock_recommendations(socket.assigns.selected_platform),
      confidence: 0.5 + :rand.uniform() * 0.4,
      viral_potential: 0.3 + :rand.uniform() * 0.5
    }

    socket
    |> assign(:analyzing?, false)
    |> assign(:analysis_result, mock_result)
    |> assign(:error_message, nil)
    |> clear_uploads()
  end

  defp get_mock_verdict(content_length) do
    cond do
      content_length < 50 -> "Content too brief - add more detail"
      content_length < 280 -> "Good length for quick engagement"
      content_length < 1000 -> "Consider breaking into thread"
      true -> "Consider summarizing key points"
    end
  end

  defp get_mock_recommendations(platform) do
    base = ["Add relevant hashtags", "Post during peak hours"]

    platform_specific =
      case platform do
        "linkedin" -> ["Use professional tone", "Include industry keywords"]
        "x" -> ["Keep it concise", "Use thread format for longer content"]
        "instagram" -> ["Focus on visual storytelling", "Use location tags"]
        "tiktok" -> ["Hook viewers in first 3 seconds", "Use trending sounds"]
        # threads canonicalized to facebook
        "facebook" -> ["Engage with replies", "Share personal insights"]
        # "threads" canonicalized to facebook - no longer a separate case
        _ -> []
      end

    Enum.take(base ++ platform_specific, 3)
  end

  defp clear_errors(socket) do
    socket
    |> assign(:error_message, nil)
    |> assign(:validation_errors, %{})
  end

  defp clear_uploads(socket) do
    case socket.assigns.uploads.image.entries do
      [] ->
        socket

      entries ->
        Enum.reduce(entries, socket, fn entry, acc ->
          cancel_upload(acc, :image, entry.ref)
        end)
    end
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
        <div class="card bg-base-200">
          <div class="card-body">
            <div class="flex justify-between items-start">
              <h2 class="card-title mb-4">Analysis Result</h2>
              <button phx-click="clear_result" class="btn btn-ghost btn-sm">
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M6 18L18 6M6 6l12 12"
                  >
                  </path>
                </svg>
              </button>
            </div>

            <div class="space-y-4">
              <!-- Verdict -->
              <div>
                <h3 class="font-semibold mb-2">Verdict</h3>
                <div class="alert alert-info">
                  <span>{@analysis_result.verdict}</span>
                </div>
              </div>
              
    <!-- Explanation -->
              <div>
                <h3 class="font-semibold mb-2">Analysis</h3>
                <p class="text-sm">{@analysis_result.explanation}</p>
              </div>
              
    <!-- Metrics -->
              <div class="stats stats-vertical lg:stats-horizontal shadow">
                <div class="stat">
                  <div class="stat-title">Confidence</div>
                  <div class="stat-value text-primary">
                    {Float.round(@analysis_result.confidence * 100, 0)}%
                  </div>
                </div>
                <div class="stat">
                  <div class="stat-title">Viral Potential</div>
                  <div class="stat-value text-secondary">
                    {Float.round(@analysis_result.viral_potential * 100, 0)}%
                  </div>
                </div>
              </div>
              
    <!-- Recommendations -->
              <%= if length(@analysis_result.recommendations) > 0 do %>
                <div>
                  <h3 class="font-semibold mb-2">Recommendations</h3>
                  <ul class="list-disc list-inside space-y-1">
                    <%= for rec <- @analysis_result.recommendations do %>
                      <li class="text-sm">{rec}</li>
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
          <div class="card bg-base-200">
            <div class="card-body">
              <h2 class="card-title mb-4">Analyze Content</h2>
              
    <!-- Content Text (Required) -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text">Content Text <span class="text-error">*</span></span>
                  <span class="label-text-alt">{String.length(@content_text)}/10,000</span>
                </label>
                <textarea
                  name="content"
                  class={"textarea textarea-bordered h-32 #{if @validation_errors[:content], do: "textarea-error"}"}
                  placeholder="Enter your content here..."
                  required
                  value={@content_text}
                />
                <%= if @validation_errors[:content] do %>
                  <label class="label">
                    <span class="label-text-alt text-error">{@validation_errors[:content]}</span>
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
                  <option value="linkedin" selected={@selected_platform == "linkedin"}>
                    LinkedIn
                  </option>
                  <option value="instagram" selected={@selected_platform == "instagram"}>
                    Instagram
                  </option>
                  <option value="tiktok" selected={@selected_platform == "tiktok"}>TikTok</option>
                  <option value="facebook" selected={@selected_platform == "facebook"}>
                    Facebook
                  </option>
                </select>
              </div>
              
    <!-- Image Upload (Optional) -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text">Image (Optional)</span>
                </label>

                <div
                  class={"border-2 border-dashed rounded-lg p-6 text-center #{if @validation_errors[:image], do: "border-error", else: "border-base-300"}"}
                  phx-drop-target={@uploads.image.ref}
                >
                  <%= for entry <- @uploads.image.entries do %>
                    <div class="mb-4">
                      <div class="flex items-center justify-between p-2 bg-base-100 rounded">
                        <span class="text-sm">{entry.client_name}</span>
                        <button
                          type="button"
                          phx-click="cancel-upload"
                          phx-value-ref={entry.ref}
                          class="btn btn-ghost btn-xs"
                        >
                          Remove
                        </button>
                      </div>
                      <%= for err <- upload_errors(@uploads.image, entry) do %>
                        <p class="text-error text-xs mt-1">{error_to_string(err)}</p>
                      <% end %>
                    </div>
                  <% end %>

                  <%= if length(@uploads.image.entries) == 0 do %>
                    <svg
                      class="mx-auto h-12 w-12 text-base-content opacity-50"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M15 13l-3-3m0 0l-3 3m3-3v12"
                      >
                      </path>
                    </svg>
                    <p class="mt-2">
                      <label class="btn btn-primary btn-sm">
                        Choose Image <.live_file_input upload={@uploads.image} class="hidden" />
                      </label>
                    </p>
                  <% end %>

                  <p class="text-xs opacity-70 mt-2">
                    PNG, JPEG, WebP • Max {Float.round(@image_limits.max_image_bytes / 1_048_576, 1)}MB •
                    Max {@image_limits.max_image_width}×{@image_limits.max_image_height}px
                  </p>
                </div>

                <%= if @validation_errors[:image] do %>
                  <label class="label">
                    <span class="label-text-alt text-error">{@validation_errors[:image]}</span>
                  </label>
                <% end %>
              </div>
              
    <!-- Error Message -->
              <%= if @error_message do %>
                <div class="alert alert-error">
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    class="stroke-current shrink-0 h-6 w-6"
                    fill="none"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  <span>{@error_message}</span>
                </div>
              <% end %>
              
    <!-- Submit Button -->
              <div class="card-actions justify-end">
                <button
                  type="submit"
                  class="btn btn-primary"
                  disabled={@analyzing? || @validation_errors != %{}}
                >
                  <%= if @analyzing? do %>
                    <span class="loading loading-spinner"></span> Analyzing...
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

  defp error_to_string(:too_large), do: "File exceeds maximum size"
  defp error_to_string(:not_accepted), do: "File type not supported"
  defp error_to_string(err), do: "Error: #{inspect(err)}"
end
