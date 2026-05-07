# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: P5.js academy demo — synthetic visualization data.
defmodule PrismaticWeb.Academy.P5DemoLive do
  @moduledoc """
  Academy P5.js Visualization Demo LiveView

  Demonstrates the comprehensive P5.js integration with Prismatic Academy,
  showcasing all four visualization types working together with real-time
  data updates and Alpine.js component integration.
  """

  use PrismaticWeb, :live_view

  import PrismaticAcademy.Templates.P5VisualizationExamples

  @impl true
  def mount(_params, _session, socket) do
    # Initialize demo data
    socket =
      socket
      |> assign(:page_title, "Academy P5.js Visualization Demo")
      |> assign(:topic_slug, "p5-demo")
      |> assign(:signals, demo_signals())
      |> assign(:conflicts, demo_conflicts())
      |> assign(:network_nodes, demo_network_nodes())
      |> assign(:network_edges, demo_network_edges())
      |> assign(:pipeline_stages, demo_pipeline_stages())
      |> assign(:flow_active, false)
      |> assign(:progress_percentage, 42)
      |> assign(:knowledge_points, demo_knowledge_points())
      |> assign(:milestones, demo_milestones())
      |> assign(:demo_mode, true)

    # Start demo timer for live updates
    if connected?(socket) do
      :timer.send_interval(3000, self(), :update_demo_data)
    end

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page_chrome
      title="Academy P5.js Visualizations"
      subtitle="Interactive creative visualizations with real-time data binding"
      breadcrumbs={[
        %{label: "Dashboard", href: "/hub/dashboard"},
        %{label: "Academy", href: "/hub/academy"},
        %{label: "P5 Demo"}
      ]}
    >
      <div class="min-h-screen bg-gray-900 p-6">
        
    <!-- P5.js Visualization Manager -->
        <.p5_visualization_manager class="space-y-8">
          
    <!-- Signal Synthesis Visualization -->
          <div class="bg-gray-800/50 rounded-lg p-6">
            <div class="mb-4">
              <h2 class="text-xl font-semibold text-white mb-2">Signal Synthesis Visualization</h2>
              <p class="text-gray-400 text-sm">
                Interactive OSINT signal correlation with particle physics. Signals interact
                based on confidence levels and conflicts are visualized through repulsion forces.
              </p>
            </div>

            <.signal_synthesis_visualization
              topic_slug={@topic_slug}
              signals={@signals}
              conflicts={@conflicts}
              class="bg-gray-900/50"
            />
            
    <!-- Demo Controls -->
            <div class="mt-4 flex gap-2">
              <button
                class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm transition-colors"
                phx-click="add_signal"
              >
                ➕ Add Signal
              </button>
              <button
                class="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg text-sm transition-colors"
                phx-click="add_conflict"
              >
                ⚡ Add Conflict
              </button>
              <button
                class="px-4 py-2 bg-yellow-600 hover:bg-yellow-700 text-white rounded-lg text-sm transition-colors"
                phx-click="record_evidence"
              >
                📊 Record Evidence
              </button>
            </div>
          </div>
          
    <!-- Network Analysis Visualization -->
          <div class="bg-gray-800/50 rounded-lg p-6">
            <div class="mb-4">
              <h2 class="text-xl font-semibold text-white mb-2">Network Analysis Visualization</h2>
              <p class="text-gray-400 text-sm">
                Interactive network topology for threat hunting with zoom/pan controls,
                threat indicators, and real-time relationship analysis.
              </p>
            </div>

            <.network_analysis_visualization
              topic_slug={@topic_slug}
              nodes={@network_nodes}
              edges={@network_edges}
              threats={[]}
              class="bg-gray-900/50"
            />
            
    <!-- Demo Controls -->
            <div class="mt-4 flex gap-2">
              <button
                class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm transition-colors"
                phx-click="add_node"
              >
                🔘 Add Node
              </button>
              <button
                class="px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm transition-colors"
                phx-click="add_edge"
              >
                🔗 Add Edge
              </button>
              <button
                class="px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-lg text-sm transition-colors"
                phx-click="add_threat"
              >
                🚨 Add Threat
              </button>
            </div>
          </div>
          
    <!-- Data Flow Visualization -->
          <div class="bg-gray-800/50 rounded-lg p-6">
            <div class="mb-4">
              <h2 class="text-xl font-semibold text-white mb-2">Data Flow Visualization</h2>
              <p class="text-gray-400 text-sm">
                Interactive pipeline visualization showing data flowing through Academy
                learning processes with particle effects and real-time metrics.
              </p>
            </div>

            <.data_flow_visualization
              topic_slug={@topic_slug}
              stages={@pipeline_stages}
              flow_active={@flow_active}
              metrics={%{throughput: 42, latency: 150}}
              class="bg-gray-900/50"
            />
          </div>
          
    <!-- Learning Progress Visualization -->
          <div class="bg-gray-800/50 rounded-lg p-6">
            <div class="mb-4">
              <h2 class="text-xl font-semibold text-white mb-2">Learning Progress Visualization</h2>
              <p class="text-gray-400 text-sm">
                Particle system showing learning progress and knowledge acquisition.
                Beautiful floating particles represent knowledge gained over time.
              </p>
            </div>

            <.learning_progress_visualization
              topic_slug={@topic_slug}
              progress_percentage={@progress_percentage}
              knowledge_points={@knowledge_points}
              milestones={@milestones}
              class="bg-gray-900/50"
            />
            
    <!-- Demo Controls -->
            <div class="mt-4 flex gap-2">
              <button
                class="px-4 py-2 bg-purple-600 hover:bg-purple-700 text-white rounded-lg text-sm transition-colors"
                phx-click="add_knowledge"
              >
                ✨ Add Knowledge
              </button>
              <button
                class="px-4 py-2 bg-green-600 hover:bg-green-700 text-white rounded-lg text-sm transition-colors"
                phx-click="trigger_milestone"
              >
                🏆 Milestone
              </button>
              <button
                class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-sm transition-colors"
                phx-click="update_progress"
              >
                📈 Update Progress
              </button>
            </div>
          </div>
        </.p5_visualization_manager>
        
    <!-- Demo Statistics -->
        <div class="mt-8 bg-gray-800/50 rounded-lg p-6">
          <h2 class="text-xl font-semibold text-white mb-4">Demo Statistics</h2>
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4 text-center">
            <div class="bg-gray-900/50 rounded-lg p-4">
              <div class="text-2xl font-bold text-blue-400">{length(@signals)}</div>
              <div class="text-sm text-gray-400">Active Signals</div>
            </div>
            <div class="bg-gray-900/50 rounded-lg p-4">
              <div class="text-2xl font-bold text-green-400">{length(@network_nodes)}</div>
              <div class="text-sm text-gray-400">Network Nodes</div>
            </div>
            <div class="bg-gray-900/50 rounded-lg p-4">
              <div class="text-2xl font-bold text-purple-400">{@progress_percentage}%</div>
              <div class="text-sm text-gray-400">Learning Progress</div>
            </div>
            <div class="bg-gray-900/50 rounded-lg p-4">
              <div class="text-2xl font-bold text-yellow-400">{length(@knowledge_points)}</div>
              <div class="text-sm text-gray-400">Knowledge Points</div>
            </div>
          </div>
        </div>
        
    <!-- Integration Info -->
        <div class="mt-8 bg-blue-900/20 border border-blue-600/30 rounded-lg p-6">
          <h2 class="text-lg font-semibold text-blue-200 mb-3">🚀 Integration Features</h2>
          <div class="grid grid-cols-1 md:grid-cols-2 gap-4 text-sm">
            <div>
              <h3 class="font-medium text-blue-300 mb-2">Real-time Data Binding</h3>
              <ul class="text-blue-100 space-y-1">
                <li>• LiveView ↔ P5.js event propagation</li>
                <li>• Alpine.js Academy store integration</li>
                <li>• Automatic performance optimization</li>
                <li>• Mobile-responsive design</li>
              </ul>
            </div>
            <div>
              <h3 class="font-medium text-blue-300 mb-2">Seamless Integration</h3>
              <ul class="text-blue-100 space-y-1">
                <li>• Works alongside Chart.js hooks</li>
                <li>• Integrates with existing Alpine.js components</li>
                <li>• No conflicts with Academy ecosystem</li>
                <li>• Extensible for custom visualizations</li>
              </ul>
            </div>
          </div>
        </div>
      </div>
    </.page_chrome>
    """
  end

  ## Event Handlers

  @impl true
  def handle_event("add_signal", _params, socket) do
    new_signal = %{
      id: "signal_#{System.unique_integer()}",
      name: Enum.random(["DNS", "Certificate", "Geolocation", "Behavioral"]),
      # 0.5-0.9
      confidence: :rand.uniform() * 0.4 + 0.5,
      risk: Enum.random(["low", "medium", "high"])
    }

    signals = [new_signal | socket.assigns.signals]
    socket = assign(socket, :signals, signals)

    # Push update to P5.js
    socket = push_event(socket, "signals_updated", %{signals: signals})

    {:noreply, socket}
  end

  def handle_event("add_conflict", _params, socket) do
    if match?([_, _ | _], socket.assigns.signals) do
      signal1 = Enum.random(socket.assigns.signals)
      signal2 = Enum.random(socket.assigns.signals -- [signal1])

      new_conflict = %{
        signal1: signal1.id,
        signal2: signal2.id,
        severity: Enum.random(["low", "medium", "high"])
      }

      conflicts = [new_conflict | socket.assigns.conflicts]
      socket = assign(socket, :conflicts, conflicts)

      # Push update to P5.js
      socket =
        push_event(socket, "signals_updated", %{
          signals: socket.assigns.signals,
          conflicts: conflicts
        })

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("record_evidence", _params, socket) do
    evidence = %{
      # 0.3-0.8
      confidence: :rand.uniform() * 0.5 + 0.3,
      signal_id: if(socket.assigns.signals == [], do: "unknown", else: Enum.random(socket.assigns.signals).id),
      # 60-90
      engagement_score: :rand.uniform() * 30 + 60,
      submission_number: System.unique_integer([:positive])
    }

    # Push evidence to P5.js
    socket = push_event(socket, "evidence_recorded", evidence)

    {:noreply, socket}
  end

  def handle_event("add_node", _params, socket) do
    new_node = %{
      id: "node_#{System.unique_integer()}",
      type: Enum.random(["threat", "target", "asset", "ioc"]),
      label: Enum.random(["Suspicious IP", "Malware Sample", "C2 Server", "Compromised Host"]),
      x: :rand.uniform() * 600 + 100,
      y: :rand.uniform() * 400 + 100
    }

    nodes = [new_node | socket.assigns.network_nodes]
    socket = assign(socket, :network_nodes, nodes)

    # Push update to P5.js
    socket =
      push_event(socket, "network_updated", %{
        nodes: nodes,
        edges: socket.assigns.network_edges
      })

    {:noreply, socket}
  end

  def handle_event("add_edge", _params, socket) do
    if match?([_, _ | _], socket.assigns.network_nodes) do
      from_node = Enum.random(socket.assigns.network_nodes)
      to_node = Enum.random(socket.assigns.network_nodes -- [from_node])

      new_edge = %{
        from: from_node.id,
        to: to_node.id,
        type: Enum.random(["uses", "attacks", "generates", "communicates"]),
        strength: :rand.uniform() * 0.5 + 0.5
      }

      edges = [new_edge | socket.assigns.network_edges]
      socket = assign(socket, :network_edges, edges)

      # Push update to P5.js
      socket =
        push_event(socket, "network_updated", %{
          nodes: socket.assigns.network_nodes,
          edges: edges
        })

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("add_threat", _params, socket) do
    threat = %{
      x: :rand.uniform() * 600 + 100,
      y: :rand.uniform() * 400 + 100,
      type: Enum.random(["malware", "phishing", "apt", "insider"])
    }

    # Push threat to P5.js
    socket = push_event(socket, "threat_detected", threat)

    {:noreply, socket}
  end

  def handle_event("start_flow", _params, socket) do
    socket = assign(socket, :flow_active, true)
    socket = push_event(socket, "flow_started", %{})
    {:noreply, socket}
  end

  def handle_event("stop_flow", _params, socket) do
    socket = assign(socket, :flow_active, false)
    socket = push_event(socket, "flow_stopped", %{})
    {:noreply, socket}
  end

  def handle_event("add_knowledge", _params, socket) do
    knowledge = %{
      type: Enum.random(["major", "normal", "interaction"]),
      confidence: :rand.uniform() * 0.4 + 0.6,
      x: :rand.uniform() * 600 + 100,
      y: :rand.uniform() * 400 + 200
    }

    # Push knowledge to P5.js
    socket = push_event(socket, "knowledge_gained", knowledge)

    {:noreply, socket}
  end

  def handle_event("trigger_milestone", _params, socket) do
    milestone = %{
      level: length(socket.assigns.milestones) + 1,
      name: "Knowledge Level #{length(socket.assigns.milestones) + 1}",
      achieved_at: DateTime.utc_now()
    }

    milestones = [milestone | socket.assigns.milestones]
    socket = assign(socket, :milestones, milestones)

    # Push milestone to P5.js
    socket =
      push_event(socket, "progress_updated", %{
        percentage: socket.assigns.progress_percentage,
        milestone_reached: true
      })

    {:noreply, socket}
  end

  def handle_event("update_progress", _params, socket) do
    new_progress = min(socket.assigns.progress_percentage + :rand.uniform() * 10, 100)
    socket = assign(socket, :progress_percentage, trunc(new_progress))

    # Push progress to P5.js
    socket =
      push_event(socket, "progress_updated", %{
        percentage: socket.assigns.progress_percentage
      })

    {:noreply, socket}
  end

  def handle_event("reset_pipeline", _params, socket) do
    socket =
      socket
      |> assign(:pipeline_stages, demo_pipeline_stages())
      |> assign(:flow_active, false)
      |> push_event("pipeline_reset", %{stages: demo_pipeline_stages()})

    {:noreply, socket}
  end

  # Handle P5.js events
  def handle_event("signal_selected", %{"signal" => _signal_id}, socket) do
    # Update signal selection in assigns if needed
    # This could trigger other Academy components
    {:noreply, socket}
  end

  def handle_event("node_selected", %{"node" => _node_id}, socket) do
    # Handle network node selection
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_demo_data, socket) do
    # Auto-update demo data every 3 seconds
    if socket.assigns.demo_mode do
      # Randomly trigger events
      case :rand.uniform(4) do
        1 -> send(self(), {:auto_evidence})
        2 -> send(self(), {:auto_progress})
        3 -> send(self(), {:auto_knowledge})
        _ -> nil
      end
    end

    {:noreply, socket}
  end

  def handle_info({:auto_evidence}, socket) do
    evidence = %{
      confidence: :rand.uniform() * 0.5 + 0.4,
      signal_id: if(socket.assigns.signals == [], do: "unknown", else: Enum.random(socket.assigns.signals).id),
      engagement_score: :rand.uniform() * 20 + 70,
      submission_number: System.unique_integer([:positive])
    }

    socket = push_event(socket, "evidence_recorded", evidence)
    {:noreply, socket}
  end

  def handle_info({:auto_progress}, socket) do
    new_progress = min(socket.assigns.progress_percentage + :rand.uniform() * 3, 100)
    socket = assign(socket, :progress_percentage, trunc(new_progress))

    socket =
      push_event(socket, "progress_updated", %{
        percentage: socket.assigns.progress_percentage
      })

    {:noreply, socket}
  end

  def handle_info({:auto_knowledge}, socket) do
    knowledge = %{
      type: "ambient",
      confidence: :rand.uniform() * 0.3 + 0.4,
      x: :rand.uniform() * 600 + 100,
      # Off-screen, will float up
      y: 450
    }

    socket = push_event(socket, "knowledge_gained", knowledge)
    {:noreply, socket}
  end

  ## Demo Data Helpers

  defp demo_signals do
    [
      %{id: "whois", name: "WHOIS", confidence: 0.85, risk: "high"},
      %{id: "social", name: "Social Media", confidence: 0.70, risk: "low"},
      %{id: "technical", name: "Technical", confidence: 0.60, risk: "medium"},
      %{id: "behavioral", name: "Behavioral", confidence: 0.90, risk: "high"}
    ]
  end

  defp demo_conflicts do
    [
      %{signal1: "whois", signal2: "social", severity: "high"},
      %{signal1: "technical", signal2: "behavioral", severity: "medium"}
    ]
  end

  defp demo_network_nodes do
    [
      %{id: "attacker", type: "threat", label: "Threat Actor", x: 150, y: 150},
      %{id: "victim", type: "target", label: "Target System", x: 450, y: 200},
      %{id: "infrastructure", type: "asset", label: "Infrastructure", x: 300, y: 300},
      %{id: "indicator", type: "ioc", label: "IoC", x: 500, y: 100}
    ]
  end

  defp demo_network_edges do
    [
      %{from: "attacker", to: "infrastructure", type: "uses", strength: 0.8},
      %{from: "infrastructure", to: "victim", type: "attacks", strength: 0.9},
      %{from: "victim", to: "indicator", type: "generates", strength: 0.6},
      %{from: "attacker", to: "indicator", type: "leaves", strength: 0.7}
    ]
  end

  defp demo_pipeline_stages do
    [
      %{id: "input", name: "Input", status: "completed", progress: 100},
      %{id: "process", name: "Process", status: "active", progress: 65},
      %{id: "analyze", name: "Analyze", status: "waiting", progress: 0},
      %{id: "synthesize", name: "Synthesize", status: "waiting", progress: 0},
      %{id: "output", name: "Output", status: "waiting", progress: 0}
    ]
  end

  defp demo_knowledge_points do
    [
      %{id: "k1", type: "major", confidence: 0.9, topic: "OSINT Fundamentals"},
      %{id: "k2", type: "normal", confidence: 0.7, topic: "Signal Analysis"},
      %{id: "k3", type: "normal", confidence: 0.8, topic: "Network Topology"},
      %{id: "k4", type: "interaction", confidence: 0.6, topic: "Threat Modeling"}
    ]
  end

  defp demo_milestones do
    [
      %{level: 1, name: "OSINT Basics", achieved_at: DateTime.add(DateTime.utc_now(), -3600)},
      %{level: 2, name: "Signal Correlation", achieved_at: DateTime.add(DateTime.utc_now(), -1800)}
    ]
  end
end
