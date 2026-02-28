defmodule Prismatic.Issues.Adapters.Behaviour do
  @moduledoc """
  Behaviour definition for external issue tracker adapters.

  ## Overview

  All issue tracker adapters must implement this behaviour to enable:

  - Bidirectional synchronization
  - Issue creation/update/close
  - Comment management
  - Remote issue fetching

  ## Implementing an Adapter

      defmodule MyApp.Issues.Adapters.Custom do
        @behaviour Prismatic.Issues.Adapters.Behaviour

        @impl true
        def sync(issues, opts) do
          # Sync implementation
        end

        @impl true
        def create(issue, opts) do
          # Create implementation
        end

        # ... implement all callbacks
      end

  ## Available Adapters

  - `Prismatic.Issues.Adapters.GitHub` - GitHub Issues
  - `Prismatic.Issues.Adapters.GitLab` - GitLab Issues
  - `Prismatic.Issues.Adapters.Jira` - Jira Issues
  - `Prismatic.Issues.Adapters.Linear` - Linear Issues
  """

  alias Prismatic.Issues.Issue

  @type sync_result :: {:ok, map()} | {:error, term()}
  @type issue_result :: {:ok, map()} | {:error, term()}
  @type comment_result :: {:ok, map()} | {:error, term()}
  @type fetch_result :: {:ok, Issue.t()} | {:error, term()}
  @type list_result :: {:ok, [Issue.t()]} | {:error, term()}

  @doc """
  Synchronizes a list of issues with the external system.

  Should handle:
  - Creating new issues (no external_id)
  - Updating existing issues (has external_id)
  - Closing completed issues

  Returns sync statistics including created, updated, closed counts and any errors.
  """
  @callback sync([Issue.t()], keyword()) :: sync_result()

  @doc """
  Creates a new issue in the external system.

  Returns external reference information (external_id, external_url) on success.
  """
  @callback create(Issue.t(), keyword()) :: issue_result()

  @doc """
  Updates an existing issue in the external system.

  Requires issue to have an external_id.
  """
  @callback update(Issue.t(), keyword()) :: issue_result()

  @doc """
  Closes an issue in the external system.

  Requires issue to have an external_id.
  """
  @callback close(Issue.t(), keyword()) :: issue_result()

  @doc """
  Adds a comment to an issue in the external system.

  Requires issue to have an external_id.
  """
  @callback add_comment(Issue.t(), String.t(), keyword()) :: comment_result()

  @doc """
  Fetches an issue from the external system by its external ID.

  Returns issue data mapped to local format.
  """
  @callback fetch(String.t(), keyword()) :: fetch_result()

  @doc """
  Lists issues from the external system.

  Supports filtering by state, labels, assignee, etc.
  """
  @callback list_remote(keyword()) :: list_result()
end
