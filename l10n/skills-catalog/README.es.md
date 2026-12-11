<!--
Source English Markdown:
- File: ./skills-catalog/README.md
- Branch: main
- Commit: ae37c2da4f3d5b3bb87f2ed3c61dbede9f835cbf
-->

# Catálogo de Skills

<p align="center">
  <a href="../../skills-catalog/README.md">English</a> •
  Español •
  <a href="README.ja.md">日本語</a> •
  <a href="README.ko.md">한국어</a> •
  <a href="README.zh-cn.md">简体中文</a>
</p>

El catálogo de skills organiza las skills del agente en grupos. Cada grupo contiene una o más carpetas de skills, cada una con un archivo `SKILL.md` y un archivo `manifest.yaml`. El archivo `manifest.yaml` contiene metadatos sobre el skill.

## Skills

<!-- BEGIN SKILLS -->
### MATLAB Core ([`matlab-core`](../../skills-catalog/matlab-core/))

Administrar instalaciones, consultar documentación, y revisar y depurar código mediante MATLAB&reg; MCP Server

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-create-live-script` | Crear MATLAB Live Scripts en texto plano con texto enriquecido, ecuaciones LaTeX y figuras en línea. |
| `matlab-debug-code` | Diagnosticar errores de MATLAB y comportamientos inesperados. |
| `matlab-install-products` | Instalar productos de MathWorks&reg; desde la línea de comandos usando MATLAB Package Manager (mpm). |
| `matlab-list-products` | Mostrar todos los productos y paquetes de soporte de MATLAB instalados para una carpeta de instalación de MATLAB dada. |
| `matlab-read-documentation` | Obtener y navegar la documentación de MathWorks específica para su versión de MATLAB para determinar la sintaxis correcta de funciones, flujos de trabajo completos y buenas prácticas para trabajar con MATLAB y Simulink&reg;. |
| `matlab-review-code` | Revisar código de MATLAB en términos de calidad, rendimiento, mantenibilidad y cumplimiento de los estándares de codificación de MathWorks. |

### MATLAB App Building ([`matlab-app-building`](../../skills-catalog/matlab-app-building/))

Compilar aplicaciones de MATLAB programáticamente usando componentes de interfaz de usuario, diseños, callbacks e integración web

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-apply-theme` | Aplicar paletas de colores, temas de marca, modo oscuro y estilos condicionales a gráficas de MATLAB y aplicaciones uifigure. |
| `matlab-build-app` | Compilar aplicaciones de MATLAB con selección guiada de arquitectura (UIFigure o UIHTML), arquetipos de diseño y planes de implementación estructurados. Para aplicaciones UIFigure, opcionalmente serializar a formato App Designer (.mlapp o texto plano). |
| `matlab-build-chart` | Crear y personalizar gráficas de MATLAB con manejo correcto de ejes, diseño moderno, anotaciones, interactividad y patrones de animación. |

### MATLAB Data Import and Analysis ([`matlab-data-import-and-analysis`](../../skills-catalog/matlab-data-import-and-analysis/))

Importar, exportar y analizar datos en MATLAB usando tablas, horarios, filtrado, agregación y operaciones de series temporales

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-analyze-data` | Analizar datos en MATLAB usando tablas, horarios, arreglos numéricos y datos reticulados — filtrado, agregación, suavizado, limpieza y operaciones de series temporales. |
| `matlab-choose-big-data-solution` | Elegir la herramienta de MATLAB adecuada para procesar datos tabulares grandes que podrían no caber en memoria. |
| `matlab-import-export-data` | Importar y exportar datos tabulares, estructurados y binarios con fidelidad entre herramientas. |
| `matlab-secure-credentials` | Almacenar, recuperar y pasar credenciales de forma segura en MATLAB usando el vault integrado de MATLAB. |

### MATLAB External Language Interfaces ([`matlab-external-language-interfaces`](../../skills-catalog/matlab-external-language-interfaces/))

Invocar bibliotecas de Python&reg; desde MATLAB, configurar Java&reg; Runtime Environment (JRE&trade;) y actualizar archivos MEX a la API interleaved complex

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-call-python` | Invocar bibliotecas de Python desde MATLAB usando la interfaz py. |
| `matlab-configure-java` | Configurar Java Runtime Environment (JRE), incluida la instalación de OpenJDK, la elección de un JDK y la interpretación del estado de carga. |
| `matlab-upgrade-mex-ic` | Convertir archivos MEX de C, C++ y Fortran de la API separate complex a la API interleaved complex con guards MX_HAS_INTERLEAVED_COMPLEX para compilaciones SC/IC y verificación de rendimiento. |

