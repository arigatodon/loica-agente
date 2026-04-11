#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

# Tool: WebSearch
# Búsqueda web con múltiples backends gratuitos.
# Intenta: Wikipedia ES → DuckDuckGo HTML → DuckDuckGo API (fallback).
class WebSearch
  # ── Punto de entrada ────────────────────────────────────────────────────────
  def self.run(query)
    puts "\e[90m[web_search] Buscando: #{query}\e[0m"

    # Backend 1: Wikipedia en español
    result = try_wikipedia(query)
    if result
      puts "\e[90m[web_search] ✓ Resultado de Wikipedia\e[0m"
      return result
    end

    # Backend 2: Wikipedia en inglés
    result = try_wikipedia(query, lang: "en")
    if result
      puts "\e[90m[web_search] ✓ Resultado de Wikipedia (EN)\e[0m"
      return result
    end

    # Backend 3: DuckDuckGo Instant Answer API
    result = try_duckduckgo_api(query)
    if result
      puts "\e[90m[web_search] ✓ Resultado de DuckDuckGo API\e[0m"
      return result
    end

    # Backend 4: DuckDuckGo HTML scraping ligero
    result = try_duckduckgo_html(query)
    if result
      puts "\e[90m[web_search] ✓ Resultado de DuckDuckGo HTML\e[0m"
      return result
    end

    "No encontré resultados para '#{query}'. Intenta reformular la búsqueda con más contexto."
  rescue => e
    "Error al buscar '#{query}': #{e.message}"
  end

  private

  # ── Wikipedia API (español por defecto) ─────────────────────────────────────
  def self.try_wikipedia(query, lang: "es")
    # Paso 1: buscar título
    search_uri = URI("https://#{lang}.wikipedia.org/w/api.php")
    search_uri.query = URI.encode_www_form(
      action: "query",
      list:   "search",
      srsearch: query,
      srlimit: 1,
      format: "json"
    )

    req = Net::HTTP::Get.new(search_uri)
    req["User-Agent"] = "loica-agent/2.0"
    res = Net::HTTP.start(search_uri.host, search_uri.port, use_ssl: true, read_timeout: 10) { |h| h.request(req) }
    search_data = JSON.parse(res.body)

    results = search_data.dig("query", "search")
    return nil if results.nil? || results.empty?

    title = results.first["title"]

    # Paso 2: obtener extracto del artículo
    extract_uri = URI("https://#{lang}.wikipedia.org/w/api.php")
    extract_uri.query = URI.encode_www_form(
      action:      "query",
      titles:      title,
      prop:        "extracts",
      exintro:     true,
      explaintext: true,
      format:      "json"
    )

    req2 = Net::HTTP::Get.new(extract_uri)
    req2["User-Agent"] = "loica-agent/2.0"
    res2 = Net::HTTP.start(extract_uri.host, extract_uri.port, use_ssl: true, read_timeout: 10) { |h| h.request(req2) }
    extract_data = JSON.parse(res2.body)

    pages = extract_data.dig("query", "pages")
    return nil unless pages

    page = pages.values.first
    extract = page["extract"]&.strip
    return nil if extract.nil? || extract.empty? || extract.length < 20

    # Limitar longitud para no saturar el contexto del modelo
    extract.length > 1500 ? extract[0..1500] + "..." : extract
  rescue => e
    puts "\e[90m[web_search] Wikipedia #{lang} error: #{e.message}\e[0m"
    nil
  end

  # ── DuckDuckGo Instant Answer API ───────────────────────────────────────────
  def self.try_duckduckgo_api(query)
    uri = URI("https://api.duckduckgo.com/")
    uri.query = URI.encode_www_form(q: query, format: "json", no_redirect: "1", no_html: "1")

    res = Net::HTTP.get_response(uri)
    data = JSON.parse(res.body)

    abstract  = data["AbstractText"]&.strip
    answer    = data["Answer"]&.strip
    related   = data["RelatedTopics"]&.first&.dig("Text")&.strip

    result = answer.to_s.empty? ? nil : answer
    result ||= abstract.to_s.empty? ? nil : abstract
    result ||= related.to_s.empty? ? nil : related
    result
  rescue => e
    puts "\e[90m[web_search] DuckDuckGo API error: #{e.message}\e[0m"
    nil
  end

  # ── DuckDuckGo HTML scraping ligero ─────────────────────────────────────────
  def self.try_duckduckgo_html(query)
    uri = URI("https://html.duckduckgo.com/html/")

    req = Net::HTTP::Post.new(uri)
    req["User-Agent"] = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"
    req.set_form_data(q: query)

    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 10) { |h| h.request(req) }
    html = res.body.force_encoding("UTF-8")

    # Extraer snippets de los resultados
    snippets = html.scan(/<a class="result__snippet"[^>]*>(.*?)<\/a>/m)
                   .flatten
                   .map { |s| s.gsub(/<[^>]+>/, "").strip }
                   .reject(&:empty?)
                   .first(3)

    return nil if snippets.empty?

    snippets.join(" | ")
  rescue => e
    puts "\e[90m[web_search] DuckDuckGo HTML error: #{e.message}\e[0m"
    nil
  end
end
