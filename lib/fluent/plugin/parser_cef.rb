# -*- coding: utf-8

require 'fluent/log'
require 'fluent/plugin/parser'
require 'time'
require 'yaml'

module Fluent
  module Plugin
    class CommonEventFormatParser < Parser
      Fluent::Plugin.register_parser("cef", self)
      config_param :log_format, :string, :default => "syslog"
      config_param :log_utc_offset, :string, :default => nil
      config_param :syslog_timestamp_format, :string, :default => '\w{3}\s+\d{1,2}\s\d{2}:\d{2}:\d{2}'
      config_param :cef_version, :integer, :default => 0
      config_param :parse_strict_mode, :bool, :default => true
      config_param :cef_keyfilename, :string, :default => 'config/cef_version_0_keys.yaml'
      config_param :output_raw_field, :bool, :default => false
      config_param :cef_additional_keys, :array, :value_type => :string, :default => []
      config_param :cef_unescape, :bool, :default => false

      CEF_HEADER_FIELDS = %w[
        cef_device_vendor cef_device_product cef_device_version
        cef_device_event_class_id cef_name cef_severity
      ].freeze

      def configure(conf)
        super
        @key_value_format_regexp =
          if @cef_unescape
            # Keys cannot contain backslashes, and escape sequences (\\, \=)
            # are consumed as a unit, so an escaped "=" never starts a key. A
            # lone backslash at the very end is kept as part of the value.
            /([^\s=\\]+)=((?:\\.|[^\\]|\\\z)*?)(?:(?=[^\s=\\]+=)|\z)/m
          else
            /([^\s=]+)=(.*?)(?:(?=[^\s=]+=)|\z)/
          end
        @valid_format_regexps = create_valid_format_regexps
        @utc_offset = get_utc_offset(@log_utc_offset)
        begin
          if @parse_strict_mode
            if @cef_keyfilename =~ /^\//
              yaml_fieldinfo = YAML.load_file(@cef_keyfilename)
            else
              yaml_fieldinfo = YAML.load_file("#{File.dirname(File.expand_path(__FILE__))}/#{@cef_keyfilename}")
            end
            @keys_array = []
            yaml_fieldinfo.each {|_key, value| @keys_array.concat(value) }
            @keys_array.concat(@cef_additional_keys)
            $log.info "running with strict mode, #{@keys_array.length} keys are valid."
          else
            $log.info "running without strict mode"
          end
        rescue => e
          @parse_strict_mode = false
          $log.warn "running without strict mode because of the following error"
          $log.warn "#{e.message}"
        end
      end

      def parse(text)
        if text.nil? || text.empty?
          yield nil, nil
          return
        end
        text.force_encoding("utf-8")
        replaced_text = text.scrub('?')
        record = {}
        record_overview = nil
        @valid_format_regexps.each do |regexp|
          record_overview = regexp.match(replaced_text)
          break unless record_overview.nil?
        end
        if record_overview.nil?
          yield Engine.now, { "raw" => replaced_text }
          return
        end
        timestamp = record_overview.names.include?("syslog_timestamp") ? record_overview["syslog_timestamp"] : nil
        time = get_unixtime_with_utc_offset(timestamp, @utc_offset)
        begin
          # Optional parts that are absent (e.g. <PRI> or the syslog header)
          # are not added to the record.
          record_overview.names.each do |key|
            record[key] = record_overview[key] unless record_overview[key].nil?
          end
          text_cef_extension = record_overview["cef_extension"]
          record.delete("cef_extension")
        rescue
          yield Engine.now, { "raw" => replaced_text }
          return
        end
        unless text_cef_extension.nil?
          record_cef_extension = parse_cef_extension(text_cef_extension)
          record.merge!(record_cef_extension)
        end
        if @cef_unescape
          CEF_HEADER_FIELDS.each do |key|
            record[key] = unescape_cef_header(record[key]) if record.key?(key)
          end
        end
        record["raw"] = replaced_text if @output_raw_field
        yield time, record
        return
      end

      private

      def get_utc_offset(text)
        utc_offset = nil
        begin
          utc_offset = Time.new.localtime(text).strftime("%:z")
          $log.info "utc_offset: #{utc_offset}"
        rescue => e
          utc_offset = Time.new.localtime.strftime("%:z")
          $log.info "#{e.message}, use localtime"
          $log.info "utc_offset: #{utc_offset}"
        end
        return utc_offset
      end

      # Formats are tried in this order:
      #   1. traditional (RFC 3164 style) syslog header
      #   2. RFC 5424 syslog header
      #   3. no syslog header (the line starts with "CEF:")
      # Each may be preceded by a syslog <PRI> value.
      def create_valid_format_regexps()
        case @log_format
        when "syslog"
          syslog_pri = /(?:<(?<syslog_pri>\d{1,3})>)?/
          rfc3164_header = /
              (?<syslog_timestamp>#{@syslog_timestamp_format})\s
              (?<syslog_hostname>\S+)\s
              (?<syslog_tag>\S*)\s*
            /x
          rfc5424_header = /
              (?<syslog_version>[1-9]\d{0,2})\s
              (?<syslog_timestamp>\S+)\s
              (?<syslog_hostname>\S+)\s
              (?<syslog_tag>\S+)\s
              (?<syslog_procid>\S+)\s
              (?<syslog_msgid>\S+)\s
              (?<syslog_structured_data>-|(?:\[(?:[^\]\\]|\\.)*\])+)\s
            /x
          # With cef_unescape, "\|" and "\\" inside a header field do not end it.
          field = @cef_unescape ? /(?:\\.|[^|\\])*/ : /[^|]*/
          cef_header = /
            CEF:(?<cef_version>#{@cef_version})\|
            (?<cef_device_vendor>#{field})\|
            (?<cef_device_product>#{field})\|
            (?<cef_device_version>#{field})\|
            (?<cef_device_event_class_id>#{field})\|
            (?<cef_name>#{field})\|
            (?<cef_severity>#{field})
          /x
          [rfc3164_header, rfc5424_header, nil].map do |syslog_header|
            Regexp.new(/
                \A
                  #{syslog_pri}
                  #{syslog_header}
                  (?:\u{feff})?
                  #{cef_header}\|
                  (?<cef_extension>.*)
                \z
              /x)
          end
        else
          raise Fluent::ConfigError, "#{@log_format} is unknown format"
        end
      end

      def get_unixtime_with_utc_offset(timestamp, utc_offset)
        # No syslog header, or the RFC 5424 NILVALUE
        return Engine.now if timestamp.nil? || timestamp == "-"
        unixtime = nil
        begin
          if timestamp =~ /(?:Z|[-+]\d{2}:?\d{2})\z/
            unixtime = Time.parse(timestamp).to_i
          else
            unixtime = Time.parse("#{timestamp} #{utc_offset}").to_i
          end
        rescue
          unixtime = Engine.now
        end
        return unixtime
      end

      def parse_cef_extension(text)
        record =
          if @parse_strict_mode == true
            parse_cef_extension_with_strict_mode(text)
          else
            parse_cef_extension_without_strict_mode(text)
          end
        record.transform_values! { |value| unescape_cef_extension(value) } if @cef_unescape
        record
      end

      # CEF header fields escape "|" and "\" with a backslash.
      def unescape_cef_header(value)
        value.gsub(/\\([|\\])/, '\\1')
      end

      # CEF extension values escape "=" and "\" with a backslash and encode
      # line breaks as \n or \r. An escaped "|" is accepted as well. Other
      # backslash sequences are kept as they are.
      def unescape_cef_extension(value)
        value.gsub(/\\([=\\|nr])/) do
          case $1
          when "n" then "\n"
          when "r" then "\r"
          else $1
          end
        end
      end

      def parse_cef_extension_with_strict_mode(text)
        record = {}
        begin
          last_valid_key_name = nil
          text.scan(@key_value_format_regexp) do |key, value|
            # A key that is not in the key list is treated as part of the
            # previous value, unless no known key has been seen yet.
            if @keys_array.include?(key) || last_valid_key_name.nil?
              record[key] = value
              record[last_valid_key_name].rstrip! unless last_valid_key_name.nil?
              last_valid_key_name = key
            else
              record[last_valid_key_name].concat("#{key}=#{value}")
            end
          end
        rescue
          return {}
        end
        return record
      end

      def parse_cef_extension_without_strict_mode(text)
        record = {}
        begin
          text.scan(@key_value_format_regexp) {|key, value| record[key] = value.rstrip }
        rescue
          return {}
        end
        return record
      end
    end
  end
end
