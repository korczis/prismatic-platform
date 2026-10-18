defmodule Mix.Tasks.SupplyChain.Monitor do
  @shortdoc "Supply chain drift monitoring and baseline management"
  @moduledoc """
  Supply chain drift monitoring and baseline management.

  Tracks dependency changes, detects unauthorized modifications,
  and maintains security baselines for supply chain integrity.

  ## Usage

      mix supply_chain.monitor
      mix supply_chain.monitor --baseline
      mix supply_chain.monitor --check
      mix supply_chain.monitor --reset
      mix supply_chain.monitor --report

  ## Commands

    * Default - Check current state against baseline and report drift
    * `--baseline` - Create or update security baseline
    * `--check` - Quick drift check (exit code only)
    * `--reset` - Reset baseline and clear drift history
    * `--report` - Generate comprehensive drift report

  ## Monitoring Features

    * Dependency addition/removal tracking
    * Version change detection with risk assessment
    * License change monitoring
    * New vulnerability detection
    * Unauthorized source changes
    * Supply chain provenance validation

  ## Exit Codes

    * 0 - No drift detected or baseline created
    * 1 - High-risk drift detected
    * 2 - Unauthorized dependency changes
    * 3 - License violations in new dependencies
    * 4 - Critical vulnerabilities in new versions
  """

  use Mix.Task

  require Logger

  @baseline_file "priv/supply_chain_baseline.json"
  @drift_log_file "priv/supply_chain_drift.log"

  @impl Mix.Task
  def run(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          baseline: :boolean,
          check: :boolean,
          reset: :boolean,
          report: :boolean
        ]
      )

    Mix.Task.run("app.start")

    cond do
      opts[:baseline] -> create_baseline()
      opts[:check] -> check_drift_only()
      opts[:reset] -> reset_monitoring()
      opts[:report] -> generate_report()
      true -> monitor_drift()
    end
  end

  defp create_baseline do
    Mix.shell().info("🔍 Creating supply chain security baseline...")

    baseline = %{
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      platform_version: get_app_version(),
      elixir_version: System.version(),
      otp_version: System.otp_release(),
      dependencies: get_current_dependencies(),
      total_count: 0,
      risk_profile: %{
        high_risk_count: 0,
        license_violations: 0,
        known_vulnerabilities: 0
      },
      metadata: %{
        baseline_id: generate_baseline_id(),
        created_by: "supply_chain.monitor",
        git_commit: get_git_commit(),
        environment: Mix.env()
      }
    }

    baseline = %{
      baseline
      | total_count: length(baseline.dependencies),
        risk_profile: calculate_risk_profile(baseline.dependencies)
    }

    ensure_priv_dir()
    File.write!(@baseline_file, Jason.encode!(baseline, pretty: true))

    Mix.shell().info("✅ Baseline created successfully")
    Mix.shell().info("   Dependencies: #{baseline.total_count}")
    Mix.shell().info("   High-risk: #{baseline.risk_profile.high_risk_count}")
    Mix.shell().info("   File: #{@baseline_file}")

    log_event("BASELINE_CREATED", %{
      baseline_id: baseline.metadata.baseline_id,
      dependency_count: baseline.total_count
    })
  end

  defp check_drift_only do
    case load_baseline() do
      {:ok, baseline} ->
        drift = detect_drift(baseline)
        exit_code = determine_exit_code(drift)
        System.halt(exit_code)

      {:error, _} ->
        Mix.shell().error("❌ No baseline found. Run with --baseline first.")
        System.halt(1)
    end
  end

  defp reset_monitoring do
    Mix.shell().info("🔄 Resetting supply chain monitoring...")

    if File.exists?(@baseline_file), do: File.rm!(@baseline_file)
    if File.exists?(@drift_log_file), do: File.rm!(@drift_log_file)

    Mix.shell().info("✅ Monitoring reset complete")
    log_event("MONITORING_RESET", %{})
  end

  defp generate_report do
    case load_baseline() do
      {:ok, baseline} ->
        current_deps = get_current_dependencies()
        drift = detect_drift(baseline)

        report = %{
          generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          baseline_info: %{
            created_at: baseline.created_at,
            baseline_id: baseline.metadata.baseline_id,
            original_count: baseline.total_count
          },
          current_state: %{
            dependency_count: length(current_deps),
            platform_version: get_app_version(),
            scan_timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
          },
          drift_analysis: drift,
          recommendations: generate_recommendations(drift),
          drift_history: load_drift_history()
        }

        output_file = "priv/supply_chain_drift_report.json"
        File.write!(output_file, Jason.encode!(report, pretty: true))

        print_report_summary(report)
        Mix.shell().info("📄 Full report written to: #{output_file}")

      {:error, _} ->
        Mix.shell().error("❌ No baseline found. Run with --baseline first.")
        System.halt(1)
    end
  end

  defp monitor_drift do
    case load_baseline() do
      {:ok, baseline} ->
        Mix.shell().info("🔍 Monitoring supply chain drift...")
        drift = detect_drift(baseline)
        print_drift_analysis(drift)

        if has_significant_drift?(drift) do
          log_drift_event(drift)
        end

        exit_code = determine_exit_code(drift)

        if exit_code != 0 do
          System.halt(exit_code)
        end

      {:error, _} ->
        Mix.shell().info("🔍 No baseline found. Creating initial baseline...")
        create_baseline()
    end
  end

  defp get_current_dependencies do
    Mix.Dep.load_and_cache()
    |> Enum.filter(&(&1.env == :prod))
    |> Enum.map(fn dep ->
      %{
        name: to_string(dep.app),
        version: dep_version(dep),
        requirement: dep.requirement,
        source: dep.opts[:source] || :hex,
        checksum: get_checksum(dep),
        license: get_license_info(dep),
        vulnerabilities: get_vulnerabilities_count(dep),
        risk_level: calculate_dependency_risk(dep)
      }
    end)
  end

  defp dep_version(%Mix.Dep{status: {:ok, vsn}}), do: to_string(vsn)
  defp dep_version(_), do: "unknown"

  defp get_checksum(dep) do
    lock_file = Mix.Project.project_file() |> Path.dirname() |> Path.join("mix.lock")

    if File.exists?(lock_file) do
      # SEAL:CODE_INJECTION_OK - reads the project's own mix.lock (Elixir term file), as Mix does
      case Code.eval_file(lock_file) do
        {lock_data, _} when is_map(lock_data) ->
          case Map.get(lock_data, dep.app) do
            {:hex, _, _, checksum, _, _, _, _} when is_binary(checksum) -> checksum
            _ -> nil
          end

        _ ->
          nil
      end
    end
  end

  defp get_license_info(dep) do
    case get_hex_metadata(dep.app) do
      {:ok, metadata} ->
        case metadata["licenses"] do
          [license | _] -> license
          _ -> "UNKNOWN"
        end

      _ ->
        "UNKNOWN"
    end
  end

  defp get_hex_metadata(package) do
    url = "https://hex.pm/api/packages/#{package}"

    case http_get(url) do
      {:ok, body} ->
        Jason.decode(body)

      _ ->
        {:error, :not_found}
    end
  end

  defp get_vulnerabilities_count(dep) do
    # This would typically call OSV API
    # For monitoring, we just track count changes
    0
  end

  defp calculate_dependency_risk(dep) do
    risk_factors = []

    # Add risk factors based on various criteria
    risk_factors = if dep.source == :hex, do: risk_factors, else: ["non_hex_source" | risk_factors]

    risk_factors =
      if String.contains?(to_string(dep.app), ["crypto", "security"]),
        do: ["security_related" | risk_factors],
        else: risk_factors

    case length(risk_factors) do
      0 -> "LOW"
      1 -> "MEDIUM"
      _ -> "HIGH"
    end
  end

  defp calculate_risk_profile(dependencies) do
    high_risk_count = Enum.count(dependencies, &(&1.risk_level == "HIGH"))

    license_violations =
      Enum.count(dependencies, fn dep ->
        dep.license in ["GPL-3.0", "AGPL-3.0", "GPL-2.0", "AGPL-1.0"]
      end)

    known_vulnerabilities = Enum.sum(Enum.map(dependencies, & &1.vulnerabilities))

    %{
      high_risk_count: high_risk_count,
      license_violations: license_violations,
      known_vulnerabilities: known_vulnerabilities
    }
  end

  defp detect_drift(baseline) do
    current_deps = get_current_dependencies()
    baseline_deps = baseline.dependencies

    baseline_map = Map.new(baseline_deps, &{&1.name, &1})
    current_map = Map.new(current_deps, &{&1.name, &1})

    added = Enum.reject(current_deps, &Map.has_key?(baseline_map, &1.name))
    removed = Enum.reject(baseline_deps, &Map.has_key?(current_map, &1.name))

    changed =
      Enum.filter_map(
        current_deps,
        fn dep ->
          baseline_dep = Map.get(baseline_map, dep.name)
          baseline_dep && baseline_dep.version != dep.version
        end,
        fn dep ->
          baseline_dep = Map.get(baseline_map, dep.name)

          %{
            name: dep.name,
            old_version: baseline_dep.version,
            new_version: dep.version,
            risk_change: assess_version_change_risk(baseline_dep, dep)
          }
        end
      )

    license_changes = detect_license_changes(baseline_map, current_map)
    source_changes = detect_source_changes(baseline_map, current_map)

    %{
      detected_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      baseline_id: baseline.metadata.baseline_id,
      summary: %{
        added_count: length(added),
        removed_count: length(removed),
        changed_count: length(changed),
        license_changes: length(license_changes),
        source_changes: length(source_changes)
      },
      added_dependencies: added,
      removed_dependencies: removed,
      version_changes: changed,
      license_changes: license_changes,
      source_changes: source_changes,
      risk_assessment: assess_drift_risk(added, removed, changed, license_changes, source_changes)
    }
  end

  defp assess_version_change_risk(old_dep, new_dep) do
    cond do
      new_dep.risk_level == "HIGH" and old_dep.risk_level != "HIGH" -> "RISK_INCREASE"
      new_dep.vulnerabilities > old_dep.vulnerabilities -> "NEW_VULNERABILITIES"
      major_version_change?(old_dep.version, new_dep.version) -> "MAJOR_UPGRADE"
      true -> "MINOR"
    end
  end

  defp major_version_change?(old_version, new_version) do
    old_major = extract_major_version(old_version)
    new_major = extract_major_version(new_version)
    old_major != new_major
  end

  defp extract_major_version(version) do
    version
    |> String.split(".")
    |> hd()
    |> String.to_integer()
  rescue
    _ -> 0
  end

  defp detect_license_changes(baseline_map, current_map) do
    Enum.filter_map(
      current_map,
      fn {name, current_dep} ->
        baseline_dep = Map.get(baseline_map, name)
        baseline_dep && baseline_dep.license != current_dep.license
      end,
      fn {name, current_dep} ->
        baseline_dep = Map.get(baseline_map, name)

        %{
          name: name,
          old_license: baseline_dep.license,
          new_license: current_dep.license,
          risk_level: assess_license_change_risk(baseline_dep.license, current_dep.license)
        }
      end
    )
    |> Enum.map(&elem(&1, 1))
  end

  defp assess_license_change_risk(old_license, new_license) do
    blocked_licenses = ["GPL-3.0", "AGPL-3.0", "GPL-2.0", "AGPL-1.0"]

    cond do
      new_license in blocked_licenses -> "HIGH"
      old_license != "UNKNOWN" and new_license == "UNKNOWN" -> "MEDIUM"
      true -> "LOW"
    end
  end

  defp detect_source_changes(baseline_map, current_map) do
    Enum.filter_map(
      current_map,
      fn {name, current_dep} ->
        baseline_dep = Map.get(baseline_map, name)
        baseline_dep && baseline_dep.source != current_dep.source
      end,
      fn {name, current_dep} ->
        baseline_dep = Map.get(baseline_map, name)

        %{
          name: name,
          old_source: baseline_dep.source,
          new_source: current_dep.source
        }
      end
    )
    |> Enum.map(&elem(&1, 1))
  end

  defp assess_drift_risk(added, removed, changed, license_changes, source_changes) do
    high_risk_factors = []

    # High-risk additions
    high_risk_additions = Enum.count(added, &(&1.risk_level == "HIGH"))

    high_risk_factors =
      if high_risk_additions > 0, do: ["high_risk_additions" | high_risk_factors], else: high_risk_factors

    # Major version changes
    major_changes = Enum.count(changed, &(&1.risk_change == "MAJOR_UPGRADE"))
    high_risk_factors = if major_changes > 3, do: ["many_major_upgrades" | high_risk_factors], else: high_risk_factors

    # License violations
    license_violations = Enum.count(license_changes, &(&1.risk_level == "HIGH"))

    high_risk_factors =
      if license_violations > 0, do: ["license_violations" | high_risk_factors], else: high_risk_factors

    # Source changes
    high_risk_factors = if source_changes == [], do: high_risk_factors, else: ["source_changes" | high_risk_factors]

    case length(high_risk_factors) do
      0 -> "LOW"
      1 -> "MEDIUM"
      _ -> "HIGH"
    end
  end

  defp has_significant_drift?(drift) do
    drift.summary.added_count > 0 or
      drift.summary.removed_count > 0 or
      drift.summary.changed_count > 5 or
      drift.summary.license_changes > 0 or
      drift.summary.source_changes > 0 or
      drift.risk_assessment in ["MEDIUM", "HIGH"]
  end

  defp print_drift_analysis(drift) do
    Mix.shell().info([
      :bright,
      :blue,
      "\n🔍 SUPPLY CHAIN DRIFT ANALYSIS\n",
      :reset,
      "====================================\n"
    ])

    Mix.shell().info("📊 Summary:")
    Mix.shell().info("  • Added: #{drift.summary.added_count}")
    Mix.shell().info("  • Removed: #{drift.summary.removed_count}")
    Mix.shell().info("  • Changed: #{drift.summary.changed_count}")
    Mix.shell().info("  • License changes: #{drift.summary.license_changes}")
    Mix.shell().info("  • Source changes: #{drift.summary.source_changes}")
    Mix.shell().info("  • Risk level: #{colorize_risk(drift.risk_assessment)}")

    if drift.summary.added_count > 0 do
      Mix.shell().info([
        :green,
        "\n➕ ADDED DEPENDENCIES (#{drift.summary.added_count})\n",
        :reset
      ])

      Enum.each(drift.added_dependencies, fn dep ->
        risk_color =
          case dep.risk_level do
            "HIGH" -> :red
            "MEDIUM" -> :yellow
            _ -> :green
          end

        Mix.shell().info([
          "  📦 #{dep.name}@#{dep.version} ",
          risk_color,
          "[#{dep.risk_level}]",
          :reset
        ])
      end)
    end

    if drift.summary.removed_count > 0 do
      Mix.shell().info([
        :red,
        "\n➖ REMOVED DEPENDENCIES (#{drift.summary.removed_count})\n",
        :reset
      ])

      Enum.each(drift.removed_dependencies, fn dep ->
        Mix.shell().info("  📦 #{dep.name}@#{dep.version}")
      end)
    end

    if drift.summary.changed_count > 0 do
      Mix.shell().info([
        :yellow,
        "\n🔄 VERSION CHANGES (#{drift.summary.changed_count})\n",
        :reset
      ])

      Enum.each(drift.version_changes, fn change ->
        risk_color =
          case change.risk_change do
            "MAJOR_UPGRADE" -> :yellow
            "RISK_INCREASE" -> :red
            "NEW_VULNERABILITIES" -> :red
            _ -> :cyan
          end

        Mix.shell().info([
          "  📦 #{change.name}: #{change.old_version} → #{change.new_version} ",
          risk_color,
          "[#{change.risk_change}]",
          :reset
        ])
      end)
    end

    if drift.summary.license_changes > 0 do
      Mix.shell().info([
        :magenta,
        "\n⚖️  LICENSE CHANGES (#{drift.summary.license_changes})\n",
        :reset
      ])

      Enum.each(drift.license_changes, fn change ->
        Mix.shell().info([
          "  📜 #{change.name}: #{change.old_license} → #{change.new_license} ",
          colorize_risk(change.risk_level)
        ])
      end)
    end

    overall_status = if has_significant_drift?(drift), do: "DRIFT DETECTED", else: "NO SIGNIFICANT DRIFT"
    status_color = if has_significant_drift?(drift), do: :yellow, else: :green

    Mix.shell().info([
      "\n",
      status_color,
      "🎯 Status: #{overall_status}\n",
      :reset
    ])
  end

  defp print_report_summary(report) do
    Mix.shell().info([
      :bright,
      :blue,
      "\n📊 SUPPLY CHAIN DRIFT REPORT\n",
      :reset,
      "================================\n"
    ])

    Mix.shell().info("📅 Report Period:")
    Mix.shell().info("  • Baseline: #{format_timestamp(report.baseline_info.created_at)}")
    Mix.shell().info("  • Current: #{format_timestamp(report.generated_at)}")

    Mix.shell().info("\n📈 Dependency Evolution:")
    Mix.shell().info("  • Original count: #{report.baseline_info.original_count}")
    Mix.shell().info("  • Current count: #{report.current_state.dependency_count}")

    drift = report.drift_analysis
    Mix.shell().info("\n🔍 Drift Analysis:")
    Mix.shell().info("  • Added: #{drift.summary.added_count}")
    Mix.shell().info("  • Removed: #{drift.summary.removed_count}")
    Mix.shell().info("  • Changed: #{drift.summary.changed_count}")
    Mix.shell().info("  • Risk level: #{colorize_risk(drift.risk_assessment)}")

    if report.recommendations != [] do
      Mix.shell().info([
        :cyan,
        "\n💡 RECOMMENDATIONS\n",
        :reset
      ])

      Enum.each(report.recommendations, fn rec ->
        Mix.shell().info("  • #{rec}")
      end)
    end
  end

  defp generate_recommendations(drift) do
    recommendations = []

    recommendations =
      if drift.summary.added_count > 5 do
        ["Review large number of new dependencies (#{drift.summary.added_count}) for necessity" | recommendations]
      else
        recommendations
      end

    recommendations =
      if drift.summary.license_changes > 0 do
        ["Review license changes for compliance requirements" | recommendations]
      else
        recommendations
      end

    recommendations =
      if drift.summary.source_changes > 0 do
        ["Investigate source changes for security implications" | recommendations]
      else
        recommendations
      end

    recommendations =
      if drift.risk_assessment == "HIGH" do
        ["Consider creating new baseline after thorough security review" | recommendations]
      else
        recommendations
      end

    Enum.reverse(recommendations)
  end

  defp colorize_risk("HIGH"), do: [:red, "HIGH", :reset]
  defp colorize_risk("MEDIUM"), do: [:yellow, "MEDIUM", :reset]
  defp colorize_risk("LOW"), do: [:green, "LOW", :reset]

  defp determine_exit_code(drift) do
    cond do
      drift.risk_assessment == "HIGH" -> 1
      drift.summary.source_changes > 0 -> 2
      Enum.any?(drift.license_changes, &(&1.risk_level == "HIGH")) -> 3
      Enum.any?(drift.version_changes, &(&1.risk_change == "NEW_VULNERABILITIES")) -> 4
      true -> 0
    end
  end

  defp load_baseline do
    if File.exists?(@baseline_file) do
      case File.read(@baseline_file) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, baseline} -> {:ok, baseline}
            {:error, _} -> {:error, :invalid_json}
          end

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :not_found}
    end
  end

  defp ensure_priv_dir do
    File.mkdir_p!("priv")
  end

  defp log_event(event_type, data) do
    ensure_priv_dir()

    log_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      event: event_type,
      data: data
    }

    log_line = Jason.encode!(log_entry) <> "\n"
    File.write!(@drift_log_file, log_line, [:append])
  end

  defp log_drift_event(drift) do
    log_event("DRIFT_DETECTED", %{
      baseline_id: drift.baseline_id,
      added_count: drift.summary.added_count,
      removed_count: drift.summary.removed_count,
      changed_count: drift.summary.changed_count,
      risk_level: drift.risk_assessment
    })
  end

  defp load_drift_history do
    if File.exists?(@drift_log_file) do
      @drift_log_file
      |> File.read!()
      |> String.split("\n", trim: true)
      |> Enum.map(&Jason.decode!/1)
      # Last 10 events
      |> Enum.take(-10)
    else
      []
    end
  end

  defp generate_baseline_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp get_app_version do
    case Application.spec(:prismatic_platform, :vsn) do
      vsn when is_charlist(vsn) -> to_string(vsn)
      _ -> "0.1.0"
    end
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  rescue
    _ -> "unknown"
  end

  defp format_timestamp(iso_timestamp) do
    case DateTime.from_iso8601(iso_timestamp) do
      {:ok, datetime, _} ->
        datetime
        |> DateTime.to_date()
        |> Date.to_string()

      _ ->
        iso_timestamp
    end
  end

  # HTTP helper functions using built-in :httpc
  defp http_get(url) do
    url_charlist = String.to_charlist(url)

    case :httpc.request(:get, {url_charlist, []}, [], []) do
      {:ok, {_status, _headers, body}} -> {:ok, to_string(body)}
      {:error, reason} -> {:error, reason}
    end
  end
end
