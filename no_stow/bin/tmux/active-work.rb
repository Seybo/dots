# frozen_string_literal: true

require 'pathname'
require_relative 'project-state'

module ActiveWork
  SESSION_VARIABLES = { 'pi' => 'PI_SESSION_ID', 'codex' => 'CODEX_THREAD_ID',
                        'claude' => 'CLAUDE_CODE_SESSION_ID' }.freeze

  def self.run(args)
    action, checkout, agent, task_id, pr = args
    unless action == 'register' && checkout && SESSION_VARIABLES.key?(agent) && args.length <= 5
      raise ArgumentError, 'Usage: active-work.rb register CHECKOUT pi|codex|claude [TASK_ID [PR]]'
    end

    thread_id = ENV.fetch('T3CODE_THREAD_ID', '')
    pane_id = ENV.fetch('TMUX_PANE', '')
    return if thread_id.empty? && pane_id.empty?

    checkout, project = ProjectState.registered_checkout(File.realpath(checkout))
    return unless project

    key, entry = location(thread_id, pane_id)
    entry['checkout'] = Pathname.new(checkout).relative_path_from(Pathname.new(project)).to_s
    entry.merge!(task(agent, task_id, pr))
    ProjectState.update(File.join(project, 'active-work.json')) { |entries| entries[key] = entry }
  end

  def self.task(agent, task_id, pr_number)
    variable = SESSION_VARIABLES.fetch(agent)
    session_id = ENV.fetch(variable, '')
    raise ArgumentError, "Missing #{variable}" if session_id.empty?

    entry = { 'agent' => agent, 'session_id' => session_id }
    entry['task_id'] = task_id unless task_id.to_s.empty?
    entry['pr'] = Integer(pr_number, 10) if pr_number
    entry
  end

  def self.location(thread_id, pane_id)
    unless thread_id.empty?
      raise ArgumentError, 'Invalid T3CODE_THREAD_ID' unless thread_id.match?(/\A(?:mcp:)?[\w-]+\z/)

      return ["t3:#{thread_id}", { 'thread_id' => thread_id }]
    end

    output, error, status = Open3.capture3('tmux', 'display-message', '-p', '-t', pane_id,
                                           "\#{session_name}\t\#{window_index}\t\#{pane_index}")
    raise error.strip unless status.success?

    session, window, pane = output.chomp.split("\t")
    [pane_id, { 'tmux_session' => session, 'window' => Integer(window, 10),
                'pane' => Integer(pane, 10), 'pane_id' => pane_id }]
  end
end

begin
  ActiveWork.run(ARGV)
rescue ArgumentError, KeyError, JSON::ParserError, RuntimeError, SystemCallError => e
  warn "active-work: #{e.message}"
  exit 1
end
