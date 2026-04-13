#!/usr/bin/env ruby
# frozen_string_literal: true

require "roo"
require "caxlsx"
require "fileutils"

# Tool: ExcelTool
# Lee y genera archivos Excel (.xlsx) en el workspace.
# Acciones: leer, crear, agregar datos, listar hojas.
class ExcelTool
  WORKSPACE = File.expand_path(File.join(__dir__, "..", "workspace"))

  def self.run(argument)
    action, params = parse_action(argument)

    case action
    when :read     then read_excel(params)
    when :create   then create_excel(params)
    when :add_row  then add_row(params)
    when :sheets   then list_sheets(params)
    when :info     then file_info(params)
    else
      "Acciones disponibles: leer <archivo>, crear <nombre> con <datos>, " \
      "agregar fila <archivo> con <datos>, hojas <archivo>, info <archivo>"
    end
  rescue => e
    "Error en ExcelTool: #{e.message}"
  end

  private

  # ── Parsea la acción del argumento ──────────────────────────────────────────
  def self.parse_action(arg)
    arg_down = arg.to_s.downcase.strip

    if arg_down.match?(/^(leer|read|ver|mostrar|abrir)/)
      filename = extract_filename(arg, :read)
      [:read, { filename: filename }]

    elsif arg_down.match?(/^(crear|create|generar|nuevo|nueva)/)
      filename = extract_filename(arg, :create)
      data = extract_data(arg)
      headers = extract_headers(arg)
      [:create, { filename: filename, data: data, headers: headers }]

    elsif arg_down.match?(/^(agregar|añadir|add|insertar|fila)/)
      filename = extract_filename(arg, :add_row)
      data = extract_data(arg)
      [:add_row, { filename: filename, data: data }]

    elsif arg_down.match?(/^(hojas|sheets|pestañas|tabs)/)
      filename = extract_filename(arg, :sheets)
      [:sheets, { filename: filename }]

    elsif arg_down.match?(/^(info|información|detalles)/)
      filename = extract_filename(arg, :info)
      [:info, { filename: filename }]

    else
      # Si hay un archivo xlsx mencionado, inferir lectura
      if arg_down.match?(/\.xlsx?/i)
        filename = extract_filename(arg, :read)
        [:read, { filename: filename }]
      else
        [nil, {}]
      end
    end
  end

  # ── Extraer nombre de archivo ───────────────────────────────────────────────
  def self.extract_filename(arg, _action)
    # Buscar nombre explícito con extensión
    if arg.match?(/\.xlsx?/i)
      m = arg.match(/([\w\-\.]+\.xlsx?)/i)
      return m[1] if m
    end

    # Buscar palabra clave después de ciertos patrones
    patterns = [
      /(?:leer|read|ver|mostrar|abrir|crear|create|generar|nuevo|nueva|agregar|añadir|add|insertar|hojas|sheets|info)\s+(\w[\w\-]*)/i
    ]

    patterns.each do |pat|
      m = arg.match(pat)
      if m
        name = m[1]
        name += ".xlsx" unless name.match?(/\.xlsx?$/i)
        return name
      end
    end

    "datos.xlsx"
  end

  # ── Extraer datos tabulares del argumento ───────────────────────────────────
  def self.extract_data(arg)
    # Buscar patrón: "datos: valor1, valor2, valor3 | valor4, valor5, valor6"
    if arg.match?(/(?:datos|data|contenido|valores)\s*[:=]\s*/i)
      data_section = arg.sub(/.*?(?:datos|data|contenido|valores)\s*[:=]\s*/i, "").strip
      return parse_tabular_data(data_section)
    end

    # Buscar patrón con "con": "crear ventas con nombre, precio, cantidad"
    if arg.match?(/\bcon\b/i)
      data_section = arg.sub(/.*?\bcon\b\s*/i, "").strip
      return parse_tabular_data(data_section)
    end

    []
  end

  # ── Extraer headers si se especifican ───────────────────────────────────────
  def self.extract_headers(arg)
    if arg.match?(/(?:columnas|headers|cabeceras|encabezados)\s*[:=]\s*/i)
      headers_section = arg.sub(/.*?(?:columnas|headers|cabeceras|encabezados)\s*[:=]\s*/i, "").strip
      # Tomar solo la parte antes de "datos" si existe
      if headers_section.match?(/^(.+?)(?:\s+datos|\s+data|\s+contenido)/i)
        headers_section = $1.strip
      end
      return headers_section.split(/[,;|]\s*/).map(&:strip).reject(&:empty?)
    end

    []
  end

  # ── Parsear datos tabulares del texto ───────────────────────────────────────
  def self.parse_tabular_data(text)
    return [] if text.strip.empty?

    rows = []

    # Separar por filas (| o salto de línea con ;)
    if text.include?("|")
      text.split("|").each do |row_text|
        cells = row_text.split(/[,;]\s*/).map(&:strip).reject(&:empty?)
        rows << cells unless cells.empty?
      end
    elsif text.include?(";")
      # Si hay ; puede ser separador de filas o celdas
      # Asumir que cada línea es una fila si hay múltiples ;
      parts = text.split(";").map(&:strip).reject(&:empty?)
      if parts.length > 3
        # Agrupar en filas de 3
        parts.each_slice(3) { |slice| rows << slice }
      else
        rows << parts
      end
    else
      # Datos simples separados por coma: una fila
      cells = text.split(/,\s*/).map(&:strip).reject(&:empty?)
      rows << cells unless cells.empty?
    end

    rows
  end

  # ── Leer un archivo Excel ──────────────────────────────────────────────────
  def self.read_excel(params)
    filename = params[:filename]
    path = resolve_path(filename)

    return "Error: archivo '#{filename}' no encontrado en workspace." unless File.exist?(path)

    xlsx = Roo::Excelx.new(path)

    sheet = xlsx.sheets.first
    xlsx.default_sheet = sheet

    rows = []
    xlsx.each_row_streaming(max_rows: 50) do |row|
      cells = row.map { |cell| cell&.value.to_s }
      rows << cells
    end

    return "El archivo '#{filename}' está vacío." if rows.empty?

    format_table(rows, sheet)
  rescue Roo::CircularReferenceError
    "Error: referencia circular en '#{filename}'."
  rescue => e
    "Error leyendo '#{filename}': #{e.message}"
  end

  # ── Crear un archivo Excel nuevo ───────────────────────────────────────────
  def self.create_excel(params)
    filename = params[:filename]
    data = params[:data]
    headers = params[:headers]
    path = resolve_path(filename)

    FileUtils.mkdir_p(File.dirname(path))

    p = Axlsx::Package.new
    wb = p.workbook

    sheet_name = filename.sub(/\.xlsx?$/i, "").capitalize
    wb.add_worksheet(name: sheet_name) do |ws|
      # Estilo header
      header_style = ws.styles.add_style(
        bg_color: "1F4E79",
        fg_color: "FFFFFF",
        b: true,
        alignment: { horizontal: :center, vertical: :center },
        border: Axlsx::STYLE_THIN_BORDER
      )

      # Estilo celda normal
      cell_style = ws.styles.add_style(
        border: Axlsx::STYLE_THIN_BORDER,
        alignment: { vertical: :center }
      )

      # Agregar headers
      unless headers.empty?
        ws.add_row(headers, style: header_style)
      end

      # Agregar datos
      if data.any?
        data.each do |row|
          ws.add_row(row, style: cell_style)
        end
      elsif headers.any?
        # Solo headers, sin datos aún
      else
        # Sin headers ni datos: crear hoja vacía con mensaje
        ws.add_row(["Archivo creado por Loica"], style: header_style)
      end

      # Auto-ajustar ancho de columnas
      ws.cols.each_with_index do |_col, i|
        max_len = 10
        ws.rows.each do |row|
          cell_val = row.cells[i]&.value.to_s
          max_len = [max_len, cell_val.length + 2].max
        end
        ws.column_widths(max_len)
      end
    end

    p.serialize(path)

    row_count = data.length + (headers.any? ? 1 : 0)
    "Archivo '#{filename}' creado en workspace (#{row_count} filas, hoja: #{sheet_name})."
  rescue => e
    "Error creando '#{filename}': #{e.message}"
  end

  # ── Agregar fila a archivo existente ───────────────────────────────────────
  def self.add_row(params)
    filename = params[:filename]
    data = params[:data]
    path = resolve_path(filename)

    return "Error: archivo '#{filename}' no encontrado en workspace." unless File.exist?(path)

    return "Error: no hay datos para agregar." if data.empty?

    # Leer existente
    existing = Roo::Excelx.new(path)
    sheet = existing.sheets.first
    existing.default_sheet = sheet

    existing_rows = []
    existing.each_row_streaming do |row|
      existing_rows << row.map { |cell| cell&.value }
    end

    # Recrear con datos nuevos
    p = Axlsx::Package.new
    wb = p.workbook
    sheet_name = sheet

    wb.add_worksheet(name: sheet_name) do |ws|
      cell_style = ws.styles.add_style(
        border: Axlsx::STYLE_THIN_BORDER,
        alignment: { vertical: :center }
      )

      existing_rows.each { |row| ws.add_row(row, style: cell_style) }
      data.each { |row| ws.add_row(row, style: cell_style) }
    end

    p.serialize(path)

    "Filas agregadas a '#{filename}' (#{data.length} filas nuevas)."
  rescue => e
    "Error agregando datos a '#{filename}': #{e.message}"
  end

  # ── Listar hojas de un archivo ─────────────────────────────────────────────
  def self.list_sheets(params)
    filename = params[:filename]
    path = resolve_path(filename)

    return "Error: archivo '#{filename}' no encontrado." unless File.exist?(path)

    xlsx = Roo::Excelx.new(path)
    sheets = xlsx.sheets

    result = sheets.map.with_index do |s, i|
      xlsx.default_sheet = s
      rows = xlsx.last_row
      "  #{i + 1}. #{s} (#{rows ? rows : 0} filas)"
    end

    "Hojas en '#{filename}':\n#{result.join("\n")}"
  rescue => e
    "Error listando hojas de '#{filename}': #{e.message}"
  end

  # ── Info de un archivo Excel ───────────────────────────────────────────────
  def self.file_info(params)
    filename = params[:filename]
    path = resolve_path(filename)

    return "Error: archivo '#{filename}' no encontrado." unless File.exist?(path)

    size = File.size(path)
    human = size < 1024 ? "#{size}B" : "#{(size / 1024.0).round(1)}KB"

    xlsx = Roo::Excelx.new(path)
    sheets = xlsx.sheets

    xlsx.default_sheet = sheets.first
    first_row = xlsx.first_row || 0
    last_row = xlsx.last_row || 0

    "Archivo: #{filename} (#{human})\n" \
    "Hojas: #{sheets.length} (#{sheets.join(', ')})\n" \
    "Primera hoja: #{first_row} a #{last_row} (#{last_row - first_row + 1} filas)"
  rescue => e
    "Error obteniendo info de '#{filename}': #{e.message}"
  end

  # ── Resolver ruta en workspace ─────────────────────────────────────────────
  def self.resolve_path(filename)
    File.join(WORKSPACE, filename)
  end

  # ── Formatear datos como tabla legible ─────────────────────────────────────
  def self.format_table(rows, sheet_name)
    return "" if rows.empty?

    # Calcular ancho de columnas
    col_widths = []
    rows.each do |row|
      row.each_with_index do |cell, i|
        len = cell.to_s.length
        col_widths[i] = [col_widths[i] || 4, len].max
      end
    end

    lines = ["Hoja: #{sheet_name}", ""]

    rows.first(50).each_with_index do |row, row_idx|
      formatted = row.each_with_index.map do |cell, i|
        w = col_widths[i] || 10
        cell.to_s.ljust(w)
      end.join(" | ")

      lines << formatted

      # Línea separadora después de headers (primera fila)
      if row_idx == 0
        sep = col_widths.map { |w| "-" * w }.join("-+-")
        lines << sep
      end
    end

    lines.join("\n")
  end
end