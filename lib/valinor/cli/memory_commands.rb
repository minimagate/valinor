module Valinor
  module Cli
    # Learning memory is versioned and append-only. Everything here either reads
    # it or appends a new version; nothing rewrites history.
    class MemoryCommands < Base
      desc "show COURSE", "Show the current learning memory for a course"
      def show(ref)
        run do
          memory = ::Memory.for(::Course.find_by_ref!(ref))
          respond(memory_data(memory), memory_text(memory, "Learning memory"))
        end
      end

      desc "global", "Show the global learning memory (how the student learns across courses)"
      def global
        run do
          memory = ::Memory.global
          respond(memory_data(memory), memory_text(memory, "Global learning memory"))
        end
      end

      desc "history COURSE", "List the versions of a course's memory"
      option :global, type: :boolean, desc: "List the global memory instead (COURSE is ignored)"
      def history(ref = nil)
        run do
          memory = options[:global] ? ::Memory.global : ::Memory.for(::Course.find_by_ref!(ref))
          versions = memory.versions.to_a
          data = versions.map { |v| { number: v.number, source: v.source, created_at: v.created_at.iso8601, conversations: v.conversation_uids } }
          text = versions.empty? ? "No versions yet." : versions.map { |v| format("v%-3d %-13s %s", v.number, v.source, v.created_at.strftime("%Y-%m-%d %H:%M")) }.join("\n")
          respond(data, text)
        end
      end

      desc "consolidate COURSE", "Fold unconsolidated conversations into the memory now (needs OPENROUTER_API_KEY)"
      def consolidate(ref)
        run do
          course = ::Course.find_by_ref!(ref)
          count = ::Memory::Consolidator.new(course).call
          respond({ conversations: count, version: ::Memory.for(course).current_number },
                  count.zero? ? "Nothing new to consolidate." : "Consolidated #{count} conversation(s); memory is now version #{::Memory.for(course).current_number}.")
        end
      end

      desc "export COURSE", "Export the current memory as JSON"
      option :output, desc: "Write to FILE instead of standard output"
      def export(ref)
        run do
          text = JSON.pretty_generate(::Memory.for(::Course.find_by_ref!(ref)).content)
          if options[:output]
            write_output(text, options[:output])
            respond({ file: options[:output] }, "Wrote #{options[:output]}")
          else
            puts text
          end
        end
      end

      desc "update COURSE --file FILE", "Replace the memory with the contents of FILE (validated; appended as a new version)"
      option :file, required: true, desc: "JSON file in the memory schema, or - for standard input"
      option :global, type: :boolean, desc: "Update the global memory instead (COURSE is ignored)"
      def update(ref = nil)
        run do
          memory = options[:global] ? ::Memory.global : ::Memory.for(::Course.find_by_ref!(ref))
          content = parse(read_input(options[:file]))
          version = memory.append_version!(::Memory::Schema.normalize(content, memory.kind), source: "manual", expected_number: memory.current_number)
          respond({ version: version.number }, "Memory is now version #{version.number}.")
        rescue ::Memory::Stale => error
          raise Valinor::Error::Conflict, error.message
        end
      end

      desc "reset COURSE", "Start the memory over (appends an empty version; history is kept)"
      option :yes, type: :boolean, desc: "Do not ask for confirmation"
      option :global, type: :boolean, desc: "Reset the global memory instead (COURSE is ignored)"
      def reset(ref = nil)
        run do
          memory = options[:global] ? ::Memory.global : ::Memory.for(::Course.find_by_ref!(ref))
          confirm!("This empties the current #{memory.kind} memory (earlier versions stay in the history).")
          version = memory.append_version!(::Memory::Schema.empty(memory.kind), source: "reset")
          respond({ version: version.number }, "Memory reset; now version #{version.number}.")
        end
      end

      no_commands do
        def parse(text)
          JSON.parse(text)
        rescue JSON::ParserError => error
          raise Valinor::Error::Invalid.new("Not valid JSON: #{error.message.lines.first.to_s.strip}")
        end

        def memory_data(memory)
          { kind: memory.kind, version: memory.current_number, content: memory.content }
        end

        def memory_text(memory, heading)
          return "#{heading}: nothing recorded yet." if memory.current_version.nil?

          ::Memory::Context.section("#{heading} (version #{memory.current_number})", memory.content, memory.kind)
        end
      end
    end
  end
end
