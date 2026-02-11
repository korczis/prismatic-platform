defmodule AppIde.Claude.JobTypes do
  @moduledoc """
  Typed job definitions for Claude Code relay operations.

  Defines the set of supported job types that can be dispatched through the
  Claude Code CLI. Each job type maps to a specific prompt template and
  expected output format.

  ## Job Types

  - `:analyze` - Analyze code for quality, patterns, and potential issues
  - `:suggest_diff` - Suggest code changes as a unified diff
  - `:apply_patch` - Apply a diff patch to a file within the workspace
  - `:explain_changes` - Explain what a set of changes does and why

  ## Prompt Construction

  Each job type builds a constrained prompt that directs Claude Code to produce
  structured, parseable output. The `--print` flag ensures non-interactive
  execution, and `--output-format stream-json` enables real-time streaming.
  """

  @type job_type :: :analyze | :suggest_diff | :apply_patch | :explain_changes

  @type job_params :: %{
          required(:workspace) => String.t(),
          required(:type) => job_type(),
          optional(:file_path) => String.t(),
          optional(:content) => String.t(),
          optional(:diff) => String.t(),
          optional(:context) => String.t(),
          optional(:model) => String.t(),
          optional(:max_turns) => pos_integer()
        }

  @type job_spec :: %{
          type: job_type(),
          prompt: String.t(),
          allowed_tools: [String.t()],
          timeout_ms: pos_integer(),
          workspace: String.t(),
          model: String.t() | nil,
          max_turns: pos_integer()
        }

  @valid_types [:analyze, :suggest_diff, :apply_patch, :explain_changes]

  @default_timeout_ms 120_000
  @default_max_turns 3

  @doc """
  Returns the list of valid job types.
  """
  @spec valid_types() :: [job_type()]
  def valid_types, do: @valid_types

  @doc """
  Validates that the given atom is a supported job type.
  """
  @spec valid_type?(atom()) :: boolean()
  def valid_type?(type) when type in @valid_types, do: true
  def valid_type?(_type), do: false

  @doc """
  Builds a job specification from parameters.

  Validates the job type, constructs the appropriate prompt, determines
  which tools to allow, and sets timeouts based on the job type.

  Returns `{:ok, job_spec}` on success, `{:error, reason}` on failure.
  """
  @spec build(job_params()) :: {:ok, job_spec()} | {:error, term()}
  def build(%{type: type, workspace: workspace} = params) when type in @valid_types do
    spec = %{
      type: type,
      prompt: build_prompt(type, params),
      allowed_tools: allowed_tools(type),
      timeout_ms: timeout_for(type),
      workspace: workspace,
      model: Map.get(params, :model),
      max_turns: Map.get(params, :max_turns, @default_max_turns)
    }

    {:ok, spec}
  end

  def build(%{type: type}), do: {:error, {:invalid_job_type, type}}
  def build(_params), do: {:error, :missing_type}

  @doc """
  Returns the default timeout in milliseconds for a given job type.
  """
  @spec timeout_for(job_type()) :: pos_integer()
  def timeout_for(:analyze), do: @default_timeout_ms
  def timeout_for(:suggest_diff), do: @default_timeout_ms
  def timeout_for(:apply_patch), do: 180_000
  def timeout_for(:explain_changes), do: 90_000
  def timeout_for(_), do: @default_timeout_ms

  # Prompt construction per job type

  defp build_prompt(:analyze, params) do
    file_path = Map.get(params, :file_path, "")
    context = Map.get(params, :context, "")

    base =
      "Analyze the following code for quality issues, patterns, potential bugs, " <>
        "and suggest improvements. Be specific and actionable."

    parts = [base]
    parts = if file_path != "", do: parts ++ ["File: #{file_path}"], else: parts
    parts = if context != "", do: parts ++ ["Context: #{context}"], else: parts

    Enum.join(parts, "\n\n")
  end

  defp build_prompt(:suggest_diff, params) do
    file_path = Map.get(params, :file_path, "")
    context = Map.get(params, :context, "")

    base =
      "Suggest code changes as a unified diff. Read the file, analyze it, " <>
        "and output your suggested changes. Use the Edit tool to show exact changes."

    parts = [base]
    parts = if file_path != "", do: parts ++ ["File to modify: #{file_path}"], else: parts
    parts = if context != "", do: parts ++ ["Change request: #{context}"], else: parts

    Enum.join(parts, "\n\n")
  end

  defp build_prompt(:apply_patch, params) do
    diff = Map.get(params, :diff, "")
    file_path = Map.get(params, :file_path, "")

    base =
      "Apply the following patch to the specified file. " <>
        "Verify the patch applies cleanly and report any conflicts."

    parts = [base]
    parts = if file_path != "", do: parts ++ ["Target file: #{file_path}"], else: parts
    parts = if diff != "", do: parts ++ ["Patch:\n```diff\n#{diff}\n```"], else: parts

    Enum.join(parts, "\n\n")
  end

  defp build_prompt(:explain_changes, params) do
    file_path = Map.get(params, :file_path, "")
    diff = Map.get(params, :diff, "")
    context = Map.get(params, :context, "")

    base =
      "Explain what the following changes do, why they were made, " <>
        "and any potential impact. Be clear and concise."

    parts = [base]
    parts = if file_path != "", do: parts ++ ["File: #{file_path}"], else: parts
    parts = if diff != "", do: parts ++ ["Changes:\n```diff\n#{diff}\n```"], else: parts
    parts = if context != "", do: parts ++ ["Additional context: #{context}"], else: parts

    Enum.join(parts, "\n\n")
  end

  # Tool access control per job type

  defp allowed_tools(:analyze), do: ["Read", "Glob", "Grep"]
  defp allowed_tools(:suggest_diff), do: ["Read", "Edit", "Glob", "Grep"]
  defp allowed_tools(:apply_patch), do: ["Read", "Edit", "Write"]
  defp allowed_tools(:explain_changes), do: ["Read", "Glob", "Grep"]
end
