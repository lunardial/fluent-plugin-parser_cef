#-*- coding: utf-8 -*-

require 'fluent/plugin/parser_cef'
require 'fluent/test'
# fluent/test loads test-unit, whose at_exit autorunner would otherwise try
# to parse RSpec's command-line options (e.g. --pattern) and fail the run.
Test::Unit::AutoRunner.need_auto_run = false if defined?(Test::Unit::AutoRunner)
require 'fluent/test/driver/parser'

RSpec.describe Fluent::Plugin::CommonEventFormatParser do

  DEFAULT_CONFIGURE = %[
    log_format  syslog
    syslog_timestamp_format  \\w{3}\\s+\\d{1,2}\\s\\d{2}:\\d{2}:\\d{2}
    cef_version  0
    parse_strict_mode  true
    cef_keyfilename  'config/cef_version_0_keys.yaml'
    output_raw_field  false
  ]
  def create_driver(conf=DEFAULT_CONFIGURE)
    Fluent::Test::Driver::Parser.new(Fluent::Plugin::CommonEventFormatParser).configure(conf)
  end

  before :all do
    Fluent::Test.setup
  end

  before :each do
    @test_driver = create_driver
  end

  describe "#parse(text)" do

    context "text == nil" do
      let (:text) { nil }
      subject do
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [nil, nil] }
    end
    context "text is empty string" do
      let (:text) { "" }
      subject do
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [nil, nil] }
    end
    context "text is not syslog format nor CEF" do
      let (:text) { "December 12 10:00:00 hostname tag message" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to contain_exactly(be_an(Fluent::EventTime), { "raw" => "December 12 10:00:00 hostname tag message" }) }
    end
    context "text is not in syslog format but is CEF" do
      let (:text) { "December 12 10:00:00 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|cs1=test" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to contain_exactly(be_an(Fluent::EventTime), { "raw" => "December 12 10:00:00 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|cs1=test" }) }
    end
    context "text is syslog format but not CEF" do
      let (:text) { "Dec 12 10:11:12 hostname tag message" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to contain_exactly(be_an(Fluent::EventTime), { "raw" => "Dec 12 10:11:12 hostname tag message" }) }
    end
    context "text is syslog format and CEF (CEF Extension field is empty)" do
      let (:text) { "Dec  2 03:17:06 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("Dec  2 03:17:06").to_i
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "Dec  2 03:17:06",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity" }]}
    end
    context "text is syslog format and CEF (there is only one valid key in the CEF Extension field), Strict mode on" do
      let (:text) { "Dec  2 03:17:06 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|cs1=test" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("Dec  2 03:17:06").to_i
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "Dec  2 03:17:06",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "cs1" => "test" }]}
    end
    context "text is syslog format and CEF (there is only one valid key in the CEF Extension field), Strict mode off" do
      let (:config) {%[
        parse_strict_mode  false
      ]}
      let (:text) { "Dec  2 03:17:06 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|foo=bar" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("Dec  2 03:17:06").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "Dec  2 03:17:06",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "foo" => "bar" }]}
    end
    context "text is syslog format and CEF (there is only one valid key in the CEF Extension field), Strict mode on, timestamp is rfc3339" do
      let (:config) {%[
        syslog_timestamp_format  \\d{4}-{,1}\\d{2}-{,1}\\d{2}T\\d{2}:\\d{2}:\\d{2}(?:\\.\\d+){,1}(?:\\Z|\\+\\d{2}:\\d{2})
      ]}
      let (:text) { "2014-06-07T18:55:09.019283+09:00 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|foo=bar" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("2014-06-07T18:55:09.019283+09:00").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "2014-06-07T18:55:09.019283+09:00",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "foo" => "bar" }]}
    end
    context "timestamp is rfc3339, UTC+3" do
      let (:config) {%[
        syslog_timestamp_format  \\d{4}-{,1}\\d{2}-{,1}\\d{2}T\\d{2}:\\d{2}:\\d{2}(?:\\.\\d+){,1}(?:\\Z|\\+\\d{2}:\\d{2})
      ]}
      let (:text) { "2014-06-07T18:55:09.019283+03:00 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|foo=bar" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("2014-06-07T18:55:09.019283+03:00").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "2014-06-07T18:55:09.019283+03:00",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "foo" => "bar" }]}
    end
    context "timestamp is rfc3339, UTC+0" do
      let (:config) {%[
        syslog_timestamp_format  \\d{4}-{,1}\\d{2}-{,1}\\d{2}T\\d{2}:\\d{2}:\\d{2}(?:\\.\\d+){,1}(?:Z|\\+\\d{2}:\\d{2})
      ]}
      let (:text) { "2014-06-07T18:55:09.019283Z hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|foo=bar" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("2014-06-07T18:55:09.019283Z").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "2014-06-07T18:55:09.019283Z",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "foo" => "bar" }]}
    end
    context "utc offset set to +04:00" do
      let (:config) {%[
        log_utc_offset  +04:00
      ]}
      let (:text) { "Dec  2 03:17:06 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|cs1=test" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("Dec  2 03:17:06 +04:00").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "Dec  2 03:17:06",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "cs1" => "test" }]}
    end
    context "utc offset set to -11:00, but log timestamp has timezone information, so utc offset is ignored" do
      let (:config) {%[
        syslog_timestamp_format  \\d{4}-{,1}\\d{2}-{,1}\\d{2}T\\d{2}:\\d{2}:\\d{2}(?:\\.\\d+){,1}(?:\\Z|\\+\\d{2}:\\d{2})
        log_utc_offset  -11:00
      ]}
      let (:text) { "2013-07-24T12:34:56.923984+03:30 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|cs1=test" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("2013-07-24T12:34:56.923984+03:30").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "2013-07-24T12:34:56.923984+03:30",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "cs1" => "test" }]}
    end
    context "syslog message is UTF-8, with BOM" do
      let (:config) {%[
        log_utc_offset  -07:00
      ]}
      let (:text) { "Dec  2 03:17:06 hostname tag ***CEF:0|Vendor|Product|Version|ID|Name|Severity|cs1=test" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("Dec  2 03:17:06 -07:00").to_i
        @test_driver = create_driver(config)
        text.setbyte(29, 0xef)
        text.setbyte(30, 0xbb)
        text.setbyte(31, 0xbf)
        text.force_encoding("ascii-8bit")
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "Dec  2 03:17:06",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "cs1" => "test" }]}
    end
    context "syslog message is UTF-8, but including invalid UTF-8 string" do
      let (:config) {%[
        log_utc_offset  +09:00
      ]}
      let (:text) { "Feb 19 00:35:11 hogehuga CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.168.1.1 spt=60000 dst=172.16.100.100 dpt=80 msg=\xe3\x2e\x2e\x2e" }
      subject do
        allow(Fluent::Engine).to receive(:now).and_return(Fluent::EventTime.now)
        @timestamp = Time.parse("Feb 19 00:35:11 +09:00").to_i
        @test_driver = create_driver(config)
        parsed = nil
        @test_driver.instance.parse(text) do |time, record|
          parsed = [time, record]
        end
        parsed
      end
      it { is_expected.to eq [
        @timestamp, {
          "syslog_timestamp" => "Feb 19 00:35:11",
          "syslog_hostname" => "hogehuga",
          "syslog_tag" => "",
          "cef_version" => "0",
          "cef_device_vendor" => "Vendor",
          "cef_device_product" => "Product",
          "cef_device_version" => "Version",
          "cef_device_event_class_id" => "ID",
          "cef_name" => "Name",
          "cef_severity" => "Severity",
          "src" => "192.168.1.1",
          "spt" => "60000",
          "dst" => "172.16.100.100",
          "dpt" => "80",
          "msg" => "\xe3\x2e\x2e\x2e".scrub('?') }]}
    end

    context "other syslog formats" do
      CEF_HEADER_FIELDS = {
        "cef_version" => "0",
        "cef_device_vendor" => "Vendor",
        "cef_device_product" => "Product",
        "cef_device_version" => "Version",
        "cef_device_event_class_id" => "ID",
        "cef_name" => "Name",
        "cef_severity" => "Severity",
      }

      def parse_text(text, conf = %[log_utc_offset +09:00])
        parsed = nil
        create_driver(conf).instance.parse(text) { |time, record| parsed = [time, record] }
        parsed
      end

      before :each do
        @now = Fluent::EventTime.now
        allow(Fluent::Engine).to receive(:now).and_return(@now)
      end

      it "parses a traditional syslog header preceded by <PRI>" do
        time, record = parse_text("<134>Dec 12 10:11:12 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1")
        expect(time).to eq Time.parse("Dec 12 10:11:12 +09:00").to_i
        expect(record).to eq({
          "syslog_pri" => "134",
          "syslog_timestamp" => "Dec 12 10:11:12",
          "syslog_hostname" => "hostname",
          "syslog_tag" => "tag",
          "src" => "192.0.2.1",
        }.merge(CEF_HEADER_FIELDS))
      end

      it "parses CEF without a syslog header and uses the current time" do
        time, record = parse_text("CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1 act=blocked")
        expect(time).to eq @now
        expect(record).to eq({ "src" => "192.0.2.1", "act" => "blocked" }.merge(CEF_HEADER_FIELDS))
      end

      it "parses CEF preceded only by <PRI>" do
        time, record = parse_text("<164>CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1")
        expect(time).to eq @now
        expect(record).to eq({ "syslog_pri" => "164", "src" => "192.0.2.1" }.merge(CEF_HEADER_FIELDS))
      end

      it "parses an RFC 5424 header with NILVALUE fields" do
        time, record = parse_text("<164>1 2024-10-02T14:35:05+02:00 fw1 - - - - CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1 dpt=443")
        expect(time).to eq Time.parse("2024-10-02T14:35:05+02:00").to_i
        expect(record).to eq({
          "syslog_pri" => "164",
          "syslog_version" => "1",
          "syslog_timestamp" => "2024-10-02T14:35:05+02:00",
          "syslog_hostname" => "fw1",
          "syslog_tag" => "-",
          "syslog_procid" => "-",
          "syslog_msgid" => "-",
          "syslog_structured_data" => "-",
          "src" => "192.0.2.1",
          "dpt" => "443",
        }.merge(CEF_HEADER_FIELDS))
      end

      it "parses an RFC 5424 header with structured data and a UTC timestamp, without <PRI>" do
        text = '1 2003-10-11T22:14:15.003Z mymachine.example.com evntslog 1234 ID47 [exampleSDID@32473 iut="3" eventSource="App\\]lication"][x@1 a="b"] CEF:0|Vendor|Product|Version|ID|Name|Severity|msg=hello'
        time, record = parse_text(text)
        expect(time).to eq Time.parse("2003-10-11T22:14:15.003Z").to_i
        expect(record).to eq({
          "syslog_version" => "1",
          "syslog_timestamp" => "2003-10-11T22:14:15.003Z",
          "syslog_hostname" => "mymachine.example.com",
          "syslog_tag" => "evntslog",
          "syslog_procid" => "1234",
          "syslog_msgid" => "ID47",
          "syslog_structured_data" => '[exampleSDID@32473 iut="3" eventSource="App\\]lication"][x@1 a="b"]',
          "msg" => "hello",
        }.merge(CEF_HEADER_FIELDS))
      end

      it "uses the current time for an RFC 5424 NILVALUE timestamp" do
        time, record = parse_text("1 - fw1 app - - - CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1")
        expect(time).to eq @now
        expect(record["syslog_timestamp"]).to eq "-"
        expect(record["src"]).to eq "192.0.2.1"
      end

      it "still emits raw for text that only contains CEF after an unknown prefix" do
        time, record = parse_text("garbage CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1")
        expect(record).to eq({ "raw" => "garbage CEF:0|Vendor|Product|Version|ID|Name|Severity|src=192.0.2.1" })
      end
    end

    context "strict mode and unknown keys" do
      def parse_extension(extension, conf = "")
        parsed = nil
        create_driver(conf).instance.parse("Dec 12 10:11:12 hostname tag CEF:0|Vendor|Product|Version|ID|Name|Severity|#{extension}") do |_time, record|
          parsed = record.reject { |key, _| key.start_with?("syslog_", "cef_") }
        end
        parsed
      end

      it "keeps the extension when the first key is unknown" do
        expect(parse_extension("vendorKey=1 src=192.0.2.1 act=blocked")).to eq(
          "vendorKey" => "1", "src" => "192.0.2.1", "act" => "blocked")
      end

      it "appends unknown keys after a known key to the previous value" do
        expect(parse_extension("src=192.0.2.1 vendorKey=1 act=blocked")).to eq(
          "src" => "192.0.2.1 vendorKey=1", "act" => "blocked")
      end

      it "treats keys listed in cef_additional_keys as known keys" do
        conf = %[cef_additional_keys vendorKey,otherKey]
        expect(parse_extension("src=192.0.2.1 vendorKey=1 otherKey=a b act=blocked", conf)).to eq(
          "src" => "192.0.2.1", "vendorKey" => "1", "otherKey" => "a b", "act" => "blocked")
      end
    end

    context "Palo Alto Networks keys" do
      let (:config) {%[
        log_utc_offset  +09:00
      ]}

      def parse_paloalto(text)
        parsed = nil
        create_driver(config).instance.parse(text) { |time, record| parsed = [time, record] }
        parsed
      end

      it "parses a PAN-OS log with an empty extension" do
        time, record = parse_paloalto("Jan 1 00:00:00 Paloalto - CEF:0|Palo Alto Networks|PAN-OS|10.1.8|TRAFFIC|end|0|")
        expect(time).to eq Time.parse("Jan 1 00:00:00 +09:00").to_i
        expect(record).to eq({
          "syslog_timestamp" => "Jan 1 00:00:00",
          "syslog_hostname" => "Paloalto",
          "syslog_tag" => "-",
          "cef_version" => "0",
          "cef_device_vendor" => "Palo Alto Networks",
          "cef_device_product" => "PAN-OS",
          "cef_device_version" => "10.1.8",
          "cef_device_event_class_id" => "TRAFFIC",
          "cef_name" => "end",
          "cef_severity" => "0",
        })
      end

      it "splits PAN-OS specific keys in strict mode" do
        time, record = parse_paloalto("Jan 1 00:00:00 Paloalto - CEF:0|Palo Alto Networks|PAN-OS|10.1.7|TRAFFIC|start|0|deviceExternalId=000000000000001 PanOSPacketsReceived=0 PanOSPacketsSent=1")
        expect(time).to eq Time.parse("Jan 1 00:00:00 +09:00").to_i
        expect(record).to include(
          "deviceExternalId" => "000000000000001",
          "PanOSPacketsReceived" => "0",
          "PanOSPacketsSent" => "1",
        )
      end
    end

    context "CEF escape sequences" do
      def parse_cef(text, conf = "")
        parsed = nil
        create_driver(conf).instance.parse(text) { |_time, record| parsed = record }
        parsed
      end

      let (:header_text) { 'CEF:0|Vend\|or|Prod\\\\uct|1.0|ID|Name|5|src=192.0.2.1' }
      let (:extension_text) { 'CEF:0|V|P|1|1|N|1|msg=a\=b c=d cs1=C:\\\\temp\\\\x cs2=line1\nline2\rend src=192.0.2.1' }

      context "with cef_unescape false (default)" do
        it "keeps the 1.1.0 behaviour for escaped pipes in the header" do
          record = parse_cef(header_text)
          expect(record["cef_device_vendor"]).to eq 'Vend\\'
          expect(record["cef_device_product"]).to eq 'or'
        end

        it "keeps escape sequences in extension values" do
          record = parse_cef(extension_text)
          expect(record["msg"]).to eq 'a\=b c=d'
          expect(record["cs1"]).to eq 'C:\\\\temp\\\\x'
          expect(record["cs2"]).to eq 'line1\nline2\rend'
        end
      end

      context "with cef_unescape true" do
        it "does not split header fields on escaped pipes and unescapes them" do
          record = parse_cef(header_text, %[cef_unescape true])
          expect(record).to include(
            "cef_device_vendor" => "Vend|or",
            "cef_device_product" => 'Prod\\uct',
            "cef_device_version" => "1.0",
            "cef_device_event_class_id" => "ID",
            "cef_name" => "Name",
            "cef_severity" => "5",
            "src" => "192.0.2.1",
          )
        end

        it "unescapes extension values in strict mode" do
          record = parse_cef(extension_text, %[cef_unescape true])
          expect(record.reject { |key, _| key.start_with?("cef_") }).to eq(
            "msg" => "a=b c=d",
            "cs1" => 'C:\\temp\\x',
            "cs2" => "line1\nline2\rend",
            "src" => "192.0.2.1",
          )
        end

        it "does not treat an escaped equals sign as a key separator without strict mode" do
          record = parse_cef(extension_text, %[cef_unescape true\nparse_strict_mode false])
          expect(record.reject { |key, _| key.start_with?("cef_") }).to eq(
            "msg" => "a=b",
            "c" => "d",
            "cs1" => 'C:\\temp\\x',
            "cs2" => "line1\nline2\rend",
            "src" => "192.0.2.1",
          )
        end

        it "unescapes values that absorbed unknown keys in strict mode" do
          record = parse_cef('CEF:0|V|P|1|1|N|1|src=192.0.2.1 vendorKey=a\=b act=x', %[cef_unescape true])
          expect(record["src"]).to eq "192.0.2.1 vendorKey=a=b"
          expect(record["act"]).to eq "x"
        end

        it "keeps a trailing backslash and unknown escape sequences" do
          record = parse_cef('CEF:0|V|P|1|1|N|1|msg=keep\t end\\', %[cef_unescape true])
          expect(record["msg"]).to eq 'keep\t end\\'
        end
      end
    end
  end
end
