defmodule SparklineWeb.VisionUploadLive do
  @moduledoc """
  LiveView component for vision analysis with image upload.

  Features:
  - Drag-and-drop image upload
  - File validation (size, format)
  - Real-time analysis progress
  - Result display with progressive disclosure
  - Cost estimation and tracking
  """

  use SparklineWeb, :live_view

  # 10MB max
  @max_file_size 10_000_000
  @allowed_extensions ~w(.jpg .jpeg .png .gif .webp .bmp)

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:uploaded_files, [])
     # :idle, :uploading, :analyzing, :completed, :failed
     |> assign(:analysis_state, :idle)
     |> assign(:analysis_result, nil)
     |> assign(:estimated_cost, nil)
     |> assign(:actual_cost, nil)
     |> assign(:show_details, false)
     |> assign(:error_message, nil)
     |> allow_upload(:image,
       accept: @allowed_extensions,
       max_entries: 1,
       max_file_size: @max_file_size,
       auto_upload: true
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto p-6">
      <div class="bg-white rounded-lg shadow-lg">
        <div class="p-6 border-b border-gray-200">
          <h2 class="text-2xl font-bold text-gray-900">Vision Analysis</h2>
          <p class="mt-2 text-sm text-gray-600">
            Upload an image to analyze visual content with epistemic validation
          </p>
        </div>

        <div class="p-6">
          <form id="upload-form" phx-change="validate" phx-submit="save">
            <!-- Upload Zone -->
            <div
              phx-drop-target={@uploads.image.ref}
              class={[
                "relative border-2 border-dashed rounded-lg p-12 text-center",
                "hover:border-gray-400 transition-colors",
                @analysis_state == :idle && "border-gray-300",
                @analysis_state == :uploading && "border-blue-400 bg-blue-50",
                @analysis_state == :analyzing && "border-indigo-400 bg-indigo-50",
                @analysis_state == :completed && "border-green-400 bg-green-50",
                @analysis_state == :failed && "border-red-400 bg-red-50"
              ]}
            >
              <%= if @analysis_state == :idle do %>
                <svg
                  class="mx-auto h-12 w-12 text-gray-400"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M15 13l-3-3m0 0l-3 3m3-3v12"
                  />
                </svg>
                <p class="mt-2 text-sm text-gray-600">
                  Drop an image here or click to browse
                </p>
                <.live_file_input upload={@uploads.image} class="hidden" />
              <% end %>

              <%= if @analysis_state == :uploading do %>
                <div class="flex items-center justify-center">
                  <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600">
                  </div>
                  <span class="ml-3 text-blue-600">Uploading image...</span>
                </div>
              <% end %>

              <%= if @analysis_state == :analyzing do %>
                <div class="flex items-center justify-center">
                  <div class="animate-pulse">
                    <svg
                      class="h-8 w-8 text-indigo-600"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M2.458 12C3.732 7.943 7.523 5 12 5c4.478 0 8.268 2.943 9.542 7-1.274 4.057-5.064 7-9.542 7-4.477 0-8.268-2.943-9.542-7z"
                      />
                    </svg>
                  </div>
                  <span class="ml-3 text-indigo-600">Analyzing image...</span>
                </div>
                <%= if @estimated_cost do %>
                  <p class="mt-2 text-xs text-gray-500">
                    Estimated cost: ${Float.round(@estimated_cost, 3)}
                  </p>
                <% end %>
              <% end %>

              <%= if @analysis_state == :completed do %>
                <svg
                  class="mx-auto h-12 w-12 text-green-500"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <p class="mt-2 text-sm text-green-600">Analysis complete!</p>
              <% end %>

              <%= if @analysis_state == :failed do %>
                <svg
                  class="mx-auto h-12 w-12 text-red-500"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <p class="mt-2 text-sm text-red-600">
                  {@error_message || "Analysis failed"}
                </p>
                <button
                  type="button"
                  phx-click="reset"
                  class="mt-4 px-4 py-2 bg-red-100 text-red-700 rounded-md hover:bg-red-200 transition-colors"
                >
                  Try Again
                </button>
              <% end %>
            </div>

            <!-- Image Preview -->
            <%= for entry <- @uploads.image.entries do %>
              <div class="mt-4 relative">
                <.live_img_preview entry={entry} class="max-w-full h-auto rounded-lg shadow-md" />
                <button
                  type="button"
                  phx-click="cancel-upload"
                  phx-value-ref={entry.ref}
                  class="absolute top-2 right-2 bg-red-500 text-white rounded-full p-1 hover:bg-red-600"
                >
                  <svg class="h-5 w-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M6 18L18 6M6 6l12 12"
                    />
                  </svg>
                </button>
              </div>
            <% end %>

            <%= if @uploads.image.entries != [] do %>
              <button
                type="submit"
                class="mt-4 w-full px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 transition-colors"
              >
                Analyze Image
              </button>
            <% end %>
          </form>

          <!-- Results Display -->
          <%= if @analysis_result do %>
            <div class="mt-6 border-t pt-6">
              <div class="flex items-center justify-between mb-4">
                <h3 class="text-lg font-semibold text-gray-900">Analysis Results</h3>
                <button
                  phx-click="toggle-details"
                  class="text-sm text-blue-600 hover:text-blue-800"
                >
                  {if @show_details, do: "Hide Details", else: "Show Details"}
                </button>
              </div>

              <!-- Summary Results -->
              <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
                <div class="bg-gray-50 p-3 rounded-lg">
                  <p class="text-xs text-gray-600">Confidence</p>
                  <p class="text-lg font-semibold">
                    {Float.round((@analysis_result["confidence_score"] || 0) * 100, 1)}%
                  </p>
                </div>

                <div class="bg-gray-50 p-3 rounded-lg">
                  <p class="text-xs text-gray-600">Cost</p>
                  <p class="text-lg font-semibold">
                    ${Float.round(@actual_cost || 0, 3)}
                  </p>
                </div>

                <%= if @analysis_result["vision_analysis"] do %>
                  <div class="bg-gray-50 p-3 rounded-lg">
                    <p class="text-xs text-gray-600">Truth Laundering</p>
                    <p class="text-lg font-semibold">
                      <%= if get_in(@analysis_result, ["vision_analysis", "truth_laundering", "detected"]) do %>
                        <span class="text-red-600">Detected</span>
                      <% else %>
                        <span class="text-green-600">Clean</span>
                      <% end %>
                    </p>
                  </div>

                  <div class="bg-gray-50 p-3 rounded-lg">
                    <p class="text-xs text-gray-600">Warnings</p>
                    <p class="text-lg font-semibold">
                      {Enum.count(
                        get_in(@analysis_result, ["vision_analysis", "warnings"]) || []
                      )}
                    </p>
                  </div>
                <% end %>
              </div>

              <!-- Detailed Results (Progressive Disclosure) -->
              <%= if @show_details do %>
                <div class="mt-6 space-y-4">
                  <!-- Vision Analysis Details -->
                  <%= if @analysis_result["vision_analysis"] do %>
                    <div class="bg-blue-50 p-4 rounded-lg">
                      <h4 class="font-medium text-blue-900 mb-2">Vision Analysis</h4>

                      <%= if get_in(@analysis_result, ["vision_analysis", "perception", "visible_text"]) do %>
                        <div class="mb-2">
                          <span class="text-sm font-medium text-gray-700">Extracted Text:</span>
                          <p class="text-sm text-gray-600 mt-1">
                            {get_in(@analysis_result, [
                              "vision_analysis",
                              "perception",
                              "visible_text"
                            ])}
                          </p>
                        </div>
                      <% end %>

                      <%= if get_in(@analysis_result, ["vision_analysis", "warnings"]) do %>
                        <div class="mt-2">
                          <span class="text-sm font-medium text-gray-700">Warnings:</span>
                          <ul class="list-disc list-inside text-sm text-gray-600 mt-1">
                            <%= for warning <- get_in(@analysis_result, ["vision_analysis", "warnings"]) || [] do %>
                              <li>{warning}</li>
                            <% end %>
                          </ul>
                        </div>
                      <% end %>
                    </div>
                  <% end %>

                  <!-- Recommendations -->
                  <%= if @analysis_result["recommendations"] do %>
                    <div class="bg-green-50 p-4 rounded-lg">
                      <h4 class="font-medium text-green-900 mb-2">Recommendations</h4>
                      <p class="text-sm text-gray-600">
                        {Enum.join(@analysis_result["recommendations"] || [], ", ")}
                      </p>
                    </div>
                  <% end %>
                </div>
              <% end %>

              <!-- Action Buttons -->
              <div class="mt-6 flex space-x-3">
                <button
                  phx-click="analyze-another"
                  class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 transition-colors"
                >
                  Analyze Another Image
                </button>

                <button
                  phx-click="download-report"
                  class="px-4 py-2 bg-gray-200 text-gray-700 rounded-md hover:bg-gray-300 transition-colors"
                >
                  Download Report
                </button>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :image, ref)}
  end

  @impl true
  def handle_event("toggle-details", _params, socket) do
    {:noreply, assign(socket, :show_details, !socket.assigns.show_details)}
  end

  @impl true
  def handle_event("analyze-another", _params, socket) do
    {:noreply,
     socket
     |> assign(:uploaded_files, [])
     |> assign(:analysis_state, :idle)
     |> assign(:analysis_result, nil)
     |> assign(:estimated_cost, nil)
     |> assign(:actual_cost, nil)
     |> assign(:error_message, nil)}
  end

  @impl true
  def handle_event("download-report", _params, socket) do
    {:noreply, put_flash(socket, :info, "Report download coming soon!")}
  end

  @impl true
  def handle_event("reset", _params, socket) do
    {:noreply,
     socket
     |> assign(:analysis_state, :idle)
     |> assign(:error_message, nil)}
  end

  @impl true
  def handle_event("save", _params, socket) do
    # Handle file upload and trigger analysis
    uploaded_files =
      consume_uploaded_entries(socket, :image, fn %{path: path}, _entry ->
        # Upload to cloud storage and get URL
        # For now, we'll simulate with a local file
        {:ok, path}
      end)

    case uploaded_files do
      [file_path | _] ->
        # Start analysis
        socket =
          socket
          |> assign(:analysis_state, :analyzing)
          # Estimated cost
          |> assign(:estimated_cost, 0.25)

        # Simulate API call to analysis endpoint
        # In production, this would call the actual API
        send(self(), {:analyze_image, file_path})

        {:noreply, socket}

      [] ->
        {:noreply, put_flash(socket, :error, "No file uploaded")}
    end
  end

  @impl true
  def handle_info({:analyze_image, _file_path}, socket) do
    # Simulate analysis completion
    # In production, this would handle the actual API response

    # Mock result for demonstration
    result = %{
      "confidence_score" => 0.75,
      "vision_analysis" => %{
        "confidence" => 0.72,
        "cost" => 0.23,
        "warnings" => ["Low perception confidence"],
        "perception" => %{
          "visible_text" => "Sample extracted text from image",
          "visual_elements" => %{"charts" => true, "logos" => false}
        },
        "truth_laundering" => %{
          "detected" => false
        }
      },
      "recommendations" => [
        "Verify claims independently",
        "Cross-reference visual data"
      ]
    }

    {:noreply,
     socket
     |> assign(:analysis_state, :completed)
     |> assign(:analysis_result, result)
     |> assign(:actual_cost, 0.23)}
  end
end
