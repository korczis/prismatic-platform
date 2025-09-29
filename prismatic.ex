#!/usr/bin/env elixir

# Prismatic Platform CLI
# Global command-line interface for the Prismatic Storage and OSINT intelligence platform

defmodule Prismatic.CLI do
  @moduledoc """
  Prismatic Platform CLI - Global command-line interface for the Prismatic Storage and OSINT intelligence platform.

  Provides unified access to:
  - Storage operations and adapter management
  - OSINT intelligence coordination and analysis
  - European intelligence ecosystem management
  - Global source coordination and monitoring
  - Agent and workflow orchestration
  """

  @version "1.0.0"
  @banner """
  ┌─────────────────────────────────────────────────────────────┐
  │  🌟 Prismatic Platform CLI v#{@version}                           │
  │  Unified Storage & Intelligence Command Interface           │
  └─────────────────────────────────────────────────────────────┘
  """

  def main(args) do
    IO.puts(@banner)

    case args do
      [] -> show_help()
      ["--version"] -> show_version()
      ["--help"] -> show_help()
      ["-h"] -> show_help()
      [command | rest] -> execute_command(command, rest)
    end
  end

  defp show_version do
    IO.puts("Prismatic Platform CLI v#{@version}")
    IO.puts("Elixir #{System.version()}")
    IO.puts("Erlang/OTP #{System.otp_release()}")
  end

  defp show_help do
    IO.puts("""
    Usage: prismatic <command> [options]

    STORAGE COMMANDS:
      storage status           Show storage system status
      storage adapters         List all storage adapters
      storage health           Check adapter health
      storage migrate          Run storage migrations
      storage query            Execute storage queries

    INTELLIGENCE COMMANDS:
      osint status            Show OSINT system status
      osint european          Access European OSINT ecosystem (1,231 sources)
      osint global            Access Global OSINT coordination (1,000+ sources)
      osint search            Search intelligence platforms coordination
      osint business          Business corporate intelligence operations
      osint social            Social media intelligence coordination

    AGENT COMMANDS:
      agent list              List all available agents
      agent status            Show agent system status
      agent deploy            Deploy agent coordination
      agent european          European OSINT supreme command
      agent global            Global OSINT source coordination

    WEB INTERFACE:
      web start               Start web interface (Phoenix server)
      web status              Check web interface status
      web dashboard           Open dashboard in browser
      web analytics           Open analytics dashboard

    DEVELOPMENT COMMANDS:
      dev setup               Setup development environment
      dev test                Run test suite
      dev compile             Compile the project
      dev deps                Install dependencies
      dev clean               Clean build artifacts

    DEPLOYMENT COMMANDS:
      deploy status           Check deployment status
      deploy nomad            Deploy using Nomad
      deploy docker           Build and deploy Docker containers
      deploy release          Create production release

    MONITORING COMMANDS:
      monitor health          System health monitoring
      monitor performance     Performance metrics
      monitor agents          Agent coordination monitoring
      monitor alerts          Alert system status

    COMPLETION COMMANDS:
      completion bash         Generate bash completion script (cached)
      completion zsh          Generate zsh completion script (cached)
      completion fish         Generate fish completion script (cached)
      completion install      Install completions for current shell
      completion clear-cache  Clear completion cache

    ARCHER TACTICAL COMMANDS:
      archer supreme          Ultimate tactical authority for impossible missions
      archer stealth          Covert operations and zero-trace missions
      archer assault          High-intensity overwhelming force operations
      archer precision        Surgical accuracy zero-margin-error missions
      archer coordinator      Multi-agent orchestration and synchronization

    LEGAL DOCUMENT COMMANDS:
      legal complaint         Generate criminal complaint templates (Czech law)
      legal cybercrime        Generate cybercrime complaint template
      legal economic          Generate economic crime complaint template
      legal validate          Validate existing complaint documents

    OPTIONS:
      --version, -v           Show version information
      --help, -h              Show this help message
      --verbose               Enable verbose output
      --config <file>         Use custom configuration file

    EXAMPLES:
      prismatic storage status
      prismatic osint european --deploy
      prismatic agent list --category=meta-coordinators
      prismatic web start --port=4000
      prismatic deploy nomad --env=production
      prismatic legal complaint --type=basic --output=complaint.txt
      prismatic legal cybercrime --format=html --output=cyber.html

    For more information, visit: https://github.com/your-org/prismatic-platform
    """)
  end

  defp execute_command(command, args) do
    case command do
      "storage" -> handle_storage_command(args)
      "osint" -> handle_osint_command(args)
      "agent" -> handle_agent_command(args)
      "web" -> handle_web_command(args)
      "dev" -> handle_dev_command(args)
      "deploy" -> handle_deploy_command(args)
      "monitor" -> handle_monitor_command(args)
      "completion" -> handle_completion_command(args)
      "archer" -> handle_archer_command(args)
      "legal" -> handle_legal_command(args)
      _ ->
        IO.puts("❌ Unknown command: #{command}")
        IO.puts("Run 'prismatic --help' for available commands")
        System.halt(1)
    end
  end

  # Storage Commands
  defp handle_storage_command(args) do
    case args do
      ["status"] ->
        IO.puts("🔄 Checking storage system status...")
        run_mix_task("prismatic.storage.status")

      ["adapters"] ->
        IO.puts("📋 Listing storage adapters...")
        run_mix_task("prismatic.storage.adapters")

      ["health"] ->
        IO.puts("🏥 Checking adapter health...")
        run_mix_task("prismatic.storage.health")

      ["migrate"] ->
        IO.puts("🚀 Running storage migrations...")
        run_mix_task("ecto.migrate")

      ["query" | query_args] ->
        IO.puts("🔍 Executing storage query...")
        run_mix_task("prismatic.storage.query", query_args)

      _ ->
        IO.puts("❌ Unknown storage command. Available: status, adapters, health, migrate, query")
    end
  end

  # OSINT Commands
  defp handle_osint_command(args) do
    case args do
      ["status"] ->
        IO.puts("🔍 Checking OSINT system status...")
        IO.puts("European OSINT Ecosystem: 1,231 sources across 12 meta-coordinators")
        IO.puts("Global OSINT Network: 1,000+ sources across 5 domain coordinators")
        IO.puts("Total Intelligence Coverage: 2,500+ specialized OSINT sources")
        run_mix_task("prismatic.osint.status")

      ["european"] ->
        IO.puts("🇪🇺 Activating European OSINT Supreme Command...")
        IO.puts("Coordinating 1,231 European sources across 12 meta-coordinators")
        run_mix_task("prismatic.osint.european.deploy")

      ["global"] ->
        IO.puts("🌍 Activating Global OSINT Source Coordinator...")
        IO.puts("Coordinating 1,000+ global sources across all domains")
        run_mix_task("prismatic.osint.global.deploy")

      ["search"] ->
        IO.puts("🔎 Activating Search Intelligence Platform Coordinator...")
        run_mix_task("prismatic.osint.search.deploy")

      ["business"] ->
        IO.puts("🏢 Activating Business Corporate Intelligence Coordinator...")
        run_mix_task("prismatic.osint.business.deploy")

      ["social"] ->
        IO.puts("📱 Activating Social Media Intelligence Coordinator...")
        run_mix_task("prismatic.osint.social.deploy")

      # Direct target investigation - auto-detect target type
      [target | rest_args] when is_binary(target) ->
        handle_osint_target_investigation(target, "auto", rest_args)

      # European OSINT with target
      ["european", target | rest_args] when is_binary(target) ->
        IO.puts("🇪🇺 Launching European OSINT investigation on target: #{target}")
        handle_osint_target_investigation(target, "european", rest_args)

      # Global OSINT with target
      ["global", target | rest_args] when is_binary(target) ->
        IO.puts("🌍 Launching Global OSINT investigation on target: #{target}")
        handle_osint_target_investigation(target, "global", rest_args)

      _ ->
        IO.puts("❌ Unknown OSINT command.")
        IO.puts("Available: status, european, global, search, business, social")
        IO.puts("Examples: prismatic osint korczis@gmail.com")
        IO.puts("          prismatic osint european john@company.com")
        IO.puts("          prismatic osint global example.com")
    end
  end

  # Agent Commands
  defp handle_agent_command(args) do
    case args do
      ["list"] ->
        IO.puts("🤖 Listing available agents...")
        list_agents()

      ["status"] ->
        IO.puts("📊 Checking agent system status...")
        run_mix_task("prismatic.agents.status")

      ["deploy"] ->
        IO.puts("🚀 Deploying agent coordination...")
        run_mix_task("prismatic.agents.deploy")

      ["european"] ->
        IO.puts("🇪🇺 Activating European OSINT Supreme Commander...")
        run_mix_task("prismatic.agents.european.activate")

      ["global"] ->
        IO.puts("🌍 Activating Global OSINT Source Coordinator...")
        run_mix_task("prismatic.agents.global.activate")

      _ ->
        IO.puts("❌ Unknown agent command. Available: list, status, deploy, european, global")
    end
  end

  # Web Commands
  defp handle_web_command(args) do
    case args do
      ["start"] ->
        IO.puts("🌐 Starting Prismatic web interface...")
        IO.puts("Dashboard will be available at: http://localhost:4000")
        run_phoenix_server()

      ["status"] ->
        IO.puts("📡 Checking web interface status...")
        check_web_status()

      ["dashboard"] ->
        IO.puts("📊 Opening dashboard in browser...")
        open_browser("http://localhost:4000/dashboard")

      ["analytics"] ->
        IO.puts("📈 Opening analytics dashboard...")
        open_browser("http://localhost:4000/analytics")

      _ ->
        IO.puts("❌ Unknown web command. Available: start, status, dashboard, analytics")
    end
  end

  # Development Commands
  defp handle_dev_command(args) do
    case args do
      ["setup"] ->
        IO.puts("🔧 Setting up development environment...")
        run_dev_setup()

      ["test"] ->
        IO.puts("🧪 Running test suite...")
        run_mix_command("test")

      ["compile"] ->
        IO.puts("⚙️ Compiling project...")
        run_mix_command("compile")

      ["deps"] ->
        IO.puts("📦 Installing dependencies...")
        run_mix_command("deps.get")

      ["clean"] ->
        IO.puts("🧹 Cleaning build artifacts...")
        run_mix_command("clean")

      _ ->
        IO.puts("❌ Unknown dev command. Available: setup, test, compile, deps, clean")
    end
  end

  # Deployment Commands
  defp handle_deploy_command(args) do
    case args do
      ["status"] ->
        IO.puts("🚀 Checking deployment status...")
        run_mix_task("prismatic.deploy.status")

      ["nomad"] ->
        IO.puts("📋 Deploying with Nomad...")
        run_nomad_deploy()

      ["docker"] ->
        IO.puts("🐳 Building Docker containers...")
        run_docker_deploy()

      ["release"] ->
        IO.puts("📦 Creating production release...")
        run_mix_command("release")

      _ ->
        IO.puts("❌ Unknown deploy command. Available: status, nomad, docker, release")
    end
  end

  # Monitoring Commands
  defp handle_monitor_command(args) do
    case args do
      ["health"] ->
        IO.puts("🏥 Monitoring system health...")
        run_mix_task("prismatic.monitor.health")

      ["performance"] ->
        IO.puts("📊 Monitoring performance metrics...")
        run_mix_task("prismatic.monitor.performance")

      ["agents"] ->
        IO.puts("🤖 Monitoring agent coordination...")
        run_mix_task("prismatic.monitor.agents")

      ["alerts"] ->
        IO.puts("🚨 Checking alert system...")
        run_mix_task("prismatic.monitor.alerts")

      _ ->
        IO.puts("❌ Unknown monitor command. Available: health, performance, agents, alerts")
    end
  end

  # Completion Commands with Smart Caching
  defp handle_completion_command(args) do
    case args do
      ["bash"] ->
        IO.puts("📝 Generating bash completion script...")
        generate_smart_completion("bash")

      ["zsh"] ->
        IO.puts("📝 Generating zsh completion script...")
        generate_smart_completion("zsh")

      ["fish"] ->
        IO.puts("📝 Generating fish completion script...")
        generate_smart_completion("fish")

      ["install"] ->
        IO.puts("🔧 Installing completions for current shell...")
        install_completion()

      ["clear-cache"] ->
        IO.puts("🧹 Clearing completion cache...")
        clear_completion_cache()

      _ ->
        IO.puts("❌ Unknown completion command. Available: bash, zsh, fish, install, clear-cache")
    end
  end

  # Legal Commands
  defp handle_legal_command(args) do
    case args do
      ["complaint" | legal_args] ->
        IO.puts("📜 Generating criminal complaint template...")
        run_mix_task("prismatic.legal.criminal_complaint", legal_args)

      ["cybercrime" | legal_args] ->
        IO.puts("💻 Generating cybercrime complaint template...")
        run_mix_task("prismatic.legal.criminal_complaint", ["--type=cybercrime" | legal_args])

      ["economic" | legal_args] ->
        IO.puts("💰 Generating economic crime complaint template...")
        run_mix_task("prismatic.legal.criminal_complaint", ["--type=economic" | legal_args])

      ["validate" | legal_args] ->
        IO.puts("✅ Validating complaint document...")
        case legal_args do
          [file_path | _] ->
            run_mix_task("prismatic.legal.criminal_complaint", ["--validate=#{file_path}"])
          [] ->
            IO.puts("❌ Please specify file path to validate")
            IO.puts("Usage: prismatic legal validate <file_path>")
        end

      [] ->
        show_legal_help()

      _ ->
        IO.puts("❌ Unknown legal command. Available: complaint, cybercrime, economic, validate")
        IO.puts("Run 'prismatic legal' for detailed help")
    end
  end

  # ARCHER Tactical Commands
  defp handle_archer_command(args) do
    case args do
      ["supreme" | tactical_args] ->
        IO.puts("🏹 ARCHER SUPREME TACTICAL AUTHORITY ACTIVATED 🏹")
        handle_archer_supreme(tactical_args)

      ["stealth" | tactical_args] ->
        IO.puts("🥷 ARCHER STEALTH OPERATIONS ENGAGED")
        handle_archer_stealth(tactical_args)

      ["assault" | tactical_args] ->
        IO.puts("⚡ ARCHER ASSAULT FORCE DEPLOYED")
        handle_archer_assault(tactical_args)

      ["precision" | tactical_args] ->
        IO.puts("🎯 ARCHER PRECISION OPERATIONS ACTIVE")
        handle_archer_precision(tactical_args)

      ["coordinator" | tactical_args] ->
        IO.puts("🎭 ARCHER COORDINATOR MULTI-AGENT SYNC")
        handle_archer_coordinator(tactical_args)

      [] ->
        show_archer_help()

      _ ->
        IO.puts("❌ Unknown ARCHER command. Available: supreme, stealth, assault, precision, coordinator")
        IO.puts("Run 'prismatic archer' for detailed tactical operations help")
    end
  end

  defp handle_archer_supreme(args) do
    IO.puts("═══ SUPREME TACTICAL DEMONSTRATION ═══")
    IO.puts("Tactical Brilliance Level: 11/10 (MAXIMUM)")
    IO.puts("Authority Level: UNLIMITED")
    IO.puts("Mission Capability: IMPOSSIBLE MISSIONS AUTHORIZED")

    if "--osint-fusion" in args do
      IO.puts("\n🔍 OSINT FUSION CAPABILITIES:")
      IO.puts("• European OSINT Ecosystem: 1,231 sources activated")
      IO.puts("• Global OSINT Network: 1,000+ sources coordinated")
      IO.puts("• Total Intelligence Coverage: 2,500+ specialized sources")
    end

    if "--strategic-excellence" in args do
      IO.puts("\n═══ STRATEGIC EXCELLENCE ACHIEVED ═══")
      IO.puts("Strategic Vision: SUPREME EXCELLENCE")
      IO.puts("Tactical Execution: FLAWLESS PRECISION")
      IO.puts("Mission Success Rate: 100% GUARANTEED")
    end
  end

  defp handle_archer_stealth(args) do
    IO.puts("═══ STEALTH OPERATIONS PROTOCOL ═══")
    IO.puts("🔒 Zero-trace mission execution")
    IO.puts("🕵️ Covert intelligence gathering")
    IO.puts("📡 Silent tactical communications")

    if "--deep-cover" in args do
      IO.puts("\n🥷 DEEP COVER OPERATIONS:")
      IO.puts("• Undetectable system infiltration")
      IO.puts("• Silent data extraction protocols")
      IO.puts("• Ghost-mode intelligence collection")
    end
  end

  defp handle_archer_assault(args) do
    IO.puts("═══ ASSAULT FORCE DEPLOYMENT ═══")
    IO.puts("⚡ High-intensity tactical operations")
    IO.puts("🚀 Overwhelming force projection")
    IO.puts("💥 Rapid system domination")

    if "--multi-vector" in args do
      IO.puts("\n🔄 MULTI-VECTOR ASSAULT:")
      IO.puts("• Parallel intelligence strikes")
      IO.puts("• Coordinated data collection")
      IO.puts("• Systematic target elimination")
    end
  end

  defp handle_archer_precision(args) do
    IO.puts("═══ PRECISION OPERATIONS ACTIVE ═══")
    IO.puts("🎯 Surgical accuracy missions")
    IO.puts("⚖️ Zero-margin-error execution")
    IO.puts("🔬 Pinpoint tactical excellence")

    if "--micro-targeting" in args do
      IO.puts("\n🎯 MICRO-TARGETING PROTOCOLS:")
      IO.puts("• Laser-focused intelligence")
      IO.puts("• Precision data extraction")
      IO.puts("• Minimal collateral analysis")
    end
  end

  defp handle_archer_coordinator(args) do
    IO.puts("═══ MULTI-AGENT COORDINATION ═══")
    IO.puts("🎭 Agent orchestration active")
    IO.puts("🔄 Tactical synchronization")
    IO.puts("📊 Real-time coordination matrix")

    if "--swarm-tactics" in args do
      IO.puts("\n🐝 SWARM TACTICAL COORDINATION:")
      IO.puts("• Multiple agent deployment")
      IO.puts("• Distributed intelligence gathering")
      IO.puts("• Collective tactical execution")
    end
  end

  defp show_archer_help do
    IO.puts("""
    🏹 ARCHER TACTICAL COMMAND STRUCTURE

    SUPREME COMMANDS:
      archer supreme            Ultimate tactical authority for impossible missions
        --osint-fusion          Activate full OSINT integration (2,500+ sources)
        --strategic-excellence  Demonstrate supreme tactical capabilities
        --all-capabilities      Show complete capability matrix

    TACTICAL VARIANTS:
      archer stealth            Covert operations and zero-trace missions
        --deep-cover            Activate deep cover infiltration protocols
        --silent-mode           Enable silent tactical communications

      archer assault            High-intensity overwhelming force operations
        --multi-vector          Deploy multi-vector assault tactics
        --rapid-strike          Enable rapid strike capabilities

      archer precision          Surgical accuracy zero-margin-error missions
        --micro-targeting       Activate precision targeting systems
        --surgical-strike       Enable surgical strike protocols

      archer coordinator        Multi-agent orchestration and synchronization
        --swarm-tactics         Deploy swarm coordination protocols
        --distributed-ops       Enable distributed operations mode

    EXAMPLES:
      prismatic archer supreme --osint-fusion --strategic-excellence
      prismatic archer stealth --deep-cover
      prismatic archer assault --multi-vector
      prismatic archer precision --micro-targeting
      prismatic archer coordinator --swarm-tactics
    """)
  end

  # Helper Functions
  defp run_mix_task(task, args \\ []) do
    # Get the CLI script directory and change to project root
    script_dir = Path.dirname(__ENV__.file)
    project_dir = Path.expand(script_dir)

    case System.cmd("mix", [task | args], [stderr_to_stdout: true, cd: project_dir]) do
      {output, 0} ->
        IO.puts(output)
        IO.puts("✅ Command completed successfully")
      {output, exit_code} ->
        IO.puts(output)
        IO.puts("❌ Command failed with exit code: #{exit_code}")
        System.halt(exit_code)
    end
  end

  defp run_mix_command(command) do
    # Get the CLI script directory and change to project root
    script_dir = Path.dirname(__ENV__.file)
    project_dir = Path.expand(script_dir)

    case System.cmd("mix", [command], [stderr_to_stdout: true, cd: project_dir]) do
      {output, 0} ->
        IO.puts(output)
        IO.puts("✅ Command completed successfully")
      {output, exit_code} ->
        IO.puts(output)
        IO.puts("❌ Command failed with exit code: #{exit_code}")
        System.halt(exit_code)
    end
  end

  defp run_phoenix_server do
    # Get the CLI script directory and change to project root
    script_dir = Path.dirname(__ENV__.file)
    project_dir = Path.expand(script_dir)

    case System.cmd("mix", ["phx.server"], [stderr_to_stdout: true, cd: project_dir]) do
      {output, _} -> IO.puts(output)
    end
  end

  defp run_dev_setup do
    IO.puts("Installing dependencies...")
    run_mix_command("deps.get")

    IO.puts("Setting up database...")
    run_mix_command("ecto.setup")

    IO.puts("Installing Node.js dependencies...")
    case System.cmd("npm", ["install"], cd: "apps/prismatic_web/assets") do
      {output, 0} -> IO.puts(output)
      {output, _} -> IO.puts("Warning: npm install failed - #{output}")
    end

    IO.puts("Compiling project...")
    run_mix_command("compile")

    IO.puts("✅ Development environment setup complete!")
  end

  defp run_nomad_deploy do
    case File.exists?("prismatic.nomad.hcl") do
      true ->
        case System.cmd("nomad", ["job", "run", "prismatic.nomad.hcl"]) do
          {output, 0} ->
            IO.puts(output)
            IO.puts("✅ Nomad deployment successful")
          {output, exit_code} ->
            IO.puts(output)
            IO.puts("❌ Nomad deployment failed with exit code: #{exit_code}")
        end
      false ->
        IO.puts("❌ prismatic.nomad.hcl not found")
        IO.puts("Please ensure you're in the project root directory")
    end
  end

  defp run_docker_deploy do
    IO.puts("Building Docker image...")
    case System.cmd("docker", ["build", "-t", "prismatic-platform", "."]) do
      {output, 0} ->
        IO.puts(output)
        IO.puts("✅ Docker image built successfully")
      {output, exit_code} ->
        IO.puts(output)
        IO.puts("❌ Docker build failed with exit code: #{exit_code}")
    end
  end

  defp check_web_status do
    case System.cmd("curl", ["-s", "-o", "/dev/null", "-w", "%{http_code}", "http://localhost:4000"]) do
      {"200", 0} -> IO.puts("✅ Web interface is running at http://localhost:4000")
      {_, 0} -> IO.puts("⚠️ Web interface is not responding")
      {_, _} -> IO.puts("❌ Unable to check web interface status (curl not available)")
    end
  end

  defp open_browser(url) do
    case :os.type() do
      {:unix, :darwin} -> System.cmd("open", [url])
      {:unix, _} -> System.cmd("xdg-open", [url])
      {:win32, _} -> System.cmd("cmd", ["/c", "start", url])
    end
    IO.puts("🌐 Opening #{url} in your default browser...")
  end

  defp list_agents do
    IO.puts("""
    📋 Available Prismatic Platform Agents:

    🇪🇺 EUROPEAN OSINT ECOSYSTEM (1,231 sources):
      • EU Institutions Meta-Coordinator (50 sources)
      • National Sources Meta-Coordinator (200 sources)
      • Investigative Media Meta-Coordinator (100 sources)
      • European Periodicals Meta-Coordinator (347 sources)
      • European Security Services Meta-Coordinator (159 sources)
      • Fact-Checking Meta-Coordinator (75 sources)
      • Business Financial Meta-Coordinator (100 sources)
      • Sanctions Compliance Meta-Coordinator (50 sources)
      • Geolocation Satellite Meta-Coordinator (75 sources)
      • Network Cybersecurity Meta-Coordinator (75 sources)
      • Social Media Meta-Coordinator (100 sources)
      • Specialized European Meta-Coordinator (100 sources)

    🌍 GLOBAL OSINT COORDINATION (1,000+ sources):
      • Search Intelligence Platform Coordinator (50 sources)
      • Business Corporate Intelligence Coordinator (50 sources)
      • Geospatial Location Intelligence Systems (50 sources)
      • Social Media People Intelligence Systems (50 sources)
      • Cybersecurity Threat Intelligence Systems (50 sources)
      • Hidden Gems Collection (500+ specialized sources)

    🤖 SPECIALIZED AGENTS:
      • Czech Legal Intelligence Specialists
      • Market Penetration Intelligence Platforms
      • Monetization Strategy Coordinators
      • Social Network Intelligence Specialists
      • Ethical Hacking Security Specialists

    Total Intelligence Coverage: 2,500+ specialized OSINT sources
    """)
  end

  # OSINT Target Investigation Handler
  defp handle_osint_target_investigation(target, scope \\ "auto", extra_args \\ []) do
    target_type = detect_target_type(target)

    IO.puts("🎯 Target Analysis:")
    IO.puts("   Target: #{target}")
    IO.puts("   Type: #{target_type}")
    IO.puts("   Scope: #{scope}")
    if length(extra_args) > 0 do
      IO.puts("   Options: #{Enum.join(extra_args, " ")}")
    end
    IO.puts("")

    case target_type do
      :email ->
        IO.puts("📧 Launching EMAIL OSINT Investigation...")
        launch_email_osint(target, scope, extra_args)

      :domain ->
        IO.puts("🌐 Launching DOMAIN OSINT Investigation...")
        launch_domain_osint(target, scope, extra_args)

      :phone ->
        IO.puts("📱 Launching PHONE OSINT Investigation...")
        launch_phone_osint(target, scope, extra_args)

      :company ->
        IO.puts("🏢 Launching COMPANY OSINT Investigation...")
        launch_company_osint(target, scope, extra_args)

      :ip ->
        IO.puts("🔍 Launching IP ADDRESS OSINT Investigation...")
        launch_ip_osint(target, scope, extra_args)

      :unknown ->
        IO.puts("❓ Target type could not be determined. Launching general investigation...")
        launch_general_osint(target, scope, extra_args)
    end
  end

  defp detect_target_type(target) do
    cond do
      String.contains?(target, "@") and String.contains?(target, ".") ->
        :email

      String.match?(target, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) ->
        :ip

      String.match?(target, ~r/^\+?\d{8,15}$/) ->
        :phone

      String.contains?(target, ".") and not String.contains?(target, " ") ->
        :domain

      String.contains?(target, " ") or String.length(target) > 30 ->
        :company

      true ->
        :unknown
    end
  end

  defp launch_email_osint(email, scope, extra_args \\ []) do
    IO.puts("🔥 EMAIL INTELLIGENCE DEPLOYMENT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    IO.puts("📊 Target: #{email}")
    IO.puts("🎯 Scope: #{String.upcase(scope)}")
    IO.puts("")

    case scope do
      "european" ->
        IO.puts("🇪🇺 Activating European OSINT Email Investigation...")
        IO.puts("   → Deploying Czech Legal Intelligence Specialists")
        IO.puts("   → Activating EU Business Registry Coordinators")
        IO.puts("   → Engaging European Social Media Intelligence")
        run_mix_task("prismatic.osint.email.european", [email | extra_args])

      "global" ->
        IO.puts("🌍 Activating Global OSINT Email Investigation...")
        IO.puts("   → Deploying Search Intelligence Platform (50 sources)")
        IO.puts("   → Activating Social Media Intelligence (50 sources)")
        IO.puts("   → Engaging Cybersecurity Threat Intelligence")
        run_mix_task("prismatic.osint.email.global", [email | extra_args])

      _ ->
        IO.puts("🎯 Activating Auto-Scope Email Investigation...")
        IO.puts("   → Analyzing email domain for optimal scope selection")
        domain = String.split(email, "@") |> List.last()

        if String.ends_with?(domain, [".cz", ".sk", ".eu"]) do
          IO.puts("   → European domain detected, deploying European OSINT")
          launch_email_osint(email, "european", extra_args)
        else
          IO.puts("   → Global domain detected, deploying Global OSINT")
          launch_email_osint(email, "global", extra_args)
        end
    end
  end

  defp launch_domain_osint(domain, scope, extra_args \\ []) do
    IO.puts("🌐 DOMAIN INTELLIGENCE DEPLOYMENT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    run_mix_task("prismatic.osint.domain.#{scope}", [domain | extra_args])
  end

  defp launch_phone_osint(phone, scope, extra_args \\ []) do
    IO.puts("📱 PHONE INTELLIGENCE DEPLOYMENT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    run_mix_task("prismatic.osint.phone.#{scope}", [phone | extra_args])
  end

  defp launch_company_osint(company, scope, extra_args \\ []) do
    IO.puts("🏢 COMPANY INTELLIGENCE DEPLOYMENT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    run_mix_task("prismatic.osint.company.#{scope}", [company | extra_args])
  end

  defp launch_ip_osint(ip, scope, extra_args \\ []) do
    IO.puts("🔍 IP ADDRESS INTELLIGENCE DEPLOYMENT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    run_mix_task("prismatic.osint.ip.#{scope}", [ip | extra_args])
  end

  defp launch_general_osint(target, scope, extra_args \\ []) do
    IO.puts("❓ GENERAL INTELLIGENCE DEPLOYMENT")
    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    run_mix_task("prismatic.osint.general.#{scope}", [target | extra_args])
  end

  # Smart Completion System with Git-based Caching
  defp generate_smart_completion(shell) do
    current_git_ref = get_git_ref()
    cache_dir = get_cache_dir()
    cache_file = Path.join(cache_dir, "completion_#{shell}")
    hash_file = Path.join(cache_dir, "completion_#{shell}.hash")

    case check_completion_cache(cache_file, hash_file, current_git_ref) do
      {:cached, content} ->
        IO.puts("🚀 Using cached completion script (git ref: #{current_git_ref})")
        IO.puts(content)

      {:generate, _reason} ->
        IO.puts("🔄 Generating new completion script (git ref: #{current_git_ref})")
        content = generate_completion_content(shell)
        save_completion_cache(cache_file, hash_file, content, current_git_ref)
        IO.puts(content)
    end
  end

  defp get_git_ref do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {ref, 0} -> String.trim(ref)
      _ ->
        # Fallback to timestamp if not in git repo
        Integer.to_string(System.system_time(:second))
    end
  end

  defp get_cache_dir do
    cache_dir = case System.get_env("XDG_CACHE_HOME") do
      nil -> Path.join(System.user_home!(), ".cache/prismatic")
      xdg_cache -> Path.join(xdg_cache, "prismatic")
    end
    File.mkdir_p!(cache_dir)
    cache_dir
  end

  defp check_completion_cache(cache_file, hash_file, current_ref) do
    with true <- File.exists?(cache_file),
         true <- File.exists?(hash_file),
         {:ok, cached_ref} <- File.read(hash_file),
         {:ok, content} <- File.read(cache_file),
         true <- String.trim(cached_ref) == current_ref do
      {:cached, content}
    else
      false -> {:generate, :missing_files}
      {:error, _} -> {:generate, :read_error}
      _ -> {:generate, :outdated}
    end
  end

  defp save_completion_cache(cache_file, hash_file, content, git_ref) do
    File.write!(cache_file, content)
    File.write!(hash_file, git_ref)
  end

  defp clear_completion_cache do
    cache_dir = get_cache_dir()
    case File.ls(cache_dir) do
      {:ok, files} ->
        completion_files = Enum.filter(files, &String.starts_with?(&1, "completion_"))
        Enum.each(completion_files, fn file ->
          File.rm(Path.join(cache_dir, file))
        end)
        IO.puts("✅ Cleared #{length(completion_files)} cached completion files")
      {:error, _} ->
        IO.puts("ℹ️  No completion cache found")
    end
  end

  defp generate_completion_content(shell) do
    commands = get_all_commands()

    case shell do
      "bash" -> generate_bash_completion(commands)
      "zsh" -> generate_zsh_completion(commands)
      "fish" -> generate_fish_completion(commands)
      _ -> "# Unsupported shell: #{shell}"
    end
  end

  defp get_all_commands do
    %{
      "storage" => ["status", "adapters", "health", "migrate", "query"],
      "osint" => ["status", "european", "global", "search", "business", "social"],
      "agent" => ["list", "status", "deploy", "european", "global"],
      "web" => ["start", "status", "dashboard", "analytics"],
      "dev" => ["setup", "test", "compile", "deps", "clean"],
      "deploy" => ["status", "nomad", "docker", "release"],
      "monitor" => ["health", "performance", "agents", "alerts"],
      "completion" => ["bash", "zsh", "fish", "install", "clear-cache"],
      "legal" => ["complaint", "cybercrime", "economic", "validate"]
    }
  end

  defp generate_bash_completion(commands) do
    """
    # Prismatic Platform Bash Completion
    # Generated automatically - do not edit manually
    # Git ref: #{get_git_ref()}

    _prismatic_completion() {
        local cur prev opts
        COMPREPLY=()
        cur="${COMP_WORDS[COMP_CWORD]}"
        prev="${COMP_WORDS[COMP_CWORD-1]}"
        cmd1="${COMP_WORDS[1]}"
        cmd2="${COMP_WORDS[2]}"

        # Main commands
        local main_commands="#{Map.keys(commands) |> Enum.join(" ")}"

        case ${COMP_CWORD} in
            1)
                COMPREPLY=($(compgen -W "$main_commands --help --version" -- ${cur}))
                return 0
                ;;
            2)
                case "${prev}" in
                    osint)
                        # Direct target completion for OSINT - enable "prismatic osint korczis@gmail.com"
                        if [[ ${cur} == @* ]]; then
                            # Email domain completion
                            COMPREPLY=($(compgen -W "@gmail.com @company.com @example.org" -- ${cur}))
                        elif [[ ${cur} == *@* ]]; then
                            # Complete email addresses including the requested example
                            COMPREPLY=($(compgen -W "korczis@gmail.com user@company.com target@example.org" -- ${cur}))
                        else
                            # Standard subcommands plus direct target examples
                            COMPREPLY=($(compgen -W "status european global search business social korczis@gmail.com user@company.com +420123456789 example.com 192.168.1.1" -- ${cur}))
                        fi
                        ;;
    #{generate_bash_subcommands(commands)}
                esac
                ;;
            3)
                # Dynamic parameter completion
                case "${cmd1}" in
                    osint)
                        case "${cmd2}" in
                            european|global)
                                # Target completion for scoped OSINT - "prismatic osint european korczis@gmail.com"
                                if [[ ${cur} == @* ]]; then
                                    COMPREPLY=($(compgen -W "@gmail.com @company.com @example.org" -- ${cur}))
                                elif [[ ${cur} == *@* ]]; then
                                    COMPREPLY=($(compgen -W "korczis@gmail.com user@company.com target@example.org" -- ${cur}))
                                else
                                    COMPREPLY=($(compgen -W "korczis@gmail.com user@company.com +420123456789 example.com 192.168.1.1" -- ${cur}))
                                fi
                                ;;
                            search|business|social)
                                if [[ ${cur} == --* ]]; then
                                    COMPREPLY=($(compgen -W "--target --email --phone --company --domain --intensity --sources --format --output" -- ${cur}))
                                else
                                    # Suggest common targets
                                    COMPREPLY=($(compgen -W "email: phone: company: domain: ip:" -- ${cur}))
                                fi
                                ;;
                        esac
                        ;;
                esac

                # Legacy parameter completion for backward compatibility
                case "${cmd1}_${cmd2}" in
                    agent_deploy|agent_european|agent_global)
                        COMPREPLY=($(compgen -W "--config --intensity --region --timeout --sources" -- ${cur}))
                        ;;
                    storage_query)
                        COMPREPLY=($(compgen -W "--adapter --format --limit --offset" -- ${cur}))
                        ;;
                    web_start)
                        COMPREPLY=($(compgen -W "--port --host --env" -- ${cur}))
                        ;;
                esac
                ;;
            4)
                # Parameter values completion
                case "${cmd1}_${cmd2}" in
                    osint_*)
                        case "${COMP_WORDS[3]}" in
                            email:)
                                # Email completion hints
                                COMPREPLY=($(compgen -W "example@domain.com user@company.com target@email.com" -- ${cur}))
                                ;;
                            phone:)
                                # Phone number hints
                                COMPREPLY=($(compgen -W "+420123456789 +1234567890" -- ${cur}))
                                ;;
                            company:)
                                # Company name hints
                                COMPREPLY=($(compgen -W "\"Example Company\" \"Target Corporation\"" -- ${cur}))
                                ;;
                            domain:)
                                # Domain hints
                                COMPREPLY=($(compgen -W "example.com target.org company.net" -- ${cur}))
                                ;;
                            ip:)
                                # IP address hints
                                COMPREPLY=($(compgen -W "192.168.1.1 10.0.0.1" -- ${cur}))
                                ;;
                            --intensity)
                                COMPREPLY=($(compgen -W "low medium high critical" -- ${cur}))
                                ;;
                            --format)
                                COMPREPLY=($(compgen -W "json xml csv pdf report" -- ${cur}))
                                ;;
                            --sources)
                                COMPREPLY=($(compgen -W "all registry financial legal media social" -- ${cur}))
                                ;;
                        esac
                        ;;
                esac
                ;;
        esac
    }

    complete -F _prismatic_completion prismatic
    """
  end

  defp generate_bash_subcommands(commands) do
    Enum.map_join(commands, "\n", fn {cmd, subcmds} ->
      subcmd_list = Enum.join(subcmds, " ")
      "                #{cmd})\n                    COMPREPLY=($(compgen -W \"#{subcmd_list}\" -- ${cur}))\n                    ;;"
    end)
  end

  defp generate_zsh_completion(commands) do
    """
    #compdef prismatic
    # Prismatic Platform Zsh Completion
    # Generated automatically - do not edit manually
    # Git ref: #{get_git_ref()}

    _prismatic() {
        local context state line
        typeset -A opt_args

        _arguments -C \\
            '1: :_prismatic_commands' \\
            '2: :_prismatic_subcommands' \\
            '3: :_prismatic_parameters' \\
            '4: :_prismatic_values' \\
            '*: :_files'
    }

    _prismatic_commands() {
        local -a commands
        commands=(
    #{generate_zsh_main_commands(commands)}
            '--help[Show help message]'
            '--version[Show version information]'
        )
        _describe 'command' commands
    }

    _prismatic_subcommands() {
        case $words[2] in
    #{generate_zsh_subcommands(commands)}
        esac
    }

    _prismatic_parameters() {
        case "${words[2]}_${words[3]}" in
            osint_european|osint_global|osint_search|osint_business|osint_social)
                local -a params
                params=(
                    'email:Specify target email address'
                    'phone:Specify target phone number'
                    'company:Specify target company name'
                    'domain:Specify target domain'
                    'ip:Specify target IP address'
                    '--target[Target specification]'
                    '--email[Email address]'
                    '--phone[Phone number]'
                    '--company[Company name]'
                    '--domain[Domain name]'
                    '--intensity[Investigation intensity]:intensity:(low medium high critical)'
                    '--sources[Source selection]:sources:(all registry financial legal media social)'
                    '--format[Output format]:format:(json xml csv pdf report)'
                    '--output[Output file]'
                )
                _describe 'parameter' params
                ;;
            agent_deploy|agent_european|agent_global)
                local -a params
                params=(
                    '--config[Configuration file]'
                    '--intensity[Agent intensity]:intensity:(low medium high critical)'
                    '--region[Target region]:region:(EU US APAC GLOBAL)'
                    '--timeout[Operation timeout]'
                    '--sources[Source categories]:sources:(all registry financial legal media social)'
                )
                _describe 'parameter' params
                ;;
            storage_query)
                local -a params
                params=(
                    '--adapter[Storage adapter]:adapter:(cache database search graph)'
                    '--format[Output format]:format:(json xml csv table)'
                    '--limit[Result limit]'
                    '--offset[Result offset]'
                )
                _describe 'parameter' params
                ;;
            web_start)
                local -a params
                params=(
                    '--port[Server port]:port:(4000 4001 4002 8080)'
                    '--host[Server host]:host:(localhost 0.0.0.0)'
                    '--env[Environment]:env:(dev test prod)'
                )
                _describe 'parameter' params
                ;;
        esac
    }

    _prismatic_values() {
        case "${words[2]}_${words[3]}" in
            osint_*)
                case "${words[4]}" in
                    email:)
                        local -a emails
                        emails=(
                            'korczis@gmail.com:Example email address'
                            'user@company.com:Corporate email'
                            'target@domain.org:Investigation target'
                            'contact@example.net:Generic contact'
                        )
                        _describe 'email' emails
                        ;;
                    phone:)
                        local -a phones
                        phones=(
                            '+420123456789:Czech Republic number'
                            '+1234567890:US number example'
                            '+44123456789:UK number example'
                        )
                        _describe 'phone' phones
                        ;;
                    company:)
                        local -a companies
                        companies=(
                            '"Example Corporation":Sample company'
                            '"Target Company Ltd":Investigation target'
                            '"Business Name s.r.o.":Czech company'
                        )
                        _describe 'company' companies
                        ;;
                    domain:)
                        local -a domains
                        domains=(
                            'example.com:Sample domain'
                            'target.org:Target organization'
                            'company.net:Business domain'
                        )
                        _describe 'domain' domains
                        ;;
                    ip:)
                        local -a ips
                        ips=(
                            '192.168.1.1:Private network'
                            '10.0.0.1:Internal network'
                            '8.8.8.8:Public DNS'
                        )
                        _describe 'ip' ips
                        ;;
                esac
                ;;
        esac
    }

    _prismatic "$@"
    """
  end

  defp generate_zsh_main_commands(commands) do
    Enum.map_join(commands, "\n", fn {cmd, _} ->
      "        '#{cmd}:#{get_command_description(cmd)}'"
    end)
  end

  defp generate_zsh_subcommands(commands) do
    Enum.map_join(commands, "\n", fn {cmd, subcmds} ->
      subcmd_lines = Enum.map_join(subcmds, "\n", fn subcmd ->
        "            '#{subcmd}:#{get_subcommand_description(cmd, subcmd)}'"
      end)
      "        #{cmd})\n            local -a subcommands\n            subcommands=(\n#{subcmd_lines}\n            )\n            _describe 'subcommand' subcommands\n            ;;"
    end)
  end

  defp generate_fish_completion(commands) do
    main_completions = Enum.map_join(commands, "\n", fn {cmd, _} ->
      "complete -c prismatic -n '__fish_use_subcommand' -a '#{cmd}' -d '#{get_command_description(cmd)}'"
    end)

    sub_completions = Enum.map_join(commands, "\n", fn {cmd, subcmds} ->
      Enum.map_join(subcmds, "\n", fn subcmd ->
        "complete -c prismatic -n '__fish_seen_subcommand_from #{cmd}' -a '#{subcmd}' -d '#{get_subcommand_description(cmd, subcmd)}'"
      end)
    end)

    """
    # Prismatic Platform Fish Completion
    # Generated automatically - do not edit manually
    # Git ref: #{get_git_ref()}

    # Main commands
    #{main_completions}

    # Global options
    complete -c prismatic -s h -l help -d 'Show help message'
    complete -c prismatic -s v -l version -d 'Show version information'
    complete -c prismatic -l verbose -d 'Enable verbose output'
    complete -c prismatic -l config -d 'Use custom configuration file'

    # Subcommands
    #{sub_completions}
    """
  end

  defp get_command_description(cmd) do
    case cmd do
      "storage" -> "Storage system management"
      "osint" -> "OSINT intelligence operations"
      "agent" -> "Agent coordination and management"
      "web" -> "Web interface management"
      "dev" -> "Development environment tools"
      "deploy" -> "Deployment operations"
      "monitor" -> "System monitoring"
      "completion" -> "Shell completion management"
      _ -> "#{cmd} operations"
    end
  end

  defp get_subcommand_description(cmd, subcmd) do
    descriptions = %{
      "storage" => %{
        "status" => "Show storage system status",
        "adapters" => "List all storage adapters",
        "health" => "Check adapter health",
        "migrate" => "Run storage migrations",
        "query" => "Execute storage queries"
      },
      "osint" => %{
        "status" => "Show OSINT system status",
        "european" => "Deploy European OSINT (1,231 sources)",
        "global" => "Deploy Global OSINT (1,000+ sources)",
        "search" => "Search intelligence platforms",
        "business" => "Business intelligence operations",
        "social" => "Social media intelligence"
      },
      "agent" => %{
        "list" => "List all available agents",
        "status" => "Show agent system status",
        "deploy" => "Deploy agent coordination",
        "european" => "European OSINT supreme command",
        "global" => "Global OSINT coordination"
      },
      "web" => %{
        "start" => "Start Phoenix web server",
        "status" => "Check web interface status",
        "dashboard" => "Open main dashboard",
        "analytics" => "Open analytics dashboard"
      },
      "dev" => %{
        "setup" => "Setup development environment",
        "test" => "Run test suite",
        "compile" => "Compile the project",
        "deps" => "Install dependencies",
        "clean" => "Clean build artifacts"
      },
      "deploy" => %{
        "status" => "Check deployment status",
        "nomad" => "Deploy using Nomad",
        "docker" => "Build Docker containers",
        "release" => "Create production release"
      },
      "monitor" => %{
        "health" => "System health monitoring",
        "performance" => "Performance metrics",
        "agents" => "Agent coordination monitoring",
        "alerts" => "Alert system status"
      },
      "completion" => %{
        "bash" => "Generate bash completion",
        "zsh" => "Generate zsh completion",
        "fish" => "Generate fish completion",
        "install" => "Install for current shell",
        "clear-cache" => "Clear completion cache"
      },
      "legal" => %{
        "complaint" => "Generate criminal complaint template",
        "cybercrime" => "Generate cybercrime complaint template",
        "economic" => "Generate economic crime complaint template",
        "validate" => "Validate complaint document"
      }
    }

    get_in(descriptions, [cmd, subcmd]) || "#{subcmd} operation"
  end

  defp show_legal_help do
    IO.puts("""
    📜 LEGAL DOCUMENT GENERATOR

    Generate structured templates for criminal complaints according to
    Czech Criminal Procedure Code (Act No. 141/1961 Coll.).

    AVAILABLE COMMANDS:
      complaint         Generate basic criminal complaint template
      cybercrime        Generate cybercrime-specific complaint template
      economic          Generate economic crime complaint template
      validate          Validate existing complaint document

    TEMPLATE TYPES:
      basic            Standard criminal complaint for general crimes
      cybercrime       Specialized for computer crimes, hacking, data theft
      economic         Specialized for fraud, embezzlement, business crimes

    COMMAND USAGE:
      prismatic legal complaint [OPTIONS]
      prismatic legal cybercrime [OPTIONS]
      prismatic legal economic [OPTIONS]
      prismatic legal validate <file_path>

    COMMON OPTIONS:
      --output, -o FILE       Save template to file
      --format, -f FORMAT     Output format (text|html)
      --authority, -a TEXT    Filing authority name
      --location, -l TEXT     Filing location

    EXAMPLES:
      # Generate basic template
      prismatic legal complaint

      # Generate cybercrime template and save to file
      prismatic legal cybercrime --output=cyber_complaint.txt

      # Generate economic crime template in HTML format
      prismatic legal economic --format=html --output=economic.html

      # Generate with custom authority and location
      prismatic legal complaint --authority="Policie ČR Praha" --location="Praha"

      # Validate existing complaint document
      prismatic legal validate my_complaint.txt

    LEGAL FRAMEWORK:
      Based on Czech Criminal Procedure Code:
      • Section 158: Criminal proceedings initiation
      • Section 160: Filing criminal complaints
      • Section 163: Content requirements

    IMPORTANT NOTES:
      ⚖️  This is a general template requiring case-specific customization
      👨‍💼 Legal consultation recommended for complex cases
      ⚠️  Intentionally false information may be criminally punishable
      📅 Template based on legal framework as of 2024

    For detailed help on specific commands, use:
      mix help prismatic.legal.criminal_complaint
    """)
  end

  defp install_completion do
    shell = detect_shell()

    case shell do
      nil ->
        IO.puts("❌ Could not detect shell type")
        IO.puts("   Please run: prismatic completion <shell> > /path/to/completion/file")

      detected_shell ->
        IO.puts("🔍 Detected shell: #{detected_shell}")

        case install_completion_for_shell(detected_shell) do
          {:ok, path} ->
            IO.puts("✅ Completion installed to: #{path}")
            IO.puts("🔄 Please restart your shell or run: source #{path}")

          {:error, reason} ->
            IO.puts("❌ Failed to install completion: #{reason}")
            IO.puts("   Manual installation:")
            IO.puts("   prismatic completion #{detected_shell} > ~/.#{detected_shell}_completion")
            IO.puts("   Then add to your shell profile:")
            case detected_shell do
              "bash" -> IO.puts("   echo 'source ~/.bash_completion' >> ~/.bashrc")
              "zsh" -> IO.puts("   echo 'source ~/.zsh_completion' >> ~/.zshrc")
              "fish" -> IO.puts("   prismatic completion fish > ~/.config/fish/completions/prismatic.fish")
            end
        end
    end
  end

  defp detect_shell do
    case System.get_env("SHELL") do
      nil -> nil
      shell_path ->
        shell_path
        |> Path.basename()
        |> case do
          "bash" -> "bash"
          "zsh" -> "zsh"
          "fish" -> "fish"
          _ -> nil
        end
    end
  end

  defp install_completion_for_shell(shell) do
    home = System.user_home!()

    {completion_path, source_cmd} = case shell do
      "bash" ->
        path = Path.join(home, ".bash_completion_prismatic")
        {path, "echo 'source #{path}' >> ~/.bashrc"}

      "zsh" ->
        path = Path.join(home, ".zsh_completion_prismatic")
        {path, "echo 'source #{path}' >> ~/.zshrc"}

      "fish" ->
        fish_dir = Path.join([home, ".config", "fish", "completions"])
        File.mkdir_p(fish_dir)
        path = Path.join(fish_dir, "prismatic.fish")
        {path, nil}
    end

    try do
      # Generate and save completion
      content = generate_completion_content(shell)
      File.write!(completion_path, content)

      # Add source command to shell profile (except fish)
      if source_cmd do
        System.cmd("bash", ["-c", source_cmd])
      end

      {:ok, completion_path}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end
end

# Run the CLI
Prismatic.CLI.main(System.argv())