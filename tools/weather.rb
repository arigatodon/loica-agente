#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"

# Tool: Weather
# Clima actual usando Open-Meteo (gratuito, sin API key).
# Geocodifica la ciudad con la API de nominatim (OpenStreetMap).
class Weather
  GEO_URL     = "https://nominatim.openstreetmap.org/search"
  WEATHER_URL = "https://api.open-meteo.com/v1/forecast"

  WMO_CODES = {
    0  => "despejado",
    1  => "mayormente despejado", 2 => "parcialmente nublado", 3 => "nublado",
    45 => "neblina", 48 => "neblina con escarcha",
    51 => "llovizna ligera", 53 => "llovizna moderada", 55 => "llovizna densa",
    61 => "lluvia ligera", 63 => "lluvia moderada", 65 => "lluvia intensa",
    71 => "nieve ligera", 73 => "nieve moderada", 75 => "nieve intensa",
    80 => "chubascos ligeros", 81 => "chubascos moderados", 82 => "chubascos fuertes",
    95 => "tormenta eléctrica", 99 => "tormenta con granizo"
  }.freeze

  def self.run(location)
    lat, lon, display_name = geocode(location)
    return "No encontré la ubicación '#{location}'. Intenta con el nombre de la ciudad en español o inglés." unless lat

    data = fetch_weather(lat, lon)
    return "No pude obtener el clima para #{display_name}." unless data

    current   = data["current"]
    temp      = current["temperature_2m"]
    feels     = current["apparent_temperature"]
    humidity  = current["relative_humidity_2m"]
    wind      = current["wind_speed_10m"]
    code      = current["weather_code"].to_i
    condition = WMO_CODES[code] || "condición #{code}"

    "#{display_name}: #{condition}, #{temp}°C (sensación #{feels}°C), " \
    "humedad #{humidity}%, viento #{wind} km/h."
  rescue => e
    "Error al consultar el clima: #{e.message}"
  end

  def self.geocode(location)
    uri = URI(GEO_URL)
    uri.query = URI.encode_www_form(q: location, format: "json", limit: 1)

    req = Net::HTTP::Get.new(uri)
    req["User-Agent"] = "ruby-agent/1.0"
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 10) { |h| h.request(req) }

    results = JSON.parse(res.body)
    return nil if results.empty?

    r = results.first
    [r["lat"].to_f, r["lon"].to_f, r["display_name"].split(",").first(2).join(", ")]
  end

  def self.fetch_weather(lat, lon)
    uri = URI(WEATHER_URL)
    uri.query = URI.encode_www_form(
      latitude:              lat,
      longitude:             lon,
      current:               "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m",
      wind_speed_unit:       "kmh",
      timezone:              "auto"
    )

    res = Net::HTTP.get_response(uri)
    JSON.parse(res.body)
  end
end
