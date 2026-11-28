module Valinor
  module Cli
    class ProgressCommands < Base
      desc "show COURSE", "Show which blocks are marked as learned, per concept"
      def show(ref)
        run do
          course = ::Course.find_by_ref!(ref)
          data = Serializer.progress(course)
          respond(data, progress_text(data))
        end
      end

      no_commands do
        def progress_text(data)
          lines = [ "#{data[:course]}: #{data[:learned]}/#{data[:total]} blocks learned" ]
          data[:concepts].each do |concept|
            lines << "" << "#{concept[:title]}  #{concept[:learned]}/#{concept[:total]}"
            concept[:blocks].each do |block|
              changed = " (changed since learned)" if block[:changed_since_learned]
              lines << "  #{block[:learned] ? '✓' : ' '} #{block[:title]}#{changed}"
            end
          end
          lines.join("\n")
        end
      end
    end
  end
end
