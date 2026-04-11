#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"

class ToolClassifier
  INDEX_FILE = File.join(__dir__, "..", "config", "tools_index.json")
  MIN_SCORE  = 2

  def initialize
    @index = load_index
  end

  def classify(user_input)
    input_down = user_input.downcase

    best_match = nil
    best_score = 0

    @index["categories"].each do |category|
      category["tools"].each do |tool|
        score = score_tool(input_down, tool["keywords"])
        if score > best_score
          best_score = score
          best_match = tool
        end
      end
    end

    return nil if best_score < MIN_SCORE

    puts "\e[90m[classifier] Tool: #{best_match["name"]} (score: #{best_score})\e[0m"
    best_match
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
    puts "\e[32m[classifier] Tool '#{tool_name}' registrada en categoría '#{category_name}'.\e[0m"
    new_tool
  end

  def list_tools
    @index["categories"].flat_map { |c| c["tools"] }
  end

  # Recargar el índice desde disco (útil después de registrar tools nuevas)
  def reload!
    @index = load_index
  end

  private

  # Keywords largas (>=6 chars) valen 2 pts, cortas valen 1.
  def score_tool(input, keywords)
    keywords.sum do |kw|
      kw_down = kw.downcase
      next 0 unless input.include?(kw_down)
      kw_down.length >= 6 ? 2 : 1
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
