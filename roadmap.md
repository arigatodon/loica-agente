# Roadmap — Agente Loica 🐦

> Historial de features implementadas y planes futuros.

---

## ✅ v1.0 — Agente Base (versión original)
- [x] Orquestador con Ollama (gemma3:4b)
- [x] Sub-agente para extracción de argumentos
- [x] Sistema de clasificación por keywords
- [x] Tool: Calculator (expresiones matemáticas)
- [x] Tool: Datetime (fecha y hora)
- [x] Tool: Weather (clima vía Open-Meteo)
- [x] Tool: WebSearch (DuckDuckGo Instant Answer API)
- [x] Registro manual de tools (`register_tool.rb`)
- [x] `tools_index.json` como cerebro de routing

---

## ✅ v2.0 — Arquitectura Modular
- [x] Reestructuración en carpetas: `lib/`, `tools/`, `config/`, `memory/`, `workspace/`, `scripts/`
- [x] Sistema de memoria persistente
  - [x] `soul.md` — personalidad y contexto del agente
  - [x] `problemas.md` — log automático de errores
  - [x] `recuerdos.md` — resúmenes de conversaciones
- [x] Web Search mejorada con múltiples backends
  - [x] Wikipedia API (ES + EN)
  - [x] DuckDuckGo HTML scraping
  - [x] DuckDuckGo Instant Answer API (fallback)
- [x] Tool: FileManager — gestión de archivos/carpetas en workspace
- [x] Auto-descubrimiento de tools
  - [x] Catálogo local de APIs gratuitas (`apis_catalog.json`)
  - [x] Generación automática de archivos .rb para nuevas tools
  - [x] Templates: translator, currency, jokes, dictionary, rest_get

---

## ✅ v2.1 — Iteración Autónoma + Coder (actual)
- [x] **Loop de iteración autónoma** — hasta 5 tools encadenadas por turno
- [x] **Planificador inteligente** — el modelo decide si necesita otra tool o puede responder
- [x] **Contexto entre tools** — los resultados de un paso se pasan al siguiente
- [x] **Tool: Coder** — genera código (HTML, Ruby, Python, JS, CSS) con Ollama
  - [x] Detecta tipo de archivo y nombre automáticamente
  - [x] Limpia fences de markdown del output del modelo
  - [x] Escribe archivos funcionales en workspace/
- [x] **Interfaz hacker** — TerminalUI con timestamps, iconos, colores matrix
  - [x] Spinner animado durante ejecución de tools
  - [x] Streaming token-por-token para respuestas
  - [x] Log visual de cada paso del agente
- [x] **Slash commands** — comandos rápidos del usuario
  - [x] `/help` — ayuda y lista de comandos
  - [x] `/tools` — listar herramientas disponibles
  - [x] `/workspace` — listar archivos del workspace
  - [x] `/memory` — ver recuerdos recientes
  - [x] `/problems` — ver problemas registrados
  - [x] `/soul` — ver personalidad del agente
  - [x] `/clear` — limpiar pantalla
  - [x] `/exit` — salir
- [x] **Fix keywords Weather** — "llovera", "lloverá", "llover", "soleado", etc.
- [x] **Tiebreaker de clasificador** — Coder prevalece sobre FileManager para código

---

## 🔮 v2.2 — Próximas mejoras planificadas
- [ ] Búsqueda web con Brave Search API (API key configurable)
- [ ] Descubrimiento dinámico de APIs desde GitHub (public-apis)
- [ ] Ejecución de código generado en sandbox (Ruby, Python)
- [ ] Templates pre-hechos para mini-apps (TODO app, API REST, etc.)
- [ ] Mejorar Coder para editar archivos existentes (no solo crear)
- [ ] Sistema de plugins con hot-reload
- [ ] Historial de herramientas usadas por sesión

---

## 🔮 v3.0 — Ideas futuras
- [ ] Interface web local (Sinatra/Roda)
- [ ] RAG sobre documentos del workspace
- [ ] Encadenamiento de tools (pipeline)
- [ ] Integración con Git para versionado del workspace
- [ ] Multi-agente con especialización por dominio
- [ ] Soporte para múltiples modelos (Llama, Phi, Qwen)
