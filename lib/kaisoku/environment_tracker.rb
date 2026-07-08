# frozen_string_literal: true

require 'digest'

module Kaisoku
  class EnvironmentTracker
    DEPENDENCY_KEY = '__ENV__'

    def initialize(env: ENV)
      @env = env
      @before = fingerprint
    end

    def changed?
      @before != fingerprint
    end

    def dependency
      [DEPENDENCY_KEY, fingerprint]
    end

    private

    def fingerprint
      Digest::SHA256.hexdigest(@env.to_h.sort.map { |key, value| "#{key}=#{value}" }.join("\0"))
    end
  end
end
