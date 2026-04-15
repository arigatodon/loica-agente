#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/orchestrator"

TerminalUI.banner

orchestrator = Orchestrator.new
history = []

loop do
  TerminalUI.prompt
  input = gets&.chomp&.strip
  break if input.nil? || input.downcase == "salir"
  next if input.empty?

  # ── Slash commands ────────────────────────────────────────────────────────
  case input.downcase
  when "/exit", "/salir", "/quit"
    break

  when "/tools", "/herramientas"
    show_tools(orchestrator)
    next

  when "/help", "/ayuda"
    show_help
    next

  when "/workspace", "/ws"
    show_workspace
    next

  when "/memory", "/recuerdos"
    show_memory(orchestrator)
    next

  when "/problems", "/problemas"
    show_problems(orchestrator)
    next

  when "/logs", "/log"
    show_logs(orchestrator)
    next

  when "/soul", "/alma"
    show_soul
    next

  when "/clear", "/limpiar"
    system("clear") || system("cls")
    TerminalUI.banner
    next
  end

  # ── Comandos con argumentos ─────────────────────────────────────────────────
  if input.downcase == "/model" || input.downcase == "/modelo"
    show_models(orchestrator)
  elsif input.downcase.start_with?("/model ") || input.downcase.start_with?("/modelo ")
    select_model(orchestrator, input)
  else
    # ── Chat normal ───────────────────────────────────────────────────────────
    history << { role: "user", content: input }
    response = orchestrator.chat(input, history)
    history << { role: "assistant", content: response.to_s }
  end
end

# Guardar resumen al cerrar
if history.length >= 2
  orchestrator.summarize_session(history)
end

TerminalUI.goodbye

# ══════════════════════════════════════════════════════════════════════════════
# Funciones de los slash commands
# ══════════════════════════════════════════════════════════════════════════════

