if defined?(Bundler) && ENV['GEM_HOME']
  $LOAD_PATH.concat(Dir.glob(File.join(ENV['GEM_HOME'], 'gems/*/lib')))
end

Pry.editor = 'vi'
Pry.color = true
Pry.config.prompt = Pry::Prompt[:rails] if Pry::Prompt[:rails]
ENV['PAGER'] = 'less --raw-control-chars -F -X'

Pry.config.commands.alias_command 'h', 'hist -T 20', desc: 'Last 20 commands'
Pry.config.commands.alias_command 'hg', 'hist -T 20 -G', desc: 'Up to 20 commands matching expression'
Pry.config.commands.alias_command 'hG', 'hist -G', desc: 'Commands matching expression ever used'
Pry.config.commands.alias_command 'hr', 'hist -r', desc: 'hist -r <command number> to run a command'
Pry.commands.alias_command '?', 'show-source -d'

begin
  require 'awesome_print'
  AwesomePrint.defaults = { indent: -2 }
  AwesomePrint.pry!
rescue LoadError
  begin
    require 'amazing_print'
    AmazingPrint.pry!
  rescue LoadError
    # Use Pry's default printer if neither gem is available.
  end
end

%w[spec test presenters lib].each do |dir|
  path = File.expand_path(dir)
  $LOAD_PATH << path if File.directory?(path) && !$LOAD_PATH.include?(path)
end

%w[_mydev/pry_helpers.rb ../_mydev/pry_helpers.rb].each do |file|
  require File.expand_path(file) if File.file?(file)
end
