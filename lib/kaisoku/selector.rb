# frozen_string_literal: true

module Kaisoku
  class Selector
    def initialize(test_map:, configuration: Configuration.new, checksum: Checksum.new)
      @test_map = test_map
      @configuration = configuration
      @checksum = checksum
    end

    def select(changed_paths:, all_entities:)
      entities = Array(all_entities)
      paths = Array(changed_paths).map { |path| @configuration.relative_path(path) }.uniq

      return Selection.all(entities: entities, reason: "test map is empty") if @test_map.empty?

      invalidating = paths.select { |path| @configuration.invalidates_map?(path) }
      unless invalidating.empty?
        return Selection.all(
          entities: entities,
          reason: "map invalidating file changed: #{invalidating.join(", ")}",
          invalidate_map: true
        )
      end

      boot_files = paths.select { |path| @configuration.boot_impact_file?(path) }
      unless boot_files.empty?
        return Selection.all(
          entities: entities,
          reason: "boot-impact file changed: #{boot_files.join(", ")}"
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
            reason: "unknown changed file: #{path}"
          )
        end

        if checksum_unchanged?(path)
          ignored << path
          next
        end

        affected = @test_map.entities_for_changed_files([path], adapter: @configuration.adapter)
        selected.concat(affected)
        reasons << "#{path} selected #{affected.length} dependent test entities"
      end

      unique = selected.uniq
      return Selection.none(ignored_files: ignored) if unique.empty?

      Selection.new(
        entities: unique,
        reason: reasons.join("; "),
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
  end
end