### MATLAB Programming ([`matlab-programming`](../../skills-catalog/matlab-programming/))

Escribir funciones de MATLAB robustas con entradas validadas

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-validate-function-arguments` | Validar entradas de funciones de MATLAB usando el bloque arguments. |

### MATLAB Software Development ([`matlab-software-development`](../../skills-catalog/matlab-software-development/))

Escribir y ejecutar pruebas, modernizar código heredado, optimizar rendimiento y memoria, documentar y crear toolboxes, crear proyectos, administrar paquetes y desarrollar planes de compilación

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-configure-toml-project` | Crear y editar archivos de proyecto matlab.toml — carpetas, dependencias, etiquetas, perfiles de exportación, scripts de ciclo de vida y metadatos de paquetes de MATLAB. |
| `matlab-instrument-opentelemetry-tracing` | Agregar spans de trazado OpenTelemetry a funciones de MATLAB con propagación de contexto y ciclo de vida correctos. |
| `matlab-modernize-code` | Modernizar funciones y patrones eliminados o desaconsejados de MATLAB. |
| `matlab-optimize-memory` | Encontrar y corregir cuellos de botella de memoria en código de MATLAB usando un flujo de trabajo estructurado de medición-perfilado-optimización-verificación. |
| `matlab-optimize-performance` | Optimizar el rendimiento del código de MATLAB usando un flujo de trabajo guiado por perfilado, incluido el perfilado basado en muestreo de baja sobrecarga para analizar puntos críticos por línea. |
| `matlab-package-toolbox` | Empaquetar código de MATLAB como una toolbox instalable .mltbx. |
| `matlab-run-tests` | Ejecutar suites de pruebas de MATLAB, recopilar cobertura de código y configurar pipelines CI/CD. |
| `matlab-use-package-manager` | Administrar e inspeccionar paquetes de MATLAB con MATLAB Package Manager integrado en el producto. |
| `matlab-write-help` | Generar o mejorar texto de ayuda de MATLAB siguiendo los estándares de documentación de MathWorks. |
| `matlab-write-performance-tests` | Escribir pruebas de rendimiento de MATLAB usando el framework matlab.perftest.TestCase. |
| `matlab-write-tests` | Generar y estructurar pruebas unitarias de MATLAB usando frameworks de pruebas basados en clases. |

### Aerospace ([`aerospace`](../../skills-catalog/aerospace/))

Soporte para Aerospace Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-compute-aerospace-environment` | Calcular propiedades del entorno aeroespacial (atmósfera, gravedad, viento, campo magnético, geoide, clima espacial, efemérides, orientación terrestre) usando funciones de Aerospace Toolbox. |
| `matlab-convert-aerospace-coordinates` | Convertir marcos de coordenadas aeroespaciales, rotaciones, tiempo y unidades. |

### AI and Statistics ([`ai-and-statistics`](../../skills-catalog/ai-and-statistics/))

Soporte para Curve Fitting Toolbox&trade;, Deep Learning Toolbox&trade;, Embedded Coder&trade;, Fixed-Point Designer&trade;, MATLAB Coder&trade;, Statistics and Machine Learning Toolbox&trade;, Deep Learning Toolbox Converter for ONNX Model Format&trade;, Deep Learning Toolbox Converter for PyTorch Models&trade; y Deep Learning Toolbox Converter for TensorFlow Models&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-analyze-reliability` | Ajustar distribuciones de vida y modelos de vida acelerada para análisis de fiabilidad. |
| `matlab-classify-tabular-data` | Comparar clasificadores con datos tabulares e identificar el nivel superior estadísticamente equivalente. |
| `matlab-deploy-embedded-ai` | Desplegar modelos de IA en hardware integrado usando MATLAB y Simulink. |
| `matlab-engineer-tabular-features` | Diseñar y seleccionar las mejores características para clasificación o regresión tabular de respuesta única en MATLAB. |
| `matlab-fit-curve` | Ajustar curvas y superficies interactivamente usando la aplicación Curve Fitter. |
| `matlab-import-external-ai-model` | Importar modelos de deep learning de PyTorch, ONNX y Keras a MATLAB y verificar la corrección numérica. |
| `matlab-interpret-machine-learning-model` | Interpretar y explicar un modelo de machine learning tabular entrenado (clasificación o regresión) en MATLAB. |
| `matlab-train-network` | Entrenar, evaluar y exportar redes neuronales a Simulink usando las API recomendadas. Migrar código heredado de entrenamiento de redes neuronales a reemplazos modernos. |
| `matlab-use-experiment-manager` | Crear, modificar, eliminar y duplicar experimentos en Experiment Manager con sincronización de UI en vivo. |
| `matlab-use-machine-learning-apps` | Entrenar, comparar y exportar modelos de machine learning usando las aplicaciones Classification Learner y Regression Learner. |

