#!/usr/bin/env ruby
# frozen_string_literal: true

# Uso:
#   ruby scripts/register_tool.rb
#
# Te guía para registrar una nueva tool en config/tools_index.json
# y crea el archivo .rb con la estructura base en tools/.

require_relative "../lib/tool_classifier"

puts "\e[36m=== 🐦 Loica — Registrar nueva tool ===\e[0m\n\n"

print "Categoría (ej: clima, traduccion, musica): "
category = gets.chomp.strip

print "Nombre de la clase Ruby (ej: WeatherTool): "
klass = gets.chomp.strip

file = klass.gsub(/([A-Z])/) { "_#{$1.downcase}" }.sub(/^_/, "") + ".rb"
print "Archivo [#{file}]: "
input_file = gets.chomp.strip
file = input_file.empty? ? file : input_file

print "Descripción breve: "
description = gets.chomp.strip

print "Keywords separadas por coma (ej: clima,temperatura,lluvia): "
keywords = gets.chomp.split(",").map(&:strip).reject(&:empty?)

classifier = ToolClassifier.new
classifier.register_tool(
  category_name: category,
  tool_name:     klass,
  tool_file:     file,
  keywords:      keywords,
  description:   description
)

# Crear archivo de la tool si no existe
tool_path = File.join(__dir__, "..", "tools", file)
unless File.exist?(tool_path)
  File.write(tool_path, <<~RUBY)
    #!/usr/bin/env ruby
    # frozen_string_literal: true

    # Tool: #{klass}
    # #{description}
    class #{klass}
      def self.run(argument)
        # TODO: implementar la lógica aquí
        # argument es el texto extraído de la pregunta del usuario
        "Resultado de #{klass} para: \#{argument}"
      end
    end
  RUBY
  puts "\e[32mArchivo creado: tools/#{file}\e[0m"
  puts "Edítalo para implementar la lógica en el método self.run(argument)."
else
  puts "\e[33mEl archivo tools/#{file} ya existe, no se sobreescribió.\e[0m"
end

puts "\n\e[36mTool registrada. Reinicia el agente para que tome efecto.\e[0m"
