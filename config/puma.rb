# Valinor listens on localhost only. `valinor start` runs the Solid Queue
# supervisor inside Puma so the worker inherits this process's environment.
threads_count = ENV.fetch("RAILS_MAX_THREADS", 5)
threads threads_count, threads_count

bind "tcp://127.0.0.1:#{ENV.fetch('PORT', 3000)}"

plugin :tmp_restart
plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]
pidfile ENV["PIDFILE"] if ENV["PIDFILE"]