### Automotive ([`automotive`](../../skills-catalog/automotive/))

Soporte para Automated Driving Toolbox&trade;, Computer Vision Toolbox&trade;, RoadRunner, RoadRunner Scenario, RoadRunner Scene Builder, Sensor Fusion and Tracking Toolbox&trade;, Vehicle Dynamics Blockset&trade;, Extended Tire Features for Vehicle Dynamics Blockset&trade;, Automated Driving Toolbox Interface for Eclipse SUMO Traffic Simulator&trade; y Scenario Builder for Automated Driving Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-cosimulate-sumo-simulink` | Compilar modelos de Simulink que co-simulan con el simulador de tráfico Eclipse&trade; SUMO. |
| `matlab-fit-tire-model` | Ajustar un modelo de neumático a datos medidos de fuerza y momento y exportarlo a un archivo .tir. |
| `matlab-import-driving-data` | Importar datos de sensores de conducción grabados (GPS, cámara, lidar, tracks de actores) en objetos scenariobuilder.* y sincronizar, recortar, desplazar y normalizar marcas de tiempo antes de la construcción del escenario. |
| `matlab-use-ncap-protocol` | Generar escenarios de prueba Euro NCAP y variantes, traducir entre simuladores y calcular puntuaciones. |
| `matlab-use-scenario-builder` | Compilar escenas de conducción, escenarios, superficies de carretera y activos 3D a partir de datos de sensores grabados y exportar a RoadRunner, drivingScenario, OpenSCENARIO&reg;, OpenDRIVE&reg;, OpenCRG&reg; o Unreal Engine&reg;. |
| `roadrunner-author-scenario` | Crear escenarios de conducción de RoadRunner programáticamente desde MATLAB, a partir de una descripción o de un archivo OpenSCENARIO 1.x. |
| `roadrunner-build-rrhd-map` | Crear mapas en formato RoadRunner HD Map, convertir mapas Lanelet2 e importarlos en RoadRunner. |
| `roadrunner-manage-project` | Conectarse a RoadRunner desde MATLAB y administrar el ciclo de vida de proyectos, escenas y escenarios. |
| `roadrunner-simulate-scenario` | Simular escenarios de RoadRunner programáticamente mediante co-simulación con MATLAB y Simulink. |

### Cloud Solutions ([`cloud-solutions`](../../skills-catalog/cloud-solutions/))

Soporte para MATLAB Drive&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-share-content` | Compartir contenido de MATLAB cargándolo a GitHub&reg;, MATLAB Drive o File Exchange y generando URLs "Open in MATLAB Online&trade;". |

### Code Generation ([`code-generation`](../../skills-catalog/code-generation/))

Soporte para Embedded Coder, Fixed-Point Designer, GPU Coder&trade;, MATLAB Coder, MATLAB Test&trade; y MATLAB Coder Support Package for PyTorch and LiteRT Models&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-deploy-ai-model` | Generar código C/C++ o CUDA a partir de modelos PyTorch ExportedProgram (.pt2) o LiteRT (.tflite) usando loadPyTorchExportedProgram, loadLiteRTModel y codegen. Incluye flujos de trabajo de integración con Simulink. |
| `matlab-deploy-embedded-code` | Desplegar código generado por MATLAB en hardware integrado con verificación PIL. |
| `matlab-generate-code` | Generar, verificar y acelerar código C/C++ o CUDA a partir de MATLAB usando MATLAB Coder, Embedded Coder o GPU Coder. |
| `matlab-optimize-gpu-codegen` | Optimizar funciones de MATLAB para GPU Coder para generar código CUDA más rápido. |
| `matlab-review-fi-object-code` | Revisar código de MATLAB de punto fijo (fi) en términos de rendimiento, eficiencia de generación de código y corrección. |

### Computational Biology ([`computational-biology`](../../skills-catalog/computational-biology/))

Soporte para Bioinformatics Toolbox&trade; y SimBiology&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-analyze-bioinformatics-data` | Analizar datos bioinformáticos con Bioinformatics Toolbox. |
| `matlab-build-biopipeline` | Compilar, ejecutar y depurar pipelines de procesamiento de datos y la aplicación Biopipeline Designer. |
| `simbiology-build-model` | Compilar modelos de SimBiology desde cero, modificar modelos existentes y generar diseños de diagramas. |
| `simbiology-fit-model` | Ajustar parámetros de modelos de SimBiology a datos. |
| `simbiology-simulate-model` | Ejecutar simulaciones, explorar parámetros, explorar escenarios de dosificación y realizar análisis de sensibilidad en modelos de SimBiology. |

