#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

# Tool: Seismograph
# Obtiene los últimos sismos reportados por la API de Gael.
# https://api.gael.cloud/general/public/sismos
class Seismograph
  API_URL = "https://api.gael.cloud/general/public/sismos"

  def self.run(query = "")
    data = fetch_sismos
    return data unless data.is_a?(Array) && data.any?

    # Si hay query (magnitud, ubicación), filtrar
    if query.to_s.length > 2
      data = filter_sismos(data, query)
    end

    format_sismos(data)
  rescue => e
    "Error en Seismograph: #{e.message}"
  end

  private

  def self.fetch_sismos
    uri = URI(API_URL)
    req = Net::HTTP::Get.new(uri, "User-Agent" => "loica-agent/2.0")
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 30) { |h| h.request(req) }
    JSON.parse(res.body)
  rescue => e
    "Error fetching sismos: #{e.message}"
  end

  def self.filter_sismos(data, query)
    q = query.to_s.downcase
    data.select do |s|
      m = s.dig("magnitud", "valor").to_s
      ref = s.dig("refGeografica", "valor").to_s.downcase
      m.include?(q) || ref.include?(q)
    end
  end

  def self.format_sismos(data)
    return "No hay sismos disponibles." unless data.any?

    lines = data.first(20).map.with_index do |s, i|
      fecha  = s.dig("fecha", "valor") || "?"
      hora   = s.dig("hora", "valor") || "?"
      magn   = s.dig("magnitud", "valor") || "?"
      prof   = s.dig("profundidad", "valor") || "?"
      ref    = s.dig("refGeografica", "valor") || "?"

      "#{i + 1}. #{fecha} #{hora} | M#{magn} | #{prof}km | #{ref}"
    end

    "Últimos sismos en Chile:\n\n" + lines.join("\n")
  end
end
