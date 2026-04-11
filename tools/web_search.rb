#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

# Tool: WebSearch
# Búsqueda web vía DuckDuckGo Instant Answer API (sin clave).
# Reemplaza run() con cualquier otra API si necesitas más potencia.
class WebSearch
  API_URL = "https://api.duckduckgo.com/"

  def self.run(query)
    uri = URI(API_URL)
    uri.query = URI.encode_www_form(q: query, format: "json", no_redirect: "1", no_html: "1")

    res = Net::HTTP.get_response(uri)
    data = JSON.parse(res.body)

    abstract  = data["AbstractText"]&.strip
    answer    = data["Answer"]&.strip
    related   = data["RelatedTopics"]&.first&.dig("Text")&.strip

    result = answer.to_s.empty? ? nil : answer
    result ||= abstract.to_s.empty? ? nil : abstract
    result ||= related.to_s.empty? ? nil : related
    result || "No encontré resultados inmediatos para '#{query}'. Intenta reformular la búsqueda."
  rescue => e
    "Error al buscar '#{query}': #{e.message}"
  end
end
