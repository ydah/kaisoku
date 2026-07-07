# frozen_string_literal: true

require "digest"
require "prism"

module Kaisoku
  class Checksum
    RUBY_EXTENSION = ".rb"
    SKIPPED_RUBY_TOKENS = %i[COMMENT IGNORED_NEWLINE NEWLINE].freeze

    def digest(path)
      return nil unless File.file?(path)

      if File.extname(path) == RUBY_EXTENSION
        ruby_digest(path)
      else
        raw_digest(path)
      end
    rescue StandardError
      raw_digest(path)
    end

    private

    def ruby_digest(path)
      result = Prism.lex_file(path)
      raise Error, "Prism failed to lex #{path}" if result.failure?

      normalized = result.value.filter_map do |token, _state|
        normalize_token(token)
      end

      Digest::SHA256.hexdigest(normalized.join("\n"))
    end

    def normalize_token(token)
      return normalize_magic_comment(token.value) if token.type == :COMMENT && magic_comment?(token.value)
      return nil if SKIPPED_RUBY_TOKENS.include?(token.type)

      "#{token.type}:#{token.value}"
    end

    def magic_comment?(value)
      value.match?(/\A#.*\b(frozen_string_literal|encoding|coding):/i)
    end

    def normalize_magic_comment(value)
      "COMMENT:#{value.strip}"
    end

    def raw_digest(path)
      Digest::SHA256.file(path).hexdigest
    end
  end
end
