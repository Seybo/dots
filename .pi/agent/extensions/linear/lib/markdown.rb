# frozen_string_literal: true

module Linear
  module Markdown
    module_function

    def existing_issue(text)
      details = text.split(/^# Story details\r?$\n/, 2)[1]&.split(/^# /, 2)&.first.to_s
      fields = details.lines.grep(/^Existing issue:/)
      return if fields.empty?

      identifier = fields.first.delete_prefix('Existing issue:').strip
      unless fields.one? && identifier.match?(/\A[A-Z][A-Z0-9]*-\d+\z/)
        raise Error, 'Use one Existing issue: field with a full Linear issue identifier'
      end

      identifier
    end

    # Linear rewrites unordered-list markers and wraps link destinations on read-back.
    def normalize_description(text)
      text.to_s.strip.gsub(/^[*-] /, '- ').gsub(/\]\(<(https?:[^>]+)>\)/, '](\1)')
    end

    def parse(text)
      lines = text.lines
      lines.shift if lines.first&.start_with?('Feature:')
      start_index = lines.index { |line| line.chomp == '# Story details' }
      title = nil
      if start_index
        end_index = ((start_index + 1)...lines.length).find { |index| lines[index].start_with?('# ') } || lines.length
        name = lines[start_index...end_index].find { |line| line.start_with?('Name:') }
        title = name&.delete_prefix('Name:')&.strip
        lines.slice!(start_index...end_index)
      end
      result = { 'description' => lines.join.sub(/\A\s*\n/, '') }
      result['title'] = title unless title.nil? || title.empty?
      result
    end
  end
end