### Computational Finance ([`computational-finance`](../../skills-catalog/computational-finance/))

Soporte para Datafeed Toolbox&trade;, Econometrics Toolbox&trade;, Financial Instruments Toolbox&trade;, Financial Toolbox&trade; y Spreadsheet Link&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-access-datafeed` | Acceder a datos financieros, económicos, climáticos y gubernamentales de Bloomberg&reg;, FRED&reg;, Haver Analytics&reg;, LSEG&reg; Datastream&trade;, la Administración Nacional Oceánica y Atmosférica y agencias de EE. UU. |
| `matlab-optimize-portfolio` | Optimizar carteras con el objeto Portfolio o con el enfoque basado en problemas para restricciones personalizadas. |
| `matlab-price-instrument` | Valorar instrumentos financieros usando Monte Carlo, FFT o árboles de tasa de interés. |
| `matlab-specify-ssm` | Convertir ecuaciones de espacio de estados de una imagen o un texto en un objeto ssm de Econometrics Toolbox. |
| `matlab-use-spreadsheet-link` | Escribir macros VBA y funciones de hoja de cálculo para intercambiar datos con Excel usando Spreadsheet Link. |

### Control Systems ([`control-systems`](../../skills-catalog/control-systems/))

Soporte para Control System Toolbox&trade;, Predictive Maintenance Toolbox&trade;, Signal Processing Toolbox&trade;, Statistics and Machine Learning Toolbox y System Identification Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-extract-battery-features` | Extraer características de baterías a partir de datos de ciclado, pulsos, EIS y mediciones en campo. |
| `matlab-extract-rotating-machinery-features` | Extraer características de datos de vibración de maquinaria rotativa para monitoreo de condición y detección de fallas. |
| `matlab-identify-linear-system` | Identificar modelos dinámicos lineales a partir de datos de medición usando System Identification Toolbox. |

### Image Processing and Computer Vision ([`image-processing-and-computer-vision`](../../skills-catalog/image-processing-and-computer-vision/))

Soporte para Computer Vision Toolbox, Deep Learning Toolbox, Image Processing Toolbox&trade;, Lidar Toolbox&trade;, Medical Imaging Toolbox&trade;, Optical Design and Simulation Library for Image Processing Toolbox&trade; y Visual Inspection Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-analyze-spectral-images` | Leer, procesar, analizar, etiquetar y clasificar imágenes hiperespectrales y multiespectrales. |
| `matlab-display-image` | Mostrar imágenes y anotaciones para procesamiento de imágenes, visión artificial e inspección visual. |
| `matlab-display-volume` | Mostrar volúmenes de imágenes 3D, volúmenes de imágenes médicas, mallas de superficie y anotaciones para procesamiento de imágenes 3D. |
| `matlab-integrate-pytorch-vision` | Crear interfaces de MATLAB para modelos de procesamiento de imágenes y visión artificial de Python a partir de repositorios de GitHub o paquetes pip usando MPyReq. |
| `matlab-model-optics` | Compilar, importar, analizar, optimizar y toleranciar sistemas ópticos y recubrimientos usando la Optical Design and Simulation Library. |
| `matlab-process-images` | Procesar, analizar y transformar imágenes usando MATLAB Image Processing Toolbox. |
| `matlab-read-write-point-cloud-file` | Leer y escribir datos de nubes de puntos 3D en formatos PLY, PCD, LAS/LAZ, PCAP, E57 e IDC. |
| `matlab-recognize-text` | Compilar pipelines de OCR en MATLAB usando la función ocr(). |
| `matlab-register-point-clouds` | Registrar y alinear nubes de puntos 3D usando algoritmos ICP, NDT, LOAM, FGR, correlación de fase y CPD. |
| `matlab-use-visual-inspection` | Compilar sistemas de inspección de visión artificial con Visual Inspection Toolbox. |

### Math and Optimization ([`math-and-optimization`](../../skills-catalog/math-and-optimization/))

Soporte para Optimization Toolbox&trade;, Partial Differential Equation Toolbox&trade; y Symbolic Math Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-solve-optimization` | Formular, resolver y validar problemas de optimización de MATLAB usando enfoques basados en problemas y basados en solvers. |
| `matlab-solve-pde` | Compilar y resolver modelos de elementos finitos para problemas térmicos, estructurales y electromagnéticos usando PDE Toolbox&trade;. |
| `matlab-use-symbolic-math` | Generar código de MATLAB correcto usando Symbolic Math Toolbox para soluciones analíticas, resolución de ecuaciones, cálculo, transformadas y generación de código. |

