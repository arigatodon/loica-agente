#!/usr/bin/env ruby
# frozen_string_literal: true

require 'net/http'
require 'uri'
require 'json'
require 'base64'

# Ollama Model Manager
# Gestiona los modelos disponibles en Ollama y permite consultarlos.
class OllamaModels
  OLLAMA_URL = 'http://localhost:11434'

  def self.run(query)
    models = list_models
    return 'No pude obtener la lista de modelos.' unless models.any?

    selection = select_model(query, models)
    return "No encontré un modelo adecuado para: #{query}" unless selection

    "Modelo seleccionado: #{selection[:name]} (#{selection[:size]}) — #{selection[:purpose]}"
  rescue StandardError => e
    "Error: #{e.message}"
  end

  # ── API: Listar todos los modelos ─────────────────────────────────────────
  def self.list_models
    uri = URI("#{OLLAMA_URL}/api/tags")
    res = Net::HTTP.get_response(uri)
    return [] unless res.is_a?(Net::HTTPSuccess)

    data = JSON.parse(res.body)
    data.dig('models') || []
  rescue StandardError
    []
  end

  # ── Seleccionar modelo según query ─────────────────────────────────────────
  def self.select_model(query, models = nil)
    models ||= list_models
    return nil if models.empty?

    q = query.to_s.downcase

    # Guía de selección por propósito
    model_guide = {
      'gemma3:1b' => { purpose: 'respuesta final', priority: 1,
                       strength: %i[redaccion respuesta escribir final] },
      'minimax-m2.7:cloud' => { purpose: 'respuesta final premium', priority: 0,
                                strength: %i[redaccion mejor premium calidad] },
      'gemma3:4b' => { purpose: 'herramientas y extracción', priority: 2,
                       strength: %i[herramienta extraer argumento clasificar planificar] },
      'gemma4:latest' => { purpose: 'orquestación y razonamiento complejo', priority: 3,
                           strength: %i[orquestar planificar razonar complejo analizar] },
      'glm-ocr:latest' => { purpose: 'análisis de imágenes', priority: 4,
                            strength: [:imagen, :foto, :screenshot, :captura, :"analizar imagen"] }
    }

    # Buscar por keywords en la query
    selected = nil
    model_guide.each do |name, info|
      info[:strength].each do |kw|
        next unless q.include?(kw)

        model = models.find { |m| m['name'] == name }
        if model
          selected = model.merge(purpose: info[:purpose])
          break
        end
      end
      break if selected
    end

    # Default: gemma3:4b para herramientas
    selected ||= models.find { |m| m['name'] == 'gemma3:4b' }&.merge(purpose: 'herramientas y extracción')
    selected ||= models.first.merge(purpose: 'default')
  end

  # ── Filtrar modelos por capacidad ───────────────────────────────────────────
  def self.models_by_purpose(purpose, models = nil)
    models ||= list_models
    guide = {
      'fast' => ['gemma3:1b'],
      'medium' => ['gemma3:4b'],
      'strong' => ['gemma4:latest', 'minimax-m2.7:cloud'],
      'vision' => ['glm-ocr:latest'],
      'reasoning' => ['gemma4:latest']
    }
    names = guide[purpose] || []
    models.select { |m| names.include?(m['name']) }
  end
end
