# Read a Code Generation Report

In R2026a and later, MATLAB Coder ships a report agent interface that reads a code generation report (`report.mldatx`) from MATLAB. Use it when you need information from a build instead of guessing from the command-line output:

- Why code generation failed: every error and warning, with the function, line, and column
- What the generated code contains: generated files and their text
- What types and sizes code generation inferred for each variable and expression
- Which MATLAB lines map to which generated code
- Code insights, such as optimization opportunities and potential differences from MATLAB, each with its line
- The configuration used for the build

## Load and query it

```matlab
agentInterface = coder.agenttools.loadCodeGenerationReport(outputFolder);  % the -d folder, or the report.mldatx file
```

1. The first time in a conversation, read `agentInterface.Instructions`. It explains how to discover and call the interface's endpoints. It is the shipping document `fullfile(matlabroot, 'toolbox', 'coder', 'coderapp', 'report_agent_tools', 'md', 'boilerplate.md')`.
2. Read `agentInterface.Overview` for this report's summary and its available endpoints.
3. Before you call an endpoint, read its definition with `describeEndpoints`, then call it with `invokeEndpoint`.

Use the report to get errors, types, and insights from the `codegen` run. Do not run `codegen` a second time, with or without `-reportinfo`, to get information that is already accessible from the report.

Potential differences are places where the generated code *can* behave differently from MATLAB; most of them never happen for real inputs. Use them when MATLAB and the generated code give different results, or when the generated code errors where MATLAB does not: read the potential differences on the lines involved to find where to start looking. Do not review or report every potential difference. Insights are also in the report of a successful build (generate with `cfg.GenerateReport = true`).

The endpoints can change between releases. Learn them from the interface each time; do not rely on names from memory. The interface is read-only.

----

Copyright 2026 The MathWorks, Inc.

----
