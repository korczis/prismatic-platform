defmodule Prismatic.Auto.GitLabSync do
  @moduledoc """
  GitLab issue writeback for the Auto development loop.

  After autonomous implementation and commit, this module updates the
  original GitLab issue with:
  - Progress comments documenting what was done
  - Label updates (status::in-progress -> status::done)
  - Optional issue closing for fully resolved items

  ## Usage

      {:ok, _} = GitLabSync.update_issue_started(config, work_item)
      {:ok, _} = GitLabSync.update_issue_completed(config, work_item)
      {:ok, _} = GitLabSync.close_issue(config, work_item)
  """

  require Logger

  alias Prismatic.Auto.WorkItem
  alias Prismatic.Utils.GitLabClient

  @doc """
  Posts a comment to the GitLab issue indicating work has started.
  """
  @spec update_issue_started(map(), WorkItem.t()) :: {:ok, map()} | {:error, term()}
  def update_issue_started(config, %WorkItem{gitlab_iid: iid, title: title}) do
    comment = """
    **Auto Development Loop - Work Started**

    The autonomous development system has picked up this issue for implementation.

    - **Issue**: #{title}
    - **Branch**: `auto/#{iid}-*`
    - **Started**: #{DateTime.truncate(DateTime.utc_now(), :second)}
    - **Mode**: Autonomous (AIAD)

    Progress updates will follow.
    """

    case GitLabClient.add_issue_comment(config, iid, String.trim(comment)) do
      {:ok, _} = result ->
        Logger.info("[Auto.GitLabSync] Posted start comment on issue ##{iid}")
        result

      {:error, reason} = error ->
        Logger.warning(
          "[Auto.GitLabSync] Failed to post start comment on ##{iid}: #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Posts a completion comment with implementation details and commit SHA.
  """
  @spec update_issue_completed(map(), WorkItem.t()) :: {:ok, map()} | {:error, term()}
  def update_issue_completed(config, %WorkItem{} = item) do
    duration_str =
      case WorkItem.duration(item) do
        nil -> "N/A"
        secs -> "#{div(secs, 60)}m #{rem(secs, 60)}s"
      end

    log_entries =
      item.progress_log
      |> Enum.reverse()
      |> Enum.map(fn {ts, msg} -> "- `#{DateTime.to_iso8601(ts)}` #{msg}" end)
      |> Enum.join("\n")

    comment = """
    **Auto Development Loop - Implementation Complete**

    - **Status**: #{if item.status == :completed, do: "SUCCESS", else: "FAILED"}
    - **Commit**: `#{item.commit_sha || "N/A"}`
    - **Branch**: `#{item.branch_name || "N/A"}`
    - **Duration**: #{duration_str}

    <details>
    <summary>Progress Log</summary>

    #{log_entries}

    </details>
    """

    case GitLabClient.add_issue_comment(config, item.gitlab_iid, String.trim(comment)) do
      {:ok, _} = result ->
        Logger.info("[Auto.GitLabSync] Posted completion comment on issue ##{item.gitlab_iid}")
        result

      {:error, reason} = error ->
        Logger.warning(
          "[Auto.GitLabSync] Failed to post completion on ##{item.gitlab_iid}: #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Updates issue labels to reflect current status.

  Removes old status labels and adds the new one.
  """
  @spec update_issue_labels(map(), integer(), String.t()) :: {:ok, map()} | {:error, term()}
  def update_issue_labels(config, iid, new_status_label) when is_integer(iid) do
    with {:ok, issue} <- GitLabClient.get_issue(config, iid) do
      current_labels =
        issue
        |> Map.get("labels", [])
        |> Enum.map(fn
          %{"name" => name} -> name
          name when is_binary(name) -> name
          _ -> ""
        end)

      # Remove old status labels, add new one
      updated_labels =
        current_labels
        |> Enum.reject(&String.starts_with?(&1, "status::"))
        |> Kernel.++([new_status_label, "autonomous"])
        |> Enum.uniq()
        |> Enum.join(",")

      update_issue(config, iid, %{labels: updated_labels})
    end
  end

  @doc """
  Closes a GitLab issue with a resolution comment.
  """
  @spec close_issue(map(), WorkItem.t()) :: {:ok, map()} | {:error, term()}
  def close_issue(config, %WorkItem{gitlab_iid: iid} = item) do
    with {:ok, _} <- update_issue_completed(config, item),
         {:ok, _} <- update_issue_labels(config, iid, "status::done"),
         {:ok, result} <- update_issue(config, iid, %{state_event: "close"}) do
      Logger.info("[Auto.GitLabSync] Closed issue ##{iid}")
      {:ok, result}
    end
  end

  @doc """
  Posts a failure comment on the GitLab issue.
  """
  @spec update_issue_failed(map(), WorkItem.t()) :: {:ok, map()} | {:error, term()}
  def update_issue_failed(config, %WorkItem{} = item) do
    comment = """
    **Auto Development Loop - Implementation Failed**

    The autonomous system was unable to complete this issue.

    - **Error**: #{item.error || "Unknown error"}
    - **Failed At**: #{item.status}
    - **Duration**: #{format_duration(item)}

    This issue has been returned to the queue for manual review or retry.
    """

    with {:ok, _} <- GitLabClient.add_issue_comment(config, item.gitlab_iid, String.trim(comment)),
         {:ok, _} <- update_issue_labels(config, item.gitlab_iid, "status::todo") do
      Logger.info("[Auto.GitLabSync] Posted failure comment on issue ##{item.gitlab_iid}")
      {:ok, :failure_reported}
    end
  end

  # Private helpers

  defp update_issue(config, iid, params) do
    project_id = encode_project_id(config.project_id)

    url =
      "#{Map.get(config, :base_url, "https://gitlab.com/api/v4")}/projects/#{project_id}/issues/#{iid}"

    body = Jason.encode!(params)

    headers = [
      {"PRIVATE-TOKEN", config.token},
      {"Content-Type", "application/json"}
    ]

    case Finch.build(:put, url, headers, body)
         |> Finch.request(Prismatic.Finch) do
      {:ok, %{status: status, body: resp_body}} when status in 200..299 ->
        case Jason.decode(resp_body) do
          {:ok, data} -> {:ok, data}
          {:error, _} -> {:ok, %{}}
        end

      {:ok, %{status: status, body: resp_body}} ->
        {:error, "GitLab API error #{status}: #{String.slice(resp_body, 0, 200)}"}

      {:error, reason} ->
        {:error, "HTTP request failed: #{inspect(reason)}"}
    end
  end

  defp encode_project_id(project_id) when is_binary(project_id) do
    URI.encode_www_form(project_id)
  end

  defp format_duration(item) do
    case WorkItem.duration(item) do
      nil -> "N/A"
      secs -> "#{div(secs, 60)}m #{rem(secs, 60)}s"
    end
  end
end
