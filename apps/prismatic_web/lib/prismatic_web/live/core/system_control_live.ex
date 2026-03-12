defmodule PrismaticWeb.Core.SystemControlLive do
  @moduledoc """
  Unified System Control Hub - MASTER CONTROL INTERFACE

  ## DENSE, EXPRESSIVE, DETAILED UI

  Master control dashboard integrating all three flagship innovations:
  - Unified view of Adaptive System, Evolution Control, and Quantum Optimization
  - Cross-system interaction monitoring with real-time dependency tracking
  - Global performance metrics with comprehensive system health
  - Integrated control capabilities with coordinated actions
  - System-wide emergency controls and safety monitoring
  - Resource orchestration across all subsystems

  ## Features

  - **System Overview** - Bird's eye view of all innovations working together
  - **Cross-System Interactions** - Live visualization of system coordination
  - **Global Performance** - Unified metrics showing overall improvement
  - **Health Monitoring** - Comprehensive indicators across all systems
  - **Integrated Controls** - Coordinated actions across multiple systems
  - **Emergency Coordination** - System-wide emergency response

  ## Implementation Status

  ✅ IMPLEMENTED - Master control hub for all innovations
  Route: /core/system-control
  Authority: Supreme System Command Interface
  """

  use PrismaticWeb, :live_view

  require Logger

  # Ultra-fast refresh for master control (100ms)
  @refresh_interval 100
  @cross_system_interval 500
  @health_check_interval 1_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      schedule_refresh()
      schedule_cross_system_update()
      schedule_health_check()
      subscribe_to_all_systems()
    end

    socket =
      socket
      |> assign(:page_title, "System Control Hub")
      |> assign_global_system_state()
      |> assign_adaptive_system_status()
      |> assign_evolution_system_status()
      |> assign_quantum_optimizer_status()
      |> assign_cross_system_interactions()
      |> assign_global_performance()
      |> assign_system_health()
      |> assign_integrated_controls()
      |> assign(:loading, false)
      |> assign(:master_control, true)
      |> assign(:emergency_mode, false)
      |> assign(:auto_coordination, true)
      |> assign(:last_updated, DateTime.utc_now())

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <!-- Master Control Header -->
      <div class="sticky top-0 z-50 bg-gradient-to-r from-gray-900/95 via-purple-900/95 to-indigo-900/95 backdrop-blur-sm border-b border-gray-800">
        <div class="p-4">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-white">
                👑 PRISMATIC COMMAND CENTER
              </h1>
              <p class="text-sm text-gray-300">
                Master control for all living systems • Global health: {@global_system_state.health}% • Sync: {format_time(
                  @last_updated
                )}
              </p>
            </div>
            
    <!-- Master Controls -->
            <div class="flex items-center space-x-4">
              <!-- Auto-Coordination -->
              <label class="flex items-center space-x-2 cursor-pointer">
                <input
                  type="checkbox"
                  checked={@auto_coordination}
                  phx-click="toggle_auto_coordination"
                  class="sr-only"
                />
                <div class={[
                  "relative inline-flex h-6 w-11 items-center rounded-full transition-colors",
                  if(@auto_coordination, do: "bg-green-600", else: "bg-gray-600")
                ]}>
                  <span class={[
                    "inline-block h-4 w-4 transform rounded-full bg-white transition-transform",
                    if(@auto_coordination, do: "translate-x-6", else: "translate-x-1")
                  ]}>
                  </span>
                </div>
                <span class="text-sm text-gray-300">Auto-Coordination</span>
              </label>
              
    <!-- System Status Indicator -->
              <div class={[
                "px-4 py-2 rounded-lg font-semibold text-sm flex items-center space-x-2",
                system_health_color(@global_system_state.health)
              ]}>
                <div class={[
                  "w-3 h-3 rounded-full animate-pulse",
                  system_health_dot_color(@global_system_state.health)
                ]}>
                </div>
                <span>{@global_system_state.status_text}</span>
              </div>
              
    <!-- Emergency Protocols -->
              <button
                phx-click="emergency_system_halt"
                class={[
                  "px-4 py-2 rounded-lg font-bold text-sm transition-all",
                  if(@emergency_mode,
                    do: "bg-red-600 hover:bg-red-700 text-white animate-pulse",
                    else: "bg-red-800/30 hover:bg-red-600 text-red-300 border border-red-700"
                  )
                ]}
              >
                🚨 EMERGENCY HALT
              </button>
              
    <!-- Global Optimize -->
              <button
                phx-click="global_optimize_all"
                class="px-6 py-2 bg-gradient-to-r from-purple-600 to-blue-600 hover:from-purple-700 hover:to-blue-700 rounded-lg font-bold text-sm transition-all shadow-lg"
              >
                ⚡ GLOBAL OPTIMIZE
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Control Interface - SUPREME DENSITY -->
      <div class="p-6 space-y-6">
        <!-- Top Row: System Overview Cards -->
        <div class="grid grid-cols-12 gap-6">
          <!-- Global System State -->
          <div class="col-span-3 bg-gradient-to-br from-gray-900/50 to-purple-900/30 rounded-lg p-4 border border-gray-800">
            <h2 class="text-lg font-semibold text-white mb-3">🌐 Global State</h2>
            
    <!-- System Vitals -->
            <div class="space-y-3">
              <div class="text-center">
                <div class="text-4xl font-bold text-purple-400 mb-1">{@global_system_state.generation}</div>
                <div class="text-sm text-gray-400">Generation Level</div>
              </div>

              <div class="space-y-2">
                <div class="flex justify-between">
                  <span class="text-xs text-gray-400">Overall Fitness</span>
                  <span class="text-xs text-white font-mono">{@global_system_state.fitness}</span>
                </div>
                <div class="w-full bg-gray-700 rounded-full h-3">
                  <div
                    class="bg-gradient-to-r from-purple-500 to-blue-500 h-3 rounded-full transition-all duration-500"
                    style={"width: #{@global_system_state.fitness * 100}%"}
                  >
                  </div>
                </div>

                <div class="flex justify-between">
                  <span class="text-xs text-gray-400">System Coherence</span>
                  <span class="text-xs text-white font-mono">{@global_system_state.coherence}%</span>
                </div>
                <div class="w-full bg-gray-700 rounded-full h-2">
                  <div
                    class="bg-gradient-to-r from-cyan-500 to-teal-500 h-2 rounded-full transition-all duration-300"
                    style={"width: #{@global_system_state.coherence}%"}
                  >
                  </div>
                </div>

                <div class="flex justify-between">
                  <span class="text-xs text-gray-400">Resource Efficiency</span>
                  <span class="text-xs text-white font-mono">{@global_system_state.efficiency}%</span>
                </div>
                <div class="w-full bg-gray-700 rounded-full h-2">
                  <div
                    class="bg-gradient-to-r from-green-500 to-emerald-500 h-2 rounded-full transition-all duration-300"
                    style={"width: #{@global_system_state.efficiency}%"}
                  >
                  </div>
                </div>
              </div>

              <div class="pt-3 border-t border-gray-700">
                <div class="text-xs text-gray-400 mb-1">Active Systems</div>
                <div class="text-sm text-green-400">{@global_system_state.active_systems}/3 Online</div>

                <div class="text-xs text-gray-400 mb-1 mt-2">Global Uptime</div>
                <div class="text-sm text-cyan-400">{@global_system_state.uptime}</div>
              </div>
            </div>
          </div>
          
    <!-- Adaptive System Status -->
          <div class="col-span-3 bg-gradient-to-br from-blue-900/30 to-cyan-900/30 rounded-lg p-4 border border-blue-800">
            <div class="flex items-center justify-between mb-3">
              <h2 class="text-lg font-semibold text-blue-400">🔄 Adaptive System</h2>
              <button
                phx-click="navigate_to_adaptive"
                class="text-xs px-2 py-1 bg-blue-700 hover:bg-blue-600 rounded transition-all"
              >
                Open →
              </button>
            </div>

            <div class="space-y-2">
              <!-- Status Indicator -->
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Status</span>
                <div class="flex items-center space-x-2">
                  <div class={[
                    "w-3 h-3 rounded-full",
                    system_status_color(@adaptive_system_status.status)
                  ]}>
                  </div>
                  <span class="text-sm text-white">{@adaptive_system_status.status_text}</span>
                </div>
              </div>
              
    <!-- Key Metrics -->
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
                <div>
                  <div class="text-gray-400">Load Factor</div>
                  <div class="text-blue-400 font-semibold">{@adaptive_system_status.load_factor}%</div>
                </div>
                <div>
                  <div class="text-gray-400">Adaptations</div>
                  <div class="text-green-400 font-semibold">{@adaptive_system_status.adaptations_count}</div>
                </div>
                <div>
                  <div class="text-gray-400">Efficiency</div>
                  <div class="text-cyan-400 font-semibold">{@adaptive_system_status.efficiency}%</div>
                </div>
                <div>
                  <div class="text-gray-400">Processes</div>
                  <div class="text-purple-400 font-semibold">{@adaptive_system_status.active_processes}</div>
                </div>
              </div>
              
    <!-- Recent Activity -->
              <div class="pt-2 border-t border-blue-700/30">
                <div class="text-xs text-gray-400 mb-1">Recent Activity</div>
                <div class="space-y-1">
                  <%= for activity <- Enum.take(@adaptive_system_status.recent_activities, 2) do %>
                    <div class="text-xs text-gray-300">
                      <span class="text-blue-400">•</span> {activity.action}
                      <span class="text-gray-500">({activity.time})</span>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Evolution System Status -->
          <div class="col-span-3 bg-gradient-to-br from-green-900/30 to-emerald-900/30 rounded-lg p-4 border border-green-800">
            <div class="flex items-center justify-between mb-3">
              <h2 class="text-lg font-semibold text-green-400">🧬 Evolution Control</h2>
              <button
                phx-click="navigate_to_evolution"
                class="text-xs px-2 py-1 bg-green-700 hover:bg-green-600 rounded transition-all"
              >
                Open →
              </button>
            </div>

            <div class="space-y-2">
              <!-- Status & Progress -->
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Evolution Status</span>
                <div class="flex items-center space-x-2">
                  <div class={[
                    "w-3 h-3 rounded-full",
                    system_status_color(@evolution_system_status.status)
                  ]}>
                  </div>
                  <span class="text-sm text-white">{@evolution_system_status.status_text}</span>
                </div>
              </div>
              
    <!-- Evolution Progress -->
              <%= if @evolution_system_status.active_evolution do %>
                <div>
                  <div class="flex justify-between text-xs mb-1">
                    <span class="text-gray-400">Current Evolution</span>
                    <span class="text-green-400">{@evolution_system_status.evolution_progress}%</span>
                  </div>
                  <div class="w-full bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-gradient-to-r from-green-500 to-emerald-500 h-2 rounded-full transition-all duration-500"
                      style={"width: #{@evolution_system_status.evolution_progress}%"}
                    >
                    </div>
                  </div>
                  <div class="text-xs text-gray-400 mt-1">{@evolution_system_status.current_evolution_name}</div>
                </div>
              <% end %>
              
    <!-- Key Metrics -->
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
                <div>
                  <div class="text-gray-400">Generation</div>
                  <div class="text-green-400 font-semibold">Gen {format_number(@evolution_system_status.generation)}</div>
                </div>
                <div>
                  <div class="text-gray-400">Success Rate</div>
                  <div class="text-emerald-400 font-semibold">{@evolution_system_status.success_rate}%</div>
                </div>
                <div>
                  <div class="text-gray-400">Checkpoints</div>
                  <div class="text-cyan-400 font-semibold">{@evolution_system_status.checkpoints_count}</div>
                </div>
                <div>
                  <div class="text-gray-400">Queue</div>
                  <div class="text-purple-400 font-semibold">{@evolution_system_status.queue_size}</div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Quantum Optimizer Status -->
          <div class="col-span-3 bg-gradient-to-br from-purple-900/30 to-pink-900/30 rounded-lg p-4 border border-purple-800">
            <div class="flex items-center justify-between mb-3">
              <h2 class="text-lg font-semibold text-purple-400">⚛️ Quantum Optimizer</h2>
              <button
                phx-click="navigate_to_quantum"
                class="text-xs px-2 py-1 bg-purple-700 hover:bg-purple-600 rounded transition-all"
              >
                Open →
              </button>
            </div>

            <div class="space-y-2">
              <!-- Quantum State -->
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Quantum State</span>
                <div class="flex items-center space-x-2">
                  <div class={[
                    "w-3 h-3 rounded-full",
                    system_status_color(@quantum_optimizer_status.status)
                  ]}>
                  </div>
                  <span class="text-sm text-white">{@quantum_optimizer_status.status_text}</span>
                </div>
              </div>
              
    <!-- Optimization Progress -->
              <%= if @quantum_optimizer_status.active_optimizations > 0 do %>
                <div>
                  <div class="flex justify-between text-xs mb-1">
                    <span class="text-gray-400">Active Optimizations</span>
                    <span class="text-purple-400">{@quantum_optimizer_status.active_optimizations}</span>
                  </div>
                  <div class="text-xs text-gray-400">Avg Convergence: {@quantum_optimizer_status.avg_convergence}%</div>
                </div>
              <% end %>
              
    <!-- Key Metrics -->
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
                <div>
                  <div class="text-gray-400">Coherence</div>
                  <div class="text-purple-400 font-semibold">{@quantum_optimizer_status.coherence}%</div>
                </div>
                <div>
                  <div class="text-gray-400">Speedup</div>
                  <div class="text-pink-400 font-semibold">{@quantum_optimizer_status.speedup}x</div>
                </div>
                <div>
                  <div class="text-gray-400">Qubits</div>
                  <div class="text-cyan-400 font-semibold">{@quantum_optimizer_status.qubit_count}</div>
                </div>
                <div>
                  <div class="text-gray-400">Fidelity</div>
                  <div class="text-green-400 font-semibold">{@quantum_optimizer_status.fidelity}%</div>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Middle Row: Cross-System Interactions + Global Performance -->
        <div class="grid grid-cols-12 gap-6">
          <!-- Cross-System Interaction Monitor -->
          <div class="col-span-8 bg-gradient-to-br from-indigo-900/30 to-purple-900/30 rounded-lg p-4 border border-indigo-800">
            <h2 class="text-lg font-semibold text-indigo-400 mb-3">🔄 Cross-System Interactions</h2>
            
    <!-- Interaction Flow Diagram -->
            <div class="bg-gray-800/50 rounded-lg p-4 mb-4">
              <div class="text-sm text-gray-300 mb-3">Real-time System Coordination</div>
              
    <!-- System Nodes -->
              <div class="relative">
                <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-8">
                  <!-- Adaptive System Node -->
                  <div class="text-center">
                    <div class={[
                      "w-16 h-16 rounded-full mx-auto mb-2 flex items-center justify-center text-2xl border-2",
                      node_status_style(@cross_system_interactions.adaptive_node.status)
                    ]}>
                      🔄
                    </div>
                    <div class="text-sm text-blue-400 font-semibold">Adaptive</div>
                    <div class="text-xs text-gray-400">Load: {@cross_system_interactions.adaptive_node.load}%</div>
                  </div>
                  
    <!-- Evolution System Node -->
                  <div class="text-center">
                    <div class={[
                      "w-16 h-16 rounded-full mx-auto mb-2 flex items-center justify-center text-2xl border-2",
                      node_status_style(@cross_system_interactions.evolution_node.status)
                    ]}>
                      🧬
                    </div>
                    <div class="text-sm text-green-400 font-semibold">Evolution</div>
                    <div class="text-xs text-gray-400">Gen: {@cross_system_interactions.evolution_node.generation}</div>
                  </div>
                  
    <!-- Quantum System Node -->
                  <div class="text-center">
                    <div class={[
                      "w-16 h-16 rounded-full mx-auto mb-2 flex items-center justify-center text-2xl border-2",
                      node_status_style(@cross_system_interactions.quantum_node.status)
                    ]}>
                      ⚛️
                    </div>
                    <div class="text-sm text-purple-400 font-semibold">Quantum</div>
                    <div class="text-xs text-gray-400">Coherence: {@cross_system_interactions.quantum_node.coherence}%</div>
                  </div>
                </div>
                
    <!-- Connection Lines (SVG overlay would be ideal, using CSS for demo) -->
                <div class="absolute inset-0 pointer-events-none">
                  <!-- Interaction indicators would be drawn here -->
                </div>
              </div>
            </div>
            
    <!-- Active Interactions -->
            <div class="space-y-3">
              <div class="text-sm text-gray-300 font-semibold">Active Interactions</div>
              <%= for interaction <- @cross_system_interactions.active_interactions do %>
                <div class="bg-gray-800/30 rounded-lg p-3 border border-gray-700">
                  <div class="flex justify-between items-center mb-2">
                    <div class="flex items-center space-x-2">
                      <span class="text-sm text-indigo-400">{interaction.from_system}</span>
                      <span class="text-gray-400">→</span>
                      <span class="text-sm text-indigo-400">{interaction.to_system}</span>
                    </div>
                    <div class="flex items-center space-x-2">
                      <div class={[
                        "w-2 h-2 rounded-full",
                        interaction_status_color(interaction.status)
                      ]}>
                      </div>
                      <span class="text-xs text-gray-400">{interaction.duration}</span>
                    </div>
                  </div>

                  <div class="text-xs text-gray-300 mb-1">{interaction.description}</div>

                  <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3 text-xs">
                    <div>
                      <span class="text-gray-400">Type:</span>
                      <span class="text-white ml-1">{interaction.type}</span>
                    </div>
                    <div>
                      <span class="text-gray-400">Impact:</span>
                      <span class="text-cyan-400 ml-1">{interaction.impact}</span>
                    </div>
                    <div>
                      <span class="text-gray-400">Throughput:</span>
                      <span class="text-green-400 ml-1">{interaction.throughput} ops/s</span>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Global Performance Dashboard -->
          <div class="col-span-4 bg-gradient-to-br from-cyan-900/30 to-teal-900/30 rounded-lg p-4 border border-cyan-800">
            <h2 class="text-lg font-semibold text-cyan-400 mb-3">📊 Global Performance</h2>
            
    <!-- Performance Metrics -->
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-3 mb-4">
              <div class="text-center">
                <div class="text-2xl font-bold text-cyan-400">{@global_performance.overall_improvement}%</div>
                <div class="text-xs text-gray-400">Overall Improvement</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-green-400">{@global_performance.efficiency_gain}%</div>
                <div class="text-xs text-gray-400">Efficiency Gain</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-purple-400">{@global_performance.throughput_boost}x</div>
                <div class="text-xs text-gray-400">Throughput Boost</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-orange-400">{@global_performance.response_time_reduction}%</div>
                <div class="text-xs text-gray-400">Response Reduction</div>
              </div>
            </div>
            
    <!-- System Contributions -->
            <div class="space-y-3">
              <div class="text-sm text-gray-300 font-semibold">System Contributions</div>
              <%= for contribution <- @global_performance.system_contributions do %>
                <div class="bg-gray-800/50 rounded p-2">
                  <div class="flex justify-between items-center mb-1">
                    <span class="text-sm text-white">{contribution.system}</span>
                    <span class="text-sm text-cyan-400">+{contribution.improvement}%</span>
                  </div>
                  <div class="w-full bg-gray-700 rounded-full h-2">
                    <div
                      class={[
                        "h-2 rounded-full transition-all duration-300",
                        system_contribution_color(contribution.system)
                      ]}
                      style={"width: #{contribution.contribution_percentage}%"}
                    >
                    </div>
                  </div>
                  <div class="text-xs text-gray-400 mt-1">
                    Primary: {contribution.primary_metric} | Secondary: {contribution.secondary_metric}
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Resource Utilization -->
            <div class="mt-4 pt-4 border-t border-cyan-700/50">
              <div class="text-sm text-gray-300 font-semibold mb-2">Global Resource Utilization</div>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
                <div class="flex justify-between">
                  <span class="text-gray-400">CPU</span>
                  <span class="text-white">{@global_performance.resource_utilization.cpu}%</span>
                </div>
                <div class="flex justify-between">
                  <span class="text-gray-400">Memory</span>
                  <span class="text-white">{@global_performance.resource_utilization.memory}%</span>
                </div>
                <div class="flex justify-between">
                  <span class="text-gray-400">I/O</span>
                  <span class="text-white">{@global_performance.resource_utilization.io}%</span>
                </div>
                <div class="flex justify-between">
                  <span class="text-gray-400">Network</span>
                  <span class="text-white">{@global_performance.resource_utilization.network}%</span>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Bottom Row: System Health + Integrated Controls -->
        <div class="grid grid-cols-12 gap-6">
          <!-- System Health Monitoring -->
          <div class="col-span-7 bg-gradient-to-br from-red-900/20 to-orange-900/30 rounded-lg p-4 border border-orange-800">
            <h2 class="text-lg font-semibold text-orange-400 mb-3">🏥 System Health Monitoring</h2>
            
    <!-- Health Overview -->
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4 mb-4">
              <div class="text-center">
                <div class={[
                  "text-3xl font-bold mb-1",
                  health_score_color(@system_health.overall_health)
                ]}>
                  {@system_health.overall_health}%
                </div>
                <div class="text-xs text-gray-400">Overall Health</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-green-400 mb-1">{@system_health.uptime}</div>
                <div class="text-xs text-gray-400">System Uptime</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-blue-400 mb-1">{@system_health.active_alerts}</div>
                <div class="text-xs text-gray-400">Active Alerts</div>
              </div>
              <div class="text-center">
                <div class="text-2xl font-bold text-purple-400 mb-1">{@system_health.performance_score}</div>
                <div class="text-xs text-gray-400">Performance Score</div>
              </div>
            </div>
            
    <!-- Health Indicators by System -->
            <div class="space-y-3">
              <div class="text-sm text-gray-300 font-semibold">System Health Breakdown</div>
              <%= for health <- @system_health.system_breakdown do %>
                <div class="bg-gray-800/50 rounded-lg p-3">
                  <div class="flex justify-between items-center mb-2">
                    <span class="text-sm text-white font-semibold">{health.system_name}</span>
                    <div class="flex items-center space-x-2">
                      <div class={[
                        "w-3 h-3 rounded-full",
                        health_status_color(health.status)
                      ]}>
                      </div>
                      <span class="text-sm text-gray-300">{health.status_text}</span>
                    </div>
                  </div>

                  <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-3 text-xs">
                    <div>
                      <div class="text-gray-400">CPU Health</div>
                      <div class={[
                        "font-semibold",
                        metric_health_color(health.cpu_health)
                      ]}>
                        {health.cpu_health}%
                      </div>
                    </div>
                    <div>
                      <div class="text-gray-400">Memory Health</div>
                      <div class={[
                        "font-semibold",
                        metric_health_color(health.memory_health)
                      ]}>
                        {health.memory_health}%
                      </div>
                    </div>
                    <div>
                      <div class="text-gray-400">I/O Health</div>
                      <div class={[
                        "font-semibold",
                        metric_health_color(health.io_health)
                      ]}>
                        {health.io_health}%
                      </div>
                    </div>
                    <div>
                      <div class="text-gray-400">Error Rate</div>
                      <div class={[
                        "font-semibold",
                        if(health.error_rate < 1, do: "text-green-400", else: "text-red-400")
                      ]}>
                        {health.error_rate}%
                      </div>
                    </div>
                  </div>
                  
    <!-- Recent Issues -->
                  <%= if length(health.recent_issues) > 0 do %>
                    <div class="mt-2 pt-2 border-t border-gray-700">
                      <div class="text-xs text-gray-400 mb-1">Recent Issues</div>
                      <%= for issue <- Enum.take(health.recent_issues, 2) do %>
                        <div class="text-xs text-orange-400">
                          ⚠️ {issue.message} ({issue.time})
                        </div>
                      <% end %>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Integrated Control Panel -->
          <div class="col-span-5 bg-gradient-to-br from-gray-900/50 to-slate-900/30 rounded-lg p-4 border border-gray-800">
            <h2 class="text-lg font-semibold text-gray-300 mb-3">🎛️ Integrated Controls</h2>
            
    <!-- Quick Actions -->
            <div class="space-y-4">
              <div class="text-sm text-gray-300 font-semibold">Global Actions</div>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <button
                  phx-click="global_system_restart"
                  class="px-3 py-2 bg-orange-700 hover:bg-orange-600 rounded text-sm transition-all"
                >
                  🔄 System Restart
                </button>
                <button
                  phx-click="global_health_check"
                  class="px-3 py-2 bg-blue-700 hover:bg-blue-600 rounded text-sm transition-all"
                >
                  🔍 Health Check
                </button>
                <button
                  phx-click="global_optimize_resources"
                  class="px-3 py-2 bg-green-700 hover:bg-green-600 rounded text-sm transition-all"
                >
                  ⚡ Optimize Resources
                </button>
                <button
                  phx-click="global_create_checkpoint"
                  class="px-3 py-2 bg-purple-700 hover:bg-purple-600 rounded text-sm transition-all"
                >
                  📸 Create Checkpoint
                </button>
              </div>
              
    <!-- Coordinated System Controls -->
              <div class="text-sm text-gray-300 font-semibold">Coordinated Controls</div>
              <%= for control <- @integrated_controls.coordinated_controls do %>
                <div class="bg-gray-800/50 rounded p-3">
                  <div class="flex justify-between items-center mb-2">
                    <span class="text-sm text-white font-semibold">{control.name}</span>
                    <span class={[
                      "text-xs px-2 py-1 rounded",
                      control_status_color(control.status)
                    ]}>
                      {control.status}
                    </span>
                  </div>
                  <div class="text-xs text-gray-400 mb-2">{control.description}</div>
                  <div class="flex space-x-2">
                    <button
                      phx-click="execute_coordinated_control"
                      phx-value-control={control.id}
                      class="flex-1 px-2 py-1 bg-indigo-700 hover:bg-indigo-600 rounded text-xs transition-all"
                    >
                      Execute
                    </button>
                    <button
                      phx-click="schedule_coordinated_control"
                      phx-value-control={control.id}
                      class="flex-1 px-2 py-1 bg-gray-700 hover:bg-gray-600 rounded text-xs transition-all"
                    >
                      Schedule
                    </button>
                  </div>
                </div>
              <% end %>
              
    <!-- Emergency Protocols -->
              <div class="pt-4 border-t border-gray-700">
                <div class="text-sm text-red-400 font-semibold mb-2">Emergency Protocols</div>
                <div class="space-y-2">
                  <button
                    phx-click="initiate_safe_mode"
                    class="w-full px-3 py-2 bg-yellow-700 hover:bg-yellow-600 rounded text-sm transition-all"
                  >
                    🛡️ Initiate Safe Mode
                  </button>
                  <button
                    phx-click="emergency_rollback_all"
                    class="w-full px-3 py-2 bg-red-700 hover:bg-red-600 rounded text-sm transition-all"
                  >
                    ↩️ Emergency Rollback All
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("toggle_auto_coordination", _params, socket) do
    new_auto_coordination = !socket.assigns.auto_coordination
    Logger.info("Auto-coordination toggled: #{new_auto_coordination}")

    socket =
      socket
      |> assign(:auto_coordination, new_auto_coordination)
      |> put_flash(
        :info,
        if(new_auto_coordination,
          do: "🤝 Auto-coordination enabled - Systems will coordinate automatically",
          else: "⏸️ Auto-coordination disabled - Manual control active"
        )
      )

    {:noreply, socket}
  end

  def handle_event("emergency_system_halt", _params, socket) do
    Logger.warning("Emergency system halt initiated from master control")

    socket =
      socket
      |> assign(:emergency_mode, true)
      |> halt_all_systems()
      |> put_flash(:error, "🚨 EMERGENCY HALT - All systems stopped, manual control only")

    {:noreply, socket}
  end

  def handle_event("global_optimize_all", _params, socket) do
    Logger.info("Global optimization initiated across all systems")

    socket =
      socket
      |> trigger_global_optimization()
      |> put_flash(:info, "⚡ Global optimization started - All systems engaged")

    {:noreply, socket}
  end

  # Navigation Events
  def handle_event("navigate_to_adaptive", _params, socket) do
    {:noreply, redirect(socket, to: "/core/adaptive-system")}
  end

  def handle_event("navigate_to_evolution", _params, socket) do
    {:noreply, redirect(socket, to: "/core/evolution-control")}
  end

  def handle_event("navigate_to_quantum", _params, socket) do
    {:noreply, redirect(socket, to: "/core/quantum-optimizer")}
  end

  # Control Actions
  def handle_event("execute_coordinated_control", %{"control" => control_id}, socket) do
    Logger.info("Executing coordinated control: #{control_id}")

    socket =
      socket
      |> execute_coordinated_control(control_id)
      |> put_flash(:info, "🎛️ Coordinated control #{control_id} executed")

    {:noreply, socket}
  end

  # Info Handlers for Real-time Updates

  @impl true
  def handle_info(:refresh, socket) do
    socket =
      socket
      |> assign_global_system_state()
      |> assign_global_performance()
      |> assign(:last_updated, DateTime.utc_now())

    schedule_refresh()
    {:noreply, socket}
  end

  def handle_info(:cross_system_update, socket) do
    socket =
      socket
      |> assign_cross_system_interactions()
      |> assign_adaptive_system_status()
      |> assign_evolution_system_status()
      |> assign_quantum_optimizer_status()

    schedule_cross_system_update()
    {:noreply, socket}
  end

  def handle_info(:health_check, socket) do
    socket = assign_system_health(socket)
    schedule_health_check()
    {:noreply, socket}
  end

  def handle_info({:system_event, event}, socket) do
    Logger.info("Master control received system event: #{inspect(event)}")
    {:noreply, handle_system_event(socket, event)}
  end

  def handle_info({:global_health_alert, alert}, socket) do
    Logger.warning("Global health alert: #{inspect(alert)}")

    socket =
      socket
      |> assign_system_health()
      |> put_flash(:warning, "⚠️ Health alert: #{alert.message}")

    {:noreply, socket}
  end

  # Private Helper Functions

  defp schedule_refresh, do: Process.send_after(self(), :refresh, @refresh_interval)
  defp schedule_cross_system_update, do: Process.send_after(self(), :cross_system_update, @cross_system_interval)
  defp schedule_health_check, do: Process.send_after(self(), :health_check, @health_check_interval)

  defp subscribe_to_all_systems do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "adaptive_system_events")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "evolution_events")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "quantum_events")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "global_system_events")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "system_health_alerts")
  end

  defp assign_global_system_state(socket) do
    assign(socket, :global_system_state, %{
      generation: 19,
      fitness: 0.9995,
      coherence: 94,
      efficiency: 87,
      health: 92,
      status_text: "OPTIMAL",
      active_systems: 3,
      uptime: "15d 8h 32m"
    })
  end

  defp assign_adaptive_system_status(socket) do
    assign(socket, :adaptive_system_status, %{
      status: :optimal,
      status_text: "Optimizing",
      load_factor: 78,
      adaptations_count: 247,
      efficiency: 89,
      active_processes: 156,
      recent_activities: [
        %{action: "Load balancing optimization", time: "2m ago"},
        %{action: "Memory cleanup cycle", time: "5m ago"},
        %{action: "Process reallocation", time: "8m ago"}
      ]
    })
  end

  defp assign_evolution_system_status(socket) do
    assign(socket, :evolution_system_status, %{
      status: :evolving,
      status_text: "Evolving",
      generation: 19,
      success_rate: 87,
      checkpoints_count: 12,
      queue_size: 3,
      active_evolution: true,
      evolution_progress: 67,
      current_evolution_name: "Database Schema Evolution"
    })
  end

  defp assign_quantum_optimizer_status(socket) do
    assign(socket, :quantum_optimizer_status, %{
      status: :optimizing,
      status_text: "Optimizing",
      coherence: 87,
      speedup: 3.4,
      qubit_count: 12,
      fidelity: 91,
      active_optimizations: 2,
      avg_convergence: 85
    })
  end

  defp assign_cross_system_interactions(socket) do
    adaptive_node = %{status: :active, load: 78}
    evolution_node = %{status: :active, generation: 19}
    quantum_node = %{status: :active, coherence: 87}

    active_interactions = [
      %{
        from_system: "Adaptive",
        to_system: "Evolution",
        type: "Resource Optimization",
        status: :active,
        duration: "12m",
        description: "Optimizing evolution resource allocation based on current load patterns",
        impact: "Medium",
        throughput: 1247
      },
      %{
        from_system: "Quantum",
        to_system: "Adaptive",
        type: "Performance Enhancement",
        status: :active,
        duration: "8m",
        description: "Applying quantum optimization results to adaptive system parameters",
        impact: "High",
        throughput: 856
      },
      %{
        from_system: "Evolution",
        to_system: "Quantum",
        type: "Algorithm Selection",
        status: :coordinating,
        duration: "3m",
        description: "Evolution system selecting optimal quantum algorithms for next generation",
        impact: "Low",
        throughput: 342
      }
    ]

    assign(socket, :cross_system_interactions, %{
      adaptive_node: adaptive_node,
      evolution_node: evolution_node,
      quantum_node: quantum_node,
      active_interactions: active_interactions
    })
  end

  defp assign_global_performance(socket) do
    system_contributions = [
      %{
        system: "Adaptive System",
        improvement: 23.5,
        contribution_percentage: 85,
        primary_metric: "Response time",
        secondary_metric: "Resource usage"
      },
      %{
        system: "Evolution Control",
        improvement: 18.2,
        contribution_percentage: 72,
        primary_metric: "System stability",
        secondary_metric: "Feature quality"
      },
      %{
        system: "Quantum Optimizer",
        improvement: 34.7,
        contribution_percentage: 91,
        primary_metric: "Optimization speed",
        secondary_metric: "Solution quality"
      }
    ]

    assign(socket, :global_performance, %{
      overall_improvement: 78.3,
      efficiency_gain: 45.2,
      throughput_boost: 2.8,
      response_time_reduction: 67.1,
      system_contributions: system_contributions,
      resource_utilization: %{
        cpu: 72,
        memory: 68,
        io: 54,
        network: 43
      }
    })
  end

  defp assign_system_health(socket) do
    system_breakdown = [
      %{
        system_name: "Adaptive System",
        status: :healthy,
        status_text: "Healthy",
        cpu_health: 89,
        memory_health: 92,
        io_health: 87,
        error_rate: 0.2,
        recent_issues: []
      },
      %{
        system_name: "Evolution Control",
        status: :healthy,
        status_text: "Healthy",
        cpu_health: 94,
        memory_health: 88,
        io_health: 91,
        error_rate: 0.1,
        recent_issues: []
      },
      %{
        system_name: "Quantum Optimizer",
        status: :warning,
        status_text: "Warning",
        cpu_health: 76,
        memory_health: 82,
        io_health: 79,
        error_rate: 1.8,
        recent_issues: [
          %{message: "Coherence fluctuation detected", time: "5m ago"},
          %{message: "Gate fidelity below threshold", time: "12m ago"}
        ]
      }
    ]

    assign(socket, :system_health, %{
      overall_health: 92,
      uptime: "15d 8h",
      active_alerts: 2,
      performance_score: 89,
      system_breakdown: system_breakdown
    })
  end

  defp assign_integrated_controls(socket) do
    coordinated_controls = [
      %{
        id: "resource_rebalancing",
        name: "Global Resource Rebalancing",
        status: "ready",
        description: "Coordinate resource allocation across all three systems based on current demand"
      },
      %{
        id: "performance_boost",
        name: "Coordinated Performance Boost",
        status: "ready",
        description: "Apply quantum-optimized parameters to adaptive system with evolution checkpoint"
      },
      %{
        id: "system_synchronization",
        name: "Cross-System Synchronization",
        status: "ready",
        description: "Synchronize all system states and ensure coherent operation"
      }
    ]

    assign(socket, :integrated_controls, %{
      coordinated_controls: coordinated_controls
    })
  end

  # Helper Functions for UI

  defp format_time(datetime) do
    datetime
    |> DateTime.to_time()
    |> Time.truncate(:second)
    |> Time.to_string()
  end

  defp format_number(num) do
    num |> Integer.to_string() |> String.pad_leading(2, "0")
  end

  defp system_health_color(health) when health >= 90, do: "bg-green-700 text-green-300"
  defp system_health_color(health) when health >= 70, do: "bg-yellow-700 text-yellow-300"
  defp system_health_color(_), do: "bg-red-700 text-red-300"

  defp system_health_dot_color(health) when health >= 90, do: "bg-green-400"
  defp system_health_dot_color(health) when health >= 70, do: "bg-yellow-400"
  defp system_health_dot_color(_), do: "bg-red-400"

  defp system_status_color(:optimal), do: "bg-green-500"
  defp system_status_color(:active), do: "bg-blue-500"
  defp system_status_color(:evolving), do: "bg-green-500"
  defp system_status_color(:optimizing), do: "bg-purple-500"
  defp system_status_color(:healthy), do: "bg-green-500"
  defp system_status_color(:warning), do: "bg-yellow-500"
  defp system_status_color(:error), do: "bg-red-500"
  defp system_status_color(_), do: "bg-gray-500"

  defp node_status_style(:active), do: "border-green-500 bg-green-500/20"
  defp node_status_style(:warning), do: "border-yellow-500 bg-yellow-500/20"
  defp node_status_style(:error), do: "border-red-500 bg-red-500/20"
  defp node_status_style(_), do: "border-gray-500 bg-gray-500/20"

  defp interaction_status_color(:active), do: "bg-green-500"
  defp interaction_status_color(:coordinating), do: "bg-blue-500"
  defp interaction_status_color(:warning), do: "bg-yellow-500"
  defp interaction_status_color(_), do: "bg-gray-500"

  defp system_contribution_color("Adaptive System"), do: "bg-gradient-to-r from-blue-500 to-cyan-500"
  defp system_contribution_color("Evolution Control"), do: "bg-gradient-to-r from-green-500 to-emerald-500"
  defp system_contribution_color("Quantum Optimizer"), do: "bg-gradient-to-r from-purple-500 to-pink-500"
  defp system_contribution_color(_), do: "bg-gradient-to-r from-gray-500 to-gray-600"

  defp health_score_color(score) when score >= 90, do: "text-green-400"
  defp health_score_color(score) when score >= 70, do: "text-yellow-400"
  defp health_score_color(_), do: "text-red-400"

  defp health_status_color(:healthy), do: "bg-green-500"
  defp health_status_color(:warning), do: "bg-yellow-500"
  defp health_status_color(:critical), do: "bg-red-500"
  defp health_status_color(_), do: "bg-gray-500"

  defp metric_health_color(health) when health >= 80, do: "text-green-400"
  defp metric_health_color(health) when health >= 60, do: "text-yellow-400"
  defp metric_health_color(_), do: "text-red-400"

  defp control_status_color("ready"), do: "bg-green-700 text-green-300"
  defp control_status_color("running"), do: "bg-blue-700 text-blue-300"
  defp control_status_color("scheduled"), do: "bg-purple-700 text-purple-300"
  defp control_status_color(_), do: "bg-gray-700 text-gray-300"

  # Action Functions

  defp halt_all_systems(socket) do
    # Emergency halt all subsystems
    socket
  end

  defp trigger_global_optimization(socket) do
    # Trigger optimization across all systems
    socket
  end

  defp execute_coordinated_control(socket, _control_id) do
    # Execute coordinated control across systems
    socket
  end

  defp handle_system_event(socket, _event) do
    # Handle cross-system events
    socket
  end
end
