defmodule PrismaticIsds.Types.Attachment do
  @moduledoc "Represents a file attachment in an ISDS data message."

  defstruct [:filename, :mime_type, :meta_type, :content, :encoded_content]

  @type t :: %__MODULE__{
          filename: String.t(),
          mime_type: String.t(),
          meta_type: String.t(),
          content: binary() | nil,
          encoded_content: String.t() | nil
        }

  @doc "Creates an attachment from a file path."
  @spec from_file(String.t(), keyword()) :: {:ok, t()} | {:error, term()}
  def from_file(path, opts \\ []) do
    mime = Keyword.get(opts, :mime_type, guess_mime(path))
    meta = Keyword.get(opts, :meta_type, "main")

    case File.read(path) do
      {:ok, content} ->
        {:ok,
         %__MODULE__{
           filename: Path.basename(path),
           mime_type: mime,
           meta_type: meta,
           content: content,
           encoded_content: Base.encode64(content)
         }}

      {:error, reason} ->
        {:error, {:file_read_error, reason}}
    end
  end

  @doc "Creates an attachment from binary content."
  @spec from_binary(String.t(), String.t(), binary(), keyword()) :: t()
  def from_binary(filename, mime_type, content, opts \\ []) do
    %__MODULE__{
      filename: filename,
      mime_type: mime_type,
      meta_type: Keyword.get(opts, :meta_type, "main"),
      content: content,
      encoded_content: Base.encode64(content)
    }
  end

  defp guess_mime(path) do
    case Path.extname(path) |> String.downcase() do
      ".pdf" -> "application/pdf"
      ".xml" -> "application/xml"
      ".doc" -> "application/msword"
      ".docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
      ".xls" -> "application/vnd.ms-excel"
      ".xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      ".png" -> "image/png"
      ".jpg" -> "image/jpeg"
      ".jpeg" -> "image/jpeg"
      ".txt" -> "text/plain"
      ".zip" -> "application/zip"
      _ -> "application/octet-stream"
    end
  end
end