### Parallel Computing ([`parallel-computing`](../../skills-catalog/parallel-computing/))

Soporte para Parallel Computing Toolbox&trade; y MATLAB Parallel Server&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-diagnose-parfor` | Diagnosticar y corregir errores de clasificación de variables parfor en MATLAB. |
| `matlab-discover-clusters` | Descubrir clusters de computación paralela y administrar perfiles de cluster. |
| `matlab-set-up-worker-state` | Configurar el entorno de workers y el estado por worker para pools paralelos. |
| `matlab-setup-gpu` | Detectar y validar la disponibilidad de GPU para computación GPU en MATLAB. |
| `matlab-use-thread-pool` | Acelerar la computación paralela local usando pool paralelo basado en hilos. |

### Radar ([`radar`](../../skills-catalog/radar/))

Soporte para Mapping Toolbox&trade;, Phased Array System Toolbox&trade;, Radar Toolbox&trade;, Sensor Fusion and Tracking Toolbox, Signal Processing Toolbox y 3D Scenarios

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-design-radar-waveform` | Diseñar, seleccionar y analizar formas de onda de radar y sonar usando Phased Array System Toolbox. |
| `matlab-design-radar` | Diseñar, configurar y analizar sistemas de radar en la aplicación Radar Designer. |
| `matlab-design-scenario` | Diseñar, simular y analizar escenarios geográficos 3D con terreno, edificios y actores. |
| `matlab-import-tracking-data` | Importar datos de seguimiento sin procesar (CSV, XLSX, TXT o tablas MATLAB) en arreglos objectDetection y arreglos objectTrack usados por Sensor Fusion and Tracking Toolbox. |
| `matlab-simulate-radar-detections` | Simular detecciones estadísticas de radar para escenarios de radar de vigilancia y seguimiento. |
| `matlab-troubleshoot-ti-mmwave-radar-setup` | Diagnosticar fallos de configuración y conexión del radar mmWave de Texas Instruments&reg; y de DCA1000. |

### Reporting and Database Access ([`reporting-and-database-access`](../../skills-catalog/reporting-and-database-access/))

