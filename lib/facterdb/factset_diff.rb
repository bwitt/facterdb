# frozen_string_literal: true

require 'json'

module FacterDB
  # Compare two factsets, ignoring values that change on every run
  module FactsetDiff
    # Facts whose values are expected to change between runs. They may change, but must not disappear.
    # Each pattern matches a fact path and everything below it. '*' matches within a single path segment.
    VOLATILE_FACTS = %w[
      disks.*.serial
      dmi.product.uuid
      hypervisors.virtualbox.*
      load_averages
      memory.system.available*
      memory.system.capacity
      memory.system.used*
      memoryfree*
      mountpoints.*.available*
      mountpoints.*.capacity
      mountpoints.*.used*
      processor*
      processors.models.*
      processors.speed
      ssh.*.fingerprints.*
      ssh*key
      sshfp_*
      system_uptime.*
      uptime
      uptime_seconds
      uuid
    ].freeze

    # Flatten nested hashes and arrays into a hash of path segment arrays to leaf values
    def self.flatten(value, path = [], result = {})
      children = case value
                 when Hash then value
                 when Array then value.each_with_index.to_h { |v, i| [i.to_s, v] }
                 end
      if children.nil? || children.empty?
        result[path] = value
      else
        children.each { |key, child| flatten(child, path + [key.to_s], result) }
      end
      result
    end

    def self.volatile?(path, patterns = VOLATILE_FACTS)
      patterns.any? do |pattern|
        segments = pattern.split('.')
        segments.length <= path.length &&
          segments.each_with_index.all? { |segment, i| File.fnmatch?(segment, path[i]) }
      end
    end

    # @return [Hash] :added and :removed paths, :changed paths with their old and new values
    def self.diff(old_facts, new_facts, patterns = VOLATILE_FACTS)
      old_flat = flatten(old_facts)
      new_flat = flatten(new_facts)
      changed = (old_flat.keys & new_flat.keys).each_with_object({}) do |path, result|
        next if old_flat[path] == new_flat[path] || volatile?(path, patterns)

        result[path] = [old_flat[path], new_flat[path]]
      end
      { added: new_flat.keys - old_flat.keys, removed: old_flat.keys - new_flat.keys, changed: changed }
    end

    # Find the factset for the same OS from the closest older facter version
    def self.previous_factset(path)
      version = Gem::Version.new(File.basename(File.dirname(path)))
      candidates = Dir[File.join(File.dirname(path, 2), '*', File.basename(path))].select do |file|
        Gem::Version.new(File.basename(File.dirname(file))) < version
      end
      candidates.max_by { |file| Gem::Version.new(File.basename(File.dirname(file))) }
    end
  end
end
