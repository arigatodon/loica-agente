#!/usr/bin/env ruby
# frozen_string_literal: true

# Busca en la memoria persistente del agente.
class MemorySearch
  MEMORY_DIR = File.join(__dir__, '..', 'memory')
  RECUEDOS_FILE = File.join(MEMORY_DIR, 'recuerdos.md')
  PROBLEMAS_FILE = File.join(MEMORY_DIR, 'problemas.md')
  SOUL_FILE = File.join(MEMORY_DIR, 'soul.md')

  def self.run(query)
    return 'Usa: recuerdos, problemas, o alma (alma/yo)' if query.to_s.strip.empty?

    q = query.to_s.downcase
    results = []

    if q.include?('recuerdo') || q.include?('memoria') || q.include?('historial')
      mem = read_file(RECUEDOS_FILE)
      results << "## Recuerdos:\n#{extract_relevant(mem, q)}" if mem.length > 10
    end

    if q.include?('problema') || q.include?('error') || q.include?('bug')
      prob = read_file(PROBLEMAS_FILE)
      results << "## Problemas:\n#{extract_relevant(prob, q)}" if prob.length > 10
    end

    if q.include?('alma') || q.include?('tú') || q.include?('yo') || q.include?('personalidad')
      soul = read_file(SOUL_FILE)
      results << "## Alma del Agente:\n#{soul}" if soul.length > 10
    end

    if results.empty?
      "Búsqueda en memoria:\n#{search_all(query)}"
    else
      results.join("\n\n")
    end
  rescue StandardError => e
    "Error al buscar en memoria: #{e.message}"
  end

  def self.read_file(path)
    return '' unless File.exist?(path)

    File.read(path)
  rescue StandardError
    ''
  end

  def self.extract_relevant(content, query)
    return content if content.length < 500

    query_words = query.split(/\s+/).reject { |w| w.length < 4 }
    lines = content.lines.select { |l| l.length > 2 }
    matched = lines.select do |l|
      query_words.any? { |w| l.downcase.include?(w) }
    end
    matched.empty? ? content[0..800] : matched.join[0..800]
  end

  def self.search_all(query)
    all_content = [RECUEDOS_FILE, PROBLEMAS_FILE, SOUL_FILE].map { |f| read_file(f) }.join("\n")
    extract_relevant(all_content, query.to_s)
  end
end