BEGIN {
  def show_tools(orchestrator)
    tools = orchestrator.list_tools
    puts ""
    puts "  \e[38;5;51m\e[1m  Herramientas disponibles (#{tools.length})\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"
    tools.each do |t|
      puts "  \e[38;5;46m  ⚙ #{t["name"]}\e[0m \e[38;5;240m→\e[0m \e[38;5;245m#{t["description"]}\e[0m"
      puts "    \e[38;5;240m  archivo: #{t["file"]}\e[0m"
    end
    puts ""
  end

  def show_help
    puts ""
    puts "  \e[38;5;51m\e[1m  Comandos disponibles\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"
    commands = {
      "/help"      => "Muestra esta ayuda",
      "/tools"     => "Lista herramientas disponibles",
      "/workspace" => "Lista archivos en el workspace",
      "/memory"    => "Muestra recuerdos recientes",
      "/problems"  => "Muestra problemas registrados",
      "/soul"      => "Muestra la personalidad del agente",
      "/model"     => "Ver y cambiar modelo de Ollama",
      "/clear"     => "Limpia la pantalla",
      "/exit"      => "Salir del agente"
    }
    commands.each do |cmd, desc|
      puts "  \e[38;5;46m  #{cmd.ljust(14)}\e[0m \e[38;5;245m#{desc}\e[0m"
    end
    puts ""
    puts "  \e[38;5;240m  También puedes escribir 'salir' para terminar.\e[0m"
    puts ""
  end

  def show_workspace
    ws_path = File.join(__dir__, "workspace")
    puts ""
    puts "  \e[38;5;51m\e[1m  Workspace\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"

    unless Dir.exist?(ws_path)
      puts "  \e[38;5;245m  (vacío)\e[0m"
      puts ""
      return
    end

    entries = Dir.glob(File.join(ws_path, "**", "*")).sort
    if entries.empty? || entries.all? { |e| File.basename(e) == ".gitkeep" }
      puts "  \e[38;5;245m  (vacío)\e[0m"
    else
      entries.each do |entry|
        next if File.basename(entry) == ".gitkeep"
        rel = entry.sub(ws_path + "/", "")
        if File.directory?(entry)
          puts "  \e[38;5;46m  📁 #{rel}/\e[0m"
        else
          size = File.size(entry)
          human = size < 1024 ? "#{size}B" : "#{(size / 1024.0).round(1)}KB"
          puts "  \e[38;5;245m  📄 #{rel} (#{human})\e[0m"
        end
      end
    end
    puts ""
  end

  def show_memory(orchestrator)
    mem = orchestrator.memory
    content = mem.recent_memories(1500)
    puts ""
    puts "  \e[38;5;51m\e[1m  Recuerdos recientes\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"
    if content.strip.empty? || content.strip == "# Recuerdos — Historial de Conversaciones 💭"
      puts "  \e[38;5;245m  (sin recuerdos aún)\e[0m"
    else
      content.lines.each { |l| puts "  \e[38;5;245m  #{l.rstrip}\e[0m" }
    end
    puts ""
  end

  def show_problems(orchestrator)
    mem = orchestrator.memory
    content = mem.recent_problems(1500)
    puts ""
    puts "  \e[38;5;51m\e[1m  Problemas registrados\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"
    if content.strip.empty? || content.include?("---") && content.lines.count <= 5
      puts "  \e[38;5;245m  (sin problemas registrados)\e[0m"
    else
      content.lines.each { |l| puts "  \e[38;5;245m  #{l.rstrip}\e[0m" }
    end
    puts ""
  end

  def show_soul
    soul_path = File.join(__dir__, "memory", "soul.md")
    puts ""
    puts "  \e[38;5;51m\e[1m  Alma del Agente\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"
    if File.exist?(soul_path)
      File.readlines(soul_path).each { |l| puts "  \e[38;5;245m  #{l.rstrip}\e[0m" }
    else
      puts "  \e[38;5;245m  (archivo soul.md no encontrado)\e[0m"
    end
    puts ""
  end

  def show_models(orchestrator)
    puts ""
    puts "  \e[38;5;51m\e[1m  Modelos de Ollama\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"

    models = orchestrator.list_ollama_models
    if models.empty?
      puts "  \e[38;5;245m  No se pudo obtener lista de modelos.\e[0m"
      puts "  \e[38;5;245m  Asegúrate de que Ollama esté corriendo.\e[0m"
    else
      current = orchestrator.current_main_model
      puts "  \e[38;5;240m  Modelo actual: \e[38;5;46m#{current}\e[0m"
      puts ""
      models.each_with_index do |m, i|
        name = m['name'] || m['model'] || 'desconocido'
        selected = name == current ? " \e[38;5;46m★\e[0m" : ""
        puts "  \e[38;5;51m#{i + 1}.\e[0m \e[38;5;245m#{name}#{selected}\e[0m"
      end
      puts ""
      puts "  \e[38;5;240m  Escribe /model <número> para cambiar\e[0m"
    end
    puts ""
  end

  def select_model(orchestrator, input)
    parts = input.split
    idx = parts[1].to_i - 1
    if idx < 0
      puts ""
      puts "  \e[38;5;196m  Uso: /model <número>\e[0m"
      puts ""
      return
    end

    models = orchestrator.list_ollama_models
    if idx >= models.length
      puts ""
      puts "  \e[38;5;196m  Número fuera de rango (#{models.length} modelos)\e[0m"
      puts ""
      return
    end

    model_name = models[idx]['name'] || models[idx]['model']
    orchestrator.set_model(model_name)
    puts ""
  end

  def show_logs(orchestrator)
    logger = orchestrator.logger
    puts ""
    puts "  \e[38;5;51m\e[1m  Logs recientes\e[0m"
    puts "  \e[38;5;240m  ─────────────────────────────────────\e[0m"
    puts logger.show_recent(5)
    puts ""
  end
}
