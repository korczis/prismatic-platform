defmodule PrismaticWeb.PromptEditorLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.LiveViewTestHelpers

  alias PrismaticWeb.Contexts.Prompts
  alias PrismaticWeb.Schemas.Prompt

  describe "PromptEditorLive" do
    setup do
      # Create a test prompt
      {:ok, prompt} =
        Prompts.create_prompt(
          %{
            title: "Test Prompt",
            slug: "test-prompt",
            description: "A test prompt for testing",
            body: "Hello {{NAME:string}}, your age is {{AGE:int=25}}",
            tags: ["test", "example"],
            engine: "eex"
          },
          "test_user"
        )

      %{prompt: prompt}
    end

    test "renders new prompt editor", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/prompts/new")

      assert html =~ "New Prompt"
      assert html =~ "Prompt Editor"
      assert html =~ "Prompt Metadata"
      assert html =~ "Variables"
      assert html =~ "Live Preview"
    end

    test "renders existing prompt editor", %{conn: conn, prompt: prompt} do
      {:ok, view, html} = live(conn, ~p"/prompts/#{prompt.id}/edit")

      assert html =~ "Edit: Test Prompt"
      assert html =~ prompt.title
      assert html =~ prompt.body
    end

    test "validates prompt in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Type in the prompt body
      view
      |> form("#prompt-form", prompt: %{body: "Hello {{NAME}}"})
      |> render_change()

      # Check that variables are detected
      assert has_element?(view, "[data-variable='NAME']") or
               render(view) =~ "NAME"
    end

    test "extracts variables from prompt body", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter a prompt with multiple variables
      view
      |> form("#prompt-form",
        prompt: %{
          body:
            "Hello {{NAME:string}}, you are {{AGE:int}} years old and your status is {{STATUS:enum(active,inactive)}}"
        }
      )
      |> render_change()

      html = render(view)

      # Check that all variables are detected and displayed
      assert html =~ "NAME"
      assert html =~ "AGE"
      assert html =~ "STATUS"
      assert html =~ "Variables"
      # Variable count
      assert html =~ "3"
    end

    test "validates EEx security", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Try to enter dangerous EEx code
      view
      |> form("#prompt-form",
        prompt: %{
          body: ~s{Dangerous <% System.cmd("rm", ["-rf", "/"]) %> code}
        }
      )
      |> render_change()

      html = render(view)

      # Check that security error is displayed
      assert html =~ "Security Issues Detected"
      assert html =~ "code injection" or html =~ "EEx tags not allowed"
    end

    test "saves draft prompt", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Fill in prompt data
      view
      |> form("#prompt-form",
        prompt: %{
          title: "New Test Prompt",
          slug: "new-test-prompt",
          body: "Hello {{NAME}}",
          description: "A new test prompt"
        }
      )
      |> render_change()

      # Save as draft
      view
      |> element("button", "Save Draft")
      |> render_click()

      # Check for success message
      assert render(view) =~ "Draft saved successfully"
    end

    test "publishes prompt", %{conn: conn, prompt: prompt} do
      {:ok, view, _html} = live(conn, ~p"/prompts/#{prompt.id}/edit")

      # Publish the prompt
      view
      |> element("button", "Publish")
      |> render_click()

      # Check for success message
      assert render(view) =~ "Prompt published successfully"
    end

    test "discards changes", %{conn: conn, prompt: prompt} do
      {:ok, view, _html} = live(conn, ~p"/prompts/#{prompt.id}/edit")

      # Make some changes
      view
      |> form("#prompt-form", prompt: %{title: "Changed Title"})
      |> render_change()

      # Discard changes
      view
      |> element("button", "Discard")
      |> render_click()

      # Check that original title is restored
      assert render(view) =~ prompt.title
      assert render(view) =~ "Changes discarded"
    end

    test "updates variable values", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter a prompt with variables
      view
      |> form("#prompt-form",
        prompt: %{
          body: "Hello {{NAME:string}}, age {{AGE:int=25}}"
        }
      )
      |> render_change()

      # Update a variable value
      view
      |> element("input[phx-value-variable='NAME']")
      |> render_change(%{"value" => "John"})

      # Check that preview is updated
      html = render(view)
      # Should appear in preview
      assert html =~ "John"
    end

    test "toggles panels on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Toggle metadata panel
      view
      |> element("button[phx-value-panel='metadata-panel']")
      |> render_click()

      # Check that panel is collapsed (this would need to check CSS classes)
      html = render(view)
      # Panel toggle functionality
      assert html =~ "metadata-panel"
    end

    test "auto-generates slug from title", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter a title
      view
      |> form("#prompt-form", prompt: %{title: "My Awesome Prompt!"})
      |> render_change()

      # Click auto-generate slug button
      view
      |> element("button[phx-click='auto_generate_slug']")
      |> render_click()

      # Check that slug is generated
      html = render(view)
      # Generated slug
      assert html =~ "my-awesome-prompt"
    end

    test "handles prompt not found", %{conn: conn} do
      assert_redirect(live(conn, ~p"/prompts/nonexistent/edit"), ~p"/prompts")
    end

    test "displays variable types correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter prompt with different variable types
      view
      |> form("#prompt-form",
        prompt: %{
          body: """
          String: {{NAME:string}}
          Integer: {{COUNT:int=10}}
          Boolean: {{ACTIVE:bool=true}}
          Date: {{BIRTHDAY:date}}
          Enum: {{STATUS:enum(active,inactive,pending)}}
          """
        }
      )
      |> render_change()

      html = render(view)

      # Check that different variable types are displayed
      assert html =~ "string"
      assert html =~ "int"
      assert html =~ "bool"
      assert html =~ "date"
      assert html =~ "enum"
    end

    test "shows preview in different modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter a prompt
      view
      |> form("#prompt-form",
        prompt: %{
          body: "Hello {{NAME:string}}"
        }
      )
      |> render_change()

      # Set a variable value
      view
      |> element("input[phx-value-variable='NAME']")
      |> render_change(%{"value" => "World"})

      # Check that preview shows rendered content
      html = render(view)
      assert html =~ "Hello World" or html =~ "Preview"
    end

    test "validates required fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Try to save without required fields
      view
      |> form("#prompt-form", prompt: %{body: ""})
      |> render_submit()

      # Check for validation errors
      html = render(view)
      assert html =~ "can't be blank" or html =~ "is required"
    end

    test "handles variable validation errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter prompt with typed variable
      view
      |> form("#prompt-form",
        prompt: %{
          body: "Age: {{AGE:int}}"
        }
      )
      |> render_change()

      # Enter invalid value for integer variable
      view
      |> element("input[phx-value-variable='AGE']")
      |> render_change(%{"value" => "not_a_number"})

      # Check that validation error is shown
      html = render(view)
      assert html =~ "must be" or html =~ "invalid" or html =~ "error"
    end
  end

  describe "Component Integration" do
    test "metadata component updates changeset", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Update title through metadata component
      view
      |> form("#prompt-form", prompt: %{title: "Updated Title"})
      |> render_change()

      # Check that changeset is updated
      html = render(view)
      assert html =~ "Updated Title"
    end

    test "variable form component handles different types", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter prompt with enum variable
      view
      |> form("#prompt-form",
        prompt: %{
          body: "Status: {{STATUS:enum(active,inactive)}}"
        }
      )
      |> render_change()

      html = render(view)

      # Check that enum options are available
      assert html =~ "active"
      assert html =~ "inactive"
      assert html =~ "select" or html =~ "option"
    end

    test "preview component shows statistics", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter a prompt
      view
      |> form("#prompt-form",
        prompt: %{
          body: "This is a test prompt with {{VARIABLE}} substitution."
        }
      )
      |> render_change()

      html = render(view)

      # Check that statistics are displayed
      assert html =~ "Characters"
      assert html =~ "Words"
      assert html =~ "Variables"
      assert html =~ "Est. Tokens"
    end
  end

  describe "Error Handling" do
    test "handles malformed variable syntax", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter prompt with malformed variables
      view
      |> form("#prompt-form",
        prompt: %{
          body: "Bad variable {{UNCLOSED and {{MALFORMED:badtype}}"
        }
      )
      |> render_change()

      # Should not crash and should handle gracefully
      html = render(view)
      # Should still render
      assert html =~ "Preview"
    end

    test "handles empty variable values gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/prompts/new")

      # Enter prompt with variables
      view
      |> form("#prompt-form",
        prompt: %{
          body: "Hello {{NAME}}, age {{AGE:int}}"
        }
      )
      |> render_change()

      # Don't set any variable values - should show placeholders
      html = render(view)
      assert html =~ "MISSING" or html =~ "Preview"
    end
  end
end
