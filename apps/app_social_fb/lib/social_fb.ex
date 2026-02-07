defmodule AppSocialFb do
  @moduledoc """
  Facebook social intelligence driver.

  Provides high-level API for Facebook intelligence gathering including:
  - Profile intelligence
  - Post analysis
  - Network mapping
  - Page intelligence

  ## Examples

      iex> {:ok, profile} = AppSocialFb.get_profile(access_token, "me")
      iex> {:ok, posts} = AppSocialFb.get_posts(access_token, "me")
      iex> {:ok, friends} = AppSocialFb.get_friends(access_token)

  """

  alias AppSocialFb.Client

  @doc """
  Gets a user's profile information.

  ## Examples

      iex> {:ok, profile} = AppSocialFb.get_profile(token, "me")

  """
  @spec get_profile(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_profile(access_token, user_id \\ "me", opts \\ []) do
    access_token
    |> Client.new()
    |> Client.get_profile(user_id, opts)
  end

  @doc """
  Gets a user's posts/feed.

  ## Examples

      iex> {:ok, posts} = AppSocialFb.get_posts(token, "me")

  """
  @spec get_posts(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_posts(access_token, user_id \\ "me", opts \\ []) do
    access_token
    |> Client.new()
    |> Client.get_posts(user_id, opts)
  end

  @doc """
  Gets a user's friends list.

  ## Examples

      iex> {:ok, friends} = AppSocialFb.get_friends(token)

  """
  @spec get_friends(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_friends(access_token, user_id \\ "me", opts \\ []) do
    access_token
    |> Client.new()
    |> Client.get_friends(user_id, opts)
  end

  @doc """
  Gets information about a Facebook page.

  ## Examples

      iex> {:ok, page} = AppSocialFb.get_page(token, "page_id")

  """
  @spec get_page(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_page(access_token, page_id, opts \\ []) do
    access_token
    |> Client.new()
    |> Client.get_page(page_id, opts)
  end

  @doc """
  Gets posts from a Facebook page.

  ## Examples

      iex> {:ok, posts} = AppSocialFb.get_page_posts(token, "page_id")

  """
  @spec get_page_posts(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_page_posts(access_token, page_id, opts \\ []) do
    access_token
    |> Client.new()
    |> Client.get_page_posts(page_id, opts)
  end
end
