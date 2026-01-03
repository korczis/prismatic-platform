defmodule SparklineWeb.App.HomeLive do
  use SparklineWeb, :live_view
  alias Sparkline.Analysis.{Input, Analyzer, Analysis}
  alias Sparkline.Image.{Security, Ingestor}
  alias Sparkline.Vision.Analyzer, as: VisionAnalyzer
  alias Phoenix.LiveView.UploadEntry

  @impl true
  def mount(_params, _session, socket) do
    # Get image limits from Security module
    limits = Security.get_limits()

    # Don't block uploads based on initial transport detection
    # WebSocket connections establish AFTER mount, so we must be optimistic
    # Only show warnings if uploads actually fail at runtime
    websocket_available? = true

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
      |> assign(:analysis_pending?, false)
      |> assign(:upload_in_progress?, false)
      |> assign(:uploading_started_at, nil)
      |> assign(:websocket_available?, websocket_available?)
      |> assign(:upload_timeout_ref, nil)
      |> allow_upload(:image,
        accept: ~w(.jpg .jpeg .png .webp),
        max_entries: 1,
        max_file_size: limits.max_image_bytes,
        auto_upload: true,
        chunk_size: 6_291_456,
        progress: &handle_progress/3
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
      # Check if there are any upload entries
      has_image = length(socket.assigns.uploads.image.entries) > 0
      upload_in_progress = upload_in_progress?(socket)

      cond do
        # No image or image already uploaded - run immediately
        not has_image or not upload_in_progress ->
          socket = run_analysis(socket)
          {:noreply, socket}

        # Image upload in progress - wait with timeout
        # We're optimistic about WebSocket availability and let the timeout handle failures
        true ->
          # Cancel any existing timeout
          if socket.assigns.upload_timeout_ref do
            Process.cancel_timer(socket.assigns.upload_timeout_ref)
          end

          # Set up new timeout (10 seconds)
          timeout_ref = Process.send_after(self(), :upload_timeout, 10_000)

          socket =
            socket
            |> assign(:analysis_pending?, true)
            |> assign(:uploading_started_at, System.monotonic_time(:millisecond))
            |> assign(:upload_timeout_ref, timeout_ref)
            |> put_flash(:info, "Uploading image…")

          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("clear_result", _params, socket) do
    # Cancel any pending timeout
    if socket.assigns.upload_timeout_ref do
      Process.cancel_timer(socket.assigns.upload_timeout_ref)
    end

    socket =
      socket
      |> assign(:analysis_result, nil)
      |> assign(:error_message, nil)
      |> assign(:content_text, "")
      |> assign(:analysis_pending?, false)
      |> assign(:uploading_started_at, nil)
      |> assign(:upload_timeout_ref, nil)
      |> clear_uploads()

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

    # Validate image upload if present
    errors = case socket.assigns.uploads.image.entries do
      [] -> errors
      [entry | _] ->
        errors
        |> validate_image_size(entry)
        |> validate_image_type(entry)
    end

    assign(socket, :validation_errors, errors)
  end

  defp validate_image_size(errors, %UploadEntry{} = entry) do
    limits = Security.get_limits()

    if entry.client_size > limits.max_image_bytes do
      max_mb = Float.round(limits.max_image_bytes / 1_048_576, 1)
      Map.put(errors, :image, "Image must be #{max_mb}MB or smaller")
    else
      errors
    end
  end

  defp validate_image_type(errors, %UploadEntry{} = entry) do
    allowed_types = ~w(image/jpeg image/png image/webp)

    if entry.client_type not in allowed_types do
      Map.put(errors, :image, "Only PNG, JPEG, and WebP images are supported")
    else
      errors
    end
  end

  defp run_analysis(socket) do
    # Process uploaded image BEFORE spawning async process (must be in main LiveView process)
    case process_uploaded_image_sync(socket) do
      {:ok, image_data} ->
        socket =
          socket
          |> assign(:analyzing?, true)
          |> assign(:error_message, nil)

        # Run analysis in a spawned process to avoid blocking
        parent = self()
        content = socket.assigns.content_text
        platform = socket.assigns.selected_platform

        spawn(fn ->
          result = perform_analysis_async(content, platform, image_data)
          send(parent, {:analysis_result, result})
        end)

        socket

      {:error, reason} ->
        # Return error immediately if image processing fails
        assign(socket, :error_message, format_error(reason))
    end
  end

  defp process_uploaded_image_sync(socket) do
    case socket.assigns.uploads.image.entries do
      [] ->
        # No image uploaded
        {:ok, nil}

      entries ->
        # Only process entries that are done uploading
        done_entries = Enum.filter(entries, & &1.done?)

        if done_entries == [] do
          # No completed uploads yet - THIS SHOULD NOT HAPPEN if we're careful
          # But safety first: return nil rather than waiting
          {:ok, nil}
        else
          # CRITICAL: Only consume done entries to avoid hanging
          # Pass a filter function to consume_uploaded_entries
          try do
            result = consume_uploaded_entries(socket, :image, fn %{path: path}, entry ->
              # Double-check entry is done before processing
              if entry.done? do
                with {:ok, binary} <- File.read(path),
                     {:ok, image_info} <- get_image_info(binary),
                     :ok <- validate_image_dimensions(image_info) do
                  # Convert to base64 for processing
                  base64 = Base.encode64(binary)

                  # Process through vision if available
                  vision_results = case process_vision(base64) do
                    {:ok, results} -> {:ok, results}
                    {:error, _} -> :error
                  end

                  {:ok, %{base64: base64, vision_results: vision_results}}
                else
                  error -> error
                end
              else
                # Skip non-done entries
                {:ok, nil}
              end
            end)

            case result do
              [image_data | _] when not is_nil(image_data) -> {:ok, image_data}
              _ -> {:ok, nil}
            end
          catch
            _kind, reason ->
              {:error, reason}
          end
        end
    end
  end

  defp perform_analysis_async(content, platform, image_data) do
    try do
      # Build input params
      input_params = %{
        "content" => content,
        "platform" => platform
      }

      # Create Input from params
      input = Input.from_params(input_params)

      # Validate input
      with {:ok, validated_input} <- Input.validate(input),
           enriched_input <- enrich_input_with_image(validated_input, image_data),
           analysis <- build_analysis(enriched_input),
           {:ok, result} <- Analyzer.analyze_core(analysis) do
        {:ok, format_result(result)}
      else
        {:error, reason} ->
          {:error, format_error(reason)}
      end
    rescue
      e ->
        {:error, "Analysis failed: #{Exception.message(e)}"}
    end
  end

  defp enrich_input_with_image(input, nil), do: input

  defp enrich_input_with_image(input, %{base64: base64, vision_results: vision_results}) do
    enriched = %{input |
      image_base64: base64,
      input_type: :combined,
      has_image: true
    }

    # Add vision metadata if available
    metadata = case vision_results do
      {:ok, results} ->
        Map.merge(input.input_metadata, %{
          "vision_results" => results,
          "vision_status" => "success",
          "vision_analyzed" => true
        })

      :error ->
        Map.merge(input.input_metadata, %{
          "vision_status" => "skipped",
          "vision_analyzed" => false
        })
    end

    %{enriched | input_metadata: metadata}
  end

  @impl true
  def handle_info({:analysis_result, result}, socket) do
    socket = handle_analysis_result(socket, result)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:upload_timeout, socket) do
    # Only handle timeout if we're still waiting for upload
    updated_socket = if socket.assigns.analysis_pending? do
      # Cancel upload timeout ref
      socket
      |> assign(:analysis_pending?, false)
      |> assign(:uploading_started_at, nil)
      |> assign(:upload_timeout_ref, nil)
      |> clear_uploads()
      |> put_flash(:error, "Upload stalled. Please try again. If this persists, disable blockers or use another browser.")
    else
      socket
    end

    {:noreply, updated_socket}
  end

  # Handle upload progress events
  def handle_progress(:image, entry, socket) do
    require Logger
    Logger.debug("[UPLOAD PROGRESS] entry.done? = #{entry.done?}, progress = #{entry.progress}, client_size = #{entry.client_size}")

    # Update upload status
    socket = assign(socket, :upload_in_progress?, not entry.done?)

    # If upload just completed and analysis is pending, trigger it
    socket = if entry.done? and socket.assigns.analysis_pending? do
      # Cancel timeout since upload completed
      if socket.assigns.upload_timeout_ref do
        Process.cancel_timer(socket.assigns.upload_timeout_ref)
      end

      socket
      |> assign(:analysis_pending?, false)
      |> assign(:uploading_started_at, nil)
      |> assign(:upload_timeout_ref, nil)
      |> clear_flash()
      |> put_flash(:info, "Analyzing…")
      |> run_analysis()
    else
      socket
    end

    {:noreply, socket}
  end

  # Check if any uploads are in progress
  defp upload_in_progress?(socket) do
    case socket.assigns.uploads.image.entries do
      [] -> false
      entries -> Enum.any?(entries, fn entry -> not entry.done? end)
    end
  end

  defp get_image_info(binary) do
    # Use Image library or parse headers to get dimensions
    # For now, simplified validation
    case :binary.match(binary, [<<0xFF, 0xD8, 0xFF>>, <<0x89, 0x50, 0x4E, 0x47>>, <<"RIFF">>]) do
      {_, _} -> {:ok, %{width: 1024, height: 768}} # Placeholder - implement actual parsing
      :nomatch -> {:error, :invalid_format}
    end
  end

  defp validate_image_dimensions(%{width: width, height: height}) do
    Security.validate_dimensions(width, height)
  end

  defp process_vision(base64) do
    # Attempt vision analysis if configured
    try do
      data_uri = "data:image/png;base64,#{base64}"
      case Ingestor.ingest(data_uri) do
        {:ok, image_bytes} ->
          VisionAnalyzer.analyze(image_bytes, [platform: "x"])
        error ->
          error
      end
    rescue
      _ -> {:error, :vision_unavailable}
    end
  end

  defp build_analysis(input) do
    content = case {input.content, input.input_type} do
      {nil, :image} -> "[Image-only content]"
      {"", :image} -> "[Image-only content]"
      {c, _} -> c || ""
    end

    %Analysis{
      input_content: content,
      input_type: to_string(input.input_type),
      analysis_type: "core",
      input_metadata: Map.put(input.input_metadata, "has_image", input.has_image),
      workspace_id: nil
    }
  end

  defp handle_analysis_result(socket, {:ok, result}) do
    socket
    |> assign(:analyzing?, false)
    |> assign(:analysis_result, result)
    |> assign(:error_message, nil)
    |> clear_uploads()
  end

  defp handle_analysis_result(socket, {:error, message}) do
    socket
    |> assign(:analyzing?, false)
    |> assign(:analysis_result, nil)
    |> assign(:error_message, message)
  end

  defp format_result(analysis_result) do
    # Extract key information from analysis
    %{
      verdict: get_verdict(analysis_result),
      explanation: get_explanation(analysis_result),
      recommendations: get_recommendations(analysis_result),
      confidence: Map.get(analysis_result, :confidence_score, 0.5),
      viral_potential: get_in(analysis_result, [:distribution_simulation, :viral_probability]) || 0.3
    }
  end

  defp get_verdict(result) do
    # Get decision from epistemic metadata or derive from scores
    case get_in(result, [:epistemic_metadata, :epistemic_status]) do
      :high_confidence -> "Post with confidence"
      :moderate_confidence -> "Consider improvements"
      :low_confidence -> "Revise before posting"
      _ -> "Needs refinement"
    end
  end

  defp get_explanation(result) do
    reasons = []

    # Add viral probability
    viral_prob = get_in(result, [:distribution_simulation, :viral_probability]) || 0.3
    reasons = ["#{Float.round(viral_prob * 100, 0)}% viral probability" | reasons]

    # Add top signals
    case get_in(result, [:weak_signals]) do
      [signal | _] -> ["Key insight: #{Map.get(signal, :description, "")}" | reasons]
      _ -> reasons
    end

    Enum.join(reasons, ". ")
  end

  defp get_recommendations(result) do
    recs = []

    # Platform optimization
    recs = if platform = get_in(result, [:platform_gates, :primary_platform]) do
      ["Optimize for #{platform}" | recs]
    else
      recs
    end

    # Counterfactuals
    recs = case get_in(result, [:counterfactuals, :scenarios]) do
      [scenario | _] ->
        change = Map.get(scenario, :modification_type, "improvement")
        ["Consider: #{change}" | recs]
      _ -> recs
    end

    Enum.take(recs, 3)
  end

  defp format_error(reason) do
    case reason do
      :invalid_content -> "Content is required and must be non-empty"
      :content_too_long -> "Content exceeds maximum length of 10,000 characters"
      :image_too_large_dimensions -> "Image dimensions exceed 4096x4096 pixels"
      :image_too_large_pixels -> "Image exceeds 12 megapixels"
      :image_unsupported_mime -> "Only PNG, JPEG, and WebP images are supported"
      :gif_not_supported -> "GIF images are not supported"
      _ -> "Analysis failed. Please try again."
    end
  end

  defp clear_errors(socket) do
    socket
    |> assign(:error_message, nil)
    |> assign(:validation_errors, %{})
  end

  defp clear_uploads(socket) do
    case socket.assigns.uploads.image.entries do
      [] -> socket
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

              <!-- Image Upload (Optional) -->
              <div class="form-control">
                <label class="label">
                  <span class="label-text">Image (Optional)</span>
                </label>

                <div class={"upload-zone border-2 border-dashed rounded-lg p-6 text-center #{if @validation_errors[:image], do: "border-error"}"}
                     phx-drop-target={@uploads.image.ref}>

                  <%= for entry <- @uploads.image.entries do %>
                    <div class="mb-4">
                      <div class="flex items-center justify-between p-2 bg-base-100 rounded">
                        <span class="text-sm"><%= entry.client_name %></span>
                        <button type="button"
                                phx-click="cancel-upload"
                                phx-value-ref={entry.ref}
                                class="btn btn-ghost btn-xs">
                          Remove
                        </button>
                      </div>
                      <%= for err <- upload_errors(@uploads.image, entry) do %>
                        <p class="text-error text-xs mt-1"><%= error_to_string(err) %></p>
                      <% end %>
                    </div>
                  <% end %>

                  <%= if length(@uploads.image.entries) == 0 do %>
                    <svg class="mx-auto h-12 w-12 text-base-content opacity-50" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 16a4 4 0 01-.88-7.903A5 5 0 1115.9 6L16 6a5 5 0 011 9.9M15 13l-3-3m0 0l-3 3m3-3v12"></path>
                    </svg>
                    <p class="mt-2">
                      <label class="btn btn-primary btn-sm">
                        Choose Image
                        <.live_file_input upload={@uploads.image} class="hidden" />
                      </label>
                    </p>
                  <% end %>

                  <p class="text-xs opacity-70 mt-2">
                    PNG, JPEG, WebP • Max <%= Float.round(@image_limits.max_image_bytes / 1_048_576, 1) %>MB •
                    Max <%= @image_limits.max_image_width %>×<%= @image_limits.max_image_height %>px
                  </p>
                </div>

                <%= if @validation_errors[:image] do %>
                  <label class="label">
                    <span class="label-text-alt text-error"><%= @validation_errors[:image] %></span>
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

  defp error_to_string(:too_large), do: "File exceeds maximum size"
  defp error_to_string(:not_accepted), do: "File type not supported"
  defp error_to_string(err), do: "Error: #{inspect(err)}"
end