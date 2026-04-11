#!/usr/bin/env ruby
# frozen_string_literal: true

require "time"

# Gestión de memoria persistente del agente.
# Maneja soul.md (personalidad), problemas.md (errores) y recuerdos.md (conversaciones).
class Memory
  MEMORY_DIR    = File.join(__dir__, "..", "memory")
  SOUL_FILE     = File.join(MEMORY_DIR, "soul.md")
  PROBLEMS_FILE = File.join(MEMORY_DIR, "problemas.md")
  MEMORIES_FILE = File.join(MEMORY_DIR, "recuerdos.md")

  def initialize
    ensure_files_exist
  end

  # ── Lee el archivo soul.md como contexto de personalidad ────────────────────
  def load_soul
    return "" unless File.exist?(SOUL_FILE)
    File.read(SOUL_FILE).strip
  rescue => e
    puts "\e[31m[memory] Error leyendo soul.md: #{e.message}\e[0m"
    ""
  end

  # ── Registra un problema con timestamp ──────────────────────────────────────
  def log_problem(tool_name, description, input = "")
    timestamp = Time.now.strftime("%Y-%m-%d %H:%M:%S")
    entry = <<~ENTRY

      ## #{timestamp} — #{tool_name}
      - **Input**: #{input}
      - **Error**: #{description}
    ENTRY

    File.open(PROBLEMS_FILE, "a") { |f| f.write(entry) }
    puts "\e[90m[memory] Problema registrado en problemas.md\e[0m"
  rescue => e
    puts "\e[31m[memory] No pude escribir en problemas.md: #{e.message}\e[0m"
  end

  # ── Guarda un resumen de conversación ───────────────────────────────────────
  def save_conversation(summary, message_count)
    timestamp = Time.now.strftime("%Y-%m-%d %H:%M:%S")
    entry = <<~ENTRY

      ## Sesión #{timestamp}
      - **Mensajes**: #{message_count}
      - **Resumen**: #{summary}
    ENTRY

    File.open(MEMORIES_FILE, "a") { |f| f.write(entry) }
    puts "\e[90m[memory] Conversación guardada en recuerdos.md\e[0m"
  rescue => e
    puts "\e[31m[memory] No pude escribir en recuerdos.md: #{e.message}\e[0m"
  end

  # ── Lee recuerdos recientes (últimos N caracteres) ──────────────────────────
  def recent_memories(max_chars = 2000)
    return "" unless File.exist?(MEMORIES_FILE)

    content = File.read(MEMORIES_FILE)
    return content if content.length <= max_chars

    # Tomar los últimos max_chars caracteres, cortando en el inicio de una sección
    tail = content[-(max_chars)..]
    section_start = tail.index("\n## ")
    section_start ? tail[section_start..] : tail
  rescue => e
    puts "\e[31m[memory] Error leyendo recuerdos: #{e.message}\e[0m"
    ""
  end

  # ── Lee problemas recientes ─────────────────────────────────────────────────
  def recent_problems(max_chars = 1000)
    return "" unless File.exist?(PROBLEMS_FILE)

    content = File.read(PROBLEMS_FILE)
    return content if content.length <= max_chars

    tail = content[-(max_chars)..]
    section_start = tail.index("\n## ")
    section_start ? tail[section_start..] : tail
  rescue => e
    ""
  end

  private

  def ensure_files_exist
    Dir.mkdir(MEMORY_DIR) unless Dir.exist?(MEMORY_DIR)

    unless File.exist?(SOUL_FILE)
      File.write(SOUL_FILE, "# Alma del Agente Loica\n\n- Soy un asistente útil y conciso.\n- Respondo en español.\n")
    end

    File.write(PROBLEMS_FILE, "# Problemas Encontrados 🐛\n\n---\n\n") unless File.exist?(PROBLEMS_FILE)
    File.write(MEMORIES_FILE, "# Recuerdos 💭\n\n---\n\n") unless File.exist?(MEMORIES_FILE)
  end
end
