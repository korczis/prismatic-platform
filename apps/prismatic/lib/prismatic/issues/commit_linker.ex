defmodule Prismatic.Issues.CommitLinker do
  @moduledoc """
  Bidirectional commit-issue linking with intelligent caching.

  Provides deep integration between Git commits and GitLab issues with:
  - Automatic commit analysis and issue matching
  - Bidirectional reference tracking
  - ETS-based caching for fast lookups
  - Background MCP sync capability
  - Progressive updates with step-by-step tracking

  ## Architecture

      Commits ↔ Cache (ETS) ↔ GitLab Issues
                   ↓
              Blackboard
                   ↓
            Background MCP

  ## Usage

      # Full bidirectional sync
      {:ok, result} = CommitLinker.sync_all()

      # Link specific commit to issue
      {:ok, link} = CommitLinker.link_commit_to_issue("abc123", 160)

      # Get all links for an issue
      {:ok, commits} = CommitLinker.get_commits_for_issue(160)

      # Background sync via MCP
      CommitLinker.start_background_sync()
  """

  use GenServer
  require Logger

  alias Prismatic.Issues.Adapters.GitLab

  @ets_table :commit_issue_links
  @blackboard_key "commit_linker:state"
  @gitlab_project "korczis/prismatic-platform"

  # Commit type patterns for automatic classification
  @commit_patterns %{
    feat: ~r/^feat(\(.+\))?:/,
    fix: ~r/^fix(\(.+\))?:/,
    docs: ~r/^docs(\(.+\))?:/,
    chore: ~r/^chore(\(.+\))?:/,
    test: ~r/^test(\(.+\))?:/,
    refactor: ~r/^refactor(\(.+\))?:/,
    perf: ~r/^perf(\(.+\))?:/,
    ci: ~r/^ci(\(.+\))?:/
  }

  # Link types
  @type link_type :: :implements | :fixes | :references | :closes | :relates_to

  @type commit_info :: %{
          hash: String.t(),
          short_hash: String.t(),
          subject: String.t(),
          body: String.t(),
          type: atom(),
          scope: String.t() | nil,
          date: DateTime.t(),
          author: String.t()
        }

  @type issue_link :: %{
          commit_hash: String.t(),
          issue_iid: integer(),
          link_type: link_type(),
          created_at: DateTime.t(),
          synced_to_gitlab: boolean(),
          confidence: float()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze all recent commits and create links to issues.
  Returns progress updates for each commit processed.
  """
  @spec sync_all(keyword()) :: {:ok, map()} | {:error, term()}
  def sync_all(opts \\ []) do
    GenServer.call(__MODULE__, {:sync_all, opts}, 120_000)
  end

  @doc """
  Link a specific commit to an issue.
  """
  @spec link_commit_to_issue(String.t(), integer(), link_type()) ::
          {:ok, issue_link()} | {:error, term()}
  def link_commit_to_issue(commit_hash, issue_iid, link_type \\ :references) do
    GenServer.call(__MODULE__, {:link, commit_hash, issue_iid, link_type}, 30_000)
  end

  @doc """
  Get all commits linked to an issue.
  """
  @spec get_commits_for_issue(integer()) :: {:ok, [commit_info()]} | {:error, term()}
  def get_commits_for_issue(issue_iid) do
    GenServer.call(__MODULE__, {:get_commits_for_issue, issue_iid}, 10_000)
  end

  @doc """
  Get all issues linked to a commit.
  """
  @spec get_issues_for_commit(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_issues_for_commit(commit_hash) do
    GenServer.call(__MODULE__, {:get_issues_for_commit, commit_hash}, 10_000)
  end

  @doc """
  Update GitLab issue with commit references.
  """
  @spec update_issue_with_commits(integer()) :: {:ok, map()} | {:error, term()}
  def update_issue_with_commits(issue_iid) do
    GenServer.call(__MODULE__, {:update_issue_with_commits, issue_iid}, 30_000)
  end

  @doc """
  Get cache statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Clear cache and rebuild from scratch.
  """
  @spec rebuild_cache() :: :ok
  def rebuild_cache do
    GenServer.call(__MODULE__, :rebuild_cache, 60_000)
  end

  @doc """
  Start background sync process via MCP.
  """
  @spec start_background_sync() :: {:ok, pid()} | {:error, term()}
  def start_background_sync do
    GenServer.call(__MODULE__, :start_background_sync, 5_000)
  end

  @doc """
  Publish current state to Blackboard for MCP coordination.
  """
  @spec publish_to_blackboard() :: :ok | {:error, term()}
  def publish_to_blackboard do
    GenServer.cast(__MODULE__, :publish_to_blackboard)
  end

  # ============================================================================
  # Server Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    # Create ETS table for caching
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %{
      commits: %{},
      issues: %{},
      links: [],
      last_sync: nil,
      sync_in_progress: false,
      background_sync_pid: nil,
      stats: %{
        total_commits: 0,
        total_issues: 0,
        total_links: 0,
        last_gitlab_update: nil
      }
    }

    # Schedule initial cache warm-up
    Process.send_after(self(), :warm_cache, 1_000)

    Logger.info("[CommitLinker] Started with ETS table #{@ets_table}")
    {:ok, state}
  end

  @impl true
  def handle_call({:sync_all, opts}, _from, state) do
    if state.sync_in_progress do
      {:reply, {:error, :sync_in_progress}, state}
    else
      new_state = %{state | sync_in_progress: true}

      {result, updated_state} = do_sync_all(opts, new_state)
      final_state = %{updated_state | sync_in_progress: false, last_sync: DateTime.utc_now()}
      {:reply, result, final_state}
    end
  end

  @impl true
  def handle_call({:link, commit_hash, issue_iid, link_type}, _from, state) do
    link = %{
      commit_hash: commit_hash,
      issue_iid: issue_iid,
      link_type: link_type,
      created_at: DateTime.utc_now(),
      synced_to_gitlab: false,
      confidence: 1.0
    }

    # Store in ETS
    :ets.insert(@ets_table, {{:link, commit_hash, issue_iid}, link})

    new_links = [link | state.links]
    new_state = %{state | links: new_links}

    Logger.info("[CommitLinker] Created link: #{commit_hash} -> ##{issue_iid} (#{link_type})")
    {:reply, {:ok, link}, new_state}
  end

  @impl true
  def handle_call({:get_commits_for_issue, issue_iid}, _from, state) do
    commits =
      :ets.match_object(@ets_table, {{:link, :_, issue_iid}, :_})
      |> Enum.map(fn {{:link, hash, _}, link} ->
        case :ets.lookup(@ets_table, {:commit, hash}) do
          [{{:commit, _}, commit}] -> Map.put(commit, :link_info, link)
          [] -> nil
        end
      end)
      |> Enum.filter(&(&1 != nil))

    {:reply, {:ok, commits}, state}
  end

  @impl true
  def handle_call({:get_issues_for_commit, commit_hash}, _from, state) do
    issues =
      :ets.match_object(@ets_table, {{:link, commit_hash, :_}, :_})
      |> Enum.map(fn {{:link, _, iid}, link} ->
        case :ets.lookup(@ets_table, {:issue, iid}) do
          [{{:issue, _}, issue}] -> Map.put(issue, :link_info, link)
          [] -> %{iid: iid, link_info: link}
        end
      end)

    {:reply, {:ok, issues}, state}
  end

  @impl true
  def handle_call({:update_issue_with_commits, issue_iid}, _from, state) do
    case do_update_issue_with_commits(issue_iid, state) do
      {:ok, result} ->
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    ets_stats = %{
      ets_size: :ets.info(@ets_table, :size),
      memory_bytes: :ets.info(@ets_table, :memory) * :erlang.system_info(:wordsize)
    }

    {:reply, Map.merge(state.stats, ets_stats), state}
  end

  @impl true
  def handle_call(:rebuild_cache, _from, state) do
    :ets.delete_all_objects(@ets_table)
    new_state = %{state | commits: %{}, issues: %{}, links: [], stats: %{}}
    send(self(), :warm_cache)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:get_all_links, _from, state) do
    links =
      :ets.match_object(@ets_table, {{:link, :_, :_}, :_})
      |> Enum.map(fn {_, link} -> link end)

    {:reply, links, state}
  end

  @impl true
  def handle_call(:verify_link_integrity, _from, state) do
    # Get all links
    links =
      :ets.match_object(@ets_table, {{:link, :_, :_}, :_})
      |> Enum.map(fn {_, link} -> link end)

    # Verify each link has corresponding commit and issue
    verification_results =
      links
      |> Enum.map(fn link ->
        commit_exists =
          case :ets.lookup(@ets_table, {:commit_short, link.commit_hash}) do
            [] -> false
            _ -> true
          end

        issue_exists =
          case :ets.lookup(@ets_table, {:issue, link.issue_iid}) do
            [] -> false
            _ -> true
          end

        %{
          link: link,
          commit_exists: commit_exists,
          issue_exists: issue_exists,
          bidirectional: commit_exists and issue_exists
        }
      end)

    valid_links = Enum.filter(verification_results, & &1.bidirectional)
    orphaned_links = Enum.reject(verification_results, & &1.bidirectional)

    links_count = Enum.count(links)
    valid_links_count = Enum.count(valid_links)

    result = %{
      total_links: links_count,
      valid_bidirectional_links: valid_links_count,
      orphaned_links: Enum.count(orphaned_links),
      integrity_score:
        if(links_count > 0, do: valid_links_count / links_count, else: 1.0),
      orphaned_details: Enum.take(orphaned_links, 10)
    }

    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call(:start_background_sync, _from, state) do
    if state.background_sync_pid && Process.alive?(state.background_sync_pid) do
      {:reply, {:ok, state.background_sync_pid}, state}
    else
      pid = spawn_link(fn -> background_sync_loop() end)
      {:reply, {:ok, pid}, %{state | background_sync_pid: pid}}
    end
  end

  @impl true
  def handle_cast(:publish_to_blackboard, state) do
    # Publish to Blackboard for MCP coordination
    blackboard_data = %{
      last_sync: state.last_sync,
      stats: state.stats,
      sync_in_progress: state.sync_in_progress,
      links_count: Enum.count(state.links)
    }

    case publish_to_mcp_blackboard(blackboard_data) do
      {:ok, _} ->
        Logger.debug("[CommitLinker] Published state to Blackboard")

      :ok ->
        Logger.debug("[CommitLinker] Published state to Blackboard")

      {:error, reason} ->
        Logger.warning("[CommitLinker] Failed to publish to Blackboard: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:warm_cache, state) do
    Logger.info("[CommitLinker] Warming cache...")

    # Load recent commits (returns empty list if git not available)
    commits = load_recent_commits(30)

    Enum.each(commits, fn commit ->
      :ets.insert(@ets_table, {{:commit, commit.hash}, commit})
    end)

    commits_count = Enum.count(commits)

    # Load GitLab issues (gracefully handle failures)
    case load_gitlab_issues() do
      {:ok, issues} ->
        Enum.each(issues, fn issue ->
          :ets.insert(@ets_table, {{:issue, issue.iid}, issue})
        end)

        issues_count = Enum.count(issues)

        new_stats = %{
          total_commits: commits_count,
          total_issues: issues_count,
          total_links: 0,
          last_gitlab_update: DateTime.utc_now()
        }

        Logger.info(
          "[CommitLinker] Cache warmed: #{commits_count} commits, #{issues_count} issues"
        )

        {:noreply, %{state | stats: new_stats}}

      {:error, :no_gitlab_token} ->
        Logger.info("[CommitLinker] GitLab token not configured, skipping issue loading")

        new_stats = %{
          total_commits: commits_count,
          total_issues: 0,
          total_links: 0,
          last_gitlab_update: nil
        }

        {:noreply, %{state | stats: new_stats}}

      {:error, reason} ->
        Logger.warning(
          "[CommitLinker] Failed to load GitLab issues: #{inspect(reason)}, continuing without issue cache"
        )

        new_stats = %{
          total_commits: commits_count,
          total_issues: 0,
          total_links: 0,
          last_gitlab_update: nil
        }

        {:noreply, %{state | stats: new_stats}}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp do_sync_all(opts, state) do
    days = Keyword.get(opts, :days, 7)
    update_gitlab = Keyword.get(opts, :update_gitlab, true)

    Logger.info("[CommitLinker] Starting full sync (last #{days} days)")

    # Step 1: Load commits
    commits = load_recent_commits(days)
    commits_count = Enum.count(commits)
    Logger.info("[CommitLinker] Step 1/5: Loaded #{commits_count} commits")

    # Step 2: Load issues
    {:ok, issues} = load_gitlab_issues()
    issues_count = Enum.count(issues)
    Logger.info("[CommitLinker] Step 2/5: Loaded #{issues_count} issues")

    # Step 3: Analyze and create links
    links = analyze_and_link(commits, issues)
    links_count = Enum.count(links)
    Logger.info("[CommitLinker] Step 3/5: Created #{links_count} links")

    # Step 4: Cache everything
    cache_all(commits, issues, links)
    Logger.info("[CommitLinker] Step 4/5: Cached all data")

    # Step 5: Update GitLab issues (if enabled)
    gitlab_updates =
      if update_gitlab do
        update_all_issues_with_commits(issues, links)
      else
        []
      end

    gitlab_updates_count = Enum.count(gitlab_updates)
    Logger.info("[CommitLinker] Step 5/5: Updated #{gitlab_updates_count} GitLab issues")

    result = %{
      commits_analyzed: commits_count,
      issues_loaded: issues_count,
      links_created: links_count,
      gitlab_updates: gitlab_updates_count,
      details: %{
        commits: Enum.map(commits, & &1.short_hash),
        issues: Enum.map(issues, & &1.iid),
        links: Enum.map(links, fn l -> "#{l.commit_hash} -> ##{l.issue_iid}" end)
      }
    }

    new_stats = %{
      total_commits: commits_count,
      total_issues: issues_count,
      total_links: links_count,
      last_gitlab_update: DateTime.utc_now()
    }

    {{:ok, result}, %{state | links: links, stats: new_stats}}
  end

  defp load_recent_commits(days) do
    since_date = Date.add(Date.utc_today(), -days)

    try do
      {output, 0} =
        System.cmd("git", [
          "log",
          "--format=%H|%h|%s|%aI|%an",
          "--since=#{since_date}",
          "-100"
        ])

      output
      |> String.split("\n", trim: true)
      |> Enum.map(&parse_commit_line/1)
      |> Enum.filter(&(&1 != nil))
    rescue
      e in ErlangError ->
        case e.original do
          :enoent ->
            Logger.info(
              "[CommitLinker] Git not available (production Docker environment), skipping commit loading"
            )

            []

          _ ->
            Logger.warning("[CommitLinker] Error loading commits: #{inspect(e)}")
            []
        end
    catch
      :error, :enoent ->
        Logger.info(
          "[CommitLinker] Git not available (production Docker environment), skipping commit loading"
        )

        []
    end
  end

  defp parse_commit_line(line) do
    case String.split(line, "|", parts: 5) do
      [hash, short, subject, date, author] ->
        {type, scope} = parse_commit_type(subject)

        %{
          hash: hash,
          short_hash: short,
          subject: subject,
          type: type,
          scope: scope,
          date: parse_date(date),
          author: author
        }

      _ ->
        nil
    end
  end

  defp parse_commit_type(subject) do
    result =
      Enum.find_value(@commit_patterns, {:other, nil}, fn {type, pattern} ->
        if Regex.match?(pattern, subject) do
          scope = extract_scope(subject)
          {type, scope}
        else
          nil
        end
      end)

    result
  end

  defp extract_scope(subject) do
    case Regex.run(~r/^\w+\(([^)]+)\):/, subject) do
      [_, scope] -> scope
      _ -> nil
    end
  end

  defp parse_date(date_string) do
    case DateTime.from_iso8601(date_string) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end

  defp load_gitlab_issues do
    token = System.get_env("GITLAB_TOKEN")

    if token do
      config = %{
        token: token,
        project_id: @gitlab_project
      }

      case GitLab.list_remote(config: config, state: "all", per_page: 100) do
        {:ok, issues} ->
          parsed =
            issues
            |> Enum.map(fn issue ->
              %{
                iid: String.to_integer(issue.external_id),
                title: issue.title,
                state: issue.status,
                labels: issue.labels,
                url: issue.external_url
              }
            end)

          {:ok, parsed}

        error ->
          error
      end
    else
      {:error, :no_gitlab_token}
    end
  end

  defp analyze_and_link(commits, issues) do
    # Build issue keyword index for matching
    issue_keywords =
      issues
      |> Enum.flat_map(fn issue ->
        keywords = extract_keywords(issue.title)
        Enum.map(keywords, fn kw -> {kw, issue.iid} end)
      end)
      |> Enum.into(%{})

    commits
    |> Enum.flat_map(fn commit ->
      matching_issues = find_matching_issues(commit, issues, issue_keywords)

      Enum.map(matching_issues, fn {iid, confidence, link_type} ->
        %{
          commit_hash: commit.short_hash,
          issue_iid: iid,
          link_type: link_type,
          created_at: DateTime.utc_now(),
          synced_to_gitlab: false,
          confidence: confidence
        }
      end)
    end)
    |> Enum.uniq_by(fn l -> {l.commit_hash, l.issue_iid} end)
  end

  defp extract_keywords(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, " ")
    |> String.split()
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.uniq()
  end

  defp find_matching_issues(commit, issues, issue_keywords) do
    commit_keywords = extract_keywords(commit.subject)
    commit_scope = commit.scope && String.downcase(commit.scope)

    issues
    |> Enum.map(fn issue ->
      # Calculate matching score
      title_lower = String.downcase(issue.title)

      # Direct keyword matches
      commit_keywords_count = Enum.count(commit_keywords)

      keyword_score =
        commit_keywords
        |> Enum.count(fn kw ->
          Map.has_key?(issue_keywords, kw) && issue_keywords[kw] == issue.iid
        end)
        |> Kernel./(max(commit_keywords_count, 1))

      # Scope match (e.g., commit scope "coverage" matches issue with "coverage" in title)
      scope_score =
        if commit_scope && String.contains?(title_lower, commit_scope) do
          0.4
        else
          0.0
        end

      # Type match (feat -> FEAT in title, fix -> FIX in title)
      type_score =
        cond do
          commit.type == :feat && String.contains?(title_lower, "feat") -> 0.3
          commit.type == :fix && String.contains?(title_lower, "fix") -> 0.3
          true -> 0.0
        end

      total_score = keyword_score + scope_score + type_score

      link_type =
        cond do
          commit.type == :fix -> :fixes
          commit.type == :feat -> :implements
          true -> :references
        end

      {issue.iid, total_score, link_type}
    end)
    |> Enum.filter(fn {_, score, _} -> score > 0.3 end)
    |> Enum.sort_by(fn {_, score, _} -> -score end)
    |> Enum.take(3)
  end

  defp cache_all(commits, issues, links) do
    # Cache commits
    Enum.each(commits, fn commit ->
      :ets.insert(@ets_table, {{:commit, commit.hash}, commit})
      :ets.insert(@ets_table, {{:commit_short, commit.short_hash}, commit})
    end)

    # Cache issues
    Enum.each(issues, fn issue ->
      :ets.insert(@ets_table, {{:issue, issue.iid}, issue})
    end)

    # Cache links
    Enum.each(links, fn link ->
      :ets.insert(@ets_table, {{:link, link.commit_hash, link.issue_iid}, link})
    end)

    :ok
  end

  defp update_all_issues_with_commits(issues, links) do
    # Group links by issue
    links_by_issue =
      links
      |> Enum.group_by(& &1.issue_iid)

    issues
    |> Enum.filter(fn issue -> Map.has_key?(links_by_issue, issue.iid) end)
    |> Enum.map(fn issue ->
      issue_links = Map.get(links_by_issue, issue.iid, [])

      case update_gitlab_issue_description(issue.iid, issue_links) do
        {:ok, _} ->
          Logger.info(
            "[CommitLinker] Updated issue ##{issue.iid} with #{Enum.count(issue_links)} commit refs"
          )

          {:ok, issue.iid}

        {:error, reason} ->
          Logger.warning(
            "[CommitLinker] Failed to update issue ##{issue.iid}: #{inspect(reason)}"
          )

          {:error, issue.iid, reason}
      end
    end)
    |> Enum.filter(fn
      {:ok, _} -> true
      _ -> false
    end)
  end

  defp do_update_issue_with_commits(issue_iid, _state) do
    links =
      :ets.match_object(@ets_table, {{:link, :_, issue_iid}, :_})
      |> Enum.map(fn {_, link} -> link end)

    if Enum.empty?(links) do
      {:ok, %{issue_iid: issue_iid, commits_added: 0}}
    else
      update_gitlab_issue_description(issue_iid, links)
    end
  end

  defp update_gitlab_issue_description(issue_iid, links) do
    token = System.get_env("GITLAB_TOKEN")

    if token do
      # Build commit reference section
      commit_section = build_commit_section(links)

      # Get current issue
      project_id = URI.encode_www_form(@gitlab_project)
      url = "https://gitlab.com/api/v4/projects/#{project_id}/issues/#{issue_iid}"

      headers = [
        {"Content-Type", "application/json"},
        {"PRIVATE-TOKEN", token}
      ]

      case Req.get(url, headers: headers) do
        {:ok, %{status: 200, body: issue}} ->
          current_description = Map.get(issue, "description", "")

          # Check if already has commit section
          new_description =
            if String.contains?(current_description, "## Related Commits") do
              # Replace existing section
              Regex.replace(
                ~r/## Related Commits\n.*?(?=\n## |\z)/s,
                current_description,
                commit_section
              )
            else
              # Append new section
              current_description <> "\n\n" <> commit_section
            end

          # Update issue
          update_body = %{description: new_description}

          case Req.put(url, headers: headers, json: update_body) do
            {:ok, %{status: 200}} ->
              # Mark links as synced
              Enum.each(links, fn link ->
                updated_link = %{link | synced_to_gitlab: true}
                :ets.insert(@ets_table, {{:link, link.commit_hash, link.issue_iid}, updated_link})
              end)

              {:ok, %{issue_iid: issue_iid, commits_added: Enum.count(links)}}

            {:ok, %{status: status, body: body}} ->
              {:error, {:api_error, status, body}}

            {:error, reason} ->
              {:error, reason}
          end

        {:ok, %{status: status}} ->
          {:error, {:fetch_failed, status}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :no_gitlab_token}
    end
  end

  defp build_commit_section(links) do
    commit_lines =
      links
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
      |> Enum.map(fn link ->
        type_emoji =
          case link.link_type do
            :implements -> "✨"
            :fixes -> "🐛"
            :closes -> "✅"
            :references -> "🔗"
            _ -> "📝"
          end

        # Clamp confidence to 0.0-1.0 range and calculate bar
        confidence = max(0.0, min(1.0, link.confidence || 0.0))
        filled = round(confidence * 5)
        empty = max(0, 5 - filled)
        confidence_bar = String.duplicate("█", filled) <> String.duplicate("░", empty)

        "- #{type_emoji} `#{link.commit_hash}` (#{link.link_type}) #{confidence_bar}"
      end)
      |> Enum.join("\n")

    """
    ## Related Commits

    #{commit_lines}

    ---
    *Auto-linked by Prismatic CommitLinker*
    """
  end

  defp background_sync_loop do
    Logger.info("[CommitLinker] Background sync loop started")

    receive do
      :stop ->
        Logger.info("[CommitLinker] Background sync loop stopped")
        :ok
    after
      # Sync every 5 minutes
      300_000 ->
        Logger.debug("[CommitLinker] Background sync tick")

        case sync_all(days: 1, update_gitlab: false) do
          {:ok, result} ->
            Logger.info("[CommitLinker] Background sync: #{result.links_created} new links")

          {:error, reason} ->
            Logger.warning("[CommitLinker] Background sync failed: #{inspect(reason)}")
        end

        # Publish to blackboard
        publish_to_blackboard()

        background_sync_loop()
    end
  end

  defp publish_to_mcp_blackboard(data) do
    # Try to publish via MCP Blackboard if available
    try do
      case Code.ensure_loaded(Prismatic.MCP.Blackboard) do
        {:module, _} ->
          # Blackboard.put requires (frame, key, value) format
          Prismatic.MCP.Blackboard.put("coordination", @blackboard_key, data)

        {:error, _} ->
          {:error, :blackboard_not_available}
      end
    rescue
      _ -> {:error, :blackboard_error}
    end
  end

  # ============================================================================
  # Extended API for Advanced Operations
  # ============================================================================

  @doc """
  Get all links from the ETS cache.
  """
  @spec get_all_links() :: [issue_link()]
  def get_all_links do
    GenServer.call(__MODULE__, :get_all_links, 10_000)
  end

  @doc """
  Verify bidirectional link integrity.
  Returns issues where commits reference issues and vice versa.
  """
  @spec verify_link_integrity() :: {:ok, map()} | {:error, term()}
  def verify_link_integrity do
    GenServer.call(__MODULE__, :verify_link_integrity, 30_000)
  end

  @doc """
  Get cache performance statistics.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    %{
      ets_size: :ets.info(@ets_table, :size),
      memory_words: :ets.info(@ets_table, :memory),
      memory_bytes: :ets.info(@ets_table, :memory) * :erlang.system_info(:wordsize),
      type: :ets.info(@ets_table, :type),
      read_concurrency: :ets.info(@ets_table, :read_concurrency)
    }
  end
end
