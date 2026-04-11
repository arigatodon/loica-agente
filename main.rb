#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "orchestrator"

puts "\e[36m╔══════════════════════════════════════╗"
puts "║   Agente Ruby — gemma3:4b + tools    ║"
puts "╚══════════════════════════════════════╝\e[0m"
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
  puts "\e[34mAgente:\e[0m #{response}\n\n"
  history << { role: "assistant", content: response }
end

puts "\e[90mHasta luego.\e[0m"
