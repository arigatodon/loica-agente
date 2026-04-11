#!/usr/bin/env ruby
# frozen_string_literal: true

require "time"

# Tool: Datetime
# Devuelve información sobre la fecha y hora actual.
class Datetime
  DIAS   = %w[domingo lunes martes miércoles jueves viernes sábado].freeze
  MESES  = %w[enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre].freeze

  def self.run(query = "")
    now   = Time.now
    dia   = DIAS[now.wday]
    mes   = MESES[now.month - 1]
    query = query.downcase

    case query
    when /hora/
      "Son las #{now.strftime("%H:%M")} (#{Time.now.zone})."
    when /dia de la semana|día de la semana/
      "Hoy es #{dia}."
    when /año/
      "Estamos en el año #{now.year}."
    else
      "Hoy es #{dia} #{now.day} de #{mes} de #{now.year}, son las #{now.strftime("%H:%M")} (#{now.zone})."
    end
  end
end
