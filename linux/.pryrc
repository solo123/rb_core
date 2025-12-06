require "awesome_print"
Pry.config.default_window_size = 15
Pry.config.memory_size = 500
Pry.config.editor = "/usr/bin/vi"
#Pry.config.history.file = "/tmp/.pry_history"

# Hit Enter to repeat last command
#Pry::Commands.command /^$/, "repeat last command" do
#  _pry_.run_command Pry.history.to_a.last
#end

if defined?(PryByebug)
  Pry.commands.alias_command 'cc', 'continue'
  Pry.commands.alias_command 'ss', 'step'
  Pry.commands.alias_command 'nn', 'next'
  Pry.commands.alias_command 'ff', 'finish'
end

AwesomePrint.pry!
