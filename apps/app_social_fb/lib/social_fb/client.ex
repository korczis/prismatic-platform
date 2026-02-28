defmodule AppSocialFb.Client do
  @moduledoc """
  Facebook Graph API client with rate limiting and error handling.

  Provides structured access to Facebook's Graph API with automatic retry,
  rate limiting, and comprehensive error handling.

  ## Configuration

      config :social_fb, :graph_api,
        base_url: "https://graph.facebook.com/v18.0",
        timeout: 30_000,
        max_retries: 3

  ## Examples

      iex> client = AppSocialFb.Client.new(access_token)
      iex> {:ok, profile} = AppSocialFb.Client.get_profile(client, "me")

  """

  require Logger

  alias AppSocialFb.RateLimiter

  @type t :: %__MODULE__{
          access_token: String.t(),
          base_url: String.t(),
          timeout: integer(),
          max_retries: integer()
        }

  defstruct [:access_token, :base_url, :timeout, :max_retries]

  @default_base_url "https://graph.facebook.com/v18.0"
  @default_timeout 30_000
  @default_max_retries 3

  @doc """
  Creates a new Facebook API client.
  """
  @spec new(String.t(), keyword()) :: t()
  def new(access_token, opts \\ []) do
    %__MODULE__{
      access_token: access_token,
      base_url: Keyword.get(opts, :base_url, @default_base_url),
      timeout: Keyword.get(opts, :timeout, @default_timeout),
      max_retries: Keyword.get(opts, :max_retries, @default_max_retries)
    }
  end

  @doc """
  Gets a user's profile information.

  ## Fields

  Available fields: id, name, email, picture, cover, about, birthday, location,
  hometown, friends, followers_count, etc.

  ## Examples

      iex> client = AppSocialFb.Client.new(token)
      iex> {:ok, profile} = AppSocialFb.Client.get_profile(client, "me")
      iex> profile["name"]
      "John Doe"

  """
  @spec get_profile(t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_profile(client, user_id \\ "me", opts \\ []) do
    fields =
      Keyword.get(
        opts,
        :fields,
        "id,name,email,username,picture,cover,about,birthday,location,hometown,followers_count,friends_count"
      )

    request(client, :get, "/#{user_id}", params: %{fields: fields})
  end

  @doc """
  Gets a user's posts/feed.

  ## Examples

      iex> client = AppSocialFb.Client.new(token)
      iex> {:ok, posts} = AppSocialFb.Client.get_posts(client, "me")
      iex> length(posts["data"])
      25

  """
  @spec get_posts(t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_posts(client, user_id \\ "me", opts \\ []) do
    params = %{
      fields:
        Keyword.get(
          opts,
          :fields,
          "id,message,story,created_time,updated_time,shares,likes.summary(true),comments.summary(true)"
        ),
      limit: Keyword.get(opts, :limit, 25)
    }

    request(client, :get, "/#{user_id}/posts", params: params)
  end

  @doc """
  Gets a user's friends list.

  Note: Due to Facebook's privacy policies, this only returns friends who also
  use your app.

  ## Examples

      iex> client = AppSocialFb.Client.new(token)
      iex> {:ok, friends} = AppSocialFb.Client.get_friends(client)

  """
  @spec get_friends(t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_friends(client, user_id \\ "me", opts \\ []) do
    params = %{
      fields: Keyword.get(opts, :fields, "id,name,picture"),
      limit: Keyword.get(opts, :limit, 100)
    }

    request(client, :get, "/#{user_id}/friends", params: params)
  end

  @doc """
  Gets information about a Facebook page.

  ## Examples

      iex> client = AppSocialFb.Client.new(token)
      iex> {:ok, page} = AppSocialFb.Client.get_page(client, "page_id")

  """
  @spec get_page(t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_page(client, page_id, opts \\ []) do
    fields =
      Keyword.get(
        opts,
        :fields,
        "id,name,username,about,description,category,cover,picture,fan_count,followers_count,website,location"
      )

    request(client, :get, "/#{page_id}", params: %{fields: fields})
  end

  @doc """
  Gets posts from a Facebook page.

  ## Examples

      iex> client = AppSocialFb.Client.new(token)
      iex> {:ok, posts} = AppSocialFb.Client.get_page_posts(client, "page_id")

  """
  @spec get_page_posts(t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_page_posts(client, page_id, opts \\ []) do
    params = %{
      fields:
        Keyword.get(
          opts,
          :fields,
          "id,message,story,created_time,shares,likes.summary(true),comments.summary(true)"
        ),
      limit: Keyword.get(opts, :limit, 25)
    }

    request(client, :get, "/#{page_id}/posts", params: params)
  end

  @doc """
  Handles pagination for Graph API results.

  ## Examples

      iex> {:ok, posts} = AppSocialFb.Client.get_posts(client, "me")
      iex> {:ok, next_page} = AppSocialFb.Client.next_page(client, posts)

  """
  @spec next_page(t(), map()) :: {:ok, map()} | {:error, term()}
  def next_page(client, response) do
    case get_in(response, ["paging", "next"]) do
      nil ->
        {:error, :no_next_page}

      next_url ->
        request_url(client, :get, next_url)
    end
  end

  # Private functions

  @spec request(t(), atom(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defp request(client, method, path, opts) do
    url = client.base_url <> path
    params = Keyword.get(opts, :params, %{})
    params = Map.put(params, :access_token, client.access_token)

    with :ok <- RateLimiter.check_rate_limit(),
         {:ok, response} <- do_request(client, method, url, params) do
      RateLimiter.record_request()
      {:ok, response}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:rate_limit_error, error}}
    end
  end

  @spec request_url(t(), atom(), String.t()) :: {:ok, map()} | {:error, term()}
  defp request_url(client, method, url) do
    with :ok <- RateLimiter.check_rate_limit(),
         {:ok, response} <- do_request_url(client, method, url) do
      RateLimiter.record_request()
      {:ok, response}
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:rate_limit_error, error}}
    end
  end

  defp do_request(client, method, url, params, retry_count \\ 0) do
    opts = [
      timeout: client.timeout,
      recv_timeout: client.timeout
    ]

    # Use Req library for HTTP requests
    result =
      case method do
        :get ->
          Req.get(url, [params: params] ++ opts)

        :post ->
          Req.post(url, [form: params] ++ opts)
      end

    case result do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %{status: status, body: body}} when status in 400..499 ->
        handle_error(body)

      {:ok, %{status: status, body: body}} when status in 500..599 ->
        if retry_count < client.max_retries do
          Logger.warning(
            "Facebook API server error, retrying... (#{retry_count + 1}/#{client.max_retries})"
          )

          # Non-blocking exponential backoff
          backoff_ms = (:math.pow(2, retry_count) * 1000) |> round()

          receive do
            {:cancel_retry} -> {:error, :retry_cancelled}
          after
            backoff_ms -> do_request(client, method, url, params, retry_count + 1)
          end
        else
          handle_error(body)
        end

      {:error, reason} ->
        if retry_count < client.max_retries do
          Logger.warning(
            "Facebook API request failed, retrying... (#{retry_count + 1}/#{client.max_retries})"
          )

          # Non-blocking exponential backoff
          backoff_ms = (:math.pow(2, retry_count) * 1000) |> round()

          receive do
            {:cancel_retry} -> {:error, :retry_cancelled}
          after
            backoff_ms -> do_request(client, method, url, params, retry_count + 1)
          end
        else
          {:error, reason}
        end
    end
  end

  defp do_request_url(client, method, url, retry_count \\ 0) do
    opts = [
      timeout: client.timeout,
      recv_timeout: client.timeout
    ]

    result =
      case method do
        :get -> Req.get(url, opts)
        :post -> Req.post(url, opts)
      end

    case result do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %{status: status, body: body}} when status in 400..499 ->
        handle_error(body)

      {:ok, %{status: status, body: body}} when status in 500..599 ->
        if retry_count < client.max_retries do
          Logger.warning(
            "Facebook API server error, retrying... (#{retry_count + 1}/#{client.max_retries})"
          )

          # Non-blocking exponential backoff
          backoff_ms = (:math.pow(2, retry_count) * 1000) |> round()

          receive do
            {:cancel_retry} -> {:error, :retry_cancelled}
          after
            backoff_ms -> do_request_url(client, method, url, retry_count + 1)
          end
        else
          handle_error(body)
        end

      {:error, reason} ->
        if retry_count < client.max_retries do
          Logger.warning(
            "Facebook API request failed, retrying... (#{retry_count + 1}/#{client.max_retries})"
          )

          # Non-blocking exponential backoff
          backoff_ms = (:math.pow(2, retry_count) * 1000) |> round()

          receive do
            {:cancel_retry} -> {:error, :retry_cancelled}
          after
            backoff_ms -> do_request_url(client, method, url, retry_count + 1)
          end
        else
          {:error, reason}
        end
    end
  end

  defp handle_error(body) when is_map(body) do
    error = get_in(body, ["error", "message"]) || "Unknown error"
    code = get_in(body, ["error", "code"])
    type = get_in(body, ["error", "type"])

    Logger.error("Facebook API error: #{error} (code: #{code}, type: #{type})")

    {:error, %{message: error, code: code, type: type}}
  end

  defp handle_error(_body) do
    {:error, :unknown_error}
  end
end
