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

## ✅ v2.0 — Arquitectura Modular (actual)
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
  - [x] Registro automático en `tools_index.json`
  - [x] Templates: translator, currency, jokes, dictionary, rest_get, rest_post
- [x] Catálogo pre-cargado con 9 APIs gratuitas:
  - LibreTranslate, ExchangeRate, JokeAPI, Free Dictionary, IP API,
    Dog Facts, Advice Slip, Quotable, Numbers API

---

## 🔮 v2.1 — Próximas mejoras planificadas
- [ ] Búsqueda web con Brave Search API (API key configurable)
- [ ] Descubrimiento dinámico de APIs desde GitHub (public-apis)
- [ ] Historial de herramientas usadas por sesión
- [ ] Comando `/tools` para listar herramientas disponibles
- [ ] Comando `/memory` para consultar recuerdos
- [ ] Mejorar tool de archivos con templates para mini-apps (HTML, Ruby, Python)
- [ ] Sistema de plugins con hot-reload

---

## 🔮 v3.0 — Ideas futuras
- [ ] Interface web local (Sinatra/Roda)
- [ ] RAG sobre documentos del workspace
- [ ] Encadenamiento de tools (pipeline)
- [ ] Ejecución de código generado en sandbox
- [ ] Integración con Git para versionado del workspace
- [ ] Multi-agente con especialización por dominio
- [ ] Soporte para múltiples modelos (Llama, Phi, Qwen)
