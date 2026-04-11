#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"

# Tool: FileManager
# Gestiona archivos y carpetas dentro del workspace del agente.
# Todas las operaciones están sandboxeadas en workspace/.
class FileManager
  WORKSPACE = File.expand_path(File.join(__dir__, "..", "workspace"))

  HELP_TEXT = <<~HELP
    Comandos disponibles:
    - crear carpeta <nombre>
    - crear archivo <nombre> con contenido <texto>
    - leer archivo <nombre>
    - listar [ruta]
    - eliminar <nombre>
    - mover <origen> a <destino>
  HELP

  def self.run(command)
    cmd = command.to_s.strip.downcase

    case cmd
    when /^crear?\s+carpeta\s+(.+)/i
      create_directory($1.strip)
    when /^crear?\s+archivo\s+(.+?)\s+con\s+contenido\s+(.+)/im
      create_file($1.strip, $2.strip)
    when /^crear?\s+archivo\s+(.+)/i
      create_file($1.strip, "")
    when /^leer\s+(?:archivo\s+)?(.+)/i
      read_file($1.strip)
    when /^listar\s*(.*)/i
      list_directory($1.strip)
    when /^eliminar\s+(.+)/i
      delete_path($1.strip)
    when /^mover\s+(.+?)\s+a\s+(.+)/i
      move_path($1.strip, $2.strip)
    when /^ayuda|help/i
      HELP_TEXT
    else
      # Intentar interpretar comandos menos estructurados
      interpret_loose(command)
    end
  rescue => e
    "Error en FileManager: #{e.message}"
  end

  private

  def self.safe_path(name)
    # Prevenir directory traversal
    clean = name.gsub(/\.\./, "").gsub(%r{^/}, "")
    path = File.join(WORKSPACE, clean)

    unless path.start_with?(WORKSPACE)
      raise "Operación fuera del workspace no permitida."
    end

    path
  end

  def self.create_directory(name)
    path = safe_path(name)
    FileUtils.mkdir_p(path)
    "✅ Carpeta '#{name}' creada en workspace/#{name}"
  end

  def self.create_file(name, content)
    path = safe_path(name)
    dir = File.dirname(path)
    FileUtils.mkdir_p(dir)
    File.write(path, content)
    "✅ Archivo '#{name}' creado con #{content.length} caracteres en workspace/#{name}"
  end

  def self.read_file(name)
    path = safe_path(name)
    return "No encontré el archivo '#{name}' en el workspace." unless File.exist?(path)
    return "Es una carpeta, no un archivo. Usa 'listar #{name}'." if File.directory?(path)

    content = File.read(path)
    if content.length > 2000
      "Contenido de '#{name}' (primeros 2000 chars):\n#{content[0..2000]}..."
    else
      "Contenido de '#{name}':\n#{content}"
    end
  end

  def self.list_directory(subpath)
    path = subpath.empty? ? WORKSPACE : safe_path(subpath)
    return "La carpeta '#{subpath}' no existe." unless Dir.exist?(path)

    entries = Dir.entries(path).reject { |e| e.start_with?(".") }.sort
    return "La carpeta está vacía." if entries.empty?

    listing = entries.map do |entry|
      full = File.join(path, entry)
      if File.directory?(full)
        "📁 #{entry}/"
      else
        size = File.size(full)
        "📄 #{entry} (#{human_size(size)})"
      end
    end

    "Contenido de workspace/#{subpath.empty? ? '' : subpath + '/'}:\n#{listing.join("\n")}"
  end

  def self.delete_path(name)
    path = safe_path(name)
    return "No encontré '#{name}' en el workspace." unless File.exist?(path)

    if File.directory?(path)
      FileUtils.rm_rf(path)
      "🗑️ Carpeta '#{name}' eliminada."
    else
      File.delete(path)
      "🗑️ Archivo '#{name}' eliminado."
    end
  end

  def self.move_path(origin, destination)
    src = safe_path(origin)
    dst = safe_path(destination)
    return "No encontré '#{origin}' en el workspace." unless File.exist?(src)

    dst_dir = File.dirname(dst)
    FileUtils.mkdir_p(dst_dir)
    FileUtils.mv(src, dst)
    "✅ '#{origin}' movido a '#{destination}'."
  end

  def self.interpret_loose(command)
    # Fallback: interpretar comandos sueltos
    if command =~ /carpeta|directorio|folder/i
      name = command.gsub(/crear|carpeta|directorio|folder|nueva?/i, "").strip
      name = "nuevo_proyecto" if name.empty?
      create_directory(name)
    elsif command =~ /archivo|file/i
      name = command.gsub(/crear|archivo|file|nuevo?/i, "").strip
      name = "nuevo_archivo.txt" if name.empty?
      create_file(name, "")
    elsif command =~ /listar|lista|ls|ver/i
      list_directory("")
    else
      HELP_TEXT
    end
  end

  def self.human_size(bytes)
    if bytes < 1024
      "#{bytes} B"
    elsif bytes < 1024 * 1024
      "#{(bytes / 1024.0).round(1)} KB"
    else
      "#{(bytes / (1024.0 * 1024)).round(1)} MB"
    end
  end
end
