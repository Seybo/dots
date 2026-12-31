# frozen_string_literal: true

require_relative 'project-state'

module PostMerge
  def self.run(args, input: $stdin)
    raise ArgumentError, 'Usage: post-merge.rb CHECKOUT < JSON' unless args.one?

    _checkout, project = ProjectState.registered_checkout(File.realpath(args.first))
    return unless project

    record = JSON.parse(input.read)
    raise ArgumentError, 'Expected a JSON object' unless record.is_a?(Hash)

    task_id, pr, actions = record.values_at('task_id', 'pr', 'actions')
    if task_id && (!task_id.is_a?(String) || task_id.strip.empty?)
      raise ArgumentError, 'task_id must be a nonblank string'
    end
    raise ArgumentError, 'pr must be a positive integer' if pr && (!pr.is_a?(Integer) || !pr.positive?)
    raise ArgumentError, 'Expected a task_id or pr' unless task_id || pr
    unless actions.is_a?(Array) && actions.all? { |action| action.is_a?(String) && !action.strip.empty? }
      raise ArgumentError, 'actions must be an array of nonblank strings'
    end

    ProjectState.update(File.join(project, 'post-merge.json')) do |entries|
      replace(entries, task_id, pr, actions)
    end
  end

  def self.replace(entries, task_id, pr, actions)
    task_key = "task:#{task_id}" if task_id
    if pr
      pr_key = "pr:#{pr}"
    else
      matches = entries.filter_map { |key, entry| key if entry['pr'] && entry['task_id'] == task_id }
      raise ArgumentError, 'Pass a PR number when a task has multiple PR entries' if matches.size > 1

      pr_key = matches.first
    end

    previous = entries.delete(pr_key) if pr_key
    entries.delete(task_key) if task_key
    return if actions.empty?

    entries[pr_key || task_key] = { 'task_id' => task_id || previous&.fetch('task_id', nil),
                                   'pr' => pr || previous&.fetch('pr', nil), 'actions' => actions }.compact
  end
end

begin
  PostMerge.run(ARGV)
rescue ArgumentError, KeyError, JSON::ParserError, RuntimeError, SystemCallError => e
  warn "post-merge: #{e.message}"
  exit 1
end
