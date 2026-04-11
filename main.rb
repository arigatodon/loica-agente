#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/orchestrator"

puts "\e[36m╔══════════════════════════════════════════╗"
puts "║   🐦 Loica — Agente Ruby + tools v2.0    ║"
puts "╚══════════════════════════════════════════╝\e[0m"
puts "\e[90mEscribe 'salir' para terminar.\e[0m\n\n"

orchestrator = Orchestrator.new
history = []

loop do
  print "\e[32mTú:\e[0m "
  input = gets&.chomp&.strip
  break if input.nil? || input.downcase == "salir"
  next if input.empty?

  history << { role: "user", content: input }
  response = orchestrator.chat(input, history)
  puts "\e[34mLoica:\e[0m #{response}\n\n"
  history << { role: "assistant", content: response }
end

# Guardar resumen de la conversación en recuerdos
if history.length >= 2
  puts "\e[90m[memory] Guardando recuerdos de la sesión...\e[0m"
  orchestrator.summarize_session(history)
end

puts "\e[90mHasta luego. 🐦\e[0m"
