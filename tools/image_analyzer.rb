#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

# Tool: ImageAnalyzer
# Analiza imágenes usando el modelo GLM-OCR de Ollama.
# Detecta screenshots, diagramas, fotos de código, etc.
class ImageAnalyzer
  OLLAMA_URL = "http://localhost:11434/api/chat"
  MODEL      = "glm-ocr:latest"

  def self.run(query)
    image_path = find_image(query)
    return "Error: no encontré ninguna imagen en el proyecto." unless image_path

    base64 = encode_image(image_path)
    return "Error: no pude codificar la imagen." unless base64

    analysis = analyze_image(base64, query)
    analysis
  rescue => e
    "Error en ImageAnalyzer: #{e.message}"
  end

  private

  def self.find_image(query)
    search_terms = query.downcase.split.grep(&:itself).first(3).map { |w| "*#{w}*" }
    patterns = search_terms.empty? ? ["*.png", "*.jpg", "*.jpeg", "*.gif", "*.webp"] : search_terms.map { |t| "*#{t}*" }

    workspace = File.expand_path(File.join(__dir__, "..", "workspace"))
    patterns.each do |pat|
      matches = Dir.glob(File.join(workspace, "**", pat), File::FNM_CASEFOLD)
      return matches.first if matches.any?
    end

    # Si no hay match, buscar cualquier imagen
    all = Dir.glob(File.join(workspace, "**", "*.{png,jpg,jpeg,gif,webp}"), File::FNM_CASEFOLD)
    all.first
  end

  def self.encode_image(path)
    File.read(path)
  rescue => e
    nil
  end

  def self.analyze_image(base64, query)
    system_prompt = <<~PROMPT
      Eres un analista de imágenes experto. Describe lo que ves en la imagen con precisión.
      Si es código, explica qué hace. Si es una interfaz, describe sus elementos.
      Si es un diagrama, explica su estructura. Si es una foto, describe lo relevante.
      Responde en español, de forma concisa y directa.
    PROMPT

    uri  = URI(OLLAMA_URL)
    body = {
      model: MODEL,
      messages: [
        { role: "system", content: system_prompt },
        { role: "user",   content: [
          { type: "image_url", image_url: { url: "data:image/png;base64,#{Base64.strict_encode64(base64)}" } },
          { type: "text",     text:     "Pregunta: #{query}" }
        ] }
      ],
      stream: false
    }.to_json

    req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    req.body = body

    res = Net::HTTP.start(uri.host, uri.port, read_timeout: 120) { |h| h.request(req) }
    data = JSON.parse(res.body)
    data.dig("message", "content") || "Sin respuesta del modelo."
  rescue => e
    "Error analizando imagen: #{e.message}"
  end
end
