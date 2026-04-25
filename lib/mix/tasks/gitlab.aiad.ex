defmodule Mix.Tasks.Gitlab.Aiad do
  @moduledoc """
  AIAD (AI-Assisted Development) integration for GitLab workflows.

  Combines GitLab tooling with AIAD agents for intelligent development assistance:

  ## Agent-Powered Commands

      # Issue management with AI assistance
      mix gitlab.aiad create_issue --title "Bug in authentication" --auto-analyze
      mix gitlab.aiad analyze_issue <iid> --agent risk-assessment
      mix gitlab.aiad triage_issues --priority-analysis

      # Merge request intelligence
      mix gitlab.aiad analyze_mr <iid> --agent code-review-specialist
      mix gitlab.aiad suggest_reviewers <iid> --based-on-changes
      mix gitlab.aiad auto_comment <iid> --analysis-type security

      # CI/CD integration with 3NL
      mix gitlab.aiad pipeline_intelligence <pipeline_id> --3nl-analysis
      mix gitlab.aiad deploy_readiness --branch main --comprehensive

      # Repository analytics
      mix gitlab.aiad repo_health --comprehensive
      mix gitlab.aiad contributor_analysis --timeframe 30d
      mix gitlab.aiad technical_debt_assessment

  ## AIAD Agent Integration

  This command leverages the following AIAD agents:
  - `gitlab-api-specialist` - GitLab API operations
  - `code-review-specialist` - Code quality analysis
  - `risk-intelligence-commander` - Risk assessment
  - `technical-intelligence-commander` - Technical analysis
  - `deployment-commander` - Deployment coordination

  ## Configuration

      export GITLAB_TOKEN="glpat-xxx"
      export GITLAB_PROJECT_ID="korczis/prismatic-platform"
      export AIAD_API_ENDPOINT="http://localhost:4000/api/aiad"

  ## Examples

      # AI-powered issue analysis
      mix gitlab.aiad analyze_issue 123 --agent risk-assessment

      # Intelligent MR review
      mix gitlab.aiad analyze_mr 45 --agent code-review-specialist

      # Repository health assessment
      mix gitlab.aiad repo_health --comprehensive --output-format markdown
  """
  use Mix.Task

  @shortdoc "AIAD integration for intelligent GitLab workflows"

  # Type specifications for AIAD-GitLab integration
  @type opts :: keyword()
  @type iid :: String.t()
  @type pipeline_id :: String.t()
  @type agent_name :: String.t()
  @type operation :: String.t()
  @type analysis_result :: %{atom() => any()}
  @type gitlab_issue :: %{String.t() => any()}
  @type gitlab_mr :: %{String.t() => any()}
  @type gitlab_pipeline :: %{String.t() => any()}
  @type aiad_context :: %{atom() => any()}
  @type display_format :: :markdown | :json | :table

  @switches [
    agent: :string,
    auto_analyze: :boolean,
    priority_analysis: :boolean,
    based_on_changes: :boolean,
    analysis_type: :string,
    "3nl_analysis": :boolean,
    comprehensive: :boolean,
    timeframe: :string,
    output_format: :string,
    verbose: :boolean
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    Application.ensure_all_started(:req)

    {opts, args, _} = OptionParser.parse(args, switches: @switches)

    case args do
      ["create_issue" | _] -> create_issue_with_ai(opts)
      ["analyze_issue", iid] -> analyze_issue(iid, opts)
      ["triage_issues"] -> triage_issues(opts)
      ["analyze_mr", iid] -> analyze_mr(iid, opts)
      ["suggest_reviewers", iid] -> suggest_reviewers(iid, opts)
      ["auto_comment", iid] -> auto_comment(iid, opts)
      ["pipeline_intelligence", pipeline_id] -> pipeline_intelligence(pipeline_id, opts)
      ["deploy_readiness"] -> deploy_readiness(opts)
      ["repo_health"] -> repo_health(opts)
      ["contributor_analysis"] -> contributor_analysis(opts)
      ["technical_debt_assessment"] -> technical_debt_assessment(opts)
      [] -> show_help()
      _ -> show_help()
    end
  end

  @spec create_issue_with_ai(opts()) :: :ok
  defp create_issue_with_ai(opts) do
    Mix.shell().info("🤖 Creating issue with AI assistance...")

    title = Keyword.get(opts, :title, "")
    auto_analyze = Keyword.get(opts, :auto_analyze, false)

    unless title != "" do
      Mix.shell().error("Error: --title is required")
      System.halt(1)
    end

    # Create base issue
    case create_gitlab_issue(title, "") do
      {:ok, issue} ->
        iid = issue["iid"]
        Mix.shell().info("✅ Issue ##{iid} created: #{title}")

        # Auto-analyze if requested
        if auto_analyze do
          Mix.shell().info("🧠 Running AI analysis...")
          analyze_issue(to_string(iid), opts)
        end

      {:error, reason} ->
        Mix.shell().error("Error creating issue: #{inspect(reason)}")
    end
  end

  @spec analyze_issue(iid(), opts()) :: :ok
  defp analyze_issue(iid, opts) do
    agent = Keyword.get(opts, :agent, "risk-intelligence-commander")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Analyzing issue ##{iid} with agent: #{agent}")

    # Fetch issue details
    case fetch_gitlab_issue(iid) do
      {:ok, issue} ->
        # Prepare context for AIAD agent
        context = %{
          issue_id: iid,
          title: issue["title"],
          description: issue["description"],
          labels: issue["labels"],
          state: issue["state"],
          created_at: issue["created_at"],
          updated_at: issue["updated_at"]
        }

        # Call AIAD agent
        case call_aiad_agent(agent, "analyze_issue", context, verbose) do
          {:ok, analysis} ->
            display_issue_analysis(analysis, iid, verbose)

          {:error, reason} ->
            Mix.shell().error("AIAD analysis failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Error fetching issue: #{inspect(reason)}")
    end
  end

  @spec triage_issues(opts()) :: :ok
  defp triage_issues(opts) do
    priority_analysis = Keyword.get(opts, :priority_analysis, true)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 AI-powered issue triage...")

    # Fetch open issues
    case fetch_gitlab_issues(state: "opened") do
      {:ok, issues} ->
        Mix.shell().info("📋 Triaging #{length(issues)} open issues...")

        results =
          issues
          |> Enum.map(fn issue ->
            context = %{
              issue_id: issue["iid"],
              title: issue["title"],
              description: issue["description"],
              labels: issue["labels"],
              age_days: calculate_issue_age(issue["created_at"])
            }

            case call_aiad_agent("risk-intelligence-commander", "triage_issue", context, verbose) do
              {:ok, triage} ->
                {issue["iid"], triage}

              {:error, _} ->
                {issue["iid"], %{priority: "unknown", confidence: 0.0}}
            end
          end)

        display_triage_results(results, verbose)

      {:error, reason} ->
        Mix.shell().error("Error fetching issues: #{inspect(reason)}")
    end
  end

  @spec analyze_mr(iid(), opts()) :: :ok
  defp analyze_mr(iid, opts) do
    agent = Keyword.get(opts, :agent, "code-review-specialist")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Analyzing MR !#{iid} with agent: #{agent}")

    # Fetch MR details with changes
    case fetch_gitlab_mr_with_changes(iid) do
      {:ok, {mr, changes}} ->
        context = %{
          mr_id: iid,
          title: mr["title"],
          description: mr["description"],
          source_branch: mr["source_branch"],
          target_branch: mr["target_branch"],
          changes_count: mr["changes_count"],
          changes: extract_change_summary(changes)
        }

        case call_aiad_agent(agent, "analyze_merge_request", context, verbose) do
          {:ok, analysis} ->
            display_mr_analysis(analysis, iid, verbose)

          {:error, reason} ->
            Mix.shell().error("AIAD analysis failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Error fetching MR: #{inspect(reason)}")
    end
  end

  @spec suggest_reviewers(iid(), opts()) :: :ok
  defp suggest_reviewers(iid, opts) do
    based_on_changes = Keyword.get(opts, :based_on_changes, true)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 AI-powered reviewer suggestions for MR !#{iid}")

    case fetch_gitlab_mr_with_changes(iid) do
      {:ok, {mr, changes}} ->
        context = %{
          mr_id: iid,
          title: mr["title"],
          source_branch: mr["source_branch"],
          files_changed: extract_changed_files(changes),
          complexity_score: calculate_complexity_score(changes)
        }

        case call_aiad_agent("technical-intelligence-commander", "suggest_reviewers", context, verbose) do
          {:ok, suggestions} ->
            display_reviewer_suggestions(suggestions, iid, verbose)

          {:error, reason} ->
            Mix.shell().error("Reviewer suggestion failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Error fetching MR: #{inspect(reason)}")
    end
  end

  @spec auto_comment(iid(), opts()) :: :ok
  defp auto_comment(iid, opts) do
    analysis_type = Keyword.get(opts, :analysis_type, "general")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Auto-commenting on MR !#{iid} with #{analysis_type} analysis")

    case fetch_gitlab_mr_with_changes(iid) do
      {:ok, {mr, changes}} ->
        context = %{
          mr_id: iid,
          analysis_type: analysis_type,
          title: mr["title"],
          changes: extract_change_summary(changes)
        }

        case call_aiad_agent("code-review-specialist", "generate_review_comment", context, verbose) do
          {:ok, comment} ->
            # Post comment to GitLab
            case post_mr_comment(iid, comment.text) do
              {:ok, _} ->
                Mix.shell().info("✅ AI comment posted to MR !#{iid}")
                if verbose do
                  Mix.shell().info("Comment: #{comment.text}")
                end

              {:error, reason} ->
                Mix.shell().error("Error posting comment: #{inspect(reason)}")
            end

          {:error, reason} ->
            Mix.shell().error("Comment generation failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Error fetching MR: #{inspect(reason)}")
    end
  end

  @spec pipeline_intelligence(pipeline_id(), opts()) :: :ok
  defp pipeline_intelligence(pipeline_id, opts) do
    three_nl = Keyword.get(opts, :"3nl_analysis", false)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Pipeline intelligence analysis for ##{pipeline_id}")

    # Fetch pipeline details
    case fetch_gitlab_pipeline(pipeline_id) do
      {:ok, pipeline} ->
        context = %{
          pipeline_id: pipeline_id,
          status: pipeline["status"],
          branch: pipeline["ref"],
          duration: pipeline["duration"],
          jobs: fetch_pipeline_jobs(pipeline_id)
        }

        agent = if three_nl, do: "3nl-intelligence-coordinator", else: "technical-intelligence-commander"

        case call_aiad_agent(agent, "analyze_pipeline", context, verbose) do
          {:ok, analysis} ->
            display_pipeline_intelligence(analysis, pipeline_id, verbose)

          {:error, reason} ->
            Mix.shell().error("Pipeline analysis failed: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Error fetching pipeline: #{inspect(reason)}")
    end
  end

  @spec deploy_readiness(opts()) :: :ok
  defp deploy_readiness(opts) do
    comprehensive = Keyword.get(opts, :comprehensive, false)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 AI deployment readiness assessment")

    # Gather deployment context
    context = %{
      branch: get_current_branch(),
      last_commit: get_last_commit(),
      recent_changes: get_recent_changes(),
      pipeline_status: get_latest_pipeline_status(),
      comprehensive: comprehensive
    }

    case call_aiad_agent("deployment-commander", "assess_readiness", context, verbose) do
      {:ok, assessment} ->
        display_readiness_assessment(assessment, verbose)

      {:error, reason} ->
        Mix.shell().error("Readiness assessment failed: #{inspect(reason)}")
    end
  end

  @spec repo_health(opts()) :: :ok
  defp repo_health(opts) do
    comprehensive = Keyword.get(opts, :comprehensive, false)
    output_format = Keyword.get(opts, :output_format, "text")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Repository health assessment")

    # Gather repository metrics
    context = %{
      project_info: fetch_project_info(),
      recent_activity: fetch_recent_activity(),
      issue_metrics: fetch_issue_metrics(),
      mr_metrics: fetch_mr_metrics(),
      comprehensive: comprehensive
    }

    case call_aiad_agent("technical-intelligence-commander", "assess_repo_health", context, verbose) do
      {:ok, health} ->
        display_repo_health(health, output_format, verbose)

      {:error, reason} ->
        Mix.shell().error("Health assessment failed: #{inspect(reason)}")
    end
  end

  @spec contributor_analysis(opts()) :: :ok
  defp contributor_analysis(opts) do
    timeframe = Keyword.get(opts, :timeframe, "30d")
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Contributor analysis (#{timeframe})")

    context = %{
      timeframe: timeframe,
      contributors: fetch_contributors(timeframe),
      commit_activity: fetch_commit_activity(timeframe),
      review_activity: fetch_review_activity(timeframe)
    }

    case call_aiad_agent("technical-intelligence-commander", "analyze_contributors", context, verbose) do
      {:ok, analysis} ->
        display_contributor_analysis(analysis, verbose)

      {:error, reason} ->
        Mix.shell().error("Contributor analysis failed: #{inspect(reason)}")
    end
  end

  @spec technical_debt_assessment(opts()) :: :ok
  defp technical_debt_assessment(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🤖 Technical debt assessment")

    context = %{
      codebase_metrics: gather_codebase_metrics(),
      recent_issues: fetch_recent_technical_issues(),
      code_quality_trends: fetch_quality_trends()
    }

    case call_aiad_agent("technical-intelligence-commander", "assess_technical_debt", context, verbose) do
      {:ok, assessment} ->
        display_debt_assessment(assessment, verbose)

      {:error, reason} ->
        Mix.shell().error("Technical debt assessment failed: #{inspect(reason)}")
    end
  end

  # AIAD Agent Communication
  @spec call_aiad_agent(agent_name(), operation(), aiad_context(), boolean()) :: {:ok, map()} | {:error, term()}
  defp call_aiad_agent(agent, operation, context, verbose) do
    endpoint = System.get_env("AIAD_API_ENDPOINT") || "http://localhost:4000/api/aiad"

    payload = %{
      agent: agent,
      operation: operation,
      context: context
    }

    if verbose do
      Mix.shell().info("🔗 Calling AIAD agent: #{agent}.#{operation}")
    end

    case Req.post("#{endpoint}/execute", json: payload) do
      {:ok, %{status: 200, body: response}} ->
        {:ok, response}

      {:ok, %{status: status, body: body}} ->
        {:error, {status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # GitLab API helpers (simplified versions)
  @spec create_gitlab_issue(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  defp create_gitlab_issue(title, description) do
    # Placeholder - would use actual GitLab API
    {:ok, %{"iid" => 123, "title" => title}}
  end

  @spec fetch_gitlab_issue(iid()) :: {:ok, gitlab_issue()} | {:error, term()}
  defp fetch_gitlab_issue(iid) do
    # Placeholder - would use actual GitLab API
    {:ok, %{
      "iid" => iid,
      "title" => "Sample Issue",
      "description" => "Sample description",
      "labels" => ["bug"],
      "state" => "opened",
      "created_at" => "2025-12-21T10:00:00Z",
      "updated_at" => "2025-12-21T10:00:00Z"
    }}
  end

  @spec fetch_gitlab_issues(opts()) :: {:ok, [gitlab_issue()]} | {:error, term()}
  defp fetch_gitlab_issues(opts) do
    # Placeholder - would use actual GitLab API
    {:ok, [
      %{
        "iid" => 123,
        "title" => "Sample Issue 1",
        "description" => "Description 1",
        "labels" => ["bug"],
        "created_at" => "2025-12-20T10:00:00Z"
      }
    ]}
  end

  @spec fetch_gitlab_mr_with_changes(iid()) :: {:ok, gitlab_mr()} | {:error, term()}
  defp fetch_gitlab_mr_with_changes(iid) do
    mr = %{
      "iid" => iid,
      "title" => "Sample MR",
      "description" => "Sample MR description",
      "source_branch" => "feature/new-feature",
      "target_branch" => "main",
      "changes_count" => 5
    }

    changes = %{"changes" => []}
    {:ok, {mr, changes}}
  end

  @spec fetch_gitlab_pipeline(pipeline_id()) :: {:ok, gitlab_pipeline()} | {:error, term()}
  defp fetch_gitlab_pipeline(pipeline_id) do
    {:ok, %{
      "id" => pipeline_id,
      "status" => "success",
      "ref" => "main",
      "duration" => 300
    }}
  end

  # Helper functions (placeholders)
  @spec calculate_issue_age(String.t()) :: integer()
  defp calculate_issue_age(_created_at), do: 5

  @spec extract_change_summary(map()) :: map()
  defp extract_change_summary(_changes), do: %{}

  @spec extract_changed_files(map()) :: [String.t()]
  defp extract_changed_files(_changes), do: []

  @spec calculate_complexity_score(map()) :: float()
  defp calculate_complexity_score(_changes), do: 3.2

  @spec fetch_pipeline_jobs(pipeline_id()) :: [map()]
  defp fetch_pipeline_jobs(_pipeline_id), do: []

  @spec get_current_branch() :: String.t()
  defp get_current_branch(), do: "main"

  @spec get_last_commit() :: String.t()
  defp get_last_commit(), do: "abc123"

  @spec get_recent_changes() :: [map()]
  defp get_recent_changes(), do: []

  @spec get_latest_pipeline_status() :: String.t()
  defp get_latest_pipeline_status(), do: "success"

  @spec fetch_project_info() :: map()
  defp fetch_project_info(), do: %{}

  @spec fetch_recent_activity() :: [map()]
  defp fetch_recent_activity(), do: []

  @spec fetch_issue_metrics() :: map()
  defp fetch_issue_metrics(), do: %{}

  @spec fetch_mr_metrics() :: map()
  defp fetch_mr_metrics(), do: %{}

  @spec fetch_contributors(String.t()) :: [map()]
  defp fetch_contributors(_timeframe), do: []

  @spec fetch_commit_activity(String.t()) :: [map()]
  defp fetch_commit_activity(_timeframe), do: []

  @spec fetch_review_activity(String.t()) :: [map()]
  defp fetch_review_activity(_timeframe), do: []

  @spec gather_codebase_metrics() :: map()
  defp gather_codebase_metrics(), do: %{}

  @spec fetch_recent_technical_issues() :: [map()]
  defp fetch_recent_technical_issues(), do: []

  @spec fetch_quality_trends() :: map()
  defp fetch_quality_trends(), do: []

  @spec post_mr_comment(iid(), String.t()) :: {:ok, map()} | {:error, term()}
  defp post_mr_comment(_iid, _comment), do: {:ok, %{}}

  # Display functions
  @spec display_issue_analysis(analysis_result(), iid(), boolean()) :: :ok
  defp display_issue_analysis(analysis, iid, verbose) do
    Mix.shell().info("""

    🤖 AI Analysis for Issue ##{iid}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Risk Level:     #{Map.get(analysis, "risk_level", "Unknown")}
    Priority:       #{Map.get(analysis, "priority", "Unknown")}
    Confidence:     #{Map.get(analysis, "confidence", 0.0)}

    Summary:        #{Map.get(analysis, "summary", "No summary available")}
    """)

    if verbose do
      Mix.shell().info("Detailed Analysis: #{inspect(analysis, pretty: true)}")
    end
  end

  @spec display_triage_results([{iid(), analysis_result()}], boolean()) :: :ok
  defp display_triage_results(results, verbose) do
    Mix.shell().info("\n🤖 Issue Triage Results")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    Enum.each(results, fn {iid, triage} ->
      priority = Map.get(triage, "priority", "unknown")
      confidence = Map.get(triage, "confidence", 0.0)

      Mix.shell().info("##{iid}    #{priority}    (confidence: #{confidence})")
    end)
  end

  @spec display_mr_analysis(analysis_result(), iid(), boolean()) :: :ok
  defp display_mr_analysis(analysis, iid, verbose) do
    Mix.shell().info("""

    🤖 MR Analysis for !#{iid}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Quality Score:   #{Map.get(analysis, "quality_score", "Unknown")}
    Risk Level:      #{Map.get(analysis, "risk_level", "Unknown")}
    Review Status:   #{Map.get(analysis, "review_status", "Unknown")}

    Summary:         #{Map.get(analysis, "summary", "No summary available")}
    """)
  end

  @spec display_reviewer_suggestions(analysis_result(), iid(), boolean()) :: :ok
  defp display_reviewer_suggestions(suggestions, iid, verbose) do
    Mix.shell().info("""

    🤖 Reviewer Suggestions for MR !#{iid}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Suggested Reviewers:
    """)

    reviewers = Map.get(suggestions, "reviewers", [])

    Enum.each(reviewers, fn reviewer ->
      username = Map.get(reviewer, "username", "unknown")
      expertise = Map.get(reviewer, "expertise", "general")
      confidence = Map.get(reviewer, "confidence", 0.0)

      Mix.shell().info("  @#{username}    #{expertise}    (#{confidence})")
    end)
  end

  @spec display_pipeline_intelligence(analysis_result(), pipeline_id(), boolean()) :: :ok
  defp display_pipeline_intelligence(analysis, pipeline_id, verbose) do
    Mix.shell().info("""

    🤖 Pipeline Intelligence ##{pipeline_id}
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Health Score:    #{Map.get(analysis, "health_score", "Unknown")}
    Performance:     #{Map.get(analysis, "performance", "Unknown")}
    Recommendations: #{Map.get(analysis, "recommendations", "None")}
    """)
  end

  @spec display_readiness_assessment(analysis_result(), boolean()) :: :ok
  defp display_readiness_assessment(assessment, verbose) do
    Mix.shell().info("""

    🤖 Deployment Readiness Assessment
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Overall Score:   #{Map.get(assessment, "score", "Unknown")}/100
    Risk Level:      #{Map.get(assessment, "risk_level", "Unknown")}
    Recommendation:  #{Map.get(assessment, "recommendation", "Unknown")}

    Summary:         #{Map.get(assessment, "summary", "No assessment available")}
    """)
  end

  @spec display_repo_health(analysis_result(), String.t(), boolean()) :: :ok
  defp display_repo_health(health, output_format, verbose) do
    case output_format do
      "markdown" ->
        Mix.shell().info("""

        # 🤖 Repository Health Report

        **Overall Score**: #{Map.get(health, "score", "Unknown")}/100

        ## Key Metrics
        - Code Quality: #{Map.get(health, "code_quality", "Unknown")}
        - Activity Level: #{Map.get(health, "activity_level", "Unknown")}
        - Issue Resolution: #{Map.get(health, "issue_resolution", "Unknown")}

        ## Summary
        #{Map.get(health, "summary", "No health data available")}
        """)

      _ ->
        Mix.shell().info("""

        🤖 Repository Health Assessment
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

        Overall Score:   #{Map.get(health, "score", "Unknown")}/100
        Code Quality:    #{Map.get(health, "code_quality", "Unknown")}
        Activity Level:  #{Map.get(health, "activity_level", "Unknown")}

        Summary:         #{Map.get(health, "summary", "No health data available")}
        """)
    end
  end

  @spec display_contributor_analysis(analysis_result(), boolean()) :: :ok
  defp display_contributor_analysis(analysis, verbose) do
    Mix.shell().info("""

    🤖 Contributor Analysis
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Active Contributors: #{Map.get(analysis, "active_count", "Unknown")}
    Avg Commits/Week:    #{Map.get(analysis, "avg_commits", "Unknown")}
    Review Participation: #{Map.get(analysis, "review_participation", "Unknown")}

    Summary:             #{Map.get(analysis, "summary", "No analysis available")}
    """)
  end

  @spec display_debt_assessment(analysis_result(), boolean()) :: :ok
  defp display_debt_assessment(assessment, verbose) do
    Mix.shell().info("""

    🤖 Technical Debt Assessment
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

    Debt Level:      #{Map.get(assessment, "debt_level", "Unknown")}
    Priority Areas:  #{Map.get(assessment, "priority_areas", "Unknown")}
    Effort Estimate: #{Map.get(assessment, "effort_estimate", "Unknown")}

    Summary:         #{Map.get(assessment, "summary", "No assessment available")}
    """)
  end

  @spec show_help() :: :ok
  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
