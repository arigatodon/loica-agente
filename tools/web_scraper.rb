#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "nokogiri"

# Tool: WebScraper
# Obtiene y procesa contenido web usando Nokogiri + Open-URI.
# Puede usar Ollama para resumir o extraer información específica.
class WebScraper
  OLLAMA_URL = "http://localhost:11434/api/chat"
  MODEL      = "gemma3:4b"

  def self.run(query)
    url = extract_url(query)
    return "Error: no pude extraer una URL válida de '#{query}'" unless valid_url?(url)

    html = fetch_html(url)
    return html unless html && html.size > 100

    content = parse_content(html, query)
    return "Error: no pude extraer contenido de #{url}" unless content

    # Siempre resumir con Ollama si el contenido es largo
    if content.length > 300
      content = summarize_content(content, query)
    end

    content
  rescue => e
    "Error en WebScraper: #{e.message}"
  end

  private

  # ── Extraer URL de texto libre ──────────────────────────────────────────────
  def self.extract_url(text)
    text = text.to_s.strip

    # 1. Buscar URL completa con esquema
    m = text.match(%r{https?://[\w\-\.]+(?::\d+)?(/[\w\-\./\?\=\&\%\$#~]*)?})
    return m[0] if m

    # 2. Buscar dominio tipo "www.cartagenarural.cl"
    m = text.match(%r{(?:www\.)?([\w\-]+(?:\.[\w\-]+)+)(?:/\S*)?}i)
    return "https://#{$1}" if $1

    nil
  end

  def self.valid_url?(url)
    return false if url.nil? || url.empty?
    uri = URI.parse(url)
    uri.is_a?(URI::HTTP) && !uri.host.nil? && uri.host.include?(".")
  rescue URI::InvalidURIError
    false
  end

  def self.fetch_html(url)
    uri = URI.parse(url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.read_timeout = 30
    req = Net::HTTP::Get.new(uri.request_uri, "User-Agent" => "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36")
    res = http.request(req)
    res.body
  rescue OpenSSL::SSL::SSLError
    http = Net::HTTP.new(uri.host, uri.port)
    http.read_timeout = 30
    req = Net::HTTP::Get.new(uri.request_uri, "User-Agent" => "Mozilla/5.0")
    res = http.request(req)
    res.body
  rescue => e
    "Error fetching #{url}: #{e.message}"
  end

  def self.parse_content(html, query)
    doc = Nokogiri::HTML(html)

    title = doc.css("title").text.strip.gsub(/\s+/, " ").strip
    description = doc.at_css("meta[name='description']")&.[]("content").to_s.strip
    headers = doc.css("h1, h2, h3").map { |h| h.text.strip.gsub(/\s+/, " ") }.reject(&:empty?).first(10)
    main_content = doc.css("article, main, [role='main'], .content, #content, .main").text.strip
    main_content = doc.css("body").text.strip if main_content.empty?

    content = main_content.gsub(/\s+/, " ").strip

    parts = []
    parts << "Título: #{title}" unless title.empty?
    parts << "Descripción: #{description}" unless description.empty?
    parts << "Headers: #{headers.join(' | ')}" unless headers.empty?
    parts << "Contenido: #{content[0..4000]}"

    parts.join("\n\n")
  rescue => e
    "Error parsing content: #{e.message}"
  end

  def self.summarize_content(content, query)
    system_prompt = <<~PROMPT
      Eres un asistente que extrae información específica de páginas web.
      Pregunta del usuario: "#{query}"
      Del contenido web dado, extrae SOLO la información relevante a la pregunta.
      Responde en español, de forma concisa y directa. Máximo 600 caracteres.
      Si no encuentras info relevante, indica qué temas sí están disponibles.
    PROMPT

    raw = ask_llm(content, system_prompt)
    raw.dig("message", "content") || content[0..600]
  rescue => e
    content[0..600]
  end

  def self.ask_llm(content, system_prompt)
    uri  = URI(OLLAMA_URL)
    body = {
      model: MODEL,
      messages: [
        { role: "system", content: system_prompt },
        { role: "user",   content: "Contenido: #{content[0..4000]}" }
      ],
      stream: false
    }.to_json

    req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    req.body = body

    res = Net::HTTP.start(uri.host, uri.port, read_timeout: 120) { |h| h.request(req) }
    JSON.parse(res.body)
  rescue => e
    {}
  end
end