Soporte para Database Toolbox&trade;, MATLAB Report Generator&trade; y Simulink Report Generator&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-connect-databricks` | Conectar MATLAB a Databricks&reg; a través de Spark o JDBC para lectura y escritura de datos. |
| `matlab-generate-report` | Generar informes estructurados en PDF, Word y HTML a partir de datos de MATLAB y modelos de Simulink usando la API de Report Generator. |
| `matlab-use-database` | Leer, escribir, actualizar y administrar bases de datos relacionales desde MATLAB. |
| `matlab-use-duckdb` | Usar DuckDB desde MATLAB como motor de operaciones no matemáticas en archivos tabulares grandes y como base de datos integrada sin configuración. Incluye enrutamiento de pre-vuelo, límites de operaciones y un flujo de trabajo de perfil-operación-cierre. |

### RF and Mixed Signal ([`rf-and-mixed-signal`](../../skills-catalog/rf-and-mixed-signal/))

Soporte para Antenna Toolbox&trade;, Mixed-Signal Blockset&trade;, RF Blockset&trade;, RF PCB Toolbox&trade;, RF Toolbox&trade;, SerDes Toolbox&trade;, Signal Integrity Toolbox, Signal Processing Toolbox y Statistics and Machine Learning Toolbox

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-analyze-ams-waveform` | Medir ruido de fase, jitter y temporización de formas de onda de simulación AMS usando Mixed-Signal Blockset. |
| `matlab-analyze-antenna-structures` | Diseñar y analizar estructuras de antena eléctricamente grandes — reflectores, reflectarrays, antenas instaladas en plataformas y sección transversal de radar. |
| `matlab-analyze-em` | Calcular parámetros S, pérdida de inserción, campos y corrientes para validación de rendimiento de PCB de RF. |
| `matlab-analyze-pcb-pdn` | Analizar distribución de voltaje y corriente DC de PDN, caída IR y verificación de reglas de diseño en layouts de PCB. |
| `matlab-assemble-pcb-layout` | Compilar estructuras de PCB personalizadas con pcbComponent, formas, operaciones booleanas, alimentaciones y apilamientos multicapa. |
| `matlab-design-antenna` | Diseñar antenas, arrays y antenas PCB usando MATLAB Antenna Toolbox. Cubre diseño de antenas de catálogo, construcción de antenas personalizadas, diseño de antenas PCB, arrays finitos e infinitos, exploración de diseño acelerada por IA y optimización. |
| `matlab-design-pcb-coupler` | Diseñar acopladores Wilkinson, branchline, ratrace y direccionales, divisores corporativos y lentes Rotman. |
| `matlab-design-pcb-filter` | Diseñar filtros RF paso banda, paso bajo y eliminador de banda usando topologías hairpin, líneas acopladas, combline, stub y SIW. |
| `matlab-design-pcb-passive` | Diseñar inductores espirales, capacitores interdigitales, baluns, resonadores y desfasadores para circuitos RF. |
| `matlab-design-pcb-transmission-line` | Diseñar líneas de transmisión microstrip, stripline, CPW y par diferencial con control de impedancia y análisis de diafonía. |
| `matlab-export-session-script` | Exportar código de MATLAB de la conversación a un script .m limpio y ejecutable. |
| `matlab-integrate-antenna` | Integrar antenas en sistemas RF usando MATLAB Antenna Toolbox y RF Toolbox. Cubre diseño de red de adaptación de impedancia, creación de antena medida, propagación RF y planificación de sitio, y estimación de SAR. |
| `matlab-integrate-pcb-circuit` | Conectar en cascada componentes PCB, agregar elementos concentrados y exportar archivos Touchstone para circuitos RF multicomponente. |
| `matlab-manage-pcb-material` | Definir sustratos dieléctricos, conductores metálicos, apilamientos multicapa y modelos de pérdida para simulación de PCB de RF. |
| `matlab-model-ams-systems` | Modelar sintetizadores de frecuencia PLL a partir de hojas de datos de IC o especificaciones de sistema usando Mixed-Signal Blockset. Extraer parámetros, seleccionar arquitectura, ensamblar modelos de Simulink, diseñar filtros de lazo, validar ruido de fase. |
| `matlab-model-rf` | Diseñar, analizar y simular sistemas RF en MATLAB usando RF Toolbox y RF Blockset -- desde E/S de parámetros S hasta simulación completa en el dominio del tiempo con Circuit Envelope. |
| `matlab-model-serdes-systems` | Modelar, simular y optimizar sistemas Serializer/Deserializer (SerDes) — enlaces serie y paralelo — usando MATLAB SerDes Toolbox. |
| `matlab-model-via` | Modelar vías con pads, antipads y vías de retorno a tierra para transiciones de capa de PCB de alta velocidad. |
| `matlab-optimize-pcb-design` | Optimizar dimensiones de componentes de PCB de RF para ancho de banda, pérdida de retorno o área usando patternsearch y surrogateopt. |
| `matlab-read-pcb-layout` | Importar archivos Gerber, ODB++ y Allegro .brd e inspeccionar redes, capas, formas y apilamientos. |
| `matlab-write-pcb-layout` | Exportar diseños pcbComponent a archivos Gerber para fabricación de PCB. |

### Robotics and Autonomous Systems ([`robotics-and-autonomous-systems`](../../skills-catalog/robotics-and-autonomous-systems/))

