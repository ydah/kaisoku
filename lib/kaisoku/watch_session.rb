# frozen_string_literal: true

module Kaisoku
  class WatchSession
    def initialize(watcher:, runner:, debounce: 0.05)
      @watcher = watcher
      @debounce = debounce.to_f
      @runner = runner
      @current_pid = nil
    end

    def start
      @watcher.each_change do |changed_paths|
        sleep @debounce
        cancel_current
        @current_pid = fork { exit!(@runner.call(changed_paths).to_i) }
        Process.detach(@current_pid)
      end
    ensure
      cancel_current
    end

    private

    def cancel_current
      return unless @current_pid

      Process.kill('TERM', @current_pid)
    rescue Errno::ESRCH
      nil
    ensure
      @current_pid = nil
    end
  end
end
