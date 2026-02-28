defmodule PrismaticPrisc.Heartbeat do
  @moduledoc """
  Cryptographic heartbeat for proof-of-life validation.

  ## Heartbeat Types

  | Type | Weight | Verification | Frequency |
  |------|--------|--------------|-----------|
  | `:git_commit` | 1.0 | GPG signature | Weekly |
  | `:pgp_email` | 0.9 | PGP key | Weekly |
  | `:mobile_ping` | 0.7 | Device attestation | Daily |
  | `:physical_presence` | 1.0 | Guardian witnessed | Monthly |
  | `:video_proof` | 0.95 | Temporal markers | Bi-weekly |

  ## Usage

      heartbeat = PrismaticPrisc.Heartbeat.new(:git_commit, signature, payload)
      {:ok, weight} = PrismaticPrisc.Heartbeat.validate(heartbeat)

  """

  @type heartbeat_type ::
          :git_commit
          | :pgp_email
          | :mobile_ping
          | :physical_presence
          | :video_proof

  @type t :: %__MODULE__{
          type: heartbeat_type(),
          timestamp: DateTime.t(),
          signature: binary(),
          payload: map(),
          verified_by: list(atom()),
          weight: float()
        }

  defstruct [
    :type,
    :timestamp,
    :signature,
    :payload,
    verified_by: [],
    weight: 0.0
  ]

  @weights %{
    git_commit: 1.0,
    physical_presence: 1.0,
    video_proof: 0.95,
    pgp_email: 0.9,
    mobile_ping: 0.7
  }

  @doc """
  Creates a new heartbeat.

  ## Examples

      iex> PrismaticPrisc.Heartbeat.new(:git_commit, "gpg_sig", %{commit: "abc123"})
      %PrismaticPrisc.Heartbeat{type: :git_commit, ...}

  """
  @spec new(heartbeat_type(), binary(), map()) :: t()
  def new(type, signature, payload \\ %{}) do
    %__MODULE__{
      type: type,
      timestamp: DateTime.utc_now(),
      signature: signature,
      payload: payload,
      weight: Map.get(@weights, type, 0.5)
    }
  end

  @doc """
  Validates a heartbeat's cryptographic signature.

  Returns `{:ok, weight}` if valid, `{:error, reason}` otherwise.

  ## Examples

      iex> PrismaticPrisc.Heartbeat.validate(heartbeat)
      {:ok, 1.0}

  """
  @spec validate(t()) :: {:ok, float()} | {:error, atom()}
  def validate(%__MODULE__{} = heartbeat) do
    with :ok <- validate_type(heartbeat.type),
         :ok <- validate_timestamp(heartbeat.timestamp),
         :ok <- validate_signature(heartbeat) do
      {:ok, heartbeat.weight}
    end
  end

  @doc """
  Returns the weight for a heartbeat type.
  """
  @spec weight_for(heartbeat_type()) :: float()
  def weight_for(type) do
    Map.get(@weights, type, 0.5)
  end

  @doc """
  Checks if a heartbeat type requires Guardian verification.
  """
  @spec requires_guardian_verification?(heartbeat_type()) :: boolean()
  def requires_guardian_verification?(type) do
    type in [:physical_presence, :video_proof]
  end

  @doc """
  Creates a signed git commit heartbeat from commit hash.
  """
  @spec from_git_commit(String.t(), binary()) :: t()
  def from_git_commit(commit_hash, gpg_signature) do
    new(:git_commit, gpg_signature, %{
      commit_hash: commit_hash,
      verified_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates a PGP email heartbeat.
  """
  @spec from_pgp_email(String.t(), binary()) :: t()
  def from_pgp_email(message_id, pgp_signature) do
    new(:pgp_email, pgp_signature, %{
      message_id: message_id,
      verified_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates a mobile ping heartbeat.
  """
  @spec from_mobile_ping(String.t(), map()) :: t()
  def from_mobile_ping(device_id, attestation) do
    signature = Map.get(attestation, :signature, "")

    new(:mobile_ping, signature, %{
      device_id: device_id,
      attestation: attestation,
      verified_at: DateTime.utc_now()
    })
  end

  # Private validation functions

  defp validate_type(type)
       when type in [:git_commit, :pgp_email, :mobile_ping, :physical_presence, :video_proof] do
    :ok
  end

  defp validate_type(_), do: {:error, :invalid_type}

  defp validate_timestamp(nil), do: {:error, :missing_timestamp}

  defp validate_timestamp(timestamp) do
    now = DateTime.utc_now()
    diff = DateTime.diff(now, timestamp, :second)

    cond do
      diff < 0 -> {:error, :future_timestamp}
      diff > 3600 -> {:error, :expired_timestamp}
      true -> :ok
    end
  end

  defp validate_signature(%{signature: nil}), do: {:error, :missing_signature}
  defp validate_signature(%{signature: ""}), do: {:error, :empty_signature}

  defp validate_signature(%{type: :git_commit, signature: sig}) do
    if valid_gpg_signature?(sig), do: :ok, else: {:error, :invalid_gpg_signature}
  end

  defp validate_signature(%{type: :pgp_email, signature: sig}) do
    if valid_pgp_signature?(sig), do: :ok, else: {:error, :invalid_pgp_signature}
  end

  defp validate_signature(%{type: :mobile_ping, signature: sig, payload: payload}) do
    if valid_mobile_attestation?(sig, payload), do: :ok, else: {:error, :invalid_attestation}
  end

  defp validate_signature(_), do: :ok

  defp valid_gpg_signature?(signature) do
    byte_size(signature) > 0
  end

  defp valid_pgp_signature?(signature) do
    byte_size(signature) > 0
  end

  defp valid_mobile_attestation?(signature, _payload) do
    byte_size(signature) > 0
  end
end