Soporte para Navigation Toolbox&trade;, UAV Toolbox&trade; y Robotics System Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-compute-gnss-position` | Calcular posiciones de sistema de posicionamiento global (GPS) o sistema global de navegación por satélite (GNSS) multi-constelación a partir de datos RINEX v3 usando rinexread, gnssmeasurements, receiverposition y gnssoptions. |
| `matlab-connect-mavlink` | Establecer conexiones MAVLink entre MATLAB y controladores de vuelo PX4 o ArduPilot. |
| `matlab-create-uav-scenario` | Crear y simular escenarios UAV con terreno, edificios, plataformas equipadas con sensores y visualización 3D. |
| `matlab-fuse-inertial-sensors` | Analizar configuraciones de sensores y crear filtros de fusión inercial en MATLAB Navigation Toolbox. |
| `matlab-model-robot-kinematics` | Compilar modelos de manipuladores y validar soluciones cinemáticas en MATLAB. |
| `matlab-plan-robot-motion` | Planificar movimiento libre de colisiones de manipuladores y generar trayectorias parametrizadas en el tiempo. |

### Signal Processing ([`signal-processing`](../../skills-catalog/signal-processing/))

Soporte para Audio Toolbox&trade;, DSP HDL Toolbox&trade;, DSP System Toolbox&trade;, Fixed-Point Designer, HDL Coder&trade;, Signal Processing Toolbox y Wavelet Toolbox&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-analyze-spectrum` | Analizar espectros de señales usando estimadores no paramétricos y paramétricos. |
| `matlab-analyze-time-frequency-content` | Analizar contenido tiempo-frecuencia usando CWT, STFT, synchrosqueezing y coherencia de wavelets. |
| `matlab-configure-scope-object` | Configurar propiedades de bloques de Simulink o objetos de MATLAB relacionados con osciloscopios. |
| `matlab-design-adaptive-filter` | Diseñar e implementar filtros adaptativos usando System objects. |
| `matlab-design-digital-filter` | Diseñar y validar filtros digitales en MATLAB. |
| `matlab-design-dsphdl-ddc` | Diseñar Digital Down Converters optimizados para HDL usando System objects dsphdl. |
| `matlab-evaluate-acoustic-metrics` | Seleccionar y calcular métricas acústicas, psicoacústicas y de calidad del habla. |
| `matlab-extract-signal-features` | Extraer características temporales, frecuenciales y tiempo-frecuencia por trama de señales 1D. |
| `matlab-play-record-audio` | Reproducir y grabar audio en MATLAB usando audiostreamer. |
| `matlab-prepare-signal-data` | Acondicionar señales sin procesar (llenar vacíos, eliminar tendencia, eliminar outliers, eliminar ruido, remuestrear/alinear) y compilar pipelines de signalDatastore para entrenamiento ML -- etiquetas, divisiones estratificadas, enmarcado, lecturas paralelas y transferencia a trainnet. |
| `matlab-process-streaming-audio` | Diseñar y ejecutar cadenas de procesamiento de audio en tiempo real usando objetos de streaming de Audio Toolbox. |
| `matlab-write-audio-plugin` | Crear plugins de Audio Toolbox que compilan a VST/AU mediante validateAudioPlugin y generateAudioPlugin. |

### Test and Measurement ([`test-and-measurement`](../../skills-catalog/test-and-measurement/))

