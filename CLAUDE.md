# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Loica is a Ruby-based autonomous agent that runs locally using Ollama LLMs. It classifies user queries, routes them to specialized tools, and can chain up to 5 tools per turn. Designed for modest hardware (8GB RAM, CPU-only). The agent speaks Spanish by default.

## Running

```bash
ruby main.rb              # Start the interactive CLI agent
ruby scripts/register_tool.rb  # Interactively register a new tool
```

**Prerequisites:** Ollama must be running (`ollama serve`) with `gemma3:4b` pulled. Optional: `glm-ocr:latest` for image analysis.

**Dependencies:** Ruby 3.x, gems in Gemfile (`gosu`, `nokogiri`). No bundler setup required — tools use stdlib only.

## Architecture

### Core flow (main.rb → Orchestrator)

1. **main.rb** — REPL loop. Handles slash commands (`/tools`, `/memory`, `/exit`, etc.) and passes chat input to `Orchestrator#chat`.
2. **Orchestrator** (`lib/orchestrator.rb`) — Central coordinator:
   - Classifies input via `ToolClassifier`
   - Extracts arguments from user input using Ollama sub-prompts
   - Runs matched tool via `Object.const_get(tool_name).run(argument)`
   - **Autonomous iteration loop**: After each tool result, asks the planner model whether to chain another tool (`TOOL:<query>`) or finish (`DONE`). Max 5 iterations.
   - Synthesizes final response from all tool results using streaming
   - Handles multiplex queries (splitting "y"/"también" into separate questions)

### Tool classification (hybrid LLM + keyword)

- **ToolClassifier** (`lib/tool_classifier.rb`) tries LLM classification first (asks Ollama to return JSON `{"tool": "...", "argument": "..."}`), falls back to keyword scoring from `config/tools_index.json`.
- Keywords ≥6 chars score 2 points, shorter ones score 1. Minimum score threshold applies.

### Tool contract

Every tool is a standalone `.rb` file in `tools/` with:
- A class matching the tool name (e.g., `Calculator`, `WebSearch`)
- A `self.run(argument)` class method
- Tools are `require`'d lazily on first use and cached in `@loaded_tools`

### Auto-discovery

When no existing tool matches, `ToolDiscoverer` (`lib/tool_discoverer.rb`) searches `config/apis_catalog.json` for free APIs. If a match is found, it generates a Ruby tool file from a template, writes it to `tools/`, and registers it in `tools_index.json` — all at runtime without restart.

### Memory system (lib/memory.rb)

Three markdown files in `memory/`:
- **soul.md** — Agent personality, loaded as system prompt context
- **problemas.md** — Auto-logged errors with timestamps
- **recuerdos.md** — Conversation summaries generated on session exit

### UI (lib/terminal_ui.rb)

Cyberpunk-styled terminal output: ANSI colors, step-by-step processing log with timestamps, animated spinner, streaming token-by-token responses. All output goes through `TerminalUI` module.

### Logging (lib/agent_logger.rb)

JSONL log file at `log/agent.log`. Each interaction records: user input, steps (tool, argument, result, duration), and final response.

## Key configuration files

- **config/tools_index.json** — Tool registry: categories → tools with name, file, description, keywords. This is the routing brain.
- **config/apis_catalog.json** — Catalog of free APIs for auto-discovery. Each entry has: name, tool_name, file, url, keywords, template type.
- **memory/soul.md** — Agent personality/context. Edit to change agent behavior.

## Adding a new tool

1. Create `tools/my_tool.rb` with a class `MyTool` and `def self.run(argument)`
2. Register in `config/tools_index.json` under the appropriate category with keywords
3. Or use `ruby scripts/register_tool.rb` which does both steps interactively

For auto-discoverable tools, add entries to `config/apis_catalog.json` with a template type (`rest_get`, `translator`, `currency`, `jokes`, `dictionary`, `rest_post`, or generic).

## Model strategy (Orchestrator::MODELS)

The orchestrator uses different Ollama models for different tasks:
- `orchestrator` / `tool_execution` / `final_response`: `gemma3:4b`
- `fast_response`: `gemma3:1b`
- `vision`: `glm-ocr:latest`

All model calls go through Ollama's local API at `http://localhost:11434/api/chat`.

## Available tools

- **Calculator** (`tools/calculator.rb`) - Evaluates mathematical expressions
- **Datetime** (`tools/datetime.rb`) - Current date and time
- **Weather** (`tools/weather.rb`) - Weather via Open-Meteo API
- **WebSearch** (`tools/web_search.rb`) - Web search (Wikipedia + DuckDuckGo)
- **FileManager** (`tools/file_manager.rb`) - File/folder management in workspace
- **Coder** (`tools/coder.rb`) - Code generation with Ollama
- **ExcelTool** (`tools/excel_tool.rb`) - Read, create and manipulate Excel (.xlsx) files in workspace

## Language

All prompts, responses, and keywords are in **Spanish**. The agent's `soul.md` and system prompts enforce Spanish output. Keywords in `tools_index.json` match Spanish user queries.