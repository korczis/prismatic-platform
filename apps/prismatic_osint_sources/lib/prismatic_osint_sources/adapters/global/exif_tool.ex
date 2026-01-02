defmodule PrismaticOsintSources.Adapters.Global.ExifTool do
  @moduledoc """
  EXIF metadata extraction OSINT adapter for image intelligence.

  Extracts comprehensive metadata from images including camera
  information, GPS coordinates, timestamps, and software used.

  ## Features

  - **Camera Info**: Make, model, lens, settings
  - **GPS Extraction**: Location from geotagged images
  - **Timestamps**: Creation, modification dates
  - **Software**: Editing software detection
  - **Forensics**: Modification detection hints

  ## Usage

  This adapter can work with:
  - Local file paths
  - Remote URLs (downloads and processes)
  - Base64 encoded image data

  ## Usage

      {:ok, state} = ExifTool.init([])
      {:ok, findings} = ExifTool.run("/path/to/image.jpg", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          exiftool_path: String.t(),
          timeout: non_neg_integer(),
          temp_dir: String.t()
        }

  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :exif_tool

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.init([])
    result
  """
  def init(opts) do
    exiftool_path = Keyword.get(opts, :exiftool_path) || find_exiftool()

    if is_nil(exiftool_path) do
      {:error, :exiftool_not_found}
    else
      {:ok,
       %{
         exiftool_path: exiftool_path,
         timeout: Keyword.get(opts, :timeout, @default_timeout),
         temp_dir: Keyword.get(opts, :temp_dir, System.tmp_dir!())
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("exif_tool"),
           {:ok, file_path} <- prepare_file(subject, state),
           {:ok, data} <- extract_exif(file_path, state) do
        findings = build_findings(subject, data)
        cleanup_temp_file(subject, file_path)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Extract EXIF data from a file.
  """
  @spec extract_exif(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes extract exif.

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.extract_exif("/path/to/file_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.extract_exif("/path/to/file_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ExifTool.extract_exif("/path/to/file_3", %{})
    result
  """
  def extract_exif(file_path, state) do
    args = ["-j", "-n", "-a", "-G", file_path]

    case System.cmd(state.exiftool_path, args, stderr_to_stdout: true) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, [data | _]} -> {:ok, data}
          {:ok, []} -> {:ok, %{}}
          {:error, _} -> {:error, :parse_error}
        end

      {error, _} ->
        Logger.warning("ExifTool error: #{error}")
        {:error, :extraction_failed}
    end
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec find_exiftool() :: String.t() | nil
  defp find_exiftool do
    case System.cmd("which", ["exiftool"], stderr_to_stdout: true) do
      {path, 0} -> String.trim(path)
      _ -> nil
    end
  end

  @spec prepare_file(String.t() | map(), state()) :: {:ok, String.t()} | {:error, term()}
  defp prepare_file(subject, state) when is_binary(subject) do
    cond do
      # URL - download first
      String.starts_with?(subject, "http") ->
        download_file(subject, state)

      # Local file path
      File.exists?(subject) ->
        {:ok, subject}

      # Base64 encoded
      String.match?(subject, ~r/^[A-Za-z0-9+\/=]+$/) and byte_size(subject) > 100 ->
        decode_and_save(subject, state)

      true ->
        {:error, :invalid_subject}
    end
  end

  defp prepare_file(%{path: path}, _state), do: {:ok, path}
  defp prepare_file(%{url: url}, state), do: download_file(url, state)
  defp prepare_file(%{data: data}, state), do: decode_and_save(data, state)
  defp prepare_file(_, _), do: {:error, :invalid_subject}

  @spec download_file(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  defp download_file(url, state) do
    headers = [
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        ext = get_extension(url)
        temp_path = Path.join(state.temp_dir, "exif_#{:rand.uniform(1_000_000)}#{ext}")

        case File.write(temp_path, List.to_string(body)) do
          :ok -> {:ok, temp_path}
          {:error, reason} -> {:error, {:write_error, reason}}
        end

      {:ok, {{_, status, _}, _, _}} ->
        {:error, {:download_error, status}}

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  @spec decode_and_save(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  defp decode_and_save(base64_data, state) do
    case Base.decode64(base64_data) do
      {:ok, binary} ->
        temp_path = Path.join(state.temp_dir, "exif_#{:rand.uniform(1_000_000)}.bin")

        case File.write(temp_path, binary) do
          :ok -> {:ok, temp_path}
          {:error, reason} -> {:error, {:write_error, reason}}
        end

      :error ->
        {:error, :invalid_base64}
    end
  end

  @spec get_extension(String.t()) :: String.t()
  defp get_extension(url) do
    url
    |> URI.parse()
    |> Map.get(:path, "")
    |> Path.extname()
    |> case do
      "" -> ".jpg"
      ext -> ext
    end
  end

  @spec cleanup_temp_file(String.t() | map(), String.t()) :: :ok
  defp cleanup_temp_file(subject, file_path) do
    # Only delete if we created a temp file
    is_temp =
      cond do
        is_binary(subject) and String.starts_with?(subject, "http") -> true
        is_binary(subject) and not File.exists?(subject) -> true
        is_map(subject) and (Map.has_key?(subject, :url) or Map.has_key?(subject, :data)) -> true
        true -> false
      end

    if is_temp and File.exists?(file_path) do
      File.rm(file_path)
    end

    :ok
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t() | map(), map()) :: [Finding.t()]
  defp build_findings(subject, data) do
    subject_str = if is_binary(subject), do: subject, else: inspect(subject)

    # Extract key metadata categories
    camera = extract_camera_info(data)
    gps = extract_gps_info(data)
    dates = extract_date_info(data)
    software = extract_software_info(data)

    has_gps = not is_nil(gps.latitude)

    [
      Finding.new(
        title:
          "EXIF: #{truncate(subject_str, 40)} - #{camera.make || "Unknown"} #{camera.model || ""}",
        snippet: build_snippet(camera, gps, dates, software),
        category: :technical,
        risk_level: if(has_gps, do: :medium, else: :low),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "exiftool",
        metadata: %{
          provider: "exif_tool",
          subject: subject_str,
          camera: camera,
          gps: gps,
          dates: dates,
          software: software,
          has_gps: has_gps,
          raw_exif: data
        }
      )
    ]
  end

  @spec extract_camera_info(map()) :: map()
  defp extract_camera_info(data) do
    %{
      make: Map.get(data, "EXIF:Make") || Map.get(data, "MakerNotes:Make"),
      model: Map.get(data, "EXIF:Model") || Map.get(data, "MakerNotes:Model"),
      lens: Map.get(data, "EXIF:LensModel") || Map.get(data, "Composite:LensID"),
      focal_length: Map.get(data, "EXIF:FocalLength"),
      aperture: Map.get(data, "EXIF:FNumber"),
      shutter_speed: Map.get(data, "EXIF:ExposureTime"),
      iso: Map.get(data, "EXIF:ISO"),
      flash: Map.get(data, "EXIF:Flash"),
      orientation: Map.get(data, "EXIF:Orientation"),
      serial_number:
        Map.get(data, "EXIF:SerialNumber") || Map.get(data, "MakerNotes:SerialNumber")
    }
  end

  @spec extract_gps_info(map()) :: map()
  defp extract_gps_info(data) do
    %{
      latitude: Map.get(data, "Composite:GPSLatitude") || Map.get(data, "EXIF:GPSLatitude"),
      longitude: Map.get(data, "Composite:GPSLongitude") || Map.get(data, "EXIF:GPSLongitude"),
      altitude: Map.get(data, "Composite:GPSAltitude") || Map.get(data, "EXIF:GPSAltitude"),
      timestamp: Map.get(data, "EXIF:GPSDateStamp"),
      direction: Map.get(data, "EXIF:GPSImgDirection")
    }
  end

  @spec extract_date_info(map()) :: map()
  defp extract_date_info(data) do
    %{
      created: Map.get(data, "EXIF:DateTimeOriginal") || Map.get(data, "EXIF:CreateDate"),
      modified: Map.get(data, "EXIF:ModifyDate") || Map.get(data, "File:FileModifyDate"),
      digitized: Map.get(data, "EXIF:DateTimeDigitized"),
      file_created: Map.get(data, "File:FileCreateDate")
    }
  end

  @spec extract_software_info(map()) :: map()
  defp extract_software_info(data) do
    %{
      software: Map.get(data, "EXIF:Software") || Map.get(data, "XMP:CreatorTool"),
      photoshop: Map.get(data, "Photoshop:PhotoshopFormat"),
      lightroom: Map.get(data, "XMP:HistorySoftwareAgent"),
      color_space: Map.get(data, "EXIF:ColorSpace"),
      image_width: Map.get(data, "EXIF:ImageWidth") || Map.get(data, "File:ImageWidth"),
      image_height: Map.get(data, "EXIF:ImageHeight") || Map.get(data, "File:ImageHeight")
    }
  end

  @spec build_snippet(map(), map(), map(), map()) :: String.t()
  defp build_snippet(camera, gps, dates, software) do
    camera_str =
      if camera.make do
        "#{camera.make} #{camera.model || ""}"
      else
        "Unknown camera"
      end

    gps_str =
      if gps.latitude do
        "GPS: #{Float.round(gps.latitude, 4)}, #{Float.round(gps.longitude, 4)}"
      else
        "No GPS data"
      end

    date_str =
      if dates.created do
        "Created: #{dates.created}"
      else
        "Date unknown"
      end

    software_str =
      if software.software do
        "Software: #{software.software}"
      else
        ""
      end

    """
    Camera: #{camera_str}
    #{gps_str}
    #{date_str}
    #{software_str}
    """
    |> String.trim()
  end

  @spec truncate(String.t(), integer()) :: String.t()
  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :exif_tool, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
