defmodule Mix.Tasks.Pack.Chatgpt do
  @moduledoc """
  Creates a ChatGPT-optimized archive and optionally uploads it.

  Optimized for the 512MB ChatGPT upload limit with manifest generation.
  Can directly upload to OpenAI API if OPENAI_API_KEY is set.

  ## Usage

      mix pack.chatgpt
      mix pack.chatgpt --upload
      mix pack.chatgpt --quality --manifest

  ## Requirements for upload

      export OPENAI_API_KEY="sk-..."

  ## Features

  - Balanced size for ChatGPT context window
  - JSON manifest with checksums
  - Quality score integration
  - Session context inclusion
  - Direct API upload support

  ## Example workflow

      # Create and upload
      mix pack.chatgpt --upload --quality

      # Create locally with manifest
      mix pack.chatgpt --manifest --quality
  """

  use Mix.Task

  @shortdoc "ChatGPT-optimized source pack with upload support"

  @impl Mix.Task
  def run(args) do
    # Default to manifest and quality for ChatGPT
    enhanced_args = ["--manifest", "--quality" | args]
    Mix.Tasks.Pack.run(enhanced_args)
  end
end
