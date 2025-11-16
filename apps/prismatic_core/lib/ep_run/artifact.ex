defmodule Artifact.V1 do
  @moduledoc """
  Version 1 of the Artifact data structure for epistemic run outputs.

  Represents an artifact produced during epistemic reasoning with typed content
  and metadata support. All instances must be created through the smart
  constructor `new/1` to ensure data integrity and invariant validation.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:name, :kind, :content]
  defstruct [:name, :kind, :content]

  @type t :: %__MODULE__{
          name: String.t(),
          kind: :md | :json | :binary,
          content: term()
        }

  @doc """
  Smart constructor for Artifact.V1.

  Validates all fields and ensures invariants:
  - name must be a non-empty binary string
  - kind must be one of: :md, :json, :binary
  - content must match the kind:
    - :md kind requires binary content
    - :json kind requires any term (will be JSON-serializable)
    - :binary kind requires binary content

  ## Examples

      iex> Artifact.V1.new(%{
      ...>   name: "analysis_report.md",
      ...>   kind: :md,
      ...>   content: "# Analysis Report\\n\\nFindings..."
      ...> })
      {:ok, %Artifact.V1{
        name: "analysis_report.md",
        kind: :md,
        content: "# Analysis Report\\n\\nFindings..."
      }}

      iex> Artifact.V1.new(%{
      ...>   name: "results.json",
      ...>   kind: :json,
      ...>   content: %{results: ["finding1", "finding2"]}
      ...> })
      {:ok, %Artifact.V1{
        name: "results.json",
        kind: :json,
        content: %{results: ["finding1", "finding2"]}
      }}

      iex> Artifact.V1.new(%{name: "", kind: :md, content: "test"})
      {:error, {:invalid, :name, :empty}}

      iex> Artifact.V1.new(%{name: "test", kind: :invalid, content: "test"})
      {:error, {:invalid, :kind, :unsupported}}

      iex> Artifact.V1.new(%{name: "test.md", kind: :md, content: 123})
      {:error, {:invalid, :content, :type_mismatch}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, name} <- validate_name(attrs),
         {:ok, kind} <- validate_kind(attrs),
         {:ok, content} <- validate_content(attrs, kind) do
      artifact = %__MODULE__{
        name: name,
        kind: kind,
        content: content
      }

      {:ok, artifact}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  @doc """
  Creates a markdown artifact with the given name and content.

  ## Examples

      iex> Artifact.V1.markdown("report.md", "# Report\\n\\nContent here")
      {:ok, %Artifact.V1{name: "report.md", kind: :md, content: "# Report\\n\\nContent here"}}

      iex> Artifact.V1.markdown("", "content")
      {:error, {:invalid, :name, :empty}}

      iex> Artifact.V1.markdown("report.md", 123)
      {:error, {:invalid, :content, :type_mismatch}}
  """
  @spec markdown(String.t(), String.t()) :: {:ok, t()} | {:error, Error.ep_error()}
  def markdown(name, content) do
    new(%{name: name, kind: :md, content: content})
  end

  @doc """
  Creates a JSON artifact with the given name and content.

  ## Examples

      iex> Artifact.V1.json("data.json", %{key: "value"})
      {:ok, %Artifact.V1{name: "data.json", kind: :json, content: %{key: "value"}}}

      iex> Artifact.V1.json("data.json", [1, 2, 3])
      {:ok, %Artifact.V1{name: "data.json", kind: :json, content: [1, 2, 3]}}
  """
  @spec json(String.t(), term()) :: {:ok, t()} | {:error, Error.ep_error()}
  def json(name, content) do
    new(%{name: name, kind: :json, content: content})
  end

  @doc """
  Creates a binary artifact with the given name and content.

  ## Examples

      iex> Artifact.V1.binary("data.bin", <<1, 2, 3, 4>>)
      {:ok, %Artifact.V1{name: "data.bin", kind: :binary, content: <<1, 2, 3, 4>>}}

      iex> Artifact.V1.binary("text.txt", "plain text content")
      {:ok, %Artifact.V1{name: "text.txt", kind: :binary, content: "plain text content"}}
  """
  @spec binary(String.t(), binary()) :: {:ok, t()} | {:error, Error.ep_error()}
  def binary(name, content) do
    new(%{name: name, kind: :binary, content: content})
  end

  @doc """
  Returns the size of the artifact content.

  For :md and :binary kinds, returns byte size.
  For :json kind, returns the size of the JSON-encoded representation.

  ## Examples

      iex> {:ok, artifact} = Artifact.V1.markdown("test.md", "hello")
      iex> Artifact.V1.size(artifact)
      5

      iex> {:ok, artifact} = Artifact.V1.json("test.json", %{a: 1})
      iex> Artifact.V1.size(artifact)
      7
  """
  @spec size(t()) :: non_neg_integer()
  def size(%__MODULE__{kind: :md, content: content}) when is_binary(content) do
    byte_size(content)
  end

  @spec size(term(), term()) :: term()
  def size(%__MODULE__{kind: :binary, content: content}) when is_binary(content) do
    byte_size(content)
  end

  @spec size(term(), term()) :: term()
  def size(%__MODULE__{kind: :json, content: content}) do
    content
    |> Jason.encode!()
    |> byte_size()
  end

  @doc """
  Validates that the artifact content can be serialized for the given kind.

  ## Examples

      iex> {:ok, artifact} = Artifact.V1.json("test.json", %{valid: "json"})
      iex> Artifact.V1.serializable?(artifact)
      true

      iex> {:ok, artifact} = Artifact.V1.markdown("test.md", "valid markdown")
      iex> Artifact.V1.serializable?(artifact)
      true
  """
  @spec serializable?(t()) :: boolean()
  def serializable?(%__MODULE__{kind: :md, content: content}) when is_binary(content) do
    true
  end

  def serializable?(%__MODULE__{kind: :binary, content: content}) when is_binary(content) do
    true
  end

  def serializable?(%__MODULE__{kind: :json, content: content}) do
    case Jason.encode(content) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  def serializable?(_), do: false

  # Private validation functions

  @spec validate_name(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_name(%{name: name}) when is_nonempty_bin(name) do
    {:ok, name}
  end

  defp validate_name(%{name: name}) when is_binary(name) do
    {:error, Error.invalid(:name, :empty)}
  end

  defp validate_name(%{name: _name}) do
    {:error, Error.invalid(:name, :not_binary)}
  end

  defp validate_name(%{}) do
    {:error, Error.invalid(:name, :missing)}
  end

  @spec validate_kind(map()) :: {:ok, atom()} | {:error, Error.ep_error()}
  defp validate_kind(%{kind: kind}) when is_valid_artifact_kind(kind) do
    {:ok, kind}
  end

  defp validate_kind(%{kind: kind}) when is_atom(kind) do
    {:error, Error.invalid(:kind, :unsupported)}
  end

  defp validate_kind(%{kind: _kind}) do
    {:error, Error.invalid(:kind, :not_atom)}
  end

  defp validate_kind(%{}) do
    {:error, Error.invalid(:kind, :missing)}
  end

  @spec validate_content(map(), atom()) :: {:ok, term()} | {:error, Error.ep_error()}
  defp validate_content(%{content: content}, :md) when is_binary(content) do
    {:ok, content}
  end

  defp validate_content(%{content: _content}, :md) do
    {:error, Error.invalid(:content, :type_mismatch)}
  end

  defp validate_content(%{content: content}, :binary) when is_binary(content) do
    {:ok, content}
  end

  defp validate_content(%{content: _content}, :binary) do
    {:error, Error.invalid(:content, :type_mismatch)}
  end

  defp validate_content(%{content: content}, :json) do
    # For JSON, we accept any term but validate it can be encoded
    case Jason.encode(content) do
      {:ok, _} -> {:ok, content}
      {:error, _} -> {:error, Error.invalid(:content, :not_json_serializable)}
    end
  end

  defp validate_content(%{}, _kind) do
    {:error, Error.invalid(:content, :missing)}
  end
end
