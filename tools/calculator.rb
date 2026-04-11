#!/usr/bin/env ruby
# frozen_string_literal: true

# Tool: Calculator
# Evalúa expresiones matemáticas básicas de forma segura.
class Calculator
  SAFE_PATTERN = /\A[\d\s\+\-\*\/\.\(\)\%\^\,]+\z/

  def self.run(expression)
    # Limpiar la expresión
    expr = expression
      .gsub(/[xX×]/, "*")
      .gsub(/÷/, "/")
      .gsub(/\^/, "**")
      .gsub(/,/, ".")
      .strip

    unless expr.match?(SAFE_PATTERN)
      return "Expresión no válida: '#{expression}'. Solo se permiten operaciones básicas."
    end

    result = eval(expr) # rubocop:disable Security/Eval — validado por SAFE_PATTERN
    result.is_a?(Float) ? result.round(8).to_s.sub(/\.?0+$/, "") : result.to_s
  rescue ZeroDivisionError
    "Error: división entre cero."
  rescue SyntaxError, TypeError => e
    "No pude evaluar '#{expression}': #{e.message}"
  end
end
