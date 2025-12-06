EM.run {
  ts = Time.now.to_f
  t = EM.add_periodic_timer(2) {
    puts '+'
    if Time.now.to_f - ts > 6
      puts '>'
      t.cancel
      puts '##'
    end
  }
  puts 'in'
}
puts 'here...'
