# 🐦 Agente Loica v2.1 — gemma3:4b + tools dinámicas + iteración autónoma

Arquitectura modular y escalable para correr un agente con tools en hardware modesto (8GB RAM, solo CPU).

## Filosofía

- **gemma3:4b** como orquestador y generador de código — rápido y eficiente.
- **Iteración autónoma** — el agente encadena hasta 5 herramientas por turno.
- **tools_index.json** como cerebro de routing — keywords simples sin embeddings.
- **Carpeta tools/** — cada herramienta es un `.rb` independiente con `self.run(arg)`.
- **Memoria persistente** — el agente recuerda conversaciones, errores y su personalidad.
- **Auto-descubrimiento** — cuando no tiene herramienta, busca en un catálogo de APIs gratuitas e instala automáticamente.
- **Interfaz hacker** — timestamps, iconos, streaming, status de cada paso.

## Requisitos

```bash
ruby --version   # Ruby 3.x
ollama serve     # Ollama corriendo
ollama pull gemma3:4b
```

## Uso

```bash
ruby main.rb
```

## Slash Commands

| Comando | Descripción |
|---------|-------------|
| `/help` | Muestra ayuda y lista de comandos |
| `/tools` | Lista herramientas disponibles |
| `/workspace` | Lista archivos del workspace |
| `/memory` | Ver recuerdos recientes |
| `/problems` | Ver problemas registrados |
| `/soul` | Ver personalidad del agente |
| `/clear` | Limpiar pantalla |
| `/exit` | Salir del agente |

## Ejemplos de conversación

```
❯ cuanto es 1234 * 5678
  ┌──── procesando ──────────
  │ 00.01 ✓ Calculator → 7006652
  └──── 1 paso ──────────────
  Loica: 7,006,652

❯ busca samimetrics en internet
  ┌──── procesando ──────────
  │ 00.01 ✓ WebSearch → resultado de DuckDuckGo
  └──── 1 paso ──────────────
  Loica: SamiMetrics automatiza el cálculo de huella de carbono...

❯ crea una web del clima de Cartagena
  ┌──── procesando ──────────
  │ 00.01 ✓ Coder → generando HTML...
  │ 15.30 ⚡ ejecutando Coder...
  │ 45.00 ✓ Coder completado → 2340 chars
  │ 45.00 ✓ plan completo
  └──── 5 pasos ─────────────
  Loica: Listo, creé index.html en el workspace con una página web del clima.

❯ /tools
  ⚙ Calculator  → Evalúa expresiones matemáticas
  ⚙ Datetime    → Fecha y hora actual
  ⚙ Weather     → Clima y temperatura actual
  ⚙ WebSearch   → Búsqueda web
  ⚙ FileManager → Gestión de archivos/carpetas
  ⚙ Coder       → Genera código con IA
  ⚙ ExcelTool   → Lee, crea y manipula archivos Excel (.xlsx)
```

## Estructura del Proyecto

```
loica0.2/
├── main.rb                      ← CLI + slash commands
├── roadmap.md                   ← Historial de features
├── README.md                    ← Este archivo
│
├── lib/                         ← Lógica del agente
│   ├── orchestrator.rb          ← Orquestador + iteración autónoma
│   ├── tool_classifier.rb       ← Routing por keywords
│   ├── memory.rb                ← Memoria persistente
│   ├── tool_discoverer.rb       ← Auto-descubrimiento de tools
│   └── terminal_ui.rb           ← Interfaz hacker para terminal
│
├── tools/                       ← Herramientas del agente
│   ├── calculator.rb            ← Expresiones matemáticas
│   ├── datetime.rb              ← Fecha y hora
│   ├── weather.rb               ← Clima vía Open-Meteo
│   ├── web_search.rb            ← Búsqueda web (Wikipedia + DuckDuckGo)
│   ├── file_manager.rb          ← Gestión de archivos/carpetas
│   ├── coder.rb                 ← Genera código con Ollama
│   └── excel_tool.rb            ← Lee, crea y manipula archivos Excel (.xlsx)
│
├── config/                      ← Configuración
│   ├── tools_index.json         ← Registro de tools + keywords
│   └── apis_catalog.json        ← Catálogo de APIs para auto-descubrimiento
│
├── memory/                      ← Memoria persistente
│   ├── soul.md                  ← Personalidad del agente
│   ├── problemas.md             ← Log automático de errores
│   └── recuerdos.md             ← Resúmenes de conversaciones
│
├── workspace/                   ← Sandbox para código y mini-apps
│   └── (archivos generados por Coder/FileManager)
│
└── scripts/                     ← Scripts de utilidad
    └── register_tool.rb         ← Registrar tools manualmente
```

## Agregar una tool nueva

```bash
ruby scripts/register_tool.rb    # Interactivo
```

O manualmente: crea `tools/mi_tool.rb` con `def self.run(arg)` y registra en `config/tools_index.json`.

## Sistema de Memoria

| Archivo | Propósito |
|---------|-----------|
| `memory/soul.md` | Personalidad. Se carga como contexto del system prompt. |
| `memory/problemas.md` | Errores con timestamp. El agente aprende a evitarlos. |
| `memory/recuerdos.md` | Resumen de cada sesión al cerrar. |

## Cómo escala

- Más tools = más archivos en `tools/` + keywords en `config/tools_index.json`
- El clasificador es O(n_keywords) — instantáneo con 100+ tools
- Auto-descubrimiento instala tools bajo demanda sin reiniciar
- Coder genera código de cualquier lenguaje usando Ollama
- La iteración autónoma encadena hasta 5 tools por turno
