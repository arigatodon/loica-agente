#!/usr/bin/env ruby
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require "fileutils"

# Logger persistente de todas las interacciones del agente.
# Guarda: timestamp, input del usuario, tool usada, argumento, resultado, duración.
class AgentLogger
  LOG_DIR  = File.join(__dir__, "..", "log")
  LOG_FILE = File.join(LOG_DIR, "agent.log")

  def initialize
    ensure_log_dir
  end

  # ── Loguear inicio de interacción ──────────────────────────────────────────
  def log_start(user_input, session_id = nil)
    @current = {
      session: session_id || Time.now.to_i,
      timestamp: Time.now.iso8601,
      user_input: user_input,
      steps: []
    }
  end

  # ── Loguear un paso (tool ejecutada) ───────────────────────────────────────
  def log_step(tool:, argument:, result:, duration_ms:, status: "ok")
    @current[:steps] << {
      tool: tool,
      argument: argument,
      result_preview: result.to_s[0..500],
      duration_ms: duration_ms,
      status: status,
      logged_at: Time.now.iso8601
    }
  end

  # ── Loguear error ───────────────────────────────────────────────────────────
  def log_error(tool:, error:, duration_ms:)
    @current[:steps] << {
      tool: tool,
      error: error,
      duration_ms: duration_ms,
      status: "error",
      logged_at: Time.now.iso8601
    }
  end

  # ── Loguear fin de interacción y flush a disco ──────────────────────────────
  def log_end(final_response:, total_ms:)
    @current[:final_response_preview] = final_response.to_s[0..1000]
    @current[:total_duration_ms] = total_ms
    @current[:completed_at] = Time.now.iso8601

    File.open(LOG_FILE, "a") { |f| f.puts(JSON.generate(@current) + "\n") }
  rescue => e
    puts "\e[31m[logger] No pude escribir log: #{e.message}\e[0m"
  end

  # ── Mostrar logs recientes ─────────────────────────────────────────────────
  def show_recent(count: 10)
    return "No hay logs." unless File.exist?(LOG_FILE)

    lines = File.readlines(LOG_FILE).last(count)
    lines.map.with_index do |line, i|
      entry = JSON.parse(line)
      steps = entry["steps"].map { |s| "#{s["tool"]}(#{s["status"]})" }.join(" → ")
      "[#{entry['timestamp']}] #{entry['user_input'][0..50]} | #{steps}"
    end.join("\n")
  rescue => e
    "Error leyendo logs: #{e.message}"
  end

  private

  def ensure_log_dir
    FileUtils.mkdir_p(LOG_DIR) unless Dir.exist?(LOG_DIR)
    File.write(LOG_FILE, "") unless File.exist?(LOG_FILE)
  end
end
