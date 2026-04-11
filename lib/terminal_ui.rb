#!/usr/bin/env ruby
# frozen_string_literal: true

# Terminal UI module — estilo cyberpunk/hacker para Loica
# Toda la salida de la aplicación pasa por aquí.
module TerminalUI
  # ── Colores ANSI ────────────────────────────────────────────────────────────
  RESET   = "\e[0m"
  BOLD    = "\e[1m"
  DIM     = "\e[2m"
  GREEN   = "\e[38;5;46m"    # verde matrix
  CYAN    = "\e[38;5;51m"    # cyan brillante
  YELLOW  = "\e[38;5;226m"   # amarillo
  RED     = "\e[38;5;196m"   # rojo
  GRAY    = "\e[38;5;240m"   # gris oscuro
  LGRAY   = "\e[38;5;245m"   # gris claro
  MAGENTA = "\e[38;5;201m"   # magenta
  WHITE   = "\e[38;5;255m"   # blanco brillante
  BG_DARK = "\e[48;5;233m"   # fondo oscuro

  # Prefijos de estado
  ARROW  = "▸"
  DOT    = "◉"
  CHECK  = "✓"
  CROSS  = "✗"
  GEAR   = "⚙"
  BOLT   = "⚡"
  SEARCH = "🔍"
  BRAIN  = "🧠"
  PLUG   = "🔌"
  SPARK  = "✦"

  @start_time = nil
  @step_count = 0

  class << self
    # ── Banner de inicio ────────────────────────────────────────────────────
    def banner
      puts ""
      puts "#{GREEN}#{BOLD}  ╔═══════════════════════════════════════════════╗#{RESET}"
      puts "#{GREEN}#{BOLD}  ║#{RESET}#{CYAN}#{BOLD}   🐦 L O I C A  v2.0 #{RESET}#{DIM}— agente autónomo #{RESET}#{GREEN}#{BOLD}   ║#{RESET}"
      puts "#{GREEN}#{BOLD}  ╚═══════════════════════════════════════════════╝#{RESET}"
      puts "#{GRAY}  ┌ gemma3:4b │ tools dinámicas │ memoria persistente ┐#{RESET}"
      puts "#{GRAY}  └ escribe #{WHITE}'salir'#{GRAY} para terminar ─────────────────────┘#{RESET}"
      puts ""
    end

    # ── Prompt del usuario ──────────────────────────────────────────────────
    def prompt
      print "#{GREEN}#{BOLD}  ❯ #{RESET}"
    end

    # ── Inicia bloque de procesamiento ──────────────────────────────────────
    def begin_processing
      @start_time = Time.now
      @step_count = 0
      puts ""
      puts "#{GRAY}  ┌─#{DIM}─── procesando ───────────────────────────────────#{RESET}"
    end

    # ── Log de paso del agente ──────────────────────────────────────────────
    def step(icon, message, detail = nil)
      @step_count += 1
      elapsed = Time.now - (@start_time || Time.now)
      time_str = format("%05.2f", elapsed)

      line = "#{GRAY}  │ #{GREEN}#{time_str}#{GRAY} #{icon} #{LGRAY}#{message}#{RESET}"
      line += "  #{DIM}#{detail}#{RESET}" if detail
      puts line
    end

    # ── Step con resultado exitoso ──────────────────────────────────────────
    def step_ok(message, detail = nil)
      step("#{GREEN}#{CHECK}#{RESET}", message, detail)
    end

    # ── Step con fallo ──────────────────────────────────────────────────────
    def step_fail(message, detail = nil)
      step("#{RED}#{CROSS}#{RESET}", message, detail)
    end

    # ── Step de trabajo en progreso ─────────────────────────────────────────
    def step_work(message, detail = nil)
      step("#{CYAN}#{ARROW}#{RESET}", message, detail)
    end

    # ── Step de herramienta ─────────────────────────────────────────────────
    def step_tool(message, detail = nil)
      step("#{YELLOW}#{GEAR}#{RESET}", message, detail)
    end

    # ── Step de descubrimiento ──────────────────────────────────────────────
    def step_discover(message, detail = nil)
      step("#{MAGENTA}#{BOLT}#{RESET}", message, detail)
    end

    # ── Cierra bloque de procesamiento ──────────────────────────────────────
    def end_processing
      elapsed = Time.now - (@start_time || Time.now)
      time_str = format("%.1f", elapsed)
      puts "#{GRAY}  └─#{DIM}─── #{@step_count} pasos en #{time_str}s ───────────────────────────#{RESET}"
      puts ""
    end

    # ── Muestra respuesta del agente (header) ───────────────────────────────
    def response_start
      print "#{CYAN}#{BOLD}  Loica#{RESET}#{GRAY}:#{RESET} "
    end

    # ── Token de streaming ──────────────────────────────────────────────────
    def response_token(token)
      print "#{WHITE}#{token}#{RESET}"
    end

    # ── Fin de respuesta ────────────────────────────────────────────────────
    def response_end
      puts ""
      puts ""
    end

    # ── Mensaje de error ────────────────────────────────────────────────────
    def error(message)
      puts "#{RED}  ⚠ #{message}#{RESET}"
      puts ""
    end

    # ── Mensaje del sistema ─────────────────────────────────────────────────
    def system_msg(message)
      puts "#{GRAY}  #{DIM}#{message}#{RESET}"
    end

    # ── Despedida ───────────────────────────────────────────────────────────
    def goodbye
      puts "#{GRAY}  #{DIM}Hasta luego. 🐦#{RESET}"
      puts ""
    end

    # ── Spinner que NO borra líneas (corre en su propia línea) ─────────────
    # Devuelve un objeto para detenerlo con spinner.stop
    def spinner(label)
      SpinnerHandle.new(label)
    end
  end

  # ── Spinner handle ────────────────────────────────────────────────────────
  class SpinnerHandle
    FRAMES = %w[⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏].freeze

    def initialize(label)
      @label = label
      @done  = false
      @thread = Thread.new do
        i = 0
        while !@done
          elapsed = Time.now - (TerminalUI.instance_variable_get(:@start_time) || Time.now)
          time_str = format("%05.2f", elapsed)
          print "\r#{TerminalUI::GRAY}  │ #{TerminalUI::GREEN}#{time_str}#{TerminalUI::GRAY} #{TerminalUI::CYAN}#{FRAMES[i % FRAMES.length]}#{TerminalUI::RESET} #{TerminalUI::LGRAY}#{@label}...#{TerminalUI::RESET}    "
          sleep 0.1
          i += 1
        end
        # Limpiar la línea del spinner y mover cursor al inicio
        print "\r\e[K"
      end
    end

    def stop(final_message = nil)
      @done = true
      @thread.join
      # Si hay mensaje final, mostrarlo como step
      TerminalUI.step_ok(final_message) if final_message
    end
  end
end
