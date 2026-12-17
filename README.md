# MATLAB Agentic Toolkit

<p align="center">
  English •
  <a href="l10n/README.es.md">Español</a> •
  <a href="l10n/README.ja.md">日本語</a> •
  <a href="l10n/README.ko.md">한국어</a> •
  <a href="l10n/README.zh-cn.md">简体中文</a>
</p>

[![Latest Release](https://img.shields.io/github/v/release/matlab/matlab-agentic-toolkit?cacheSeconds=1800)](https://github.com/matlab/matlab-agentic-toolkit/releases/latest)
[![Release Date](https://img.shields.io/github/release-date/matlab/matlab-agentic-toolkit?cacheSeconds=1800)](https://github.com/matlab/matlab-agentic-toolkit/releases/latest)

The MATLAB&reg; Agentic Toolkit allows you to use AI agents with MATLAB by giving your AI agent the knowledge and context to work efficiently with MATLAB and its toolboxes. Use this toolkit to provide proven MATLAB capabilities to your agent. This toolkit can prevent your AI coding agent from hallucinating toolbox functions, missing new features, and wasting time with extra steps that experienced MATLAB users would skip. 

Use this toolkit to: 

- Connect your AI agent to MATLAB. This toolkit does this by automatically installing the [MATLAB MCP Server](https://github.com/matlab/matlab-mcp-server), the bridge between your agent and MATLAB. You can then use your agent to write idiomatic code, generate and run tests, diagnose errors, build apps, and more.

- Provide curated expertise, called skills, to your agent. These skills equip your agent with knowledge of MATLAB workflows, conventions, and best practices while minimizing token burn. To see the skills provided by this toolkit, see [Skills Catalog](skills-catalog/).

> [!Note]
> To use AI agents efficiently with Simulink&reg;, also install [Simulink Agentic Toolkit](https://github.com/matlab/simulink-agentic-toolkit).

## Table of Contents

- [Requirements](#requirements)
- [Install MATLAB Agentic Toolkit](#install-matlab-agentic-toolkit)
  - [Install from Command Line](#install-from-command-line)
  - [Install from MATLAB](#install-from-matlab)
  - [Choose Skill Groups](#choose-skill-groups)
  - [Connect to Existing MATLAB Session](#connect-to-existing-matlab-session)
  - [Explore MCP Tools and Resources](#explore-mcp-tools-and-resources)
- [Get Started with MATLAB Agentic Toolkit](#get-started-with-matlab-agentic-toolkit)
  - [Create Plot](#create-plot)
  - [Save Code as Script](#save-code-as-script)
  - [Debug Script Using Skill](#debug-script-using-skill)
  - [Work with Code in Editor](#work-with-code-in-editor)
- [Update MATLAB Agentic Toolkit](#update-matlab-agentic-toolkit)
- [Security Considerations](#security-considerations)
- [Data Collection](#data-collection)
- [Licensing and Usage](#licensing-and-usage)
- [Support and Contributions](#support-and-contributions)

## Requirements

* MATLAB R2021a or later
* AI coding agent that supports MCP servers and skills. Supported agents are configured automatically. Otherwise, refer to your agent’s documentation to manually configure the MCP server and install skills. Supported agents include:
    - Claude&reg; Code
    - GitHub&reg; Copilot
    - OpenAI&reg; Codex&reg;
    - Gemini&trade; CLI
    - Amp
    - OpenCode&trade;

---
## Install MATLAB Agentic Toolkit

These steps show you how to install MATLAB Agentic Toolkit. After you install it, your agent can connect to MATLAB through the MATLAB MCP Server and use skills for MATLAB workflows. You can set up the MATLAB Agentic Toolkit from the command line or from MATLAB.

### Install from Command Line

To install the toolkits from the command line, download the [Agentic Toolkit Installer](https://github.com/matlab/agentic-toolkit-installer#download-the-installer).

Use the Agentic Toolkit Installer if you use Claude Code, GitHub Copilot CLI, GitHub Copilot in Visual Studio&reg; Code, OpenAI Codex, or OpenCode. It installs MATLAB Agentic Toolkit, Simulink Agentic Toolkit, and MATLAB MCP Server together from an operating system command line. Simulink Agentic Toolkit requires the Agentic Toolkit Installer.

On the download page, choose the version for your operating system, and then follow the steps to run it. During installation, the Agentic Toolkit Installer asks you to select skill groups. For help choosing, see [Choose Skill Groups](#choose-skill-groups).

> Note: The Agentic Toolkit Installer replaces any existing installations of the agentic toolkits and MATLAB MCP Server.

For customization, offline installation, and other options, see [Agentic Toolkit Installer](https://github.com/matlab/agentic-toolkit-installer).

### Install from MATLAB

You can also use the MATLAB installer add-on to install MATLAB Agentic Toolkit and MATLAB MCP Server directly from MATLAB. Do not use the MATLAB installer add-on to install Simulink Agentic Toolkit since the resulting installation does not behave correctly.

If you use one of these agents, use the MATLAB installer add-on:

- Gemini CLI or Amp.
- An unsupported AI agent that looks for skills in `~/.agents/skills/`.

> Note: For instructions on installation from local files, installation in an offline environment, configuration options for this toolkit, platform-specific notes, verification steps, troubleshooting, and manual setup without the installer, see [Configuration and Troubleshooting](Configuration_and_Troubleshooting.md). If you already have the MCP server installed and only need to add skills, see [Adding Skills Only](Configuration_and_Troubleshooting.md#adding-skills-only).

To install the toolkit from MATLAB, follow these steps.

1. To download the MATLAB installer add-on, click [agenticToolkitInstaller.mltbx](https://github.com/matlab/simulink-agentic-toolkit/releases/download/SATK-2026.11.b/agenticToolkitInstaller.mltbx).
2. To install the MATLAB installer add-on, open the downloaded file with MATLAB.
3. In MATLAB, run this command.

   ```matlab
   setupAgenticToolkit("install")
   ```

4. Select skill groups. For help choosing, see [Choose Skill Groups](#choose-skill-groups).

   > Note: If you use an unsupported AI agent that looks for skills in `~/.agents/skills/`, select **Codex** when `setupAgenticToolkit("install")` asks which agent you use. The MATLAB installer add-on then puts skills in `~/.agents/skills/`. Then, to manually configure the MATLAB MCP Server, follow the instructions in the [MATLAB MCP Server](https://github.com/matlab/matlab-mcp-server) GitHub repository.

### Choose Skill Groups

During installation, you select skill groups. Skills give your agent specialized instructions and workflows for specific tasks. Skills are organized into groups: some groups cover MATLAB tasks, such as debugging, testing, and app building, and others cover toolbox workflows, such as Signal Processing, AI and Statistics, and Wireless Communications. To help your agent trigger the right skills reliably, install the smallest set of groups that matches your work.

For details about each skill group, including the skills it contains and the MATLAB workflows they support, see the [Skills Catalog](skills-catalog/). Use it to decide which skill groups to select when you install. 

To add more skill groups later, rerun the Agentic Toolkit Installer or the MATLAB installer add-on, whichever you used.

### Connect to Existing MATLAB Session

By default, your agent creates a new MATLAB session when you call it. To connect your agent to the existing MATLAB session, run this command in the MATLAB Command Window.

```matlab
shareMATLABSession()
```

If you are running multiple MATLAB sessions, the agent connects to the MATLAB session where you most recently ran this command. Alternatively, you can add this command to your MATLAB [Startup Script](https://www.mathworks.com/help/matlab/ref/startup.html).

### Explore MCP Tools and Resources

After you install the toolkit, your agent has access to these tools and resources:

- MCP tools: Tools that let your agent run code, run tests, check code, and work with the MATLAB desktop. The tools that work with the MATLAB desktop are available only if you install the toolkit using the Agentic Toolkit Installer. To see what each tool does, see the [Tools Catalog](tools-catalog/).
- MCP resources: Guidelines that your agent reads as needed: `matlab_coding_guidelines` for MATLAB coding standards, and `plain_text_live_code_guidelines` for the plain text live script format.

---
## Get Started with MATLAB Agentic Toolkit

After you install the toolkit, you can ask your agent to perform a variety of MATLAB tasks. This example shows how you can use your agent to run MATLAB code, debug code, and work with code in the MATLAB Editor.

Before you start:

- Install the **MATLAB Core** skill group. This example uses the `matlab-debug-code` skill from that group.
- In MATLAB, run `shareMATLABSession()` so that your agent works in the same MATLAB session as you.

### Create Plot

Open your agent and paste this prompt.

```text
Using MATLAB, plot sin(x) and cos(x) for x from 0 to 2*pi on the same axes.
Add a title, axis labels, and a legend. Save the figure as trig_plot.png in
the current MATLAB folder and tell me the full path.
```

> Note: Your agent asks for permission before it runs MATLAB code or changes files. Review what it is about to do, and then approve it. For important actions, keep a human in the loop. See [Security Considerations](#security-considerations).

To interact with MATLAB, your agent chooses MCP tools automatically. After you approve, the plot appears in MATLAB and your agent reports where it saves the plot.

### Save Code as Script

Ask your agent to save the code so that you can reuse it.

```text
Save the code you used as plotTrig.m in the current folder.
```

Your agent saves the script in the current MATLAB folder.

### Debug Script Using Skill

Introduce a simple bug into the script. Open `plotTrig.m` in the MATLAB Editor and find the line that plots `cos(x)`. To remove the last element from the first input that contains the x values, add `(1:end-1)` after the variable name. For example, if the line is `plot(x, cos(x))`, change it to `plot(x(1:end-1), cos(x))`. Then, save the file.

Next, ask your agent to debug the script. Your agent decides when to use MathWorks&reg; curated skills based on your request. For example, if you ask your agent why your code returns an error, it can choose the `matlab-debug-code` skill on its own. Because your agent makes this choice, it might not always use the skill you expect. To make sure that your agent uses a particular skill, refer to the skill by name in your request. If your agent supports slash commands, you can instead type the skill name as a command, such as `/matlab-debug-code`. To find skill names, see the [Skills Catalog](skills-catalog/). 

Paste this prompt into your agent.

```text
Use the matlab-debug-code skill to find out 
why plotTrig.m fails when I run it, and then fix it.
```

Your agent runs the script, inspects the variables involved in the error, and explains why the vectors have different lengths. After you approve the change, your agent fixes the line and the script runs again.

### Work with Code in Editor

> Note: This step requires MATLAB R2025a or later. You must also have installed the toolkit using the Agentic Toolkit Installer.

In the MATLAB Editor, select a line in `plotTrig.m`, such as the line that adds the title. Then, ask your agent about it.

```text
What does the code I have selected do?
```

Your agent reads your selection from the MATLAB Editor and explains that code. To read the Editor, your agent uses an MCP tool, and you see a `read_matlab_desktop` call. Your agent reads the Editor directly, so it also sees edits that you have not saved. 

Your agent can also select code for you.

```text
Highlight the line in plotTrig.m that adds the legend.
```

Your agent uses the `control_matlab_desktop` tool to select the line that calls `legend` in the MATLAB Editor. For more information about these and other MCP tools, see the [Tools Catalog](tools-catalog/).

---
## Update MATLAB Agentic Toolkit

If you installed the toolkit using the Agentic Toolkit Installer, see [Update Installer and Toolkits](https://github.com/matlab/agentic-toolkit-installer#update-the-installer-and-toolkits) to update your toolkit.

If you installed the toolkit using the MATLAB installer add-on instead, run this command in MATLAB.

```matlab
setupAgenticToolkit("update")
```

This step updates the skills, configurations, and MCP server binary for your installed toolkits.

---
## Security Considerations
When using the MATLAB Agentic Toolkit and MATLAB MCP Server, you should thoroughly review and validate all tool calls before you run them. Always keep a human in the loop for important actions and only proceed once you are confident the call will do exactly what you expect. For more information, see [User Interaction Model (MCP)](https://modelcontextprotocol.io/specification/latest/server/tools#user-interaction-model) and [Security Considerations (MCP)](https://modelcontextprotocol.io/specification/latest/server/tools#security-considerations).

---
## Data Collection

The MATLAB MCP Server collects anonymized usage data by default. For full details, see [Data Collection](https://github.com/matlab/matlab-mcp-server#data-collection) in the MCP server documentation. To opt out, see [Disable Data Collection](Configuration_and_Troubleshooting.md#disable-data-collection).

---
## Licensing and Usage
The license is available in the [LICENSE.md](LICENSE.md) file in this GitHub repository.

MCP servers are only permitted to be used with MATLAB in accordance with the MathWorks Software License Agreement, and must not be shared by multiple users. Contact MathWorks if you need to support shared or centralized server use.

---
## Support and Contributions
MathWorks encourages you to use this repository and provide feedback. Pull requests are not enabled on this repository. To request technical support or submit an enhancement request, [create a GitHub issue](https://github.com/matlab/matlab-agentic-toolkit/issues) or [contact technical support](https://www.mathworks.com/support/contact_us.html). 


----

Copyright 2026 The MathWorks, Inc.

----

