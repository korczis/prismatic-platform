defmodule AiDrift.Artifact do
  @moduledoc """
  Artifact stamping for forensic attribution.

  Every Decision carries an Artifact that records the exact conditions
  under which it was produced: git commit, configuration hash,
  policy version, and timestamp. This enables full traceability
  and reproducibility of any drift detection decision.
  """

  @enforce_keys [:timestamp, :policy_version]
  defstruct [
    :commit_sha,
    :config_hash,
    :dataset_hash,
    :policy_version,
    :timestamp
  ]

  @type t :: %__MODULE__{
          commit_sha: String.t() | nil,
          config_hash: String.t() | nil,
          dataset_hash: String.t() | nil,
          policy_version: String.t(),
          timestamp: DateTime.t()
        }

  @doc """
  Create an artifact stamp for the current pipeline execution.

  ## Parameters

  - `policy` — The `%AiDrift.Policy{}` used for this decision
  - `opts` — Options:
    - `:commit_sha` — Git commit SHA (auto-detected if not provided)
    - `:config_hash` — Hash of the config (auto-computed from policy if not provided)

  ## Returns

  `{:ok, %Artifact{}}`.
  """
  @spec stamp(AiDrift.Policy.t(), keyword()) :: {:ok, t()}
  def stamp(%AiDrift.Policy{} = policy, opts \\ []) do
    commit_sha = Keyword.get(opts, :commit_sha, detect_commit_sha())
    config_hash = Keyword.get(opts, :config_hash, compute_config_hash(policy))
    dataset_hash = Keyword.get(opts, :dataset_hash)

    {:ok,
     %__MODULE__{
       commit_sha: commit_sha,
       config_hash: config_hash,
       dataset_hash: dataset_hash,
       policy_version: policy.version,
       timestamp: DateTime.utc_now()
     }}
  end

  @doc """
  Compute a SHA-256 hash of observation data for dataset provenance.

  Accepts a list of numbers (reference or observed distributions) and returns
  a truncated hex-encoded hash suitable for inclusion in artifact metadata.
  """
  @spec hash_observations([number()]) :: String.t()
  def hash_observations(observations) when is_list(observations) do
    observations
    |> Enum.map(&to_string/1)
    |> Enum.join(",")
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end

  @doc """
  Serialize artifact to a JSON-compatible map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = a) do
    %{
      commit_sha: a.commit_sha,
      config_hash: a.config_hash,
      dataset_hash: a.dataset_hash,
      policy_version: a.policy_version,
      timestamp: DateTime.to_iso8601(a.timestamp)
    }
  end

  @spec detect_commit_sha() :: String.t() | nil
  defp detect_commit_sha do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {sha, 0} -> String.trim(sha)
      _ -> nil
    end
  rescue
    # "Could not run git at all" — nil is the right answer for each of these,
    # since a missing sha is a legitimate state (the artifact is simply built
    # outside a git checkout). A non-zero exit is already handled by the case
    # above, so this clause never sees a git that ran and failed.
    #
    #   ErlangError       git is not on PATH (:enoent), or another posix errno
    #                     surfaced by the underlying port
    #   SystemLimitError  System.cmd/3 shells out via :erlang.open_port, which
    #                     raises this under port or process exhaustion. Easy to
    #                     miss, and the one that matters most: stamp/2 calls
    #                     this unconditionally on every artifact, so under
    #                     resource pressure omitting it would crash the caller
    #                     where the previous bare rescue degraded to nil
    #   ArgumentError     null-byte or non-binary args; unreachable with the
    #                     hardcoded args above, covered defensively
    #
    # Deliberately NOT a bare rescue: catching everything would swallow
    # unrelated failures raised inside this function and report them as "no
    # commit sha", which is indistinguishable from a legitimate absence.
    #
    # This list is the set reachable from THIS call site with THESE fixed
    # arguments — not a claim that System.cmd/3 can fail no other way. Widening
    # the arguments means revisiting it.
    _ in [ErlangError, SystemLimitError, ArgumentError] -> nil
  end

  @spec compute_config_hash(AiDrift.Policy.t()) :: String.t()
  defp compute_config_hash(policy) do
    data =
      Jason.encode!(%{
        version: policy.version,
        cost_fp: policy.cost_fp,
        cost_fn: policy.cost_fn,
        profile: policy.profile,
        tests: policy.tests,
        calibration_method: policy.calibration_method,
        derived_threshold: policy.derived_threshold
      })

    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> binary_part(0, 12)
  end
end
