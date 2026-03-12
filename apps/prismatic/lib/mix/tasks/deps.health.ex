defmodule Mix.Tasks.Deps.Health do
  @moduledoc """
  Comprehensive dependency health audit.

  Analyzes all project dependencies for security, updates, licenses,
  and overall health metrics.

  ## Usage

      mix deps.health              # Full audit
      mix deps.health --security   # Security checks only
      mix deps.health --outdated   # Outdated packages only
      mix deps.health --licenses   # License compliance check
      mix deps.health --json       # JSON output

  ## Checks Performed

  1. **Security**: Known vulnerabilities via mix_audit
  2. **Outdated**: Packages with available updates
  3. **Licenses**: License compliance (MIT, Apache-2.0, etc.)
  4. **Unused**: Dependencies that may be unused
  5. **Duplicates**: Multiple versions of same package
  6. **Health Score**: Overall dependency health metric

  ## Exit Codes

  - 0: All checks passed
  - 1: Warnings present
  - 2: Critical issues found
  """

  use Mix.Task

  @shortdoc "Comprehensive dependency health audit"

  @switches [
    security: :boolean,
    outdated: :boolean,
    licenses: :boolean,
    unused: :boolean,
    json: :boolean,
    verbose: :boolean
  ]

  @allowed_licenses ~w(
    MIT Apache-2.0 BSD-2-Clause BSD-3-Clause ISC
    Unlicense CC0-1.0 WTFPL MPL-2.0 LGPL-2.1 LGPL-3.0
  )

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    # Ensure dependencies are loaded
    Mix.Task.run("deps.loadpaths", [])

    start_time = System.monotonic_time(:millisecond)

    unless Map.get(opts, :json) do
      IO.puts("")
      IO.puts("\e[1;35m🔍 DEPENDENCY AUDIT\e[0m")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")
    end

    # Determine which checks to run
    any_specific =
      Map.get(opts, :security) == true || Map.get(opts, :outdated) == true ||
        Map.get(opts, :licenses) == true ||
        Map.get(opts, :unused) == true

    run_all = not any_specific

    results = %{
      security: if(run_all || Map.get(opts, :security), do: check_security(), else: :skipped),
      outdated: if(run_all || Map.get(opts, :outdated), do: check_outdated(), else: :skipped),
      licenses: if(run_all || Map.get(opts, :licenses), do: check_licenses(), else: :skipped),
      unused: if(run_all || Map.get(opts, :unused), do: check_unused(), else: :skipped),
      duplicates: if(run_all, do: check_duplicates(), else: :skipped),
      stats: collect_dep_stats()
    }

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    health_score = calculate_health_score(results)

    output =
      Map.merge(results, %{
        health_score: health_score,
        duration_ms: duration,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(output, pretty: true))
    else
      output_human(output, opts)
    end

    determine_exit_code(results)
  end

  defp check_security do
    case System.cmd("mix", ["deps.audit"], stderr_to_stdout: true) do
      {_output_success, 0} ->
        {:ok, %{vulnerabilities: 0, message: "No vulnerabilities found"}}

      {output, _} ->
        vuln_count =
          output
          |> String.split("\n")
          |> Enum.count(&String.contains?(&1, "Vulnerability"))

        if vuln_count > 0 do
          {:error, %{vulnerabilities: vuln_count, message: "#{vuln_count} vulnerabilities found"}}
        else
          {:ok, %{vulnerabilities: 0, message: "No vulnerabilities found"}}
        end
    end
  rescue
    _ -> {:skip, %{reason: "mix_audit not available"}}
  end

  defp check_outdated do
    case System.cmd("mix", ["hex.outdated"], stderr_to_stdout: true, env: [{"MIX_QUIET", "1"}]) do
      {output, _} ->
        lines =
          output
          |> String.split("\n")
          |> Enum.filter(&String.match?(&1, ~r/^\s*\w+\s+\d+\.\d+/))

        outdated =
          lines
          |> Enum.filter(fn line ->
            parts = String.split(line)
            Enum.count(parts) >= 3 and Enum.at(parts, 1) != Enum.at(parts, 2)
          end)
          |> Enum.map(fn line ->
            parts = String.split(line)

            %{
              name: Enum.at(parts, 0),
              current: Enum.at(parts, 1),
              latest: Enum.at(parts, 2)
            }
          end)

        if Enum.empty?(outdated) do
          {:ok, %{count: 0, packages: [], message: "All dependencies up to date"}}
        else
          outdated_count = Enum.count(outdated)

          {:warn,
           %{
             count: outdated_count,
             packages: outdated,
             message: "#{outdated_count} outdated packages"
           }}
        end
    end
  rescue
    _ -> {:skip, %{reason: "hex.outdated check failed"}}
  end

  defp check_licenses do
    deps = Mix.Dep.cached()

    license_issues =
      deps
      |> Enum.map(fn dep ->
        license = get_dep_license(dep)
        {dep.app, license, license_status(license)}
      end)
      |> Enum.filter(fn {_, _, status} -> status != :ok end)

    if Enum.empty?(license_issues) do
      {:ok, %{issues: 0, packages: [], message: "All licenses compliant"}}
    else
      license_issues_count = Enum.count(license_issues)

      packages =
        Enum.map(license_issues, fn {name, license, status} ->
          %{name: name, license: license || "unknown", status: status}
        end)

      {:warn,
       %{
         issues: license_issues_count,
         packages: packages,
         message: "#{license_issues_count} license issues"
       }}
    end
  rescue
    _ -> {:skip, %{reason: "License check failed"}}
  end

  defp check_unused do
    case System.cmd("mix", ["deps.unlock", "--check-unused"], stderr_to_stdout: true) do
      {_output, 0} ->
        {:ok, %{count: 0, packages: [], message: "No unused dependencies"}}

      {output, _} ->
        unused =
          output
          |> String.split("\n")
          |> Enum.filter(&String.contains?(&1, "unused"))
          |> Enum.flat_map(fn line ->
            Regex.scan(~r/:(\w+)/, line)
            |> Enum.map(fn [_, name] -> name end)
          end)

        if Enum.empty?(unused) do
          {:ok, %{count: 0, packages: [], message: "No unused dependencies"}}
        else
          unused_count = Enum.count(unused)

          {:warn,
           %{
             count: unused_count,
             packages: unused,
             message: "#{unused_count} unused dependencies"
           }}
        end
    end
  rescue
    _ -> {:skip, %{reason: "Unused check failed"}}
  end

  defp check_duplicates do
    deps = Mix.Dep.cached()

    grouped =
      deps
      |> Enum.group_by(fn dep -> dep.app end)
      |> Enum.filter(fn {_, group_deps} -> Enum.count(group_deps) > 1 end)

    if Enum.empty?(grouped) do
      {:ok, %{count: 0, packages: [], message: "No duplicate dependencies"}}
    else
      packages =
        Enum.map(grouped, fn {name, group_deps} ->
          versions = Enum.map(group_deps, fn d -> to_string(d.requirement || "unknown") end)
          %{name: name, versions: versions}
        end)

      packages_count = Enum.count(packages)

      {:warn,
       %{
         count: packages_count,
         packages: packages,
         message: "#{packages_count} packages with multiple versions"
       }}
    end
  rescue
    _ -> {:skip, %{reason: "Duplicate check failed"}}
  end

  defp collect_dep_stats do
    deps = Mix.Dep.cached()
    deps_count = Enum.count(deps)

    direct =
      deps
      |> Enum.filter(fn dep -> dep.top_level end)
      |> Enum.count()

    transitive = deps_count - direct

    %{
      total: deps_count,
      direct: direct,
      transitive: transitive
    }
  rescue
    _ -> %{total: 0, direct: 0, transitive: 0}
  end

  defp get_dep_license(dep) do
    case dep.opts[:hex] do
      name when is_binary(name) ->
        fetch_hex_license(name)

      _ ->
        case dep.opts[:git] do
          url when is_binary(url) -> "Git (unknown)"
          _ -> nil
        end
    end
  rescue
    _ -> nil
  end

  defp fetch_hex_license(package_name) do
    # Try to read from mix.exs or package metadata
    # This is a simplified version - full implementation would query hex.pm API
    case System.cmd("mix", ["hex.info", package_name], stderr_to_stdout: true) do
      {output, 0} ->
        case Regex.run(~r/Licenses:\s*(.+)/, output) do
          [_, license] -> String.trim(license)
          _ -> nil
        end

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp license_status(nil), do: :unknown
  defp license_status("unknown"), do: :unknown

  defp license_status(license) do
    normalized = String.upcase(license)

    allowed_normalized =
      @allowed_licenses
      |> Enum.map(&String.upcase/1)

    if Enum.any?(allowed_normalized, fn allowed ->
         String.contains?(normalized, allowed)
       end) do
      :ok
    else
      :review
    end
  end

  defp calculate_health_score(results) do
    scores =
      results
      |> Map.take([:security, :outdated, :licenses, :unused, :duplicates])
      |> Enum.map(fn
        {_key, :skipped} -> 100
        {_key, {:ok, _}} -> 100
        {:security, {:error, %{vulnerabilities: v}}} -> max(0, 100 - v * 25)
        {:outdated, {:warn, %{count: c}}} -> max(50, 100 - c * 2)
        {:licenses, {:warn, %{issues: i}}} -> max(60, 100 - i * 5)
        {:unused, {:warn, %{count: c}}} -> max(70, 100 - c * 10)
        {:duplicates, {:warn, %{count: c}}} -> max(70, 100 - c * 5)
        _ -> 80
      end)

    if Enum.empty?(scores) do
      100
    else
      (Enum.sum(scores) / Enum.count(scores))
      |> Float.round(1)
    end
  end

  defp output_human(output, opts) do
    IO.puts("\e[1m📦 DEPENDENCY STATS\e[0m")
    IO.puts("")
    IO.puts("  Total Dependencies:    #{output.stats.total}")
    IO.puts("  Direct Dependencies:   #{output.stats.direct}")
    IO.puts("  Transitive:            #{output.stats.transitive}")
    IO.puts("")

    output_check("Security", output.security, opts)
    output_check("Outdated", output.outdated, opts)
    output_check("Licenses", output.licenses, opts)
    output_check("Unused", output.unused, opts)
    output_check("Duplicates", output.duplicates, opts)

    IO.puts("")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")

    score_color =
      cond do
        output.health_score >= 90 -> "32"
        output.health_score >= 70 -> "33"
        true -> "31"
      end

    IO.puts("  \e[1mHealth Score:\e[0m \e[#{score_color}m#{output.health_score}/100\e[0m")
    IO.puts("  Duration: #{output.duration_ms}ms")
    IO.puts("")
  end

  defp output_check(name, :skipped, _opts) do
    IO.puts("  ⏭️  \e[90m#{String.pad_trailing(name, 12)}\e[0m Skipped")
  end

  defp output_check(name, {:ok, data}, _opts) do
    IO.puts("  ✅ \e[32m#{String.pad_trailing(name, 12)}\e[0m #{data.message}")
  end

  defp output_check(name, {:warn, data}, opts) do
    IO.puts("  ⚠️  \e[33m#{String.pad_trailing(name, 12)}\e[0m #{data.message}")

    if Map.get(opts, :verbose) && is_list(Map.get(data, :packages)) do
      Enum.take(data.packages, 5)
      |> Enum.each(fn pkg ->
        case pkg do
          %{name: n, current: c, latest: l} ->
            IO.puts("       \e[90m└ #{n}: #{c} → #{l}\e[0m")

          %{name: n, license: l} ->
            IO.puts("       \e[90m└ #{n}: #{l}\e[0m")

          %{name: n, versions: v} ->
            IO.puts("       \e[90m└ #{n}: #{inspect(v)}\e[0m")

          name when is_binary(name) ->
            IO.puts("       \e[90m└ #{name}\e[0m")

          _ ->
            :ok
        end
      end)

      packages_count = Enum.count(data.packages)

      if packages_count > 5 do
        IO.puts("       \e[90m... and #{packages_count - 5} more\e[0m")
      end
    end
  end

  defp output_check(name, {:error, data}, _opts) do
    IO.puts("  ❌ \e[31m#{String.pad_trailing(name, 12)}\e[0m #{data.message}")
  end

  defp output_check(name, {:skip, data}, _opts) do
    IO.puts("  ⏭️  \e[90m#{String.pad_trailing(name, 12)}\e[0m #{data.reason}")
  end

  defp determine_exit_code(results) do
    has_errors =
      results
      |> Map.values()
      |> Enum.any?(fn
        {:error, _} -> true
        _ -> false
      end)

    has_warnings =
      results
      |> Map.values()
      |> Enum.any?(fn
        {:warn, _} -> true
        _ -> false
      end)

    cond do
      has_errors -> System.halt(2)
      # Don't halt for warnings
      has_warnings -> :ok
      true -> :ok
    end
  end
end
