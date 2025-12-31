defmodule SparklineWeb.DevSparklineConsoleHTML do
  @moduledoc """
  HTML view module for DevSparklineConsole controller.
  """
  use SparklineWeb, :html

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
                <form action="/dev/sparkline_console/analyze" method="post" class="space-y-4">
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
                      <option value="threads">Threads</option>
                    </select>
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
            <div class="bg-blue-50 border border-blue-200 rounded p-6">
              <h3 class="text-lg font-bold mb-4">Analysis Results</h3>
              
    <!-- Credit Usage -->
              <div class="bg-white rounded p-4 mb-4">
                <div class="grid grid-cols-3 gap-4 text-center">
                  <div>
                    <div class="text-sm text-gray-600">Credits Before</div>
                    <div class="text-xl font-bold">{@analysis_result.credits_before}</div>
                  </div>
                  <div>
                    <div class="text-sm text-gray-600">Credits Used</div>
                    <div class="text-xl font-bold text-red-600">-{@analysis_result.credits_used}</div>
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
                    <strong>Score:</strong> {format_score(
                      @analysis_result.response["analysis"]["score"]
                    )}
                  </div>
                  <div>
                    <strong>Confidence:</strong> {format_score(
                      @analysis_result.response["analysis"]["confidence"]
                    )}
                  </div>
                  <div>
                    <strong>Decision:</strong>
                    <span class={decision_class(@analysis_result.response["analysis"]["decision"])}>
                      {@analysis_result.response["analysis"]["decision"]}
                    </span>
                  </div>
                  <div>
                    <strong>Epistemic Status:</strong> {@analysis_result.response["analysis"][
                      "epistemic_status"
                    ]}
                  </div>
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

  defp format_score(nil), do: "0"
  defp format_score(score) when is_float(score), do: "#{Float.round(score, 2)}"
  defp format_score(score), do: "#{score}"

  defp decision_class("strong_post"), do: "text-green-600 font-semibold"
  defp decision_class("weak_post"), do: "text-yellow-600 font-semibold"
  defp decision_class("do_not_post"), do: "text-red-600 font-semibold"
  defp decision_class(_), do: "text-gray-600"
end
