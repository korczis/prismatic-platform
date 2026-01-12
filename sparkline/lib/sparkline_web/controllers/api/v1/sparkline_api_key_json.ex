defmodule SparklineWeb.Api.V1.SparklineApiKeyJSON do
  @moduledoc """
  JSON rendering for simplified API key provisioning endpoint.
  """

  @doc """
  Renders response when API key already exists.
  """
  def provision_exists(_assigns) do
    %{
      data: %{
        has_key: true
      }
    }
  end

  @doc """
  Renders response when new API key is created.
  """
  def provision_created(%{raw_key: raw_key}) do
    %{
      data: %{
        key: raw_key
      }
    }
  end

  @doc """
  Renders error responses.
  """
  def error(%{changeset: changeset}) do
    %{
      error: %{
        message: "Validation failed",
        details: translate_errors(changeset)
      }
    }
  end

  def error(%{reason: :no_workspace_specified}) do
    %{
      error: %{
        message:
          "No workspace specified. Please provide X-Workspace-ID header or workspace_id in request."
      }
    }
  end

  def error(%{reason: :workspace_not_found}) do
    %{
      error: %{
        message: "Workspace not found"
      }
    }
  end

  def error(%{reason: :forbidden}) do
    %{
      error: %{
        code: "forbidden",
        message: "You don't have permission to manage API keys for this workspace"
      }
    }
  end

  def error(%{reason: reason}) do
    %{
      error: %{
        message: "An error occurred",
        details: to_string(reason)
      }
    }
  end

  defp translate_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
