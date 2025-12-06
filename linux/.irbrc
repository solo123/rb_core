require "awesome_print"
AwesomePrint.irb!
require "wirble"
Wirble.init
#Wirble.colorize

#IRB.conf[:HISTORY_FILE] = '~/.irb_history'
#IRB.conf[:SAVE_HISTORY] = 1000
#IRB.conf[:EVAL_HISTORY] = 200

IRB.conf[:AUTO_INDENT] = true
IRB.conf[:USE_READLINE] = true
IRB.conf[:LOAD_MODULES] = [] unless IRB.conf.key?(:LOAD_MODULES)
unless IRB.conf[:LOAD_MODULES].include?('irb/completion')
    IRB.conf[:LOAD_MODULES] << 'irb/completion'
end
