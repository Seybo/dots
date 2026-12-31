#!/usr/bin/env ruby
# This script works best when invoked by zsh alias 'theme'
# frozen_string_literal: true

require 'fileutils'

THEMES_DIR = File.expand_path('themes', ENV.fetch('STOW_DIR'))
ACTIVE_DIR = File.join(THEMES_DIR, 'active')

abort "Usage: #{$0} <theme_name>" unless ARGV[0]
theme = ARGV[0].strip

abort 'Theme name is invalid.' unless theme.match?(/\A[a-z0-9][a-z0-9._-]*\z/) && theme != 'active'

theme_dir = File.join(THEMES_DIR, theme)
abort "Theme '#{theme}' does not exist (expected directory: #{theme_dir})" unless Dir.exist?(theme_dir)

FileUtils.mkdir_p(ACTIVE_DIR)
Dir.glob(File.join(ACTIVE_DIR, '*')).each { |file| File.delete(file) }
FileUtils.cp(Dir.glob(File.join(theme_dir, '*')), ACTIVE_DIR)

# Pi only hot-reloads themes from each profile's native themes directory.
pi_theme = File.join(ACTIVE_DIR, 'pi.json')
if File.file?(pi_theme)
  %w[work personal].each do |profile|
    directory = File.expand_path("~/.pi/#{profile}/themes")
    FileUtils.mkdir_p(directory)
    File.write(File.join(directory, 'env-active.json'), File.read(pi_theme))
  end
end
