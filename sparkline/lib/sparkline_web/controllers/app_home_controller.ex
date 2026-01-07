defmodule SparklineWeb.AppHomeController do
  @moduledoc """
  Controller for the main app home page with content analysis form.
  Replaces the LiveView implementation with classic controller pattern.
  """
  use SparklineWeb, :controller

  alias Sparkline.Image.Security

  def index(conn, _params) do
    # Get image limits for display
    limits = Security.get_limits()

    # Check for analysis result in session (one-shot display)
    analysis_result = get_session(conn, :analysis_result)

    # Log for debugging
    if analysis_result do
      require Logger
      Logger.info("APP_HOME displaying result (one-shot), will clear after render")
    end

    # IMPORTANT: Delete session AFTER rendering by configuring the response
    # This ensures the template sees the data but it's cleared for next request
    conn =
      if analysis_result do
        # Configure session deletion AFTER the response is sent
        configure_session(conn, delete: [:analysis_result])
      else
        conn
      end

    conn
    |> put_layout(html: {SparklineWeb.Layouts, :app})
    |> render(:index,
      page_title: "Content Analysis - Sparkline",
      active_tab: :home,
      analysis_result: analysis_result,
      image_limits: limits,
      selected_platform: "x",
      content_text: "",
      image_url: "",
      error_message: Phoenix.Flash.get(conn.assigns.flash, :error),
      info_message: Phoenix.Flash.get(conn.assigns.flash, :info)
    )
  end

  def clear(conn, _params) do
    # Clear any session data and redirect back
    conn
    |> delete_session(:analysis_result)
    |> redirect(to: "/app")
  end
end
