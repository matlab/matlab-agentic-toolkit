# Template Configuration Files

Reference MCP server configurations for manual setup. Each file is a starting point for a specific agent platform.

**Prefer automated setup.** Use the [Agentic Toolkit Installer](https://github.com/matlab/agentic-toolkit-installer) or the MATLAB installer add-on. For details, see [Get Started with MATLAB Agentic Toolkit](../README.md#get-started-with-matlab-agentic-toolkit). These templates are for users who prefer or need to manually configure the MATLAB MCP Server.

## Usage

1. Copy the template for your platform to the location your agent expects (see table below)
2. Replace `/path/to/matlab-mcp-server` with the absolute path to your installed binary
3. If MATLAB is not on PATH, add `--matlab-root /path/to/MATLAB/R20XXx` to the args

## Templates

| File | Platform | Copy to |
|------|----------|---------|
| `codex-mcp.json` | OpenAI&reg; Codex&reg; | Use `codex mcp add` instead, or edit `~/.codex/config.toml` |
| `gemini-extension.json` | Gemini&trade; CLI | Project root, then `gemini extensions link .` (local dev) or `gemini extensions install` (from GitHub&reg;) |
| `vscode-mcp.json` | GitHub Copilot / VS Code | `.vscode/mcp.json` in each project |
| `amp-settings.json` | Amp | `~/.config/amp/settings.json` (global) or `.amp/settings.json` (project) |

For full instructions, see [Configuration and Troubleshooting](../Configuration_and_Troubleshooting.md).

----

Copyright 2026 The MathWorks, Inc.

----

