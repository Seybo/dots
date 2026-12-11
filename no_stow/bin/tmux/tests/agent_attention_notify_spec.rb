# frozen_string_literal: true

require 'rspec'

ENV['MACHINE_NAME'] ||= 'squirrel'
load File.expand_path('../agent-attention-notify', __dir__)

RSpec.describe 'Pi attention sound' do
  let(:prompt) do
    "Ask mode requires approval.\n\n  → Allow once\n    Allow everything for this session\n    Reject\n"
  end
  let(:reply) { 'Do you want to run the tests?' }
  let(:chimes) { [] }
  let(:setting) { { value: '' } }
  let(:pane_id) { '%7' }

  before do
    stub_const('RUBY_PLATFORM', 'arm64-darwin')
    stub_const('MACHINE_NAME', 'squirrel')
    allow(self).to receive(:read_tmux_global_option).with('@pi-attention-sound') { setting[:value] }
    allow(self).to receive(:pane_label).with(pane_id).and_return('test:1.0')
    allow(self).to receive(:log_event)
    allow(self).to receive(:ghostty_frontmost?).and_return(true)
    allow(self).to receive(:set_tmux_attention_marker)
    allow(self).to receive(:clear_tmux_attention_marker)
    allow(Process).to receive(:spawn).with('/usr/bin/afplay', '/System/Library/Sounds/Glass.aiff', out: File::NULL, err: File::NULL) do
      chimes << :chime
      123
    end
    allow(Process).to receive(:detach).with(123)
  end

  def watch(frames, is_pi: true)
    Dir.mktmpdir do |dir|
      allow(Dir).to receive(:tmpdir).and_return(dir)
      allow(Signal).to receive(:trap)
      allow(self).to receive(:pane_exists?).with(pane_id) { !frames.empty? }
      allow(self).to receive(:'`').with(/tmux capture-pane/) { frames.shift }
      allow(self).to receive(:sleep) { yield if block_given? }

      run_pane_watcher(pane_id, is_pi: is_pi)
    end
  end

  it 'reads the current toggle for each new Pi prompt without chiming on redraws or ordinary replies' do
    frames = [prompt, '', reply, prompt, prompt, '', prompt]
    watch(frames) do
      setting[:value] = 'on' if frames.size == 5
      setting[:value] = 'off' if frames.size == 2
    end

    expect(chimes).to eq([:chime])
    expect(self).to have_received(:set_tmux_attention_marker).with(pane_id).exactly(3).times
  end

  it 'keeps other agents silent even if their prompt text resembles a Pi selector' do
    setting[:value] = 'on'
    watch([prompt], is_pi: false)

    expect(chimes).to be_empty
    expect(self).to have_received(:set_tmux_attention_marker).with(pane_id)
  end

  it 'chimes for a new Manager badge with Ghostty in front, not an already marked badge' do
    setting[:value] = 'on'
    allow(self).to receive(:tmux_attention_pane).with(pane_id).and_return('', pane_id)

    set_manager_attention_marker(pane_id)
    set_manager_attention_marker(pane_id)

    expect(chimes).to eq([:chime])
    expect(self).to have_received(:set_tmux_attention_marker).with(pane_id).twice
  end
end
