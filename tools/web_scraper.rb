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
    return html unless html

    content = parse_content(html, query)
    return "Error: no pude extraer contenido de #{url}" unless content

    # Si hay más de 500 caracteres, resumir con Ollama
    if content.length > 500 && !query.to_s.include?("scraping") && !query.to_s.include?("extraer")
      content = summarize_content(content, query)
    end

    content
  rescue => e
    "Error en WebScraper: #{e.message}"
  end

  private

  def self.extract_url(query)
    url = query.to_s.strip
    url = "https://#{url}" unless url =~ /\Ahttps?:\/\//
    url
  end

  def self.valid_url?(url)
    uri = URI.parse(url)
    uri.is_a?(URI::HTTP) && !uri.host.nil?
  rescue URI::InvalidURIError
    false
  end

  def self.fetch_html(url)
    uri = URI.parse(url)
    Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", read_timeout: 30) do |http|
      req = Net::HTTP::Get.new(uri.request_uri, "User-Agent" => "Mozilla/5.0")
      res = http.request(req)
      res.body
    end
  rescue => e
    "Error fetching #{url}: #{e.message}"
  end

  def self.parse_content(html, query)
    doc = Nokogiri::HTML(html)

    title = doc.css("title").text.strip

    main_content = doc.css("article, main, [role='main'], .content, #content").text.strip
    main_content = doc.css("body").text.strip if main_content.empty?

    content = main_content.gsub(/\s+/, " ").strip

    if query.to_s.length > 10
      query_words = query.to_s.downcase.split.grep(&:itself).first(3)
      query_words.each do |word|
        nodes = doc.css("*").select { |n| n.text.to_s.downcase.include?(word) }
        if nodes.any?
          content = nodes.map { |n| n.text.strip }.reject(&:empty?).join(" | ")
          break
        end
      end
    end

    "#{title}\n\n#{content[0..3000]}"
  rescue => e
    "Error parsing content: #{e.message}"
  end

  def self.summarize_content(content, query)
    system_prompt = <<~PROMPT
      Eres un asistente que resume contenido web de forma concisa.
      Del contenido dado, extrae la información más relevante relacionada con: #{query}
      Responde en español, máximo 500 caracteres.
    PROMPT

    raw = ask_llm(content, system_prompt)
    raw.dig("message", "content") || content[0..500]
  rescue => e
    content[0..500]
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
