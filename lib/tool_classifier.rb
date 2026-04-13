#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

# Clasificador híbrido: LLM + keywords como fallback.
# Usa gemma3:4b para clasificar, con fallback a keywords si falla.
class ToolClassifier
  INDEX_FILE       = File.join(__dir__, "..", "config", "tools_index.json")
  OLLAMA_URL      = "http://localhost:11434/api/chat"
  CLASSIFIER_MODEL = "gemma3:4b"
  MIN_LLM_SCORE   = 2

  def initialize
    @index = load_index
  end

  # ── Clasifica: intenta LLM primero, fallback a keywords ──────────────────
  def classify(user_input)
    # Intentar con LLM
    result = classify_with_llm(user_input)
    return result if result

    # Fallback: keyword-based
    classify_with_keywords(user_input)
  end

  # ── LLM-based classification ──────────────────────────────────────────────
  def classify_with_llm(user_input)
    tools_desc = build_tools_description

    prompt = <<~PROMPT
      Eres un clasificador de consultas para un asistente con herramientas.
      Dada la consulta del usuario, decide cuál herramienta usar y qué argumento pasarle.

      HERRAMIENTAS DISPONIBLES:
      #{tools_desc}

      REGLAS:
      - Responde SOLO con JSON válido, nada más.
      - Si ninguna herramienta sirve, responde: {"tool": null, "argument": "<la consulta original>"}
      - El campo "reasoning" es opcional.

      Formato de respuesta:
      {"tool": "NombreTool", "argument": "argumento para la tool"}

      Consulta del usuario: "#{user_input}"
    PROMPT

    raw = ask_llm(prompt)
    parse_llm_response(raw, user_input)
  rescue => e
    puts "\e[33m[classify_with_llm] Fallback a keywords por error: #{e.message}\e[0m"
    nil
  end

  # ── Keyword-based fallback ─────────────────────────────────────────────────
  def classify_with_keywords(user_input)
    input_down = user_input.downcase

    best_match = nil
    best_score = 0

    @index["categories"].each do |category|
      category["tools"].each do |tool|
        score = score_tool(input_down, tool["keywords"])
        if score >= best_score
          best_score = score
          best_match = tool
        end
      end
    end

    return nil if best_score < MIN_LLM_SCORE

    {
      "name" => best_match["name"],
      "file" => best_match["file"],
      "argument" => user_input
    }
  end

  def register_tool(category_name:, tool_name:, tool_file:, keywords:, description:)
    existing = @index["categories"].find { |c| c["name"] == category_name }

    new_tool = {
      "name"        => tool_name,
      "file"        => tool_file,
      "description" => description,
      "keywords"    => keywords
    }

    if existing
      return if existing["tools"].any? { |t| t["name"] == tool_name }
      existing["tools"] << new_tool
    else
      @index["categories"] << { "name" => category_name, "tools" => [new_tool] }
    end

    save_index
    new_tool
  end

  def list_tools
    @index["categories"].flat_map { |c| c["tools"] }
  end

  def reload!
    @index = load_index
  end

  private

  def build_tools_description
    @index["categories"].flat_map { |c|
      c["tools"].map { |t| "- #{t['name']} (#{t['file']}): #{t['description']}" }
    }.join("\n")
  end

  def ask_llm(prompt)
    uri  = URI(OLLAMA_URL)
    body = {
      model: CLASSIFIER_MODEL,
      messages: [
        { role: "system", content: "Eres un clasificador preciso. Respondes SOLO con JSON válido." },
        { role: "user",   content: prompt }
      ],
      stream: false
    }.to_json

    req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    req.body = body

    res = Net::HTTP.start(uri.host, uri.port, read_timeout: 60) { |h| h.request(req) }
    data = JSON.parse(res.body)
    data.dig("message", "content")&.strip || ""
  rescue => e
    raise "LLM error: #{e.message}"
  end

  def parse_llm_response(raw, _fallback_input)
    return nil if raw.empty?

    # Limpiar markdown
    json_str = raw.gsub(/```json\s*/i, "").gsub(/```\s*/i, "").strip

    data = JSON.parse(json_str)
    tool_name = data.dig("tool")

    return nil if tool_name.nil? || tool_name.to_s.empty?

    tool_info = find_tool(tool_name)
    return nil unless tool_info

    {
      "name" => tool_info["name"],
      "file" => tool_info["file"]
    }
  rescue JSON::ParserError => e
    puts "\e[33m[parse_llm_response] JSON inválido: #{e.message}\e[0m"
    nil
  end

  def find_tool(name)
    @index["categories"].flat_map { |c| c["tools"] }.find do |t|
      t["name"].casecmp(name.to_s).zero?
    end
  end

  # Keywords largas (>=6) valen 2 pts, cortas valen 1
  def score_tool(input, keywords)
    keywords.sum do |kw|
      next 0 unless input.include?(kw.downcase)
      kw.length >= 6 ? 2 : 1
    end
  end

  def load_index
    return default_index unless File.exist?(INDEX_FILE)
    JSON.parse(File.read(INDEX_FILE))
  rescue JSON::ParserError
    default_index
  end

  def save_index
    File.write(INDEX_FILE, JSON.pretty_generate(@index))
  end

  def default_index
    { "version" => "2.0", "categories" => [] }
  end
end
