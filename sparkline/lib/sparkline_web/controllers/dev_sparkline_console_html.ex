defmodule SparklineWeb.DevSparklineConsoleHTML do
  @moduledoc """
  HTML view module for DevSparklineConsole controller.
  """
  use SparklineWeb, :html

  alias SparklineWeb.Presenters.AnalysisResultPresenter

  def index(assigns) do
    ~H"""
    <div class="min-h-screen bg-white text-slate-900 p-6">
      <div class="max-w-7xl mx-auto">
        <!-- Header -->
        <div class="bg-red-600 text-white p-4 rounded-t-lg">
          <h1 class="text-2xl font-bold">Sparkline Test Console (DEV ONLY)</h1>
          <p class="text-sm mt-1">
            Environment: {Mix.env()} | Console Enabled: {System.get_env("DEV_CONSOLE_ENABLED") ||
              "false"}
          </p>
        </div>
        
    <!-- Main container with border -->
        <div class="bg-white border-x border-b rounded-b-lg p-6">
          <!-- Current User Info -->
          <%= if @current_user do %>
            <div class="bg-green-100 border border-green-400 rounded p-4 mb-6">
              <div class="flex justify-between items-center">
                <div>
                  <strong>Current User:</strong> {@current_user.email} (ID: {@current_user.id})<br />
                  <%= if @current_user.workspace do %>
                    <strong>Workspace:</strong> {@current_user.workspace.name} (ID: {@current_user.workspace.id})
                  <% end %>
                </div>
                <form action="/dev/sparkline_console/logout" method="post">
                  <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
                  <button
                    type="submit"
                    class="bg-red-500 text-white px-4 py-2 rounded hover:bg-red-600"
                  >
                    Logout
                  </button>
                </form>
              </div>
            </div>
          <% end %>
          
    <!-- Section 1: Register -->
          <div class="mb-8">
            <h2 class="text-xl font-bold mb-4 text-slate-900">1. Register New User</h2>
            <div class="bg-gray-50 p-4 rounded">
              <form action="/dev/sparkline_console/register" method="post" class="space-y-4">
                <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">Email</label>
                    <input
                      type="email"
                      name="email"
                      required
                      class="w-full px-3 py-2 border rounded text-slate-900 placeholder-slate-400 focus:ring-2 focus:ring-blue-500"
                      placeholder="test@example.com"
                    />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">Password</label>
                    <input
                      type="password"
                      name="password"
                      required
                      class="w-full px-3 py-2 border rounded text-slate-900 placeholder-slate-400 focus:ring-2 focus:ring-blue-500"
                      placeholder="password123"
                    />
                  </div>
                </div>
                <button
                  type="submit"
                  class="bg-blue-500 text-white px-6 py-2 rounded hover:bg-blue-600"
                >
                  Register (Auto-confirms in DEV)
                </button>
              </form>
            </div>
          </div>
          
    <!-- Section 2: Login -->
          <div class="mb-8">
            <h2 class="text-xl font-bold mb-4 text-slate-900">2. Login Existing User</h2>
            <div class="bg-gray-50 p-4 rounded">
              <form action="/dev/sparkline_console/login" method="post" class="space-y-4">
                <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
                <div class="grid grid-cols-2 gap-4">
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">Email</label>
                    <input
                      type="email"
                      name="email"
                      required
                      class="w-full px-3 py-2 border rounded text-slate-900 placeholder-slate-400 focus:ring-2 focus:ring-blue-500"
                      placeholder="test@example.com"
                    />
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">Password</label>
                    <input
                      type="password"
                      name="password"
                      required
                      class="w-full px-3 py-2 border rounded text-slate-900 placeholder-slate-400 focus:ring-2 focus:ring-blue-500"
                      placeholder="Enter your password"
                    />
                  </div>
                </div>
                <button
                  type="submit"
                  class="bg-green-500 text-white px-6 py-2 rounded hover:bg-green-600"
                >
                  Login
                </button>
              </form>
            </div>
          </div>
          
    <!-- Section 3: Grant Credits -->
          <div class="mb-8">
            <h2 class="text-xl font-bold mb-4 text-slate-900">
              3. Grant Credits
              <%= if @current_user do %>
                <span class="text-green-600 ml-2">(Balance: {@credit_balance} credits)</span>
              <% else %>
                <span class="text-gray-500 ml-2">(Login Required)</span>
              <% end %>
            </h2>
            <div class="bg-gray-50 p-4 rounded">
              <%= if @current_user do %>
                <form action="/dev/sparkline_console/grant_100" method="post" class="space-y-4">
                  <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">
                      Amount (Fixed)
                    </label>
                    <input
                      type="text"
                      value="100 credits"
                      readonly
                      class="w-full px-3 py-2 border rounded text-slate-900 bg-gray-100"
                    />
                  </div>
                  <button
                    type="submit"
                    class="bg-green-500 text-white px-6 py-2 rounded hover:bg-green-600"
                  >
                    Grant 100 Credits
                  </button>
                </form>
                
    <!-- Transactions list -->
                <%= if @transactions != [] do %>
                  <div class="mt-4">
                    <h3 class="font-semibold mb-2">Recent Transactions</h3>
                    <div class="space-y-1 max-h-32 overflow-y-auto">
                      <%= for txn <- @transactions do %>
                        <div class="flex justify-between text-sm">
                          <span>
                            <span class={
                              if txn.amount > 0, do: "text-green-600", else: "text-red-600"
                            }>
                              {if txn.amount > 0, do: "+", else: ""}{txn.amount}
                            </span>
                            - {txn.description}
                          </span>
                          <span class="text-gray-500">
                            {format_datetime(txn.inserted_at)}
                          </span>
                        </div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              <% else %>
                <p class="text-gray-500">Please login to grant credits.</p>
              <% end %>
            </div>
          </div>
          
    <!-- Section 4: Analyze -->
          <div class="mb-8">
            <h2 class="text-xl font-bold mb-4 text-slate-900">
              4. Analyze Content
              <%= if @current_user do %>
                <span class="text-blue-600 ml-2">(Ready)</span>
              <% else %>
                <span class="text-gray-500 ml-2">(Login Required)</span>
              <% end %>
            </h2>
            <div class="bg-gray-50 p-4 rounded">
              <%= if @current_user do %>
                <form
                  action="/dev/sparkline_console/analyze"
                  method="post"
                  class="space-y-4"
                  enctype="multipart/form-data"
                >
                  <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">Platform</label>
                    <select
                      name="platform"
                      required
                      class="w-full px-3 py-2 border rounded text-slate-900 focus:ring-2 focus:ring-blue-500"
                    >
                      <option value="linkedin">LinkedIn</option>
                      <option value="x">X (Twitter)</option>
                      <option value="instagram">Instagram</option>
                      <option value="tiktok">TikTok</option>
                      <option value="facebook">Facebook</option>
                    </select>
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">
                      Image to Analyze (Optional)
                    </label>
                    <input
                      type="file"
                      name="image"
                      accept="image/png,image/jpeg,image/webp"
                      class="w-full px-3 py-2 border rounded text-slate-900 focus:ring-2 focus:ring-blue-500 file:mr-4 file:py-1 file:px-4 file:rounded file:border-0 file:text-sm file:font-medium file:bg-blue-50 file:text-blue-700 hover:file:bg-blue-100"
                    />
                    <p class="mt-1 text-xs text-gray-500">
                      Supported formats: PNG, JPEG, WebP (max 10MB, max 4096px)
                    </p>
                  </div>
                  <div>
                    <label class="block text-sm font-medium text-slate-700 mb-1">
                      Text to Analyze
                    </label>
                    <textarea
                      name="content"
                      rows="4"
                      required
                      class="w-full px-3 py-2 border rounded text-slate-900 placeholder-slate-400 focus:ring-2 focus:ring-blue-500"
                      placeholder="Enter text for analysis..."
                    >The quick brown fox jumps over the lazy dog.</textarea>
                  </div>
                  <button
                    type="submit"
                    class="bg-blue-500 text-white px-6 py-2 rounded hover:bg-blue-600"
                  >
                    Analyze (Uses Credits)
                  </button>
                </form>
              <% else %>
                <p class="text-gray-500">Please login to analyze content.</p>
              <% end %>
            </div>
          </div>
          
    <!-- Analysis Result -->
          <%= if @analysis_result do %>
            <% normalized =
              AnalysisResultPresenter.normalize_analysis_result(@analysis_result.response) %>
            <div class="bg-blue-50 border border-blue-200 rounded p-6">
              <h3 class="text-lg font-bold mb-4">
                Analysis Results
              </h3>
              
    <!-- Credit Usage -->
              <div class="bg-white rounded p-4 mb-4">
                <div class="grid grid-cols-3 gap-4 text-center">
                  <div>
                    <div class="text-sm text-gray-600">Credits Before</div>
                    <div class="text-xl font-bold">{@analysis_result.credits_before}</div>
                  </div>
                  <div>
                    <div class="text-sm text-gray-600">Credits Used</div>
                    <div class="text-xl font-bold text-red-600">
                      {AnalysisResultPresenter.format_credits_used(@analysis_result.credits_used)}
                    </div>
                  </div>
                  <div>
                    <div class="text-sm text-gray-600">Credits After</div>
                    <div class="text-xl font-bold">{@analysis_result.credits_after}</div>
                  </div>
                </div>
              </div>
              
    <!-- Analysis Details -->
              <%= if @analysis_result.response["analysis"] do %>
                <div class="grid grid-cols-2 gap-4 mb-4">
                  <div>
                    <strong>Epistemic Confidence:</strong> {AnalysisResultPresenter.format_score_safe(
                      normalized.epistemic_confidence || normalized.summary_confidence
                    )}
                    <span class="text-sm text-gray-600 ml-1">(content reliability)</span>
                  </div>
                  <div>
                    <strong>Performance Score:</strong> {AnalysisResultPresenter.format_score_safe(
                      normalized.performance_score || normalized.score
                    )}
                    <span class="text-sm text-gray-600 ml-1">(predicted engagement)</span>
                  </div>
                  <div>
                    <strong>Decision:</strong>
                    <span class={decision_class(normalized.decision || "pending")}>
                      {normalized.decision || "pending"}
                    </span>
                  </div>
                  <div>
                    <strong>Epistemic Status:</strong> {normalized.epistemic_status || "evaluating"}
                  </div>
                </div>
              <% end %>
              
    <!-- Vision Analysis Results (if image was uploaded) -->
              <%= if @analysis_result.response["vision_analysis"] do %>
                <div class="mb-4 p-4 bg-purple-50 rounded">
                  <h4 class="font-semibold mb-2 text-purple-900">
                    Vision Analysis
                    <%= if @analysis_result.response["vision_analysis"]["status"] == "rejected" do %>
                      <span class="text-sm font-normal text-red-600 ml-2">
                        (Rejected - Safety Limits)
                      </span>
                    <% end %>
                  </h4>

                  <%= if @analysis_result.response["vision_analysis"]["status"] == "rejected" do %>
                    <div class="mb-2 p-3 bg-red-50 border border-red-200 rounded">
                      <strong class="text-red-700">Vision Rejected:</strong>
                      <div class="text-sm text-red-600 mt-1">
                        {@analysis_result.response["vision_analysis"]["error_message"]}
                      </div>
                      <%= if @analysis_result.response["vision_analysis"]["recommendations"] do %>
                        <div class="mt-2 text-sm text-gray-700">
                          <strong>Recommendations:</strong>
                          <ul class="list-disc list-inside">
                            <%= for rec <- (@analysis_result.response["vision_analysis"]["recommendations"]["for_users"] || []) do %>
                              <li>{rec}</li>
                            <% end %>
                          </ul>
                        </div>
                      <% end %>
                    </div>
                  <% else %>
                    <!-- Scene Description -->
                    <%= if normalized.scene_description do %>
                      <div class="mb-2">
                        <strong>Scene Description:</strong>
                        {normalized.scene_description}
                      </div>
                    <% end %>
                    
    <!-- Truth Laundering Risk -->
                    <%= if normalized.truth_laundering_risk do %>
                      <div class="mb-2">
                        <strong>Truth Laundering Risk:</strong>
                        <span class={
                          truth_laundering_class(
                            AnalysisResultPresenter.format_truth_laundering_risk(
                              normalized.truth_laundering_risk
                            )
                          )
                        }>
                          {AnalysisResultPresenter.format_truth_laundering_risk(
                            normalized.truth_laundering_risk
                          )}
                        </span>
                        <%= if normalized.truth_laundering_message do %>
                          <div class="text-sm text-orange-600 mt-1">
                            {normalized.truth_laundering_message}
                          </div>
                        <% end %>
                      </div>
                    <% end %>
                    
    <!-- Vision Confidence -->
                    <%= if normalized.vision_confidence_base || normalized.vision_confidence_final do %>
                      <div class="mb-2">
                        <strong>Vision Confidence:</strong>
                        Base: {AnalysisResultPresenter.format_score_safe(
                          normalized.vision_confidence_base
                        )} →
                        Final: {AnalysisResultPresenter.format_score_safe(
                          normalized.vision_confidence_final
                        )}
                      </div>
                    <% end %>
                    
    <!-- Warnings -->
                    <%= if length(normalized.warnings) > 0 do %>
                      <div class="mt-2">
                        <strong>Warnings:</strong>
                        <ul class="list-disc list-inside text-sm">
                          <%= for warning <- Enum.take(normalized.warnings, 3) do %>
                            <li class="text-orange-600">
                              {warning}
                            </li>
                          <% end %>
                        </ul>
                      </div>
                    <% end %>
                  <% end %>
                </div>
              <% end %>
              
    <!-- Platform Intelligence -->
              <%= if @analysis_result.response["platform_intelligence"] do %>
                <div class="mb-4">
                  <strong>Platform:</strong> {@analysis_result.response["platform_intelligence"][
                    "platform"
                  ]}<br />
                  <strong>Optimal Platform:</strong> {@analysis_result.response[
                    "platform_intelligence"
                  ]["optimal_platform"]}
                </div>
              <% end %>
              
    <!-- Platform Decision Gates -->
              <%= if @analysis_result.response["platform_intelligence"]["decision_gates"] || @analysis_result.response["platform_intelligence"]["decision_gates_summary"] do %>
                <% # Check if decision gates are actually available (not just empty placeholders) %>
                <% gates_available =
                  (is_map(
                     @analysis_result.response["platform_intelligence"]["decision_gates_summary"]
                   ) &&
                     @analysis_result.response["platform_intelligence"]["decision_gates_summary"][
                       "best_platform"
                     ] != nil) ||
                    (is_map(@analysis_result.response["platform_intelligence"]["decision_gates"]) &&
                       map_size(@analysis_result.response["platform_intelligence"]["decision_gates"]) >
                         0) %>

                <div class="mb-4 p-4 bg-gradient-to-br from-indigo-50 to-purple-50 rounded-lg border border-indigo-200">
                  <h4 class="font-bold text-lg mb-3 text-indigo-900 flex items-center">
                    <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"
                      >
                      </path>
                    </svg>
                    Platform Decision Gates
                  </h4>

                  <%= if gates_available do %>
                    <!-- Gates Summary -->
                    <%= if @analysis_result.response["platform_intelligence"]["decision_gates_summary"] do %>
                      <% summary =
                        @analysis_result.response["platform_intelligence"]["decision_gates_summary"] %>
                      <div class="bg-white p-3 rounded mb-3 shadow-sm">
                        <div class="grid grid-cols-2 lg:grid-cols-4 gap-3 text-sm">
                          <!-- Best Platform -->
                          <div class="flex flex-col">
                            <span class="text-gray-600 text-xs uppercase tracking-wider mb-1">
                              Best Platform
                            </span>
                            <div class="flex items-center">
                              <span class="font-bold text-lg text-indigo-700">
                                {format_platform_name(summary["best_platform"])}
                              </span>
                              <%= if summary["best_platform_probability"] do %>
                                <span class="ml-2 text-green-600 font-semibold">
                                  {format_percentage_safe(summary["best_platform_probability"])}
                                </span>
                              <% end %>
                            </div>
                          </div>
                          
    <!-- Average Probability -->
                          <div class="flex flex-col">
                            <span class="text-gray-600 text-xs uppercase tracking-wider mb-1">
                              Avg Gate Pass
                            </span>
                            <span class={"font-bold text-lg #{gate_probability_class(summary["average_gate_probability"])}"}>
                              {format_percentage_safe(summary["average_gate_probability"])}
                            </span>
                          </div>
                          
    <!-- Viral Potential -->
                          <div class="flex flex-col">
                            <span class="text-gray-600 text-xs uppercase tracking-wider mb-1">
                              Viral Potential
                            </span>
                            <%= if summary["viral_potential_detected"] == true do %>
                              <span class="flex items-center">
                                <svg
                                  class="w-5 h-5 text-green-500 mr-1"
                                  fill="currentColor"
                                  viewBox="0 0 20 20"
                                >
                                  <path
                                    fill-rule="evenodd"
                                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                                    clip-rule="evenodd"
                                  >
                                  </path>
                                </svg>
                                <span class="font-semibold text-green-600">Detected</span>
                              </span>
                            <% else %>
                              <span class="flex items-center">
                                <svg
                                  class="w-5 h-5 text-gray-400 mr-1"
                                  fill="currentColor"
                                  viewBox="0 0 20 20"
                                >
                                  <path
                                    fill-rule="evenodd"
                                    d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                                    clip-rule="evenodd"
                                  >
                                  </path>
                                </svg>
                                <span class="font-semibold text-gray-500">Not Detected</span>
                              </span>
                            <% end %>
                          </div>
                          
    <!-- Recommended Platforms -->
                          <div class="flex flex-col">
                            <span class="text-gray-600 text-xs uppercase tracking-wider mb-1">
                              Recommended
                            </span>
                            <div class="flex flex-wrap gap-1">
                              <%= for platform <- (summary["recommended_platforms"] || []) do %>
                                <span class="px-2 py-1 bg-indigo-100 text-indigo-700 rounded text-xs font-medium">
                                  {format_platform_name(platform)}
                                </span>
                              <% end %>
                              <%= if (summary["recommended_platforms"] || []) == [] do %>
                                <span class="text-gray-500 text-sm">—</span>
                              <% end %>
                            </div>
                          </div>
                        </div>
                      </div>
                    <% end %>
                    
    <!-- Detailed Per-Platform Gates -->
                    <%= if @analysis_result.response["platform_intelligence"]["decision_gates"] do %>
                      <details class="group">
                        <summary class="cursor-pointer text-indigo-700 hover:text-indigo-900 font-medium flex items-center">
                          <svg
                            class="w-4 h-4 mr-1 transform group-open:rotate-90 transition-transform"
                            fill="currentColor"
                            viewBox="0 0 20 20"
                          >
                            <path
                              fill-rule="evenodd"
                              d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                              clip-rule="evenodd"
                            >
                            </path>
                          </svg>
                          View Detailed Gate Analysis
                        </summary>

                        <div class="mt-3 bg-white rounded-lg overflow-hidden shadow-sm">
                          <table class="min-w-full divide-y divide-gray-200">
                            <thead class="bg-gray-50">
                              <tr>
                                <th class="px-3 py-2 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Platform
                                </th>
                                <th class="px-3 py-2 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Gate Type
                                </th>
                                <th class="px-3 py-2 text-center text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Threshold
                                </th>
                                <th class="px-3 py-2 text-center text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Measured
                                </th>
                                <th class="px-3 py-2 text-center text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Status
                                </th>
                                <th class="px-3 py-2 text-center text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Probability
                                </th>
                                <th class="px-3 py-2 text-center text-xs font-medium text-gray-500 uppercase tracking-wider">
                                  Reach ×
                                </th>
                              </tr>
                            </thead>
                            <tbody class="bg-white divide-y divide-gray-200">
                              <%= for {platform, gate_data} <- @analysis_result.response["platform_intelligence"]["decision_gates"] do %>
                                <% # Adapt field names for different platforms %>
                                <% {threshold_val, measured_val, passes_gate} =
                                  extract_gate_values(gate_data) %>
                                <tr class="hover:bg-gray-50">
                                  <td class="px-3 py-2 text-sm font-medium text-gray-900">
                                    {format_platform_name(platform)}
                                  </td>
                                  <td class="px-3 py-2 text-sm text-gray-700">
                                    {format_gate_type(gate_data["gate_type"])}
                                  </td>
                                  <td class="px-3 py-2 text-sm text-center text-gray-600">
                                    {format_gate_value_safe(threshold_val)}
                                  </td>
                                  <td class={"px-3 py-2 text-sm text-center font-mono #{measured_value_class(passes_gate)}"}>
                                    {format_gate_value_safe(measured_val)}
                                  </td>
                                  <td class="px-3 py-2 text-center">
                                    <%= if passes_gate == true do %>
                                      <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800">
                                        <svg
                                          class="w-3 h-3 mr-1"
                                          fill="currentColor"
                                          viewBox="0 0 20 20"
                                        >
                                          <path
                                            fill-rule="evenodd"
                                            d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                                            clip-rule="evenodd"
                                          >
                                          </path>
                                        </svg>
                                        Pass
                                      </span>
                                    <% else %>
                                      <%= if passes_gate == false do %>
                                        <span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800">
                                          <svg
                                            class="w-3 h-3 mr-1"
                                            fill="currentColor"
                                            viewBox="0 0 20 20"
                                          >
                                            <path
                                              fill-rule="evenodd"
                                              d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                                              clip-rule="evenodd"
                                            >
                                            </path>
                                          </svg>
                                          Fail
                                        </span>
                                      <% else %>
                                        <span class="text-gray-400">—</span>
                                      <% end %>
                                    <% end %>
                                  </td>
                                  <td class="px-3 py-2 text-sm text-center">
                                    <span class={"font-semibold #{gate_probability_class(gate_data["gate_pass_probability"])}"}>
                                      {format_percentage_safe(gate_data["gate_pass_probability"])}
                                    </span>
                                  </td>
                                  <td class="px-3 py-2 text-sm text-center">
                                    <%= if gate_data["expected_reach_multiplier"] && gate_data["expected_reach_multiplier"] != nil do %>
                                      <span class={"font-bold #{reach_multiplier_class(gate_data["expected_reach_multiplier"])}"}>
                                        {format_multiplier_safe(
                                          gate_data["expected_reach_multiplier"]
                                        )}
                                      </span>
                                    <% else %>
                                      <span class="text-gray-400">—</span>
                                    <% end %>
                                  </td>
                                </tr>
                                <%= if gate_data["viral_amplification_likely"] do %>
                                  <tr>
                                    <td colspan="7" class="px-3 py-2 bg-yellow-50">
                                      <div class="flex items-center text-xs text-yellow-800">
                                        <svg
                                          class="w-4 h-4 mr-1 text-yellow-600"
                                          fill="currentColor"
                                          viewBox="0 0 20 20"
                                        >
                                          <path d="M11.3 1.046A1 1 0 0112 2v5h4a1 1 0 01.82 1.573l-7 10A1 1 0 018 18v-5H4a1 1 0 01-.82-1.573l7-10a1 1 0 011.12-.38z">
                                          </path>
                                        </svg>
                                        <strong class="mr-1">Viral Amplification Likely:</strong>
                                        {gate_data["notes"] ||
                                          "Platform algorithm favors this content type"}
                                      </div>
                                    </td>
                                  </tr>
                                <% end %>
                              <% end %>
                            </tbody>
                          </table>
                        </div>
                      </details>
                    <% end %>
                  <% else %>
                    <!-- Decision gates not available message -->
                    <div class="bg-gray-50 rounded-lg p-4 border border-gray-200">
                      <div class="flex items-center text-gray-600">
                        <svg
                          class="w-5 h-5 mr-2 text-gray-400"
                          fill="none"
                          stroke="currentColor"
                          viewBox="0 0 24 24"
                        >
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                          >
                          </path>
                        </svg>
                        <span class="text-sm">
                          Decision gates not available for this analysis (legacy platform scoring used).
                        </span>
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>
              
    <!-- Raw JSON -->
              <details class="mt-4">
                <summary class="cursor-pointer text-blue-600 hover:text-blue-800">
                  View Raw JSON Response
                </summary>
                <pre class="bg-white p-4 rounded mt-2 overflow-x-auto text-xs"><%= Jason.encode!(@analysis_result.response, pretty: true) %></pre>
              </details>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions
  defp format_datetime(nil), do: "N/A"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%m-%d %H:%M")
  end

  defp decision_class("strong_post"), do: "text-green-600 font-semibold"
  defp decision_class("weak_post"), do: "text-yellow-600 font-semibold"
  defp decision_class("do_not_post"), do: "text-red-600 font-semibold"
  defp decision_class("pending"), do: "text-gray-500 italic"
  defp decision_class(_), do: "text-gray-600"

  defp truth_laundering_class("critical"), do: "text-red-600 font-bold"
  defp truth_laundering_class("high"), do: "text-orange-600 font-semibold"
  defp truth_laundering_class("medium"), do: "text-yellow-600 font-semibold"
  defp truth_laundering_class("low"), do: "text-blue-600"
  defp truth_laundering_class(_), do: "text-gray-600"

  # Safer percentage formatting that always returns a clean string
  defp format_percentage_safe(nil), do: "—"

  defp format_percentage_safe(value) when is_float(value) and value >= 0 and value <= 1,
    do: "#{round(value * 100)}%"

  defp format_percentage_safe(value) when is_integer(value) and value >= 0 and value <= 100,
    do: "#{value}%"

  defp format_percentage_safe(_), do: "—"

  defp gate_probability_class(nil), do: "text-gray-500"

  defp gate_probability_class(probability) when is_float(probability) do
    cond do
      probability >= 0.8 -> "text-green-600"
      probability >= 0.6 -> "text-yellow-600"
      probability >= 0.4 -> "text-orange-600"
      true -> "text-red-600"
    end
  end

  defp gate_probability_class(_), do: "text-gray-600"

  defp format_gate_type(nil), do: "Unknown"
  defp format_gate_type("retweet_velocity"), do: "Retweet Velocity"
  defp format_gate_type("engagement_ratio"), do: "Engagement Ratio"
  defp format_gate_type("save_ratio"), do: "Save Ratio"
  defp format_gate_type("share_velocity"), do: "Share Velocity"
  defp format_gate_type("comment_ratio"), do: "Comment Ratio"
  defp format_gate_type("view_duration"), do: "View Duration"

  defp format_gate_type(type) when is_binary(type) do
    type
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_gate_type(_), do: "Unknown"

  # Safer gate value formatting with better fallbacks
  defp format_gate_value_safe(nil), do: "—"

  defp format_gate_value_safe(value) when is_number(value) do
    cond do
      value < 0.001 -> "< 0.001"
      value < 0.1 -> :erlang.float_to_binary(value * 1.0, [{:decimals, 4}, :compact])
      value < 1 -> :erlang.float_to_binary(value * 1.0, [{:decimals, 3}, :compact])
      value < 100 -> :erlang.float_to_binary(value * 1.0, [{:decimals, 1}, :compact])
      true -> "#{round(value)}"
    end
  end

  defp format_gate_value_safe(value) when is_binary(value), do: value
  defp format_gate_value_safe(_), do: "—"

  defp measured_value_class(true), do: "text-green-700 font-semibold"
  defp measured_value_class(false), do: "text-red-700"
  defp measured_value_class(_), do: "text-gray-700"

  # Safer multiplier formatting
  defp format_multiplier_safe(nil), do: "—"

  defp format_multiplier_safe(value) when is_number(value) and value > 0 do
    cond do
      value >= 100 -> "#{round(value)}×"
      value >= 10 -> "#{Float.round(value * 1.0, 1)}×"
      value >= 1 -> "#{Float.round(value * 1.0, 1)}×"
      true -> "#{Float.round(value * 1.0, 2)}×"
    end
  end

  defp format_multiplier_safe(_), do: "—"

  defp reach_multiplier_class(nil), do: "text-gray-500"

  defp reach_multiplier_class(multiplier) when is_number(multiplier) do
    cond do
      multiplier >= 10 -> "text-purple-700"
      multiplier >= 5 -> "text-indigo-700"
      multiplier >= 2 -> "text-blue-600"
      multiplier >= 1 -> "text-green-600"
      true -> "text-gray-600"
    end
  end

  defp reach_multiplier_class(_), do: "text-gray-600"

  # Format platform names nicely
  defp format_platform_name(nil), do: "—"
  defp format_platform_name("x"), do: "X"
  defp format_platform_name("linkedin"), do: "LinkedIn"
  defp format_platform_name("instagram"), do: "Instagram"
  defp format_platform_name("tiktok"), do: "TikTok"
  defp format_platform_name("threads"), do: "Facebook"
  defp format_platform_name("facebook"), do: "Facebook"

  defp format_platform_name(name) when is_binary(name) do
    name
    |> String.capitalize()
  end

  defp format_platform_name(_), do: "—"

  # Extract gate values with platform-specific field adaptation
  defp extract_gate_values(gate_data) when is_map(gate_data) do
    # Standard field names
    threshold = gate_data["threshold"]
    measured = gate_data["measured_value"]
    passes = gate_data["passes_gate"]

    # Check for TikTok-specific fields
    threshold =
      if is_nil(threshold) and Map.has_key?(gate_data, "view_threshold"),
        do: gate_data["view_threshold"],
        else: threshold

    measured =
      if is_nil(measured) and Map.has_key?(gate_data, "measured_views"),
        do: gate_data["measured_views"],
        else: measured

    passes =
      if is_nil(passes) and Map.has_key?(gate_data, "passes_view_gate"),
        do: gate_data["passes_view_gate"],
        else: passes

    # Check for other platform-specific variations
    threshold = threshold || gate_data["required_threshold"] || gate_data["min_threshold"]
    measured = measured || gate_data["current_value"] || gate_data["actual_value"]
    passes = passes || gate_data["gate_passed"] || gate_data["is_passing"]

    {threshold, measured, passes}
  end

  defp extract_gate_values(_), do: {nil, nil, nil}
end
