# frozen_string_literal: true

require 'fileutils'
require 'open3'
require 'rspec'
require 'tmpdir'

RSpec.describe 'tmux workspace startup' do # rubocop:disable Metrics/BlockLength
  let(:helpers) { File.expand_path('..', __dir__) }
  let(:aliases) { File.expand_path('../../../shell_aliases.sh', __dir__) }

  around do |example| # rubocop:disable Metrics/BlockLength
    Dir.mktmpdir('switch-session-') do |home| # rubocop:disable Metrics/BlockLength
      @helpers = File.join(home, '.dots/no_stow/bin/tmux')
      @stow = File.join(home, 'omadots')
      dev_root = File.join(home, 'dev')
      bin = File.join(home, 'bin')
      layouts = File.join(@stow, '.private/tmuxinator')
      FileUtils.mkdir_p([@helpers, File.join(@stow, '.config/tmuxinator'), layouts, bin,
                         File.join(dev_root, 'app/1st'), File.join(dev_root, 'app/_tasks')])
      FileUtils.cp([File.join(helpers, 'switch-session'), File.join(helpers, 'start-workspace')], @helpers)
      File.write(File.join(@stow, '.private/projects.yml'), <<~YAML)
        projects:
          app:
            checkout_layout: ordinal_workspaces
            code_root: app
            tmux_layout: app
      YAML
      File.write(File.join(layouts, 'app.yml'), "name: app\n")
      File.write(File.join(bin, 'tmux'), <<~'BASH')
        #!/bin/bash
        if [[ "$1" == has-session ]]; then [[ "${EXISTING_SESSION:-}" == "$3" ]]; exit; fi
        printf 'tmux %s\n' "$*"
      BASH
      File.write(File.join(bin, 'tmuxinator'), <<~'BASH')
        #!/bin/bash
        if [[ "$1" == list ]]; then printf 'base\n'; exit; fi
        printf 'tmuxinator %s %s\n' "$TMUXINATOR_CONFIG" "$*"
      BASH
      FileUtils.chmod(0o755, [File.join(bin, 'tmux'), File.join(bin, 'tmuxinator')])
      @env = { 'HOME' => home, 'STOW_DIR' => @stow, 'DEV_ROOT' => dev_root,
               'PATH' => "#{bin}:#{ENV.fetch('PATH')}", 'TMUX' => nil, 'EXISTING_SESSION' => nil }
      example.run
    end
  end

  def run_command(*args, env: {})
    output, status = Open3.capture2e(@env.merge(env), *args)
    expect(status).to be_success, output
    output
  end

  def mux(*args, env: {})
    run_command('bash', '-c', 'source "$1"; shift; mux "$@"', '_', aliases, *args, env: env)
  end

  it 'starts the same registered workspace through mux and switch-session' do
    output = mux('app1')
    expect(output).to include("tmuxinator #{@stow}/.private/tmuxinator start --skip-attach --name app1 app")
    expect(output).to end_with("tmux attach-session -t app1\n")
    expect(run_command(File.join(@helpers, 'switch-session'), 'to', 'app1')).to eq(output)
  end

  it 'switches to a registered workspace already running instead of starting it again' do
    expect(mux('app1', env: { 'TMUX' => 'test', 'EXISTING_SESSION' => 'app1' })).to eq("tmux switch-client -t app1\n")
  end

  it 'preserves plain Tmuxinator commands and layouts' do
    expect(mux('list')).to eq("base\n")
    expect(mux('debug', 'base')).to eq("tmuxinator #{@stow}/.private/tmuxinator debug base\n")
    output = run_command(File.join(@helpers, 'switch-session'), 'to', 'base')
    expect(output).to eq("tmuxinator #{@stow}/.private/tmuxinator start base\n")
  end

  it 'uses the public base layout without private configuration' do
    FileUtils.rm_r(File.join(@stow, '.private'))
    output = run_command(File.join(@helpers, 'switch-session'), 'to', 'base')
    expect(output).to eq("tmuxinator #{@stow}/.config/tmuxinator start base\n")
  end

  it 'switches to an existing session even when it is not a project' do
    expect(run_command(File.join(@helpers, 'switch-session'), 'to', 'adhoc',
                       env: { 'TMUX' => 'test', 'EXISTING_SESSION' => 'adhoc' })).to eq("tmux switch-client -t adhoc\n")
  end
end
