# Tools Catalog

With the toolkit, your agent automatically invokes MCP tools when needed to complete your requests. These tools allow your agent to interact with MATLAB&reg; and perform specific tasks. Some tools are built into the MATLAB MCP Server, and others are added by MATLAB Agentic Toolkit.

## Tools Provided by MATLAB MCP Server

| Tasks you can ask your agent to do | Tool used by agent |
|------|------------------------|
| Run MATLAB code and return Command Window output | `evaluate_matlab_code` |
| Run a MATLAB program | `run_matlab_file` |
| Run tests via `runtests` with structured results | `run_matlab_test_file` |
| Static analysis with the Code Analyzer | `check_matlab_code` |
| List installed MATLAB version and toolboxes | `detect_matlab_toolboxes` |

For details, see the [MATLAB MCP Server](https://github.com/matlab/matlab-mcp-server) documentation.

## Tools Provided by MATLAB Agentic Toolkit

To get these tools, install the toolkit using the Agentic Toolkit Installer. For details, see [Install from Command Line](../README.md#install-from-command-line). The MATLAB installer add-on does not install these tools.

| Tasks you can ask your agent to do | Tool used by agent | Folder |
|------|------------------------|--------|
| Read the MATLAB desktop's Editor documents, unsaved edits, selection, panels, and layout (R2025a and later) | `read_matlab_desktop` | [`matlab-core/read-matlab-desktop`](matlab-core/read-matlab-desktop/) |
| Open, edit, save, and close Editor documents, and arrange MATLAB desktop panels and layout (R2025a and later) | `control_matlab_desktop` | [`matlab-core/control-matlab-desktop`](matlab-core/control-matlab-desktop/) |

----

Copyright 2026 The MathWorks, Inc.

----