Soporte para Data Acquisition Toolbox&trade;, Image Acquisition Toolbox&trade;, Image Processing Toolbox, Industrial Communication Toolbox&trade;, Vehicle Network Toolbox&trade; y MATLAB Support Package for Arduino Hardware&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-build-industrial-hmi` | Compilar dashboards SCADA/HMI de grado industrial en MATLAB siguiendo las convenciones ISA-101. Escribe una especificación de HMI revisable, se detiene hasta obtener la aprobación del usuario y luego entrega la especificación aprobada a matlab-build-app para producir una aplicación real de App Designer (.mlapp) cuando matlab-build-app está disponible, y recurre a una aplicación programática .m en caso contrario. |
| `matlab-call-nidaqmx` | Traducir funciones C de NI-DAQmx a llamadas calldaqlib correctas en MATLAB. |
| `matlab-connect-arduino` | Descubrir, configurar y conectarse a placas Arduino&reg; desde MATLAB mediante USB. |
| `matlab-connect-bluetooth-low-energy-device` | Descubrir y conectarse a dispositivos periféricos Bluetooth Low Energy desde MATLAB. |
| `matlab-create-custom-arduino-library` | Crear bibliotecas de complementos personalizadas de Arduino para acceder a sensores y periféricos no compatibles desde MATLAB. |
| `matlab-discover-hardware` | Descubrir, inspeccionar y configurar dispositivos de hardware compatibles con MATLAB mediante funciones auxiliares. |
| `matlab-enhance-camera-image` | Diagnosticar y mejorar la calidad de imagen de cámaras conectadas mediante Image Acquisition Toolbox. |
| `matlab-find-pi-assets` | Encontrar y consultar tags de PI Data Archive y elementos de Asset Framework usando piclient y afclient. |
| `matlab-guide-hardware-wiring` | Guiar el cableado de hardware y depurar circuitos de placas conectadas a MATLAB. |
| `matlab-import-export-vehicle-data` | Importar, decodificar y exportar datos de redes vehiculares desde/hacia archivos de registro (ASC, BLF, MDF, DAT, TXT) con manejo correcto de tipos de retorno polimórficos, pipelines de decodificación CAN/CAN FD/LIN y flujos de trabajo de escritura MDF/BLF. |
| `matlab-modernize-daq` | Migrar código heredado de Data Acquisition Toolbox basado en sesiones a la interfaz moderna DataAcquisition. |
| `matlab-use-cameras` | Conectarse y capturar imágenes de cámaras usando la interfaz videoinput de Image Acquisition Toolbox. |
| `matlab-use-opcua-client` | Descubrir servidores OPC UA, crear conexiones seguras de cliente MATLAB y explorar y navegar los nodos del servidor. |
| `matlab-use-vehicle-network` | Configurar, solucionar problemas y analizar comunicación de redes vehiculares CAN/CAN FD en MATLAB usando Vehicle Network Toolbox en todos los proveedores de hardware soportados. |

### Wireless Communications ([`wireless-communications`](../../skills-catalog/wireless-communications/))

Soporte para 5G Toolbox&trade;, Bluetooth&reg; Toolbox&trade;, Communications Toolbox&trade;, Satellite Communications Toolbox&trade;, Wireless Network Toolbox&trade;, Wireless Testbench&trade;, WLAN Toolbox&trade;, 6G Exploration Library for 5G Toolbox&trade; y Wireless Testbench Support Package for NI USRP Radios&trade;

| Skill | Qué le enseña a su agente |
|-------|---------------------------|
| `matlab-add-awgn` | Agregar ruido blanco gaussiano aditivo (AWGN) y convertir entre SNR, Eb/No, Es/No y SNR por subportadora para simulaciones de comunicaciones. |
| `matlab-design-ofdm-system` | Diseñar y simular sistemas OFDM personalizados usando ofdmmod/ofdmdemod, con configuración de canal con desvanecimiento, ecualización, sincronización (temporización/CFO), codificación LDPC, manejo de SNR, asignación de subportadoras y estimación de canal basada en pilotos. |
| `matlab-detect-capture-usrp` | Detectar y capturar señales RF en radios USRP usando triggers de energía o preámbulo. |
| `matlab-generate-5g-waveform` | Generar formas de onda en banda base 5G NR de enlace descendente y ascendente compatibles con 3GPP. |
| `matlab-generate-ble-waveform` | Generar y analizar formas de onda PHY de Bluetooth Low Energy. |
| `matlab-generate-gnss-waveform` | Generar formas de onda GNSS en banda base (GPS, Galileo, NavIC) con deterioros de canal físicamente realistas o especificados por el usuario usando Satellite Communications Toolbox. |
| `matlab-generate-wlan-waveform` | Generar formas de onda WLAN compatibles con el estándar IEEE 802.11. |
| `matlab-set-up-usrp-radio` | Configurar y verificar radios NI USRP para uso con Wireless Testbench. |
| `matlab-simulate-6g-system` | Crear simulaciones pre-6G de formas de onda, a nivel de enlace, de ISAC, RIS e IA, y de MIMO sin celdas. |
| `matlab-simulate-bluetooth-network` | Simular redes Bluetooth a nivel de sistema incluyendo BLE, Classic BR/EDR y LE Audio. |
| `matlab-simulate-wireless-network` | Configurar y ejecutar simulaciones de redes inalámbricas usando wirelessNetworkSimulator. |
| `matlab-transmit-capture-usrp` | Transmitir y capturar formas de onda RF usando Wireless Testbench con radios NI USRP. |

<!-- END SKILLS -->

## Cómo se instalan las skills

Para obtener detalles sobre cómo se instalan estas skills, consulte
[Introducción a MATLAB Agentic Toolkit](../README.es.md#introduccion-a-matlab-agentic-toolkit).

----

Copyright 2026 The MathWorks, Inc.

----
