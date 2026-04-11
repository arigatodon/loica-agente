# Agente Ruby — gemma3:4b + tools dinámicas

Arquitectura ligera para correr un agente con tools en hardware modesto (8GB RAM, solo CPU).

## Filosofía

- **gemma3:4b** como orquestador — sigue instrucciones al pie de la letra, rápido y eficiente.
- **gemma3:1b / 2b** como sub-agente — invoca tools con un prompt mínimo, sin contexto largo.
- **tools_index.json** como cerebro de routing — keywords simples sin embeddings ni vectores.
- **Carpeta tools/** — cada herramienta es un `.rb` independiente con un único método `self.run(arg)`.

## Requisitos

```bash
# Ruby 3.x
ruby --version

# Ollama corriendo con los modelos descargados
ollama serve
ollama pull gemma3:4b
ollama pull gemma3:1b   # o gemma3:2b
```

## Uso

```bash
# Iniciar el agente
ruby main.rb

# Registrar una nueva tool interactivamente
ruby register_tool.rb
```

## Ejemplos de conversación

```
Tú: cuanto es 1234 * 5678
Agente: [usa Calculator] 7,006,652

Tú: que día es hoy
Agente: [usa Datetime] Hoy es lunes 14 de enero de 2025, son las 10:32 (CLT).

Tú: quien fue Alan Turing
Agente: [usa WebSearch] Alan Turing fue un matemático...

Tú: cuéntame un chiste
Agente: [respuesta directa sin tool]
```

## Agregar una tool nueva manualmente

1. Crea `tools/mi_tool.rb`:

```ruby
class MiTool
  def self.run(argument)
    # tu lógica aquí
    "resultado para #{argument}"
  end
end
```

2. Registra en `tools_index.json`:

```json
{
  "name": "MiTool",
  "file": "mi_tool.rb",
  "description": "Descripción breve",
  "keywords": ["palabra1", "palabra2"]
}
```

O usa `ruby register_tool.rb` que hace ambas cosas.

## Estructura

```
agent/
├── main.rb              ← CLI — punto de entrada
├── orchestrator.rb      ← Lógica principal + llamadas a Ollama
├── tool_classifier.rb   ← Routing por keywords sobre tools_index.json
├── tools_index.json     ← Registro de categorías y tools
├── register_tool.rb     ← Script para agregar tools dinámicamente
└── tools/
    ├── calculator.rb    ← Expresiones matemáticas
    ├── datetime.rb      ← Fecha y hora
    └── web_search.rb    ← DuckDuckGo Instant Answer API
```

## Ajustar el modelo sub-agente

En `orchestrator.rb` cambia `SMALL_MODEL`:

```ruby
SMALL_MODEL = "gemma3:2b"  # si tienes más RAM
SMALL_MODEL = "gemma3:1b"  # mínimo absoluto
```

## Cómo escala

- Más tools = más líneas en `tools_index.json` + más archivos en `tools/`
- El clasificador es O(n_keywords) — sigue siendo instantáneo con 100 tools
- El sub-agente recibe solo el prompt de **esa** tool, nunca el contexto completo
- El orquestador solo carga el historial de chat, no los prompts de tools
