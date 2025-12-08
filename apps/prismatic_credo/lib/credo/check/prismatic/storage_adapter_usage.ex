defmodule Credo.Check.Prismatic.StorageAdapterUsage do
  @moduledoc """
  Enforces proper storage adapter usage patterns in the Prismatic platform.

  ## Rationale

  All storage operations MUST go through the unified `PrismaticStorage` API to ensure:
  - Consistent adapter selection and routing
  - Proper telemetry emission
  - Transaction coordination
  - Migration safety
  - Multi-backend consistency

  ## Historical Context

  - 2025-12: Platform-specific check for storage layer quality
  - Based on 4 storage backends (ETS, Ecto, Meilisearch, KuzuDB)
  - Ensures unified storage abstraction compliance

  ## Pattern Detection

  Detects improper storage usage:
  - Direct Repo calls that should use PrismaticStorage
  - Direct ETS operations outside storage adapters
  - Direct Meilisearch client calls
  - Inconsistent adapter selection

  ## Example

      # Bad - Direct Repo call
      def get_user(id) do
        MyApp.Repo.get(User, id)
      end

      # Good - Through PrismaticStorage
      def get_user(id) do
        PrismaticStorage.get(:database, "user:\#{id}")
      end

      # Bad - Direct ETS operation
      def cache_result(key, value) do
        :ets.insert(:my_cache, {key, value})
      end

      # Good - Through storage adapter
      def cache_result(key, value) do
        PrismaticStorage.put(:cache, key, value)
      end

  ## Configuration

      {Credo.Check.Prismatic.StorageAdapterUsage, [
        priority: :normal,
        allow_direct_repo: ["Repo.transaction", "Repo.query"],
        exclude_paths: ["storage/", "adapters/"]
      ]}
  """

  @explanation [check: @moduledoc]
  @default_params [
    allow_direct_repo: [:transaction, :query, :query!, :all, :one],
    exclude_paths: [
      "/storage/",
      "/adapters/",
      "prismatic_storage",
      "_adapter.ex",
      "/repo.ex"
    ],
    direct_ets_allowed_modules: ["PrismaticStorageEts", "Cache", "Registry"]
  ]

  use Credo.Check, category: :design, base_priority: :normal

  alias Credo.Check.Params
  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{} = source_file, params \\ []) do
    issue_meta = IssueMeta.for(source_file, params)
    exclude_paths = Params.get(params, :exclude_paths, @default_params)

    # Skip storage adapter implementations and excluded paths
    if should_skip?(source_file.filename, exclude_paths) do
      []
    else
      Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, params))
    end
  end

  defp should_skip?(filename, exclude_paths) do
    downcased = String.downcase(filename)
    Enum.any?(exclude_paths, fn pattern ->
      String.contains?(downcased, String.downcase(pattern))
    end)
  end

  # Detect direct :ets operations
  defp traverse({:., meta, [:ets, operation]} = ast, issues, issue_meta, params)
       when operation in [:insert, :lookup, :delete, :new, :select] do
    ets_allowed = Params.get(params, :direct_ets_allowed_modules, @default_params)

    # Check if we're in an allowed module
    # Note: This is a simplified check - full implementation would track module context
    if not in_allowed_module?(meta, ets_allowed) do
      issue = issue_for_direct_ets(issue_meta, Keyword.get(meta, :line), operation)
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  # Detect direct Repo operations (get, insert, update, delete)
  defp traverse(
         {{:., meta, [{:__aliases__, _, repo_parts}, operation]}, _, _args} = ast,
         issues,
         issue_meta,
         params
       )
       when is_list(repo_parts) do
    module_name = Enum.map(repo_parts, &Atom.to_string/1) |> Enum.join(".")
    allowed_ops = Params.get(params, :allow_direct_repo, @default_params)

    if String.ends_with?(module_name, "Repo") and
         operation in [:get, :get!, :insert, :insert!, :update, :update!, :delete, :delete!] and
         operation not in allowed_ops do
      issue = issue_for_direct_repo(issue_meta, Keyword.get(meta, :line), operation)
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  # Detect direct Meilisearch client calls
  defp traverse(
         {{:., meta, [{:__aliases__, _, parts}, operation]}, _, _args} = ast,
         issues,
         issue_meta,
         _params
       )
       when is_list(parts) do
    module_name = Enum.map(parts, &Atom.to_string/1) |> Enum.join(".")

    if String.contains?(module_name, "Meilisearch") and
         operation in [:search, :add_documents, :delete_document, :get_document] do
      issue = issue_for_direct_meilisearch(issue_meta, Keyword.get(meta, :line), operation)
      {ast, [issue | issues]}
    else
      {ast, issues}
    end
  end

  defp traverse(ast, issues, _issue_meta, _params) do
    {ast, issues}
  end

  defp in_allowed_module?(_meta, _allowed_modules) do
    # Simplified check - in a full implementation, we would track module context
    # For now, we rely on path-based exclusions
    false
  end

  defp issue_for_direct_ets(issue_meta, line_no, operation) do
    format_issue(
      issue_meta,
      message: """
      Direct :ets.#{operation} call detected.
      Use PrismaticStorage.put/get/delete(:cache, ...) for ETS operations.
      """,
      trigger: ":ets.#{operation}",
      line_no: line_no
    )
  end

  defp issue_for_direct_repo(issue_meta, line_no, operation) do
    format_issue(
      issue_meta,
      message: """
      Direct Repo.#{operation} call detected.
      Consider using PrismaticStorage.put/get/delete(:database, ...) for unified storage access.
      """,
      trigger: "Repo.#{operation}",
      line_no: line_no
    )
  end

  defp issue_for_direct_meilisearch(issue_meta, line_no, operation) do
    format_issue(
      issue_meta,
      message: """
      Direct Meilisearch.#{operation} call detected.
      Use PrismaticStorage interface for search operations.
      """,
      trigger: "Meilisearch.#{operation}",
      line_no: line_no
    )
  end
end
