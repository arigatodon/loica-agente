# 🐦 Agente Loica v2.0 — gemma3:4b + tools dinámicas

Arquitectura modular y escalable para correr un agente con tools en hardware modesto (8GB RAM, solo CPU).

## Filosofía

- **gemma3:4b** como orquestador — rápido y eficiente.
- **gemma3:4b** como sub-agente — invoca tools con un prompt mínimo.
- **tools_index.json** como cerebro de routing — keywords simples sin embeddings ni vectores.
- **Carpeta tools/** — cada herramienta es un `.rb` independiente con un único método `self.run(arg)`.
- **Memoria persistente** — el agente recuerda conversaciones, errores y su personalidad.
- **Auto-descubrimiento** — cuando no tiene herramienta, busca en un catálogo de APIs gratuitas e instala automáticamente.

## Requisitos

```bash
# Ruby 3.x
ruby --version

# Ollama corriendo con los modelos descargados
ollama serve
ollama pull gemma3:4b
```

## Uso

```bash
# Iniciar el agente
ruby main.rb

# Registrar una nueva tool interactivamente
ruby scripts/register_tool.rb
```

## Ejemplos de conversación

```
Tú: cuanto es 1234 * 5678
Loica: [usa Calculator] 7,006,652

Tú: que día es hoy
Loica: [usa Datetime] Hoy es jueves 10 de abril de 2026...

Tú: busca samimetrics en internet
Loica: [usa WebSearch → Wikipedia] Samimetrics es...

Tú: crea una carpeta mi_proyecto
Loica: [usa FileManager] ✅ Carpeta 'mi_proyecto' creada en workspace/

Tú: traduce hola al inglés
Loica: [auto-instala Translator] Hello

Tú: cuéntame un chiste
Loica: [auto-instala JokeTeller] ...
```

## Estructura del Proyecto

```
loica0.2/
├── main.rb                      ← CLI — punto de entrada
├── roadmap.md                   ← Historial de features
├── README.md                    ← Este archivo
│
├── lib/                         ← Lógica del agente
│   ├── orchestrator.rb          ← Orquestador principal + Ollama
│   ├── tool_classifier.rb       ← Routing por keywords
│   ├── memory.rb                ← Memoria persistente (soul/problemas/recuerdos)
│   └── tool_discoverer.rb       ← Auto-descubrimiento e instalación de tools
│
├── tools/                       ← Herramientas del agente
│   ├── calculator.rb            ← Expresiones matemáticas
│   ├── datetime.rb              ← Fecha y hora
│   ├── weather.rb               ← Clima vía Open-Meteo
│   ├── web_search.rb            ← Búsqueda web (Wikipedia + DuckDuckGo)
│   └── file_manager.rb          ← Gestión de archivos/carpetas
│
├── config/                      ← Configuración
│   ├── tools_index.json         ← Registro de categorías y tools
│   └── apis_catalog.json        ← Catálogo de APIs para auto-descubrimiento
│
├── memory/                      ← Memoria persistente
│   ├── soul.md                  ← Personalidad del agente
│   ├── problemas.md             ← Log automático de errores
│   └── recuerdos.md             ← Resúmenes de conversaciones
│
├── workspace/                   ← Carpeta de trabajo para mini-apps
│   └── (archivos creados por el agente)
│
└── scripts/                     ← Scripts de utilidad
    └── register_tool.rb         ← Registrar tools manualmente
```

## Agregar una tool nueva

### Opción 1: Automática (interactiva)
```bash
ruby scripts/register_tool.rb
```

### Opción 2: Manual
1. Crea `tools/mi_tool.rb`:
```ruby
class MiTool
  def self.run(argument)
    # tu lógica aquí
    "resultado para #{argument}"
  end
end
```

2. Registra en `config/tools_index.json`:
```json
{
  "name": "MiTool",
  "file": "mi_tool.rb",
  "description": "Descripción breve",
  "keywords": ["palabra1", "palabra2"]
}
```

### Opción 3: Auto-descubrimiento
Agrega la API al archivo `config/apis_catalog.json` y el agente la instalará automáticamente cuando la necesite.

## Sistema de Memoria

| Archivo | Propósito |
|---------|-----------|
| `memory/soul.md` | Personalidad y contexto. Se carga como parte del system prompt. |
| `memory/problemas.md` | Errores encontrados con timestamp. El agente aprende a evitarlos. |
| `memory/recuerdos.md` | Resumen de cada sesión al cerrar. Contexto para futuras conversaciones. |

## Ajustar el modelo

En `lib/orchestrator.rb` cambia:
```ruby
MAIN_MODEL  = "gemma3:4b"   # modelo principal
SMALL_MODEL = "gemma3:2b"   # sub-agente (si tienes más RAM)
```

## Cómo escala

- Más tools = más líneas en `config/tools_index.json` + más archivos en `tools/`
- El clasificador es O(n_keywords) — sigue siendo instantáneo con 100+ tools
- Auto-descubrimiento instala tools bajo demanda sin reiniciar
- El workspace permite crear mini-aplicaciones aisladas
- La memoria crece orgánicamente sesión tras sesión
