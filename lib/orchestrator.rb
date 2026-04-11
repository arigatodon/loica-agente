#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "net/http"
require "uri"
require_relative "tool_classifier"
require_relative "memory"
require_relative "tool_discoverer"
require_relative "terminal_ui"

class Orchestrator
  OLLAMA_URL  = "http://localhost:11434/api/chat"

  # Estrategia de modelos por propósito
  MODELS = {
    orchestrator: "gemma4:latest",      # Planificación, razonamiento complejo
    tool_execution: "gemma3:4b",       # Ejecutar tools, extraer argumentos
    final_response: "gemma3:4b", #"minimax-m2.7:cloud", # Respuesta final al usuario (mejor redacción)
    fast_response: "gemma3:1b",         # Respuestas rápidas y simples
    vision: "glm-ocr:latest"            # Análisis de imágenes
  }

  MAIN_MODEL  = "gemma3:4b"
  SMALL_MODEL = "gemma3:4b"

  TOOLS_DIR      = File.join(__dir__, "..", "tools")
  MAX_ITERATIONS = 5

  # ── Prompts ─────────────────────────────────────────────────────────────────
  LEAN_PROMPT = "Eres Loica. Responde conciso, directo, en español. No expliques el proceso."

  SUB_PROMPT = <<~PROMPT
    Extrae SOLO el argumento principal para la herramienta "%s".
    Responde ÚNICAMENTE con el argumento. Sin comillas, sin explicaciones.
    Ejemplo: "¿cuánto es 5 por 8?" → 5 * 8
    Ejemplo: "¿qué tiempo hace en Santiago?" → Santiago Chile
    Ejemplo: "busca noticias de IA" → noticias IA
    Ejemplo: "crea una carpeta proyecto1" → crear carpeta proyecto1
    Ejemplo: "crea una web del clima" → página web que muestre el clima
  PROMPT

  # Prompt con contexto de pasos anteriores para encadenamiento
  SUB_PROMPT_WITH_CONTEXT = <<~PROMPT
    Extrae el argumento para la herramienta "%s".
    IMPORTANTE: Incorpora los datos de contexto en el argumento.

    Contexto de pasos anteriores:
    %s

    Combina la solicitud con el contexto para formar un argumento completo y útil.
    Responde ÚNICAMENTE con el argumento. Sin comillas ni explicaciones.
  PROMPT

  PLAN_PROMPT = <<~PROMPT
    Dado el resultado de herramientas, decide:
    - Si la respuesta es SUFICIENTE para responder al usuario, responde: DONE
    - Si necesitas OTRA herramienta, responde: TOOL:<consulta específica>

    Herramientas disponibles: Calculator, Datetime, Weather, WebSearch, FileManager, Coder
    - Calculator: operaciones matemáticas
    - Weather: clima de una ciudad
    - WebSearch: buscar información en internet
    - FileManager: crear/leer/listar/eliminar archivos y carpetas
    - Coder: generar código (HTML, Ruby, Python, JS) y guardarlo como archivo

    Responde SOLO con DONE o TOOL:<consulta>. Nada más.
  PROMPT

  def initialize
    @classifier   = ToolClassifier.new
    @memory       = Memory.new
    @discoverer   = ToolDiscoverer.new(@classifier, @memory)
    @loaded_tools = {}
    @soul         = @memory.load_soul
  end

  attr_reader :memory

  def full_system_prompt
    base = "Eres Loica, un asistente conciso. Responde SOLO en español."
    soul = @soul.to_s.strip
    base += "\n#{soul}" unless soul.empty?
    base
  end

  # ── Chat principal con iteración autónoma ───────────────────────────────────
  def chat(user_input, history = [])
    TerminalUI.begin_processing

    tool_info = classify_input(user_input)

    # Sin tool → respuesta directa del modelo (usa mejor modelo para redacción)
    unless tool_info
      TerminalUI.step_work("sin herramienta, respondiendo directo")
      response = ask_with_spinner("generando respuesta",
        MODELS[:final_response], build_messages(history, full_system_prompt))
      TerminalUI.end_processing
      TerminalUI.response_start
      TerminalUI.response_token(response)
      TerminalUI.response_end
      # Guardar interacción directa (sin herramienta)
      @memory.save_conversation("Interacción directa: #{response.to_s[0..100]}", 2) if response.to_s.length > 10
      return response
    end

    # ── Loop de iteración autónoma ──────────────────────────────────────────
    results_chain = []
    current_input = user_input
    iteration = 0

    loop do
      iteration += 1
      break if iteration > MAX_ITERATIONS

      tool_name = tool_info["name"]
      tool_file = tool_info["file"]

      # Cargar tool
      unless load_tool(tool_name, tool_file)
        TerminalUI.step_fail("#{tool_name}", "archivo '#{tool_file}' no encontrado")
        @memory.log_problem(tool_name, "Archivo '#{tool_file}' no encontrado", current_input)
        break
      end

      # Extraer argumento (con contexto si hay pasos previos)
      TerminalUI.step_work("extrayendo argumento", tool_name)
      if results_chain.any?
        argument = extract_argument_with_context(current_input, tool_name, results_chain)
      else
        argument = extract_argument(current_input, tool_name)
      end
      TerminalUI.step_ok("argumento", "\"#{argument[0..60]}\"")

      # Ejecutar tool con spinner
      TerminalUI.step_tool("#{tool_name}.run()", "ejecutando...")
      sp = TerminalUI.spinner("ejecutando #{tool_name}")
      result = run_tool_class(tool_name, argument)
      sp.stop

      if result.to_s.start_with?("Error")
        TerminalUI.step_fail(tool_name, result.to_s[0..80])
        @memory.log_problem(tool_name, result, argument)
      else
        TerminalUI.step_ok("#{tool_name} completado", "#{result.to_s.length} chars")
      end

      results_chain << { tool: tool_name, argument: argument, result: result, is_error: result.to_s.include?("Error") || result.to_s.include?("Timeout") || result.to_s.include?("⚠️") }

      # ¿Necesita otra tool?
      if iteration < MAX_ITERATIONS
        TerminalUI.step_work("planificando siguiente paso")
        next_action = decide_next(user_input, results_chain)

        if next_action.start_with?("TOOL:")
          next_query = next_action.sub("TOOL:", "").strip
          TerminalUI.step_discover("encadenando herramienta", "\"#{next_query[0..50]}\"")

          tool_info = classify_input(next_query)

          if tool_info
            current_input = next_query
            next
          else
            TerminalUI.step_work("no hay tool para eso, sintetizando")
            break
          end
        else
          TerminalUI.step_ok("plan completo")
          break
        end
      else
        TerminalUI.step_ok("máximo de pasos alcanzado")
        break
      end
    end

    # Sintetizar todos los resultados con streaming
    TerminalUI.step_work("sintetizando respuesta", "streaming")
    TerminalUI.end_processing

    response = synthesize_chain(user_input, results_chain, history)
    # Guardar cada interacción con herramienta
    @memory.save_conversation("Herramienta #{results_chain.first[:tool]}: #{response.to_s[0..100]}", history.length + 2) if response.to_s.length > 10
    response
  end

  # ── Listar tools disponibles ────────────────────────────────────────────────
  def list_tools
    @classifier.list_tools
  end

  # ── Resumen de sesión ───────────────────────────────────────────────────────
  def summarize_session(history)
    return if history.empty?

    TerminalUI.system_msg("guardando recuerdos de la sesión...")

    prompt = <<~MSG
      Resume en 2 líneas concisas en español. Menciona temas y herramientas usadas.
      #{history.last(6).map { |m| "#{m[:role]}: #{m[:content][0..100]}" }.join("\n")}
    MSG

    summary = ask_model(SMALL_MODEL, [
      { role: "system", content: "Resume conversaciones." },
      { role: "user", content: prompt }
    ])
    @memory.save_conversation(summary, history.length)
    TerminalUI.system_msg("recuerdos guardados ✓")
  end

  private

  # ── Clasifica input: busca tool o intenta descubrir ─────────────────────────
  def classify_input(user_input)
    TerminalUI.step_work("clasificando consulta")

    tool_info = @classifier.classify(user_input)

    if tool_info
      TerminalUI.step_ok("herramienta encontrada", tool_info["name"])
      return tool_info
    end

    # Intentar auto-descubrimiento
    TerminalUI.step_work("buscando en catálogo de APIs")
    discovered = @discoverer.try_discover(user_input)

    if discovered
      @classifier.reload!
      TerminalUI.step_discover("tool auto-instalada", discovered["name"])
      return discovered
    end

    TerminalUI.step_fail("sin herramienta disponible")
    nil
  end

  # ── Planificador: ¿necesita otra tool? ──────────────────────────────────────
  def decide_next(user_input, results_chain)
    summary = results_chain.map { |r|
      "#{r[:tool]}(\"#{r[:argument][0..80]}\") → #{r[:result].to_s[0..200]}"
    }.join("\n")

    prompt = <<~MSG
      Pregunta del usuario: "#{user_input}"
      Resultados obtenidos:
      #{summary}
      ¿El resultado es suficiente o necesitas otra herramienta?
    MSG

    raw = ask_model(MODELS[:orchestrator], [
      { role: "system", content: PLAN_PROMPT },
      { role: "user",   content: prompt }
    ])

    raw.strip.lines.first.to_s.strip
  rescue => e
    "DONE"
  end

  # ── Extrae argumento (sin contexto previo) ──────────────────────────────────
  def extract_argument(user_input, tool_name)
    system_msg = format(SUB_PROMPT, tool_name)
    raw = ask_model(MODELS[:tool_execution], [
      { role: "system", content: system_msg },
      { role: "user",   content: user_input }
    ])

    arg = raw.gsub(/^(argumento|respuesta|resultado)[:\s]+/i, "").strip
    arg.empty? ? user_input : arg
  end

  # ── Extrae argumento CON contexto de pasos previos ──────────────────────────
  def extract_argument_with_context(user_input, tool_name, results_chain)
    context = results_chain.map { |r|
      "#{r[:tool]}: #{r[:result].to_s[0..500]}"
    }.join("\n")

    system_msg = format(SUB_PROMPT_WITH_CONTEXT, tool_name, context)
    raw = ask_model(MODELS[:tool_execution], [
      { role: "system", content: system_msg },
      { role: "user",   content: user_input }
    ])

    arg = raw.gsub(/^(argumento|respuesta|resultado)[:\s]+/i, "").strip
    arg.empty? ? user_input : arg
  end

  # ── Sintetiza cadena de resultados con streaming ────────────────────────────
  def synthesize_chain(user_input, results_chain, history)
    if results_chain.length == 1
      r = results_chain.first
      prompt = <<~MSG
        Pregunta: "#{user_input}"
        Herramienta: #{r[:tool]} → #{r[:result].to_s[0..800]}
        Responde natural y directo al usuario en español.
      MSG
    else
      chain_text = results_chain.map.with_index { |r, i|
        "Paso #{i+1}: #{r[:tool]} → #{r[:result].to_s[0..400]}"
      }.join("\n")

      prompt = <<~MSG
        Pregunta: "#{user_input}"
        Pasos ejecutados:
        #{chain_text}
        Integra todos los resultados en una respuesta natural y directa en español.
      MSG
    end

    TerminalUI.response_start
    response = stream_response(MODELS[:final_response], [
      { role: "system", content: LEAN_PROMPT },
      { role: "user",   content: prompt }
    ])
    TerminalUI.response_end
    response
  end

  # ── Carga clase Ruby de la tool ─────────────────────────────────────────────
  def load_tool(tool_name, tool_file)
    return true if @loaded_tools[tool_name]

    path = File.expand_path(File.join(TOOLS_DIR, tool_file))
    return false unless File.exist?(path)

    require path
    @loaded_tools[tool_name] = true
    true
  rescue LoadError => e
    false
  end

  # ── Ejecuta la clase de la tool ─────────────────────────────────────────────
  def run_tool_class(tool_name, argument)
    tool_class = Object.const_get(tool_name)
    tool_class.run(argument)
  rescue NameError
    "Error: la clase '#{tool_name}' no está definida."
  rescue => e
    "Error al ejecutar '#{tool_name}': #{e.message}"
  end

  # ── Llamada a Ollama con spinner visual ─────────────────────────────────────
  def ask_with_spinner(label, model, messages)
    sp = TerminalUI.spinner(label)
    result = ask_model(model, messages)
    sp.stop(label)
    result
  end

  # ── Llamada a Ollama (sin streaming) ────────────────────────────────────────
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
  rescue Net::ReadTimeout
    "⚠️  Timeout del modelo."
  rescue => e
    "⚠️  Error: #{e.message}"
  end

  # ── Streaming: token por token ──────────────────────────────────────────────
  def stream_response(model, messages)
    uri  = URI(OLLAMA_URL)
    body = { model: model, messages: messages, stream: true }.to_json

    req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    req.body = body

    full_response = ""

    Net::HTTP.start(uri.host, uri.port, read_timeout: 120) do |http|
      http.request(req) do |res|
        res.read_body do |chunk|
          chunk.each_line do |line|
            next if line.strip.empty?
            begin
              data = JSON.parse(line)
              token = data.dig("message", "content")
              if token
                TerminalUI.response_token(token)
                full_response += token
              end
            rescue JSON::ParserError
              next
            end
          end
        end
      end
    end

    full_response.strip
  rescue Errno::ECONNREFUSED
    TerminalUI.response_token("⚠️  Ollama no está corriendo.")
    ""
  rescue Net::ReadTimeout
    full_response.strip.empty? ? "⚠️  Timeout" : full_response.strip
  rescue => e
    TerminalUI.response_token("⚠️  #{e.message}")
    full_response.strip
  end

  def build_messages(history, sys_prompt)
    [{ role: "system", content: sys_prompt }] + history
  end
end
