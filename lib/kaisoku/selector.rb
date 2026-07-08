# frozen_string_literal: true

module Kaisoku
  class Selector
    def initialize(
      test_map:,
      configuration: Configuration.new,
      checksum: Checksum.new,
      static_analyzer: StaticAnalysis::Analyzer.new(configuration: configuration),
      rails_integration: Rails::Integration.new(configuration: configuration),
      hybrid_policy: nil
    )
      @test_map = test_map
      @configuration = configuration
      @checksum = checksum
      @static_analyzer = static_analyzer
      @method_map = MethodMap.new(configuration: configuration)
      @rails_integration = rails_integration
      @hybrid_policy = hybrid_policy || HybridPolicy.new(test_map: test_map, configuration: configuration)
    end

    def select(changed_paths:, all_entities:)
      entities = Array(all_entities)
      paths = Array(changed_paths).map { |path| @configuration.relative_path(path) }.uniq

      return Selection.all(entities: entities, reason: 'test map is empty') if @test_map.empty?

      invalidating = paths.select { |path| @configuration.invalidates_map?(path) }
      unless invalidating.empty?
        return Selection.all(
          entities: entities,
          reason: "map invalidating file changed: #{invalidating.join(', ')}",
          invalidate_map: true
        )
      end

      boot_files = paths.select { |path| @configuration.boot_impact_file?(path) }
      unless boot_files.empty?
        rails_selection = rails_boot_selection(boot_files, entities)
        return rails_selection if rails_selection

        return Selection.all(
          entities: entities,
          reason: "boot-impact file changed: #{boot_files.join(', ')}"
        )
      end

      select_from_known_changes(paths, entities)
    end

    private

    def select_from_known_changes(paths, all_entities)
      selected = []
      ignored = []
      reasons = []

      paths.each do |path|
        if @configuration.test_file?(path)
          direct = direct_test_entities(path, all_entities)
          selected.concat(direct)
          reasons << "#{path} directly selected #{direct.length} test entities"
          next
        end

        unless @test_map.known_file?(path)
          return Selection.all(
            entities: all_entities,
            reason: "unknown changed file: #{path}",
            warnings: static_warnings(path)
          )
        end

        if checksum_unchanged?(path)
          ignored << path
          next
        end

        affected = affected_entities(path)
        conventional = conventional_test_entities(path, all_entities) - affected
        selected.concat(affected)
        selected.concat(conventional)
        reasons << selection_reason(path, affected, conventional)
      end

      unique = selected.uniq
      return Selection.none(ignored_files: ignored) if unique.empty?

      Selection.new(
        entities: unique,
        reason: reasons.join('; '),
        ignored_files: ignored
      )
    end

    def direct_test_entities(path, all_entities)
      from_map = @test_map.entities_for_test_files([path], adapter: @configuration.adapter)
      return from_map unless from_map.empty?

      all_entities.select { |entity| entity.adapter == @configuration.adapter && entity.file == path }
    end

    def checksum_unchanged?(path)
      stored = @test_map.checksums_for_file(path)
      return false if stored.empty?

      current = @checksum.digest(@configuration.absolute_path(path))
      return false unless current

      stored.all? { |checksum| checksum == current }
    end

    def affected_entities(path)
      method_keys = changed_method_keys(path)
      if !method_keys.empty? && @hybrid_policy.method_level?(path)
        entities = @test_map.entities_for_dependency_keys(method_keys, adapter: @configuration.adapter)
        return entities unless entities.empty?
      end

      @test_map.entities_for_changed_files([path], adapter: @configuration.adapter)
    end

    def conventional_test_entities(path, all_entities)
      @static_analyzer.conventional_tests_for(path).flat_map do |test_path|
        direct_test_entities(test_path, all_entities)
      end
    end

    def selection_reason(path, affected, conventional)
      reason = "#{path} selected #{affected.length} dependent test entities"
      return reason if conventional.empty?

      "#{reason} and #{conventional.length} conventional test entities"
    end

    def changed_method_keys(path)
      stored = @test_map.method_checksums_for_file(path)
      return [] if stored.empty?

      current = @method_map.checksums(path)
      changed = stored.keys.reject { |key| current[key] == stored[key] }
      return [top_level_key(path)] if changed.empty? && !checksum_unchanged?(path)

      changed
    end

    def top_level_key(path)
      "#{@configuration.relative_path(path)}##{MethodMap::TOP_LEVEL}"
    end

    def static_warnings(path)
      tests = @static_analyzer.conventional_tests_for(path)
      return [] if tests.empty?

      ["static analysis found conventional tests: #{tests.join(', ')}; falling back to all tests for safety"]
    end

    def rails_boot_selection(paths, all_entities)
      return nil unless paths.any? { |path| @rails_integration.database_change?(path) }

      db_entities = @test_map.entities_with_dependency_prefixes(
        @rails_integration.db_dependency_prefixes,
        adapter: @configuration.adapter
      )
      return nil if db_entities.empty?

      Selection.new(
        entities: db_entities & all_entities,
        reason: "Rails database-impact file changed: #{paths.join(', ')}"
      )
    end
  end
end
