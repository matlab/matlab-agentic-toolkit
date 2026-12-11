<!--
Source English Markdown:
- File: ./README.md
- Branch: main
- Commit: 4c441ae109a43f20180c1ada499245afc9161474
-->

# MATLAB Agentic Toolkit

<p align="center">
  <a href="../README.md">English</a> •
  Español •
  <a href="README.ja.md">日本語</a> •
  <a href="README.ko.md">한국어</a> •
  <a href="README.zh-cn.md">简体中文</a>
</p>

[![Latest Release](https://img.shields.io/github/v/release/matlab/matlab-agentic-toolkit?cacheSeconds=1800)](https://github.com/matlab/matlab-agentic-toolkit/releases/latest)
[![Release Date](https://img.shields.io/github/release-date/matlab/matlab-agentic-toolkit?cacheSeconds=1800)](https://github.com/matlab/matlab-agentic-toolkit/releases/latest)

MATLAB&reg; Agentic Toolkit permite usar agentes de IA con MATLAB proporcionando al agente de IA el conocimiento y el contexto necesarios para trabajar eficientemente con MATLAB y sus toolboxes. Use este toolkit para proporcionar funcionalidades probadas de MATLAB a su agente. Este toolkit puede evitar que su agente de IA alucine funciones de toolboxes, pase por alto funcionalidades nuevas y pierda tiempo con pasos adicionales que los usuarios experimentados de MATLAB omitirían.

Use este toolkit para:

- Conectar su agente de IA a MATLAB. Este toolkit lo hace instalando automáticamente el [MATLAB MCP Server](https://github.com/matlab/matlab-mcp-server). Luego puede usar su agente para escribir código idiomático, generar y ejecutar pruebas, diagnosticar errores, compilar aplicaciones y más.

- Proporcionar conocimientos seleccionados, llamados skills, a su agente. Estas skills equipan a su agente con conocimiento de flujos de trabajo, convenciones y buenas prácticas de MATLAB, a la vez que minimizan el consumo de tokens.

> [!Note]
> Para usar agentes de IA de forma eficiente con Simulink&reg;, instale [Simulink Agentic Toolkit](https://github.com/matlab/simulink-agentic-toolkit). Al instalar cualquiera de los dos toolkits, puede elegir instalar ambos.

## Requisitos

* MATLAB R2021a o posterior
* Agente de IA que admita servidores MCP y skills. Los agentes compatibles se configuran automáticamente. De lo contrario, consulte la documentación de su agente para configurar manualmente el servidor MCP e instalar skills. Los agentes compatibles incluyen:
    - Claude&reg; Code
    - GitHub&reg; Copilot
    - OpenAI&reg; Codex&reg;
    - Gemini&trade; CLI
    - Amp

---
## Introduccion a MATLAB Agentic Toolkit

Estos pasos muestran cómo usar MATLAB Agentic Toolkit para instalar MATLAB MCP Server y agregar skills a su agente. Puede configurar MATLAB Agentic Toolkit desde la línea de comandos o desde MATLAB.

### Instalar MATLAB Agentic Toolkit desde la línea de comandos

Para Claude Code, GitHub Copilot CLI, GitHub Copilot en Visual Studio&reg; Code u OpenAI Codex, utilice Agentic Toolkit Installer para instalar MATLAB Agentic Toolkit, Simulink Agentic Toolkit y MATLAB MCP Server a la vez desde una línea de comandos del sistema operativo. Este instalador se recomienda para los usuarios de estos agentes de IA y es necesario para Simulink Agentic Toolkit. Reemplaza cualquier instalación existente de los toolkits y de MATLAB MCP Server. Si usa Simulink Agentic Toolkit con un agente que el instalador no admite, consulte [Manual Coding Agent Setup](https://github.com/matlab/simulink-agentic-toolkit/blob/main/Manual-Coding-Agent-Setup.md).

Para obtener más detalles, incluida la documentación para personalizar su configuración o instalar los toolkits sin conexión, consulte [Agentic Toolkit Installer](https://github.com/matlab/agentic-toolkit-installer).

### Instalar MATLAB Agentic Toolkit desde MATLAB

También puede utilizar el complemento del instalador de MATLAB para instalar MATLAB Agentic Toolkit y MATLAB MCP Server directamente desde MATLAB. El complemento no instala Simulink Agentic Toolkit.

Utilice el complemento del instalador de MATLAB si usa:
- Gemini CLI o Amp.
- Un agente de IA no compatible que busque skills en `~/.agents/skills/`. Seleccione Codex en el complemento para instalar skills en la carpeta `~.agents/skills/` y, a continuación, siga las instrucciones del repositorio de GitHub de [MATLAB MCP Server](https://github.com/matlab/matlab-mcp-core-server) para configurar manualmente MATLAB MCP Server.

> Nota: Para obtener instrucciones sobre la instalación desde archivos locales, la instalación en un entorno sin conexión, las opciones de configuración de este toolkit, notas específicas de la plataforma, pasos de verificación, resolución de problemas y la configuración manual sin el instalador, consulte [Configuración y solución de problemas](Configuration_and_Troubleshooting.es.md). Si ya tiene instalado el servidor MCP y solo necesita agregar skills, consulte [Agregar solo skills](Configuration_and_Troubleshooting.es.md#agregar-solo-skills).

Para instalar el toolkit desde MATLAB, siga estos pasos.

1. Para descargar el complemento del instalador, haga clic en [agenticToolkitInstaller.mltbx](https://github.com/matlab/simulink-agentic-toolkit/releases/download/SATK-2026.11.b/agenticToolkitInstaller.mltbx).
2. Abra el archivo descargado con MATLAB para instalar el complemento del instalador.
3. En MATLAB, ejecute este comando.

```matlab
setupAgenticToolkit("install")
```

4. Instale solo los grupos de skills relevantes para su trabajo. Esto ayuda a que su agente active de manera confiable las skills correctas. Para agregar más grupos de skills posteriormente, vuelva a ejecutar el instalador.
5. De forma predeterminada, su agente crea una nueva sesión de MATLAB cuando lo invoca. Para conectar su agente a la sesión de MATLAB existente, ejecute este comando en la ventana de comandos de MATLAB.

```
shareMATLABSession()
```

Si está ejecutando varias sesiones de MATLAB, el agente se conecta a la sesión de MATLAB donde ejecutó este comando más recientemente.

Como alternativa, también puede agregar este comando a su [Startup Script](https://www.mathworks.com/help/matlab/ref/startup.html) de MATLAB.

### Verificar
Pregunte a su agente:

```
¿Qué versión de MATLAB se está ejecutando? Quiero ver una lista de las toolboxes instaladas.
```

### Ejecutar y probar código de MATLAB usando herramientas MCP
Después de instalar MATLAB Agentic Toolkit, su agente puede usar estas herramientas.

| Tareas que puede pedir a su agente | Herramienta usada por el agente |
|------|------------------------|
| Ejecutar código de MATLAB y devolver la salida de la ventana de comandos | `evaluate_matlab_code` |
| Ejecutar un programa de MATLAB | `run_matlab_file` |
| Ejecutar pruebas mediante `runtests` con resultados estructurados | `run_matlab_test_file`|
| Análisis de código estático usando Code Analyzer | `check_matlab_code` |
| Ver una lista de la versión de MATLAB y las toolboxes instaladas | `detect_matlab_toolboxes` |
| Leer los documentos del Editor del escritorio de MATLAB, las ediciones no guardadas, la selección, los paneles y el diseño (R2025a+) | `read_matlab_desktop` |
| Abrir, editar, guardar y cerrar documentos del Editor, y organizar los paneles y el diseño del escritorio de MATLAB (R2025a+) | `control_matlab_desktop` |

El servidor también proporciona dos recursos MCP: `matlab_coding_guidelines` (estándares de codificación) y `plain_text_live_code_guidelines` (reglas de formato de Live Script). Estos recursos proporcionan información de referencia que los agentes pueden consultar según sea necesario.

### Ejecutar flujos de trabajo de MATLAB usando skills del agente
Después de instalar MATLAB Agentic Toolkit, su agente puede usar skills seleccionadas por MathWorks&reg;. Para obtener mejores resultados, instale solo los grupos de skills relevantes para su trabajo — los agentes activan skills de manera más confiable cuando hay menos cargadas. También puede activar manualmente una skill específica por nombre (por ejemplo, `/matlab-write-tests` en Claude Code) para garantizar que se cargue. Para leer detalles sobre todas las skills, consulte el [catálogo de skills](skills-catalog/README.es.md). Los grupos de skills incluyen:

<!-- BEGIN SKILLS -->
#### Skills de MATLAB

| Grupo de skills | Descripción |
|-------------|-------------|
| [**MATLAB Core**](skills-catalog/README.es.md#matlab-core-matlab-core) | Administrar instalaciones, consultar documentación, y revisar y depurar código mediante MATLAB MCP Server |
| [**MATLAB App Building**](skills-catalog/README.es.md#matlab-app-building-matlab-app-building) | Compilar aplicaciones de MATLAB programáticamente usando componentes de interfaz de usuario, diseños, callbacks e integración web |
| [**MATLAB Data Import and Analysis**](skills-catalog/README.es.md#matlab-data-import-and-analysis-matlab-data-import-and-analysis) | Importar, exportar y analizar datos en MATLAB usando tablas, horarios, filtrado, agregación y operaciones de series temporales |
| [**MATLAB External Language Interfaces**](skills-catalog/README.es.md#matlab-external-language-interfaces-matlab-external-language-interfaces) | Invocar bibliotecas de Python&reg; desde MATLAB, configurar Java&reg; Runtime Environment (JRE&trade;) y actualizar archivos MEX a la API interleaved complex |
| [**MATLAB Programming**](skills-catalog/README.es.md#matlab-programming-matlab-programming) | Escribir funciones de MATLAB robustas con entradas validadas |
| [**MATLAB Software Development**](skills-catalog/README.es.md#matlab-software-development-matlab-software-development) | Escribir y ejecutar pruebas, modernizar código heredado, optimizar rendimiento y memoria, documentar y crear toolboxes, crear proyectos, administrar paquetes y desarrollar planes de compilación |

#### Skills de toolboxes

| Grupo de skills | Productos compatibles |
|-------------|--------------------|
| [**Aerospace**](skills-catalog/README.es.md#aerospace-aerospace) | Aerospace Toolbox&trade; |
| [**AI and Statistics**](skills-catalog/README.es.md#ai-and-statistics-ai-and-statistics) | Curve Fitting Toolbox&trade;, Deep Learning Toolbox&trade;, Embedded Coder&trade;, Fixed-Point Designer&trade;, MATLAB Coder&trade;, Statistics and Machine Learning Toolbox&trade;, Deep Learning Toolbox Converter for ONNX Model Format&trade;, Deep Learning Toolbox Converter for PyTorch Models&trade; y Deep Learning Toolbox Converter for TensorFlow Models&trade; |
| [**Automotive**](skills-catalog/README.es.md#automotive-automotive) | Automated Driving Toolbox&trade;, Computer Vision Toolbox&trade;, RoadRunner, RoadRunner Scenario, RoadRunner Scene Builder, Sensor Fusion and Tracking Toolbox&trade;, Vehicle Dynamics Blockset&trade;, Extended Tire Features for Vehicle Dynamics Blockset&trade;, Automated Driving Toolbox Interface for Eclipse SUMO Traffic Simulator&trade; y Scenario Builder for Automated Driving Toolbox&trade; |
| [**Cloud Solutions**](skills-catalog/README.es.md#cloud-solutions-cloud-solutions) | MATLAB Drive&trade; |
| [**Code Generation**](skills-catalog/README.es.md#code-generation-code-generation) | Embedded Coder, Fixed-Point Designer, GPU Coder&trade;, MATLAB Coder, MATLAB Test&trade; y MATLAB Coder Support Package for PyTorch and LiteRT Models&trade; |
| [**Computational Biology**](skills-catalog/README.es.md#computational-biology-computational-biology) | Bioinformatics Toolbox&trade; y SimBiology&trade; |
| [**Computational Finance**](skills-catalog/README.es.md#computational-finance-computational-finance) | Datafeed Toolbox&trade;, Econometrics Toolbox&trade;, Financial Instruments Toolbox&trade;, Financial Toolbox&trade; y Spreadsheet Link&trade; |
| [**Control Systems**](skills-catalog/README.es.md#control-systems-control-systems) | Control System Toolbox&trade;, Predictive Maintenance Toolbox&trade;, Signal Processing Toolbox&trade;, Statistics and Machine Learning Toolbox y System Identification Toolbox&trade; |
| [**Image Processing and Computer Vision**](skills-catalog/README.es.md#image-processing-and-computer-vision-image-processing-and-computer-vision) | Computer Vision Toolbox, Deep Learning Toolbox, Image Processing Toolbox&trade;, Lidar Toolbox&trade;, Medical Imaging Toolbox&trade;, Optical Design and Simulation Library for Image Processing Toolbox&trade; y Visual Inspection Toolbox&trade; |
| [**Math and Optimization**](skills-catalog/README.es.md#math-and-optimization-math-and-optimization) | Optimization Toolbox&trade;, Partial Differential Equation Toolbox&trade; y Symbolic Math Toolbox&trade; |
| [**Parallel Computing**](skills-catalog/README.es.md#parallel-computing-parallel-computing) | Parallel Computing Toolbox&trade; y MATLAB Parallel Server&trade; |
| [**Radar**](skills-catalog/README.es.md#radar-radar) | Mapping Toolbox&trade;, Phased Array System Toolbox&trade;, Radar Toolbox&trade;, Sensor Fusion and Tracking Toolbox, Signal Processing Toolbox y 3D Scenarios |
| [**Reporting and Database Access**](skills-catalog/README.es.md#reporting-and-database-access-reporting-and-database-access) | Database Toolbox&trade;, MATLAB Report Generator&trade; y Simulink Report Generator&trade; |
| [**RF and Mixed Signal**](skills-catalog/README.es.md#rf-and-mixed-signal-rf-and-mixed-signal) | Antenna Toolbox&trade;, Mixed-Signal Blockset&trade;, RF Blockset&trade;, RF PCB Toolbox&trade;, RF Toolbox&trade;, SerDes Toolbox&trade;, Signal Integrity Toolbox, Signal Processing Toolbox y Statistics and Machine Learning Toolbox |
| [**Robotics and Autonomous Systems**](skills-catalog/README.es.md#robotics-and-autonomous-systems-robotics-and-autonomous-systems) | Navigation Toolbox&trade;, UAV Toolbox&trade; y Robotics System Toolbox&trade; |
| [**Signal Processing**](skills-catalog/README.es.md#signal-processing-signal-processing) | Audio Toolbox&trade;, DSP HDL Toolbox&trade;, DSP System Toolbox&trade;, Fixed-Point Designer, HDL Coder&trade;, Signal Processing Toolbox y Wavelet Toolbox&trade; |
| [**Test and Measurement**](skills-catalog/README.es.md#test-and-measurement-test-and-measurement) | Data Acquisition Toolbox&trade;, Image Acquisition Toolbox&trade;, Image Processing Toolbox, Industrial Communication Toolbox&trade;, Vehicle Network Toolbox&trade; y MATLAB Support Package for Arduino Hardware&trade; |
| [**Wireless Communications**](skills-catalog/README.es.md#wireless-communications-wireless-communications) | 5G Toolbox&trade;, Bluetooth&reg; Toolbox&trade;, Communications Toolbox&trade;, Satellite Communications Toolbox&trade;, Wireless Network Toolbox&trade;, Wireless Testbench&trade;, WLAN Toolbox&trade;, 6G Exploration Library for 5G Toolbox&trade; y Wireless Testbench Support Package for NI USRP Radios&trade; |
<!-- END SKILLS -->
---
## Actualizar MATLAB Agentic Toolkit

Para actualizar el toolkit, descargue el complemento del instalador haciendo clic en [agenticToolkitInstaller.mltbx](https://github.com/matlab/simulink-agentic-toolkit/releases/download/SATK-2026.11.b/agenticToolkitInstaller.mltbx). Abra el archivo descargado con MATLAB y ejecute este comando en MATLAB.

```matlab
setupAgenticToolkit("update")
```

Esto actualiza las skills, configuraciones y el binario del servidor MCP para MATLAB y Simulink Agentic Toolkits.

---
## Consideraciones de seguridad
Cuando use MATLAB Agentic Toolkit y MATLAB MCP Server, debe revisar y validar exhaustivamente todas las llamadas a herramientas antes de ejecutarlas. Mantenga siempre un humano en el ciclo para las acciones importantes y proceda solo cuando tenga seguridad de que la llamada hará exactamente lo que espera. Para obtener más información, consulte [User Interaction Model (MCP)](https://modelcontextprotocol.io/specification/latest/server/tools#user-interaction-model) y [Security Considerations (MCP)](https://modelcontextprotocol.io/specification/latest/server/tools#security-considerations).

---
## Recopilación de datos

MATLAB MCP Server recopila datos de uso anonimizados de forma predeterminada. Para obtener más detalles, consulte [Data Collection](https://github.com/matlab/matlab-mcp-server/blob/main/l10n/README.es.md#recopilación-de-datos) en la documentación del servidor MCP. Para desactivar la recopilación, consulte [Deshabilitar la recopilación de datos](Configuration_and_Troubleshooting.es.md#deshabilitar-la-recopilación-de-datos).

---
## Licencia y uso
La licencia está disponible en el archivo [LICENSE.md](../LICENSE.md) de este repositorio de GitHub.

Los servidores MCP solo están permitidos para su uso con MATLAB de acuerdo con el MathWorks Software License Agreement, y no deben ser compartidos por múltiples usuarios. Contacte con MathWorks si necesita admitir el uso de servidores compartidos o centralizados.

---
## Soporte y contribuciones
MathWorks le anima a usar este repositorio y proporcionar comentarios. Las solicitudes de cambios (pull requests) no están habilitadas en este repositorio. Para solicitar soporte técnico o enviar una solicitud de mejora, [cree un issue en GitHub](https://github.com/matlab/matlab-agentic-toolkit/issues) o [contacte con el soporte técnico](https://www.mathworks.com/support/contact_us.html).

----

Copyright 2026 The MathWorks, Inc.

----
