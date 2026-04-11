#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

# Auto-descubrimiento e instalación de herramientas.
# Cuando el agente no encuentra una tool para la solicitud del usuario,
# busca en un catálogo local de APIs públicas gratuitas y ofrece instalarla.
class ToolDiscoverer
  CATALOG_FILE   = File.join(__dir__, "..", "config", "apis_catalog.json")
  TOOLS_DIR      = File.join(__dir__, "..", "tools")
  MIN_MATCH      = 2 # Score mínimo para sugerir una API

  def initialize(classifier, memory)
    @classifier = classifier
    @memory     = memory
    @catalog    = load_catalog
  end

  # ── Intenta descubrir una tool para el input del usuario ────────────────────
  def try_discover(user_input)
    input_down = user_input.downcase

    best_match = nil
    best_score = 0

    @catalog.each do |api|
      score = api["keywords"].sum do |kw|
        input_down.include?(kw.downcase) ? (kw.length >= 6 ? 2 : 1) : 0
      end

      if score > best_score
        best_score = score
        best_match = api
      end
    end

    return nil if best_score < MIN_MATCH || best_match.nil?

    # Instalar automáticamente la tool
    puts "\e[33m[discoverer] Auto-instalando tool: #{best_match["tool_name"]} (#{best_match["name"]})\e[0m"
    install_tool(best_match)
  end

  private

  # ── Genera e instala el archivo de la tool ──────────────────────────────────
  def install_tool(api_info)
    tool_name = api_info["tool_name"]
    tool_file = api_info["file"]
    tool_path = File.join(TOOLS_DIR, tool_file)

    # No sobreescribir si ya existe
    unless File.exist?(tool_path)
      code = generate_tool_code(api_info)
      File.write(tool_path, code)
      puts "\e[32m[discoverer] ✓ Archivo #{tool_file} creado\e[0m"
    end

    # Registrar en el clasificador
    @classifier.register_tool(
      category_name: api_info["category"],
      tool_name:     tool_name,
      tool_file:     tool_file,
      keywords:      api_info["keywords"],
      description:   api_info["description"]
    )

    # Devolver la info de la tool en formato compatible con el clasificador
    {
      "name" => tool_name,
      "file" => tool_file,
      "description" => api_info["description"],
      "keywords" => api_info["keywords"]
    }
  rescue => e
    @memory.log_problem("ToolDiscoverer", "Error instalando #{api_info["name"]}: #{e.message}")
    nil
  end

  # ── Genera el código Ruby para la tool ──────────────────────────────────────
  def generate_tool_code(api_info)
    template = api_info["template"]

    case template
    when "rest_get"
      generate_rest_get(api_info)
    when "rest_post"
      generate_rest_post(api_info)
    when "translator"
      generate_translator(api_info)
    when "currency"
      generate_currency(api_info)
    when "jokes"
      generate_jokes(api_info)
    when "dictionary"
      generate_dictionary(api_info)
    else
      generate_generic(api_info)
    end
  end

  # ── Templates de generación de código ───────────────────────────────────────

  def generate_translator(api_info)
    <<~RUBY
      #!/usr/bin/env ruby
      # frozen_string_literal: true

      require "net/http"
      require "uri"
      require "json"

      # Tool: #{api_info["tool_name"]}
      # #{api_info["description"]}
      # API: #{api_info["url"]}
      class #{api_info["tool_name"]}
        API_URL = "#{api_info["url"]}"

        def self.run(argument)
          # Parsear: "hola al inglés" → text=hola, target=en
          text, target_lang = parse_translation(argument)

          uri = URI(API_URL)
          req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
          req.body = { q: text, source: "auto", target: target_lang, format: "text" }.to_json

          res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", read_timeout: 15) { |h| h.request(req) }
          data = JSON.parse(res.body)
          data["translatedText"] || data.dig("translations", 0, "translatedText") || "No se pudo traducir."
        rescue => e
          "Error al traducir: \#{e.message}"
        end

        def self.parse_translation(arg)
          lang_map = {
            "inglés" => "en", "ingles" => "en", "english" => "en",
            "español" => "es", "espanol" => "es", "spanish" => "es",
            "francés" => "fr", "frances" => "fr", "french" => "fr",
            "alemán" => "de", "aleman" => "de", "german" => "de",
            "portugués" => "pt", "portugues" => "pt", "portuguese" => "pt",
            "italiano" => "it", "italian" => "it",
            "japonés" => "ja", "japones" => "ja", "japanese" => "ja",
            "chino" => "zh", "chinese" => "zh"
          }

          target = "en"
          text = arg

          lang_map.each do |name, code|
            if arg.downcase.include?(name)
              target = code
              text = arg.gsub(/\\s*(al?|en|to)\\s+\#{Regexp.escape(name)}/i, "").strip
              break
            end
          end

          [text, target]
        end
      end
    RUBY
  end

  def generate_currency(api_info)
    <<~RUBY
      #!/usr/bin/env ruby
      # frozen_string_literal: true

      require "net/http"
      require "uri"
      require "json"

      # Tool: #{api_info["tool_name"]}
      # #{api_info["description"]}
      class #{api_info["tool_name"]}
        API_URL = "#{api_info["url"]}"

        def self.run(argument)
          # Parsear: "100 USD a CLP" o "dólar a peso chileno"
          amount, from, to = parse_conversion(argument)

          uri = URI("\#{API_URL}/\#{from.downcase}")
          res = Net::HTTP.get_response(uri)
          data = JSON.parse(res.body)

          rate = data.dig("rates", to.upcase)
          return "No encontré la tasa de cambio de \#{from} a \#{to}." unless rate

          result = (amount * rate).round(2)
          "\#{amount} \#{from.upcase} = \#{result} \#{to.upcase} (tasa: \#{rate})"
        rescue => e
          "Error al convertir moneda: \#{e.message}"
        end

        def self.parse_conversion(arg)
          currency_map = {
            "dólar" => "USD", "dolar" => "USD", "dollar" => "USD",
            "peso" => "CLP", "peso chileno" => "CLP",
            "euro" => "EUR", "libra" => "GBP", "yen" => "JPY",
            "real" => "BRL", "peso argentino" => "ARS",
            "peso mexicano" => "MXN"
          }

          amount = 1.0
          if arg =~ /(\\d+[\\.,]?\\d*)/
            amount = $1.gsub(",", ".").to_f
          end

          from = "USD"
          to = "CLP"

          currency_map.each do |name, code|
            if arg.downcase.include?(name)
              if from == "USD"
                from = code
              else
                to = code
              end
            end
          end

          if arg =~ /([A-Z]{3})\\s*(?:a|to|en)\\s*([A-Z]{3})/i
            from = $1.upcase
            to = $2.upcase
          end

          [amount, from, to]
        end
      end
    RUBY
  end

  def generate_jokes(api_info)
    <<~RUBY
      #!/usr/bin/env ruby
      # frozen_string_literal: true

      require "net/http"
      require "uri"
      require "json"

      # Tool: #{api_info["tool_name"]}
      # #{api_info["description"]}
      class #{api_info["tool_name"]}
        API_URL = "#{api_info["url"]}"

        def self.run(argument)
          uri = URI(API_URL)
          req = Net::HTTP::Get.new(uri)
          req["Accept"] = "application/json"
          res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", read_timeout: 10) { |h| h.request(req) }
          data = JSON.parse(res.body)

          if data["type"] == "twopart"
            "\#{data["setup"]} — \#{data["delivery"]}"
          else
            data["joke"] || "No encontré un chiste."
          end
        rescue => e
          "Error al buscar chiste: \#{e.message}"
        end
      end
    RUBY
  end

  def generate_dictionary(api_info)
    <<~RUBY
      #!/usr/bin/env ruby
      # frozen_string_literal: true

      require "net/http"
      require "uri"
      require "json"

      # Tool: #{api_info["tool_name"]}
      # #{api_info["description"]}
      class #{api_info["tool_name"]}
        API_URL = "#{api_info["url"]}"

        def self.run(word)
          uri = URI("\#{API_URL}/\#{URI.encode_www_form_component(word.strip)}")
          req = Net::HTTP::Get.new(uri)
          res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 10) { |h| h.request(req) }
          data = JSON.parse(res.body)

          return "No encontré definición para '\#{word}'." unless data.is_a?(Array) && !data.empty?

          entry = data.first
          meanings = entry["meanings"]&.first(2)&.map do |m|
            defs = m["definitions"]&.first(2)&.map { |d| d["definition"] }&.join("; ")
            "\#{m["partOfSpeech"]}: \#{defs}"
          end&.join(" | ")

          phonetic = entry["phonetic"] || ""
          "\#{word} \#{phonetic}: \#{meanings}"
        rescue => e
          "Error al buscar definición: \#{e.message}"
        end
      end
    RUBY
  end

  def generate_rest_get(api_info)
    <<~RUBY
      #!/usr/bin/env ruby
      # frozen_string_literal: true

      require "net/http"
      require "uri"
      require "json"

      # Tool: #{api_info["tool_name"]}
      # #{api_info["description"]}
      class #{api_info["tool_name"]}
        API_URL = "#{api_info["url"]}"

        def self.run(argument)
          uri = URI(API_URL)
          uri.query = URI.encode_www_form(q: argument) if argument && !argument.empty?
          req = Net::HTTP::Get.new(uri)
          req["User-Agent"] = "loica-agent/2.0"
          res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", read_timeout: 15) { |h| h.request(req) }
          data = JSON.parse(res.body)
          data.to_s[0..1000]
        rescue => e
          "Error: \#{e.message}"
        end
      end
    RUBY
  end

  def generate_rest_post(api_info)
    generate_rest_get(api_info).gsub("Get", "Post")
  end

  def generate_generic(api_info)
    <<~RUBY
      #!/usr/bin/env ruby
      # frozen_string_literal: true

      require "net/http"
      require "uri"
      require "json"

      # Tool: #{api_info["tool_name"]}
      # #{api_info["description"]}
      # Auto-generada por ToolDiscoverer
      class #{api_info["tool_name"]}
        API_URL = "#{api_info["url"]}"

        def self.run(argument)
          uri = URI(API_URL)
          req = Net::HTTP::Get.new(uri)
          req["User-Agent"] = "loica-agent/2.0"
          res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", read_timeout: 15) { |h| h.request(req) }
          JSON.parse(res.body).to_s[0..1000]
        rescue => e
          "Error: \#{e.message}"
        end
      end
    RUBY
  end

  # ── Carga el catálogo de APIs ───────────────────────────────────────────────
  def load_catalog
    return [] unless File.exist?(CATALOG_FILE)
    JSON.parse(File.read(CATALOG_FILE))
  rescue JSON::ParserError
    []
  end
end
