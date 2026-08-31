defmodule Prismatic.Milestones.Marker do
  @moduledoc """
  Correlation marker and managed region for GitLab descriptions.

  Every projected milestone and issue description contains a machine-managed
  region delimited by HTML comments (invisible in GitLab's rendering):

      <!-- prismatic-milestone:begin {"spec":"key","issue":"a","rev":1} -->
      ...generated Markdown...
      <!-- prismatic-milestone:end -->

  The JSON in the begin marker is the correlation key that makes projection
  idempotent (a retry finds the existing issue instead of creating a twin) and
  carries the spec revision that produced the region. Text outside the region
  belongs to humans and is preserved on every update; text inside is
  regenerated when the spec revision advances.
  """

  @begin_prefix "<!-- prismatic-milestone:begin "
  @begin_suffix " -->"
  @end_marker "<!-- prismatic-milestone:end -->"
  @begin_regex ~r/<!-- prismatic-milestone:begin (\{.*?\}) -->/

  @typedoc "Decoded marker payload."
  @type payload :: %{spec: String.t(), issue: String.t() | nil, rev: pos_integer()}

  @doc """
  Encodes the begin marker line.

  ## Examples

      iex> Prismatic.Milestones.Marker.begin_line(%{spec: "k", issue: "a", rev: 2})
      ~s(<!-- prismatic-milestone:begin {"spec":"k","issue":"a","rev":2} -->)

  """
  @spec begin_line(payload()) :: String.t()
  def begin_line(%{spec: spec, rev: rev} = payload) do
    # Explicit key order: small-map key order is not stable across OTP
    # releases, and the marker must render byte-identically for idempotency.
    json =
      Jason.encode!(
        Jason.OrderedObject.new(spec: spec, issue: Map.get(payload, :issue), rev: rev)
      )

    @begin_prefix <> json <> @begin_suffix
  end

  @doc """
  The end marker line.

      iex> Prismatic.Milestones.Marker.end_line()
      "<!-- prismatic-milestone:end -->"
  """
  @spec end_line() :: String.t()
  def end_line, do: @end_marker

  @doc """
  Wraps generated Markdown into a managed region.

  ## Examples

      iex> Prismatic.Milestones.Marker.wrap("# Objective\\n\\nx", %{spec: "k", issue: nil, rev: 1}) |> String.split("\\n") |> List.last()
      "<!-- prismatic-milestone:end -->"

  """
  @spec wrap(String.t(), payload()) :: String.t()
  def wrap(markdown, payload) do
    Enum.join([begin_line(payload), String.trim(markdown), end_line()], "\n")
  end

  @doc """
  Decodes the marker payload from a description.

  ## Examples

      iex> Prismatic.Milestones.Marker.decode(~s(intro\\n<!-- prismatic-milestone:begin {"spec":"k","issue":null,"rev":3} -->\\nbody\\n<!-- prismatic-milestone:end -->))
      {:ok, %{spec: "k", issue: nil, rev: 3}}
      iex> Prismatic.Milestones.Marker.decode("plain text")
      :error

  """
  @spec decode(String.t() | nil) :: {:ok, payload()} | :error
  def decode(nil), do: :error

  def decode(description) when is_binary(description) do
    with [_, json] <- Regex.run(@begin_regex, description),
         {:ok, %{"spec" => spec, "rev" => rev} = map} when is_binary(spec) and is_integer(rev) <-
           Jason.decode(json) do
      {:ok, %{spec: spec, issue: Map.get(map, "issue"), rev: rev}}
    else
      _other -> :error
    end
  end

  @doc """
  Splits a description into the text before the managed region, the region
  itself (including markers) and the text after it. Returns `:none` when no
  complete region exists.

  ## Examples

      iex> Prismatic.Milestones.Marker.split("human intro\\n<!-- prismatic-milestone:begin {\\"spec\\":\\"k\\",\\"rev\\":1} -->\\nbody\\n<!-- prismatic-milestone:end -->\\nhuman outro")
      {:ok, %{before: "human intro\\n", managed: "<!-- prismatic-milestone:begin {\\"spec\\":\\"k\\",\\"rev\\":1} -->\\nbody\\n<!-- prismatic-milestone:end -->", after: "\\nhuman outro"}}
      iex> Prismatic.Milestones.Marker.split("nothing here")
      :none

  """
  @spec split(String.t() | nil) ::
          {:ok, %{before: String.t(), managed: String.t(), after: String.t()}} | :none
  def split(nil), do: :none

  def split(description) when is_binary(description) do
    # All offsets below are BYTE offsets (Regex :index and :binary.match both
    # report bytes); slicing with binary_part keeps multi-byte text intact.
    with [{begin_at, _len} | _] <- Regex.run(@begin_regex, description, return: :index),
         rest = binary_part(description, begin_at, byte_size(description) - begin_at),
         {end_offset, end_len} <- :binary.match(rest, @end_marker) do
      managed_len = end_offset + end_len
      after_at = begin_at + managed_len

      {:ok,
       %{
         before: binary_part(description, 0, begin_at),
         managed: binary_part(description, begin_at, managed_len),
         after: binary_part(description, after_at, byte_size(description) - after_at)
       }}
    else
      _other -> :none
    end
  end

  @doc """
  Merges a freshly generated managed region into an existing description,
  preserving everything humans wrote outside the region. When the existing
  description has no region, the region is placed first and the existing text
  is kept below it.

  ## Examples

      iex> existing = "note\\n<!-- prismatic-milestone:begin {\\"spec\\":\\"k\\",\\"rev\\":1} -->\\nold\\n<!-- prismatic-milestone:end -->\\ntail"
      iex> Prismatic.Milestones.Marker.merge(existing, "NEW")
      "note\\nNEW\\ntail"
      iex> Prismatic.Milestones.Marker.merge("legacy body", "NEW")
      "NEW\\n\\nlegacy body"
      iex> Prismatic.Milestones.Marker.merge(nil, "NEW")
      "NEW"

  """
  @spec merge(String.t() | nil, String.t()) :: String.t()
  def merge(existing, managed) do
    case split(existing) do
      {:ok, parts} -> parts.before <> managed <> parts.after
      :none when existing in [nil, ""] -> managed
      :none -> managed <> "\n\n" <> String.trim_trailing(existing)
    end
  end

  @doc """
  True when the managed region of `existing` differs from `expected` — a
  human edited inside the machine-managed block.

  ## Examples

      iex> region = Prismatic.Milestones.Marker.wrap("body", %{spec: "k", issue: nil, rev: 1})
      iex> Prismatic.Milestones.Marker.managed_region_edited?("x\\n" <> region <> "\\ny", region)
      false
      iex> Prismatic.Milestones.Marker.managed_region_edited?("x\\n" <> String.replace(region, "body", "edited") <> "\\ny", region)
      true

  """
  @spec managed_region_edited?(String.t() | nil, String.t()) :: boolean()
  def managed_region_edited?(existing, expected) do
    case split(existing) do
      {:ok, %{managed: managed}} -> iid_insensitive(managed) != iid_insensitive(expected)
      :none -> false
    end
  end

  @doc """
  True when the managed region differs from `expected` only by issue
  references (`#123` vs `(not yet in GitLab)` vs another `#iid`) — i.e. it is
  our own earlier render that can be refreshed, not a human edit.

  ## Examples

      iex> old = Prismatic.Milestones.Marker.wrap("requires `a` (not yet in GitLab)", %{spec: "k", issue: "b", rev: 1})
      iex> new = Prismatic.Milestones.Marker.wrap("requires `a` #12", %{spec: "k", issue: "b", rev: 1})
      iex> Prismatic.Milestones.Marker.managed_region_stale?(old, new)
      true
      iex> Prismatic.Milestones.Marker.managed_region_stale?(new, new)
      false

  """
  @spec managed_region_stale?(String.t() | nil, String.t()) :: boolean()
  def managed_region_stale?(existing, expected) do
    case split(existing) do
      {:ok, %{managed: managed}} ->
        normalize(managed) != normalize(expected) and
          iid_insensitive(managed) == iid_insensitive(expected)

      :none ->
        false
    end
  end

  # -- status region -------------------------------------------------------------

  @status_begin "<!-- prismatic-milestone-status:begin -->"
  @status_end "<!-- prismatic-milestone-status:end -->"

  @doc """
  Wraps derived-state Markdown into the status region.

      iex> Prismatic.Milestones.Marker.wrap_status("# Current Status") |> String.split("\\n") |> List.first()
      "<!-- prismatic-milestone-status:begin -->"
  """
  @spec wrap_status(String.t()) :: String.t()
  def wrap_status(markdown),
    do: Enum.join([@status_begin, String.trim(markdown), @status_end], "\n")

  @doc """
  Splits out the status region, if present.

      iex> Prismatic.Milestones.Marker.split_status("no region here")
      :none
      iex> {:ok, %{before: before}} = Prismatic.Milestones.Marker.split_status("intro " <> Prismatic.Milestones.Marker.wrap_status("x"))
      iex> before
      "intro "
  """
  @spec split_status(String.t() | nil) ::
          {:ok, %{before: String.t(), managed: String.t(), after: String.t()}} | :none
  def split_status(nil), do: :none

  def split_status(description) when is_binary(description) do
    with {begin_at, _} <- :binary.match(description, @status_begin) |> no_match_to_error(),
         rest = binary_part(description, begin_at, byte_size(description) - begin_at),
         {end_offset, end_len} <- :binary.match(rest, @status_end) |> no_match_to_error() do
      managed_len = end_offset + end_len
      after_at = begin_at + managed_len

      {:ok,
       %{
         before: binary_part(description, 0, begin_at),
         managed: binary_part(description, begin_at, managed_len),
         after: binary_part(description, after_at, byte_size(description) - after_at)
       }}
    else
      _other -> :none
    end
  end

  @doc """
  Replaces the status region, or places it right after the specification
  region (or at the end) when none exists yet.

  ## Examples

      iex> spec = Prismatic.Milestones.Marker.wrap("s", %{spec: "k", issue: nil, rev: 1})
      iex> status = Prismatic.Milestones.Marker.wrap_status("st")
      iex> merged = Prismatic.Milestones.Marker.merge_status(spec <> "\\nhuman", status)
      iex> merged == spec <> "\\n\\n" <> status <> "\\nhuman"
      true
      iex> Prismatic.Milestones.Marker.merge_status(merged, Prismatic.Milestones.Marker.wrap_status("st2")) =~ "st2"
      true

  """
  @spec merge_status(String.t() | nil, String.t()) :: String.t()
  def merge_status(existing, status_region) do
    case split_status(existing) do
      {:ok, parts} ->
        parts.before <> status_region <> parts.after

      :none ->
        case split(existing) do
          {:ok, parts} -> parts.before <> parts.managed <> "\n\n" <> status_region <> parts.after
          :none when existing in [nil, ""] -> status_region
          :none -> String.trim_trailing(existing) <> "\n\n" <> status_region
        end
    end
  end

  @doc """
  True when the existing status region differs from `expected` (a wrapped
  region, as produced by `wrap_status/1`).

      iex> Prismatic.Milestones.Marker.status_region_stale?(nil, "x")
      true
      iex> region = Prismatic.Milestones.Marker.wrap_status("x")
      iex> Prismatic.Milestones.Marker.status_region_stale?("intro " <> region, region)
      false
  """
  @spec status_region_stale?(String.t() | nil, String.t()) :: boolean()
  def status_region_stale?(existing, expected) do
    case split_status(existing) do
      {:ok, %{managed: managed}} -> normalize(managed) != normalize(expected)
      :none -> true
    end
  end

  # -- private ------------------------------------------------------------------

  defp no_match_to_error(:nomatch), do: :error
  defp no_match_to_error(match), do: match

  # Issue references are volatile: they appear once GitLab assigns iids and
  # change when issues are recreated. Comparing without them separates our own
  # refreshes from human edits.
  defp iid_insensitive(text) do
    text
    |> normalize()
    |> String.replace(~r/\(not yet in GitLab\)/, "#?")
    |> String.replace(~r/#\d+/, "#?")
  end

  defp normalize(text), do: text |> String.replace("\r\n", "\n") |> String.trim()
end
