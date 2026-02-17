# Gemini Tool Registry

**Version**: 1.0.0
**Status**: Active

This document serves as the definitive registry for all tools available to Gemini agents operating within the Prismatic Platform.

## Core Principles

- **Interoperability**: Tools are designed to be compatible with the Prismatic Platform's architecture.
- **Extensibility**: New tools can be added to expand Gemini's capabilities.
- **Polyglot Compatibility**: Tools can be invoked by any agent that adheres to the `AGENT_FORMAT_POLYGLOT.md` specification.

## Available Tools

### Filesystem Tools

- **`list_directory`**: Lists the contents of a directory.
- **`read_file`**: Reads the contents of a file.
- **`write_file`**: Writes content to a file.
- **`replace`**: Replaces a string in a file.
- **`glob`**: Finds files matching a glob pattern.
- **`search_file_content`**: Searches for a pattern within files.
- **`read_many_files`**: Reads multiple files at once.

### Execution Tools

- **`run_shell_command`**: Executes a shell command.

### Web Tools

- **`web_fetch`**: Fetches content from a URL.
- **`google_web_search`**: Performs a web search.

### Memory Tools

- **`save_memory`**: Saves a fact to long-term memory.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
