defmodule PrismaticOsintSocialMedia.CapabilityLedger do
  @moduledoc """
  Loads and validates `priv/capability_ledger.json`.

  The ledger records which governed capabilities are considered operational,
  which module owns each, and which tests exercise them.

  This module exists so the ledger is *read* rather than merely present. A data
  file that nothing loads cannot be wrong in any way anyone notices, which is how
  it silently drifted out of step with `CapabilityTaxonomy`.

  The ledger deliberately carries no self-reported validation verdicts. Whether a
  capability works is established by its tests, not by a string in a JSON file
  claiming it passed.
  """

  alias PrismaticOsintSocialMedia.CapabilityTaxonomy

  @type capability_entry :: map()

  @doc """
  Reads and decodes the capability ledger.
  """
  @spec load() :: {:ok, map()} | {:error, term()}
  def load do
    case :code.priv_dir(:prismatic_osint_social_media) do
      {:error, reason} ->
        {:error, {:priv_dir, reason}}

      dir ->
        with {:ok, body} <- File.read(Path.join(dir, "capability_ledger.json")),
             {:ok, decoded} <- Jason.decode(body) do
          {:ok, decoded}
        end
    end
  end

  @doc """
  Returns the ledger's capability entries.
  """
  @spec capabilities() :: {:ok, [capability_entry()]} | {:error, term()}
  def capabilities do
    case load() do
      {:ok, %{"capabilities" => caps}} when is_list(caps) -> validate_entries(caps)
      {:ok, _other} -> {:error, :malformed_ledger}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc false
  # Every entry is a map with a non-empty string "id". One that is not is the
  # ledger being wrong, reported with its position: skipping it would let an
  # entry whose id was renamed or deleted pass every drift check unseen.
  @spec validate_entries(list()) :: {:ok, [capability_entry()]} | {:error, term()}
  def validate_entries(caps) when is_list(caps) do
    caps
    |> Enum.with_index()
    |> Enum.find(fn {entry, _index} -> not valid_entry?(entry) end)
    |> case do
      nil -> {:ok, caps}
      {_entry, index} -> {:error, {:malformed_ledger, {:entry, index}}}
    end
  end

  defp valid_entry?(%{"id" => id}) when is_binary(id), do: String.trim(id) != ""
  defp valid_entry?(_entry), do: false

  @doc """
  Returns ledger capability ids that `CapabilityTaxonomy` does not recognise.

  A non-empty result means the ledger and the taxonomy have drifted; the
  taxonomy is the one the policy engine actually consults.
  """
  @spec unknown_capabilities() :: {:ok, [String.t()]} | {:error, term()}
  def unknown_capabilities do
    case capabilities() do
      {:ok, caps} ->
        {:ok, caps |> Enum.map(& &1["id"]) |> Enum.reject(&CapabilityTaxonomy.valid?/1)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Returns taxonomy capabilities the ledger does not record.

  The ledger lists only the capabilities considered operational, so this is a
  report, not drift: it names what the policy engine knows how to govern and no
  ledger entry claims as operational.
  """
  @spec untracked_capabilities() :: {:ok, [String.t()]} | {:error, term()}
  def untracked_capabilities do
    case capabilities() do
      {:ok, caps} -> {:ok, Enum.sort(CapabilityTaxonomy.all() -- Enum.map(caps, & &1["id"]))}
      {:error, reason} -> {:error, reason}
    end
  end
end
