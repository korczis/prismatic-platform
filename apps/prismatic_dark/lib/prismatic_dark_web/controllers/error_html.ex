defmodule PrismaticDarkWeb.ErrorHTML do
  @moduledoc """
  Error HTML templates for PrismaticDark educational web interface.

  **EDUCATIONAL PURPOSE ONLY**

  All error pages maintain educational context and provide
  helpful guidance while preserving ethical constraints.
  """

  use PrismaticDarkWeb, :html

  @doc """
  Renders error pages with educational context.

  In keeping with the educational nature of PrismaticDark,
  error pages provide clear explanations and maintain the
  synthetic data and educational simulation context.
  """

  def render(template, _assigns) do
    case template do
      "404.html" ->
        """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <title>404 - Page Not Found | PrismaticDark Educational Simulation</title>
          <style>
            body { font-family: system-ui, sans-serif; max-width: 600px; margin: 2rem auto; padding: 1rem; }
            .warning { background: #fff3cd; padding: 1rem; border-radius: 4px; margin: 1rem 0; }
            h1 { color: #dc3545; }
          </style>
        </head>
        <body>
          <h1>404 - Page Not Found</h1>
          <div class="warning">
            <strong>EDUCATIONAL SIMULATION</strong><br>
            This is part of the PrismaticDark educational surveillance simulation system.
            All data is synthetic and for learning purposes only.
          </div>
          <p>The requested page could not be found within the educational simulation environment.</p>
          <p><a href="/dashboard">Return to Educational Dashboard</a></p>
        </body>
        </html>
        """

      "500.html" ->
        """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <title>500 - Server Error | PrismaticDark Educational Simulation</title>
          <style>
            body { font-family: system-ui, sans-serif; max-width: 600px; margin: 2rem auto; padding: 1rem; }
            .warning { background: #fff3cd; padding: 1rem; border-radius: 4px; margin: 1rem 0; }
            h1 { color: #dc3545; }
          </style>
        </head>
        <body>
          <h1>500 - Internal Server Error</h1>
          <div class="warning">
            <strong>EDUCATIONAL SIMULATION</strong><br>
            This is part of the PrismaticDark educational surveillance simulation system.
            All data is synthetic and for learning purposes only.
          </div>
          <p>An internal error occurred in the educational simulation environment.</p>
          <p>Please try again or <a href="/dashboard">return to the Educational Dashboard</a>.</p>
        </body>
        </html>
        """

      _ ->
        """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8">
          <title>Error | PrismaticDark Educational Simulation</title>
        </head>
        <body>
          <h1>Error</h1>
          <p>An error occurred in the educational simulation environment.</p>
        </body>
        </html>
        """
    end
  end
end
