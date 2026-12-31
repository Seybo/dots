# frozen_string_literal: true

require 'json'
require 'open3'
require 'rbconfig'
require 'tempfile'

module ProjectState
  RESOLVER = File.expand_path('../../../.pi/agent/extensions/repo-permissions/resolve_task_root.rb', __dir__)

  def self.registered_checkout(checkout)
    project = project_root(checkout)
    return [checkout, project] if project
    return unless File.file?(File.join(checkout, '.git'))

    output, error, status = Open3.capture3('git', '-C', checkout, 'worktree', 'list', '--porcelain', '-z')
    raise error.strip unless status.success?

    primary = File.realpath(output.split("\0", 2).first.delete_prefix('worktree '))
    [primary, project_root(primary)] unless primary == checkout
  end

  def self.project_root(checkout)
    stow = ENV.fetch('STOW_DIR')
    output, error, status = Open3.capture3(RbConfig.ruby, RESOLVER, File.join(stow, '.private/projects.yml'), checkout,
                                           ENV.fetch('DEV_ROOT'), stow)
    raise error.strip unless status.success?

    task_root = output.chomp
    File.dirname(task_root) unless task_root.empty?
  end

  def self.update(path)
    directory = File.dirname(path)
    name = File.basename(path, '.json')
    # The manager uses this same lock, which stays in place when the JSON is replaced.
    File.open(File.join(directory, ".#{name}.lock"), File::RDWR | File::CREAT, 0o600) do |lock|
      lock.flock(File::LOCK_EX)
      original = File.read(path) if File.exist?(path)
      entries = JSON.parse(original || '{}')
      unless entries.is_a?(Hash) && entries.values.all? { |entry| entry.is_a?(Hash) }
        raise ArgumentError, "Expected #{name}.json to contain a map of entries"
      end

      yield entries
      return if original.nil? && entries.empty?

      content = "#{JSON.pretty_generate(entries)}\n"
      return if content == original

      Tempfile.create(".#{name}-", directory) do |file|
        file.write(content)
        file.close
        File.rename(file.path, path)
      end
    end
  end

  private_class_method :project_root
end
