# TACH:PROPERTY_OK - Pure function module, property tests in test/
# KNOW:INTERNAL - Internal infrastructure module
defmodule Prismatic.ErrorIntelligence.Fingerprinter do
  @moduledoc """
  Generates stable fingerprints for frontend/runtime error events.

  Fingerprints are used to group identical errors into incidents for
  deduplication and trend analysis. The fingerprint is a SHA-256 hash
  of the normalized error signature components.

  ## Fingerprint Components

  The fingerprint is computed from:
  - Error source classification (`:frontend_js`, `:service_worker`, etc.)
  - Normalized error message (first line, stripped of dynamic values)
  - File path (if available)
  - Route/pathname (if available)

  ## Examples

      iex> Prismatic.ErrorIntelligence.Fingerprinter.compute(%{
      ...>   source: :frontend_js,
      ...>   message: "Cannot read property 'foo' of undefined",
      ...>   file: "/assets/js/app.js",
      ...>   route: "/dashboard"
      ...> })
      "a1b2c3d4..."

  """

  @type t :: term()

  @doc """
  Compute a stable fingerprint for an error event.

  ## Parameters

  - `event` - Map with at minimum `:source` and `:message` keys.

  ## Returns

  A hex-encoded SHA-256 hash string.

  ## Examples

      iex> fp1 = Prismatic.ErrorIntelligence.Fingerprinter.compute(%{source: :frontend_js, message: "TypeError: x is not a function"})
      iex> fp2 = Prismatic.ErrorIntelligence.Fingerprinter.compute(%{source: :frontend_js, message: "TypeError: x is not a function"})
      iex> fp1 == fp2
      true

  """
  @spec compute(map()) :: String.t()
  def compute(event) when is_map(event) do
    components = [
      to_string(Map.get(event, :source, :unknown)),
      normalize_message(Map.get(event, :message, "")),
      normalize_file(Map.get(event, :file, "")),
      normalize_route(Map.get(event, :route, ""))
    ]

    components
    |> Enum.join("|")
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  @doc """
  Normalize an error message by stripping dynamic values.

  Removes UUIDs, numbers, hex strings, timestamps, URLs with query params,
  and other volatile content to produce stable grouping keys.

  ## Examples

      iex> Prismatic.ErrorIntelligence.Fingerprinter.normalize_message("Error at line 42 in request abc-123-def")
      iex> is_binary(Prismatic.ErrorIntelligence.Fingerprinter.normalize_message("Error at line 42"))
      true

  """
  @spec normalize_message(String.t() | nil) :: String.t()
  def normalize_message(nil), do: ""

  def normalize_message(message) when is_binary(message) do
    message
    |> String.split("\n")
    |> List.first("")
    |> String.trim()
    # Strip UUIDs
    |> String.replace(~r/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i, "<UUID>")
    # Strip hex hashes (8+ chars)
    |> String.replace(~r/\b[0-9a-f]{8,}\b/i, "<HEX>")
    # Strip numbers
    |> String.replace(~r/\b\d+\b/, "<N>")
    # Strip quoted strings with dynamic content
    |> String.replace(~r/'[^']*\d[^']*'/, "'<DYN>'")
    # Collapse whitespace
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  @spec normalize_file(String.t() | nil) :: String.t()
  defp normalize_file(nil), do: ""
  defp normalize_file(""), do: ""

  defp normalize_file(file) when is_binary(file) do
    file
    # Strip cache-busting hashes from asset filenames
    # credo:disable-for-next-line Credo.Check.Readability.StringSigils
    |> String.replace(~r/-[0-9a-f]{8,}\.(js|css)/, ".<EXT>")
    # Strip query strings
    |> String.replace(~r/\?.*$/, "")
  end

  @spec normalize_route(String.t() | nil) :: String.t()
  defp normalize_route(nil), do: ""
  defp normalize_route(""), do: ""

  defp normalize_route(route) when is_binary(route) do
    route
    # Strip UUIDs from route segments
    # credo:disable-for-next-line Credo.Check.Readability.StringSigils
    |> String.replace(
      ~r/\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i,
      "/<ID>"
    )
    # Strip numeric IDs
    # credo:disable-for-next-line Credo.Check.Readability.StringSigils
    |> String.replace(~r/\/\d+/, "/<N>")
    # Strip query string
    |> String.replace(~r/\?.*$/, "")
  end
end
