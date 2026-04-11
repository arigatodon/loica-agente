#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "net/http"
require "uri"
require_relative "tool_classifier"
require_relative "memory"
require_relative "tool_discoverer"

class Orchestrator
  OLLAMA_URL  = "http://localhost:11434/api/chat"
  MAIN_MODEL  = "gemma3:4b"
  SMALL_MODEL = "gemma3:4b"   # ajusta a gemma3:2b si tienes más RAM

  TOOLS_DIR = File.join(__dir__, "..", "tools")

  def initialize
    @classifier = ToolClassifier.new
    @memory     = Memory.new
    @discoverer = ToolDiscoverer.new(@classifier, @memory)
    @loaded_tools = {}

    # Cargar alma del agente como contexto
    @soul = @memory.load_soul
  end

  attr_reader :memory

  def system_prompt
    base = <<~PROMPT
      Eres un asistente útil y conciso llamado Loica. Responde SOLO en español.
      Responde directamente sin explicar qué vas a hacer.
    PROMPT

    # Agregar contexto del alma si existe
    unless @soul.empty?
      base += "\n\nContexto sobre ti:\n#{@soul}\n"
    end

    # Agregar problemas recientes como contexto de aprendizaje
    problems = @memory.recent_problems(500)
    unless problems.strip.empty?
      base += "\n\nProblemas recientes que has tenido (evítalos):\n#{problems}\n"
    end

    base
  end

  # Prompt para el sub-agente: extraer el argumento limpio de la pregunta
  SUB_PROMPT = <<~PROMPT
    Extrae el argumento principal de la siguiente pregunta para pasárselo a la herramienta "%s".
    Responde ÚNICAMENTE con el argumento, sin comillas, sin explicaciones, sin puntuación final.
    Ejemplo: si preguntan "¿cuánto es 5 por 8?" responde: 5 * 8
    Ejemplo: si preguntan "¿qué tiempo hace en Santiago?" responde: Santiago Chile
    Ejemplo: si preguntan "busca noticias de IA" responde: noticias IA
    Ejemplo: si preguntan "crea una carpeta proyecto1" responde: crear carpeta proyecto1
  PROMPT

  def chat(user_input, history = [])
    tool_info = @classifier.classify(user_input)

    if tool_info
      run_with_tool(user_input, tool_info, history)
    else
      # Intentar auto-descubrimiento antes de responder sin tool
      discovered = @discoverer.try_discover(user_input)
      if discovered
        # Recargar el clasificador y ejecutar con la nueva tool
        @classifier.reload!
        run_with_tool(user_input, discovered, history)
      else
        ask_model(MAIN_MODEL, build_messages(history, system_prompt))
      end
    end
  end

  # ── Genera un resumen de la conversación para guardar en recuerdos ──────────
  def summarize_session(history)
    return if history.empty?

    prompt = <<~MSG
      Resume esta conversación en 2-3 líneas concisas en español.
      Menciona los temas principales y las herramientas usadas.
      Responde SOLO con el resumen, sin encabezados ni bullets.

      Conversación:
      #{history.last(10).map { |m| "#{m[:role]}: #{m[:content]}" }.join("\n")}
    MSG

    messages = [{ role: "user", content: prompt }]
    summary = ask_model(SMALL_MODEL, build_messages(messages, "Resume conversaciones de forma concisa."))
    @memory.save_conversation(summary, history.length)
  end

  private

  # ── Sub-agente: extrae argumento y ejecuta tool ─────────────────────────────
  def run_with_tool(user_input, tool_info, history)
    tool_name = tool_info["name"]
    tool_file = tool_info["file"]

    # Cargar el archivo de la tool (una sola vez por sesión)
    unless load_tool(tool_name, tool_file)
      @memory.log_problem(tool_name, "Archivo '#{tool_file}' no encontrado", user_input)
      return "⚠️  No encontré el archivo '#{tool_file}' para la herramienta '#{tool_name}'.\n" \
             "Crea el archivo en tools/#{tool_file} con el método self.run(argument)."
    end

    # Sub-agente pequeño extrae el argumento limpio
    argument = extract_argument(user_input, tool_name)
    puts "\e[90m[tool] #{tool_name}.run(\"#{argument}\")\e[0m"

    # Ejecutar la tool directamente en Ruby
    result = run_tool_class(tool_name, argument)

    # Registrar problema si la tool devuelve error
    if result.to_s.start_with?("Error")
      @memory.log_problem(tool_name, result, argument)
    end

    # El modelo principal convierte el resultado en respuesta natural
    synthesize(user_input, tool_name, argument, result, history)
  end

  # ── Carga la clase Ruby de la tool ─────────────────────────────────────────
  def load_tool(tool_name, tool_file)
    return true if @loaded_tools[tool_name]

    path = File.expand_path(File.join(TOOLS_DIR, tool_file))
    return false unless File.exist?(path)

    require path
    @loaded_tools[tool_name] = true
    true
  rescue LoadError => e
    puts "\e[31m[error] No se pudo cargar #{tool_file}: #{e.message}\e[0m"
    false
  end

  # ── Sub-agente pequeño: extrae el argumento de la pregunta ──────────────────
  def extract_argument(user_input, tool_name)
    system_msg = format(SUB_PROMPT, tool_name)
    messages   = [{ role: "user", content: user_input }]
    raw = ask_model(SMALL_MODEL, build_messages(messages, system_msg))

    # Fallback: si el modelo devuelve algo raro, usar el input original
    arg = raw.gsub(/^(argumento|respuesta|resultado)[:\s]+/i, "").strip
    arg.empty? ? user_input : arg
  end

  # ── Ejecuta la clase de la tool ─────────────────────────────────────────────
  def run_tool_class(tool_name, argument)
    tool_class = Object.const_get(tool_name)
    tool_class.run(argument)
  rescue NameError
    "Error: la clase '#{tool_name}' no está definida en su archivo."
  rescue => e
    "Error al ejecutar '#{tool_name}': #{e.message}"
  end

  # ── El modelo principal convierte el resultado en lenguaje natural ───────────
  def synthesize(user_input, tool_name, argument, result, history)
    prompt = <<~MSG
      El usuario preguntó: "#{user_input}"
      Usaste la herramienta #{tool_name} con el argumento "#{argument}".
      El resultado fue: #{result}

      Redacta una respuesta natural, concisa y directa en español para el usuario.
      No menciones el nombre de la herramienta ni el argumento técnico.
    MSG

    messages = build_messages(history, system_prompt)
    messages << { role: "user", content: prompt }
    ask_model(MAIN_MODEL, messages)
  end

  # ── Llamada a Ollama ────────────────────────────────────────────────────────
  def ask_model(model, messages)
    uri  = URI(OLLAMA_URL)
    body = { model: model, messages: messages, stream: false }.to_json

    req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    req.body = body

    res = Net::HTTP.start(uri.host, uri.port, read_timeout: 120) { |h| h.request(req) }
    data = JSON.parse(res.body)
    data.dig("message", "content")&.strip || "(sin respuesta)"
  rescue Errno::ECONNREFUSED
    "⚠️  Ollama no está corriendo. Inicia con: ollama serve"
  rescue => e
    "⚠️  Error de conexión: #{e.message}"
  end

  def build_messages(history, sys_prompt)
    [{ role: "system", content: sys_prompt }] + history
  end
end
