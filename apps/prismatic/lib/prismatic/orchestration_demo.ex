# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Demonstration module — stdout output to CLI is intentional.
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Orchestration demo — synthetic latency injection.
defmodule Prismatic.OrchestrationDemo do
  @moduledoc """
  Demonstration module for P0 Orchestration Skeleton.

  Shows complete workflow using Session, Job, and Artifact modules
  with realistic OSINT investigation scenario.

  ## Usage

      # From IEx
      iex> Prismatic.OrchestrationDemo.run_osint_investigation()

      # From Mix task
      mix run -e "Prismatic.OrchestrationDemo.run_osint_investigation()"

  """

  alias Prismatic.Orchestration.{Artifact, Job, Session}

  require Logger

  @doc """
  Run a complete OSINT investigation demonstration.

  Creates a session, executes multiple jobs, emits artifacts,
  and shows querying capabilities.
  """
  def run_osint_investigation do
    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("P0 ORCHESTRATION SKELETON - OSINT INVESTIGATION DEMO")
    IO.puts(String.duplicate("=", 70) <> "\n")

    # Step 1: Initialize storage
    IO.puts("Step 1: Initializing ETS storage...")
    Job.init_storage()
    Artifact.init_storage()
    IO.puts("✅ Storage initialized\n")

    # Step 2: Create and start session
    IO.puts("Step 2: Creating investigation session...")
    session_id = "osint-#{:erlang.unique_integer([:positive])}"

    session = %Session{
      id: session_id,
      status: :new,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        operation: "osint_investigation",
        # REAL:DOCTEST_OK - documentation/test example
        target: "example.com",
        priority: :high,
        investigator: "archer-supreme"
      }
    }

    {:ok, running_session} = Session.start(session)
    IO.puts("✅ Session started: #{session_id}")
    IO.puts("   Status: #{running_session.status}")
    IO.puts("   Target: #{running_session.metadata.target}\n")

    # Step 3: Execute OSINT collection jobs
    IO.puts("Step 3: Executing OSINT collection jobs...")

    jobs = [
      {:dns_lookup, %{query_type: "A", nameservers: ["8.8.8.8"]}},
      {:whois_query, %{registrar_lookup: true}},
      {:ssl_cert_check, %{port: 443, verify_chain: true}},
      {:subdomain_enum, %{wordlist: "common", depth: 2}}
    ]

    _executed_jobs =
      Enum.map(jobs, fn {job_type, spec} ->
        {:ok, job} = Job.enqueue(session_id, job_type, spec)
        IO.puts("   Enqueued: #{job_type}")

        {:ok, running_job} = Job.start(job)

        # Simulate job execution with artifacts
        artifacts = execute_job_with_artifacts(session_id, running_job)

        # Complete job
        {:ok, completed_job} =
          Job.complete(running_job, %{
            artifacts_created: length(artifacts),
            execution_time_ms: :rand.uniform(1000) + 500
          })

        IO.puts("   ✅ Completed: #{job_type} (#{length(artifacts)} artifacts)")

        {completed_job, artifacts}
      end)

    IO.puts("")

    # Step 4: Query system state
    IO.puts("Step 4: Querying orchestration state...")

    all_jobs = Job.list_for_session(session_id)
    all_artifacts = Artifact.list_for_session(session_id)

    IO.puts("   Total jobs: #{length(all_jobs)}")
    IO.puts("   Total artifacts: #{length(all_artifacts)}")
    IO.puts("   Completed jobs: #{Enum.count(all_jobs, &(&1.status == :completed))}")

    # Filter high-confidence artifacts
    high_confidence = Artifact.list(session_id, tags: ["high-confidence"])
    IO.puts("   High-confidence artifacts: #{length(high_confidence)}\n")

    # Step 5: Generate investigation report
    IO.puts("Step 5: Generating investigation report...")

    report = generate_report(session_id, all_jobs, all_artifacts)
    IO.puts(report)

    # Step 6: Complete session
    IO.puts("\nStep 6: Completing session...")

    {:ok, completed_session} =
      Session.complete(running_session, %{
        jobs_completed: length(all_jobs),
        artifacts_collected: length(all_artifacts),
        high_confidence_findings: length(high_confidence),
        success_rate: 1.0
      })

    IO.puts("✅ Session completed: #{session_id}")
    IO.puts("   Duration: #{calculate_duration(completed_session)}ms")
    IO.puts("   Success rate: #{completed_session.metadata.success_rate * 100}%\n")

    # Step 7: Demonstrate cleanup
    IO.puts("Step 7: Cleanup demonstration...")

    cleanup_count = Artifact.clear_session_artifacts(session_id)
    IO.puts("✅ Cleaned up #{cleanup_count} artifacts\n")

    IO.puts(String.duplicate("=", 70))
    IO.puts("DEMO COMPLETE")
    IO.puts(String.duplicate("=", 70) <> "\n")

    {:ok,
     %{
       session: completed_session,
       jobs: all_jobs,
       artifacts_collected: length(all_artifacts),
       report: report
     }}
  end

  @doc """
  Run a failure scenario demonstration.

  Shows error handling and job failure workflow.
  """
  def run_failure_scenario do
    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("P0 ORCHESTRATION SKELETON - FAILURE SCENARIO DEMO")
    IO.puts(String.duplicate("=", 70) <> "\n")

    Job.init_storage()
    Artifact.init_storage()

    session_id = "failure-demo-#{:erlang.unique_integer([:positive])}"

    session = %Session{
      id: session_id,
      status: :new,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{operation: "failure_test"}
    }

    {:ok, running_session} = Session.start(session)
    IO.puts("Session started: #{session_id}\n")

    # Job that will fail
    {:ok, job} = Job.enqueue(session_id, :risky_operation, %{timeout: 100})
    {:ok, running_job} = Job.start(job)

    IO.puts("Job started: #{job.id}")

    # Simulate failure
    error_details = %{
      error_type: "timeout",
      message: "Operation exceeded 100ms timeout",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      stack_trace: ["line 1", "line 2"]
    }

    # Emit error artifact
    {:ok, _error_artifact} =
      Artifact.emit(
        session_id,
        job.id,
        :error_report,
        error_details,
        ["critical", "timeout"]
      )

    {:ok, failed_job} = Job.fail(running_job, error_details)
    IO.puts("✅ Job failed gracefully: #{failed_job.id}")
    IO.puts("   Error: #{failed_job.error.error_type}\n")

    # Fail session
    {:ok, failed_session} =
      Session.fail(running_session, %{
        reason: "job_failure",
        failed_job_id: failed_job.id,
        error: error_details
      })

    IO.puts("✅ Session failed: #{session_id}")
    IO.puts("   Reason: #{failed_session.metadata.error.reason}\n")

    IO.puts(String.duplicate("=", 70))
    IO.puts("FAILURE SCENARIO COMPLETE")
    IO.puts(String.duplicate("=", 70) <> "\n")

    {:ok, %{session: failed_session, job: failed_job}}
  end

  @doc """
  Run concurrent operations demonstration.

  Shows thread-safe ETS operations with multiple sessions.
  """
  def run_concurrent_demo(num_sessions \\ 5) do
    IO.puts("\n" <> String.duplicate("=", 70))
    IO.puts("P0 ORCHESTRATION SKELETON - CONCURRENT OPERATIONS DEMO")
    IO.puts(String.duplicate("=", 70) <> "\n")

    Job.init_storage()
    Artifact.init_storage()

    IO.puts("Spawning #{num_sessions} concurrent sessions...\n")

    tasks =
      for i <- 1..num_sessions do
        Task.async(fn ->
          session_id = "concurrent-#{i}"

          session = %Session{
            id: session_id,
            status: :new,
            started_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{worker: i}
          }

          {:ok, running_session} = Session.start(session)

          # Create 3 jobs per session
          jobs =
            for j <- 1..3 do
              {:ok, job} = Job.enqueue(session_id, :task, %{index: j})
              {:ok, running_job} = Job.start(job)

              # Emit artifact
              {:ok, _} =
                Artifact.emit(
                  session_id,
                  job.id,
                  :result,
                  %{value: i * j},
                  []
                )

              {:ok, completed_job} = Job.complete(running_job, %{})
              completed_job
            end

          {:ok, completed_session} =
            Session.complete(running_session, %{
              jobs_count: length(jobs)
            })

          IO.puts("✅ Session #{i} complete: #{length(jobs)} jobs")

          {session_id, completed_session, jobs}
        end)
      end

    results = Task.await_many(tasks, 10_000)

    total_jobs = Enum.sum(Enum.map(results, fn {_, _, jobs} -> length(jobs) end))

    total_artifacts =
      Enum.sum(
        Enum.map(results, fn {session_id, _, _} ->
          Artifact.count_for_session(session_id)
        end)
      )

    IO.puts("\n📊 Concurrent Operations Summary:")
    IO.puts("   Sessions: #{num_sessions}")
    IO.puts("   Total jobs: #{total_jobs}")
    IO.puts("   Total artifacts: #{total_artifacts}")
    IO.puts("   ✅ All operations thread-safe\n")

    IO.puts(String.duplicate("=", 70))
    IO.puts("CONCURRENT DEMO COMPLETE")
    IO.puts(String.duplicate("=", 70) <> "\n")

    {:ok, results}
  end

  # Private Functions

  defp execute_job_with_artifacts(session_id, job) do
    case job.kind do
      :dns_lookup ->
        [
          emit_artifact(
            session_id,
            job.id,
            :osint_data,
            %{
              record_type: "A",
              ip_addresses: ["93.184.216.34"],
              ttl: 3600
            },
            ["dns", "high-confidence"]
          ),
          emit_artifact(
            session_id,
            job.id,
            :log_entry,
            %{
              level: :info,
              message: "DNS lookup completed successfully"
            },
            ["info"]
          )
        ]

      :whois_query ->
        [
          emit_artifact(
            session_id,
            job.id,
            :osint_data,
            %{
              registrar: "Example Registrar Inc.",
              creation_date: "1995-08-13",
              expiration_date: "2025-08-12",
              status: ["clientTransferProhibited"]
            },
            ["whois", "high-confidence"]
          ),
          emit_artifact(
            session_id,
            job.id,
            :metadata,
            %{
              query_time_ms: 245,
              whois_server: "whois.verisign-grs.com"
            },
            ["metrics"]
          )
        ]

      :ssl_cert_check ->
        [
          emit_artifact(
            session_id,
            job.id,
            :osint_data,
            %{
              issuer: "DigiCert Inc",
              valid_from: "2024-01-15",
              valid_until: "2025-01-14",
              # REAL:DOCTEST_OK - documentation/test example
              san: ["example.com", "www.example.com"]
            },
            ["ssl", "high-confidence"]
          ),
          emit_artifact(
            session_id,
            job.id,
            :analysis,
            %{
              cert_grade: "A+",
              vulnerabilities: [],
              recommendations: ["Renew before 2025-01-14"]
            },
            ["security"]
          )
        ]

      :subdomain_enum ->
        [
          emit_artifact(
            session_id,
            job.id,
            :osint_data,
            %{
              subdomains_found: ["www", "mail", "ftp"],
              total_queries: 1000,
              response_rate: 0.003
            },
            ["subdomain"]
          ),
          emit_artifact(
            session_id,
            job.id,
            :log_entry,
            %{
              level: :info,
              message: "Subdomain enumeration completed"
            },
            ["info"]
          )
        ]

      _ ->
        []
    end
  end

  defp emit_artifact(session_id, job_id, kind, payload, tags) do
    {:ok, artifact} = Artifact.emit(session_id, job_id, kind, payload, tags)
    artifact
  end

  defp generate_report(session_id, jobs, artifacts) do
    osint_artifacts = Enum.filter(artifacts, &(&1.kind == :osint_data))

    """

    ┌─────────────────────────────────────────────────────────────┐
    │              OSINT INVESTIGATION REPORT                     │
    ├─────────────────────────────────────────────────────────────┤
    │ Session ID: #{session_id}
    │ Jobs Executed: #{length(jobs)}
    │ Artifacts Collected: #{length(artifacts)}
    │ OSINT Data Points: #{length(osint_artifacts)}
    ├─────────────────────────────────────────────────────────────┤
    │ FINDINGS SUMMARY:                                           │
    │                                                             │
    │ ✓ DNS Records: Found #{count_by_tag(artifacts, "dns")} entries
    │ ✓ WHOIS Data: #{count_by_tag(artifacts, "whois")} records
    │ ✓ SSL Certificate: Verified                                │
    │ ✓ Subdomains: #{count_by_tag(artifacts, "subdomain")} discovered
    │                                                             │
    │ High-confidence findings: #{count_by_tag(artifacts, "high-confidence")}
    └─────────────────────────────────────────────────────────────┘
    """
  end

  defp count_by_tag(artifacts, tag) do
    Enum.count(artifacts, fn artifact ->
      tag in artifact.tags
    end)
  end

  defp calculate_duration(%Session{started_at: started_at, finished_at: finished_at}) do
    if finished_at do
      DateTime.diff(finished_at, started_at, :millisecond)
    else
      0
    end
  end
end
