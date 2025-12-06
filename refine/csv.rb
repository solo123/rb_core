# frozen_string_literal: true
# Author: Jason.liu, Contact: jminfo@126.com

class CSV
  BOM_STR = "\u{FEFF}"
  def self.create_with_bom(filename, mode = 'wb:UTF-8', **options)
    # wrap a File opened with the remaining +args+ with no newline
    # decorator
    file_opts = {universal_newline: false}.merge(options.merge!(write_headers: true))

    begin
      f = File.open(filename, mode, file_opts)
    rescue ArgumentError => e
      raise unless /needs binmode/ =~ e.message and mode == "r"
      mode = "rb"
      file_opts = {encoding: Encoding.default_external}.merge(file_opts)
      retry
    end
    begin
      f.write(BOM_STR)
      csv = new(f, options)
    rescue Exception
      f.close
      raise
    end

    # handle blocks like Ruby's open(), not like the CSV library
    if block_given?
      begin
        yield csv
      ensure
        csv.close
      end
    else
      csv
    end
  end
end
