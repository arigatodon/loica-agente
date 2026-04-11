#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require "fileutils"

# Tool: Coder
# Genera código usando Ollama y lo guarda en workspace.
# Soporta: HTML, Ruby, Python, JavaScript, CSS, Shell, etc.
class Coder
  OLLAMA_URL = "http://localhost:11434/api/chat"
  MODEL      = "gemma3:4b"
  WORKSPACE  = File.expand_path(File.join(__dir__, "..", "workspace"))

  CODE_PROMPT = <<~PROMPT
    Eres un programador experto. Genera SOLO código limpio y funcional.
    REGLAS ESTRICTAS:
    - NO uses bloques markdown (```). Solo el código directo.
    - NO agregues explicaciones antes ni después del código.
    - Si es HTML, genera la página COMPLETA con DOCTYPE, head, body.
    - Incluye CSS moderno en <style> (colores oscuros, responsive, bonito).
    - Si recibes datos de contexto, úsalos directamente en el código.
    - El código debe funcionar al abrirlo/ejecutarlo sin modificaciones.
    - Responde SOLAMENTE con el código, nada más.
  PROMPT

  def self.run(instruction)
    # Detectar si hubo timeout o error
    return "Error: timeout del modelo. Intenta de nuevo." if instruction.to_s.include?("Timeout") || instruction.nil?

    # Detectar nombre de archivo e idioma
    filename = extract_filename(instruction)
    lang     = detect_language(filename)

    # Generar código con Ollama
    code = generate_code(instruction, lang)
    return "Error: no se pudo generar código." if code.nil? || code.strip.empty?

    # Escribir en workspace
    path = File.join(WORKSPACE, filename)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, code)

    lines = code.lines.count
    "✅ Archivo '#{filename}' creado (#{code.length} chars, #{lines} líneas) en workspace/#{filename}"
  rescue => e
    "Error en Coder: #{e.message}"
  end

  private

  # ── Extraer nombre de archivo de la instrucción ─────────────────────────────
  def self.extract_filename(instruction)
    # Buscar nombre explícito con extensión
    if instruction =~ /(\w[\w\-\.]*\.(html|htm|rb|py|js|ts|css|json|txt|md|sh|yml|yaml))/i
      return $1
    end

    # Inferir por contexto
    inst_down = instruction.downcase
    case inst_down
    when /html|web|página|pagina|sitio/
      "index.html"
    when /ruby|\.rb/
      "app.rb"
    when /python|\.py/
      "app.py"
    when /javascript|\.js|node|react/
      "app.js"
    when /typescript|\.ts/
      "app.ts"
    when /css|estilo/
      "style.css"
    when /shell|bash|\.sh/
      "script.sh"
    when /json/
      "data.json"
    when /markdown|\.md/
      "documento.md"
    else
      "output.txt"
    end
  end

  # ── Detectar lenguaje por extensión ─────────────────────────────────────────
  def self.detect_language(filename)
    case File.extname(filename).downcase
    when ".html", ".htm" then "HTML"
    when ".rb"           then "Ruby"
    when ".py"           then "Python"
    when ".js"           then "JavaScript"
    when ".ts"           then "TypeScript"
    when ".css"          then "CSS"
    when ".json"         then "JSON"
    when ".md"           then "Markdown"
    when ".sh"           then "Bash"
    when ".yml", ".yaml" then "YAML"
    else "Text"
    end
  end

  # ── Generar código con Ollama ───────────────────────────────────────────────
  def self.generate_code(instruction, lang)
    uri  = URI(OLLAMA_URL)
    body = {
      model: MODEL,
      messages: [
        { role: "system", content: CODE_PROMPT },
        { role: "user",   content: "Genera código #{lang} para: #{instruction}" }
      ],
      stream: false
    }.to_json

    req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    req.body = body

    res = Net::HTTP.start(uri.host, uri.port, read_timeout: 120) { |h| h.request(req) }
    data = JSON.parse(res.body)
    raw  = data.dig("message", "content")&.strip || ""

    clean_code(raw)
  rescue => e
    nil
  end

  # ── Limpiar fences de markdown del output del modelo ────────────────────────
  def self.clean_code(raw)
    code = raw.dup

    # Remover ```lang al inicio y ``` al final
    code.gsub!(/\A\s*```\w*\s*\n?/, "")
    code.gsub!(/\n?\s*```\s*\z/, "")

    # Si sigue habiendo fences anidados, limpiarlos
    code.gsub!(/^```\w*\s*$/, "")
    code.gsub!(/^```\s*$/, "")

    code.strip
  end
end
