# fluent-plugin-parser_cef

[![Gem Version](https://img.shields.io/gem/v/fluent-plugin-parser_cef.svg)](https://rubygems.org/gems/fluent-plugin-parser_cef)
[![Test](https://github.com/lunardial/fluent-plugin-parser_cef/actions/workflows/test.yml/badge.svg)](https://github.com/lunardial/fluent-plugin-parser_cef/actions/workflows/test.yml)
[![downloads](https://img.shields.io/gem/dt/fluent-plugin-parser_cef.svg)](https://rubygems.org/gems/fluent-plugin-parser_cef)
[![MIT License](https://img.shields.io/badge/license-MIT-blue.svg?style=flat)](LICENSE)

A [Fluentd](https://www.fluentd.org/) parser plugin for ArcSight
**Common Event Format (CEF)** messages sent over syslog. It splits the syslog
header, the CEF header and the CEF extension (`key=value` pairs) into record
fields.

## Requirements

| fluent-plugin-parser_cef | fluentd    | Ruby   |
|--------------------------|------------|--------|
| >= 1.0.1                 | >= v0.14.0 | >= 2.7 |
| 1.0.0                    | >= v0.14.0 | 2.x    |
| < 1.0.0                  | v0.12.x    | -      |

1.0.0 could only be installed on Ruby 2.x. Use 1.0.1 or later with
fluent-package v5 / v6 and other Ruby 3.x or later environments.

The 1.x series is tested against Fluentd v1 on Ruby 2.7 and 3.1 - 4.0.

## Installation

```bash
# fluent-package (formerly td-agent)
sudo fluent-gem install fluent-plugin-parser_cef

# plain Ruby / Bundler
gem install fluent-plugin-parser_cef
```

Official Fluentd container images and Helm charts do not include this plugin.
If you see `Unknown parser plugin 'cef'`, install the gem in your image, for
example:

```dockerfile
FROM fluent/fluentd:v1.17-debian-1
USER root
RUN fluent-gem install fluent-plugin-parser_cef
USER fluent
```

With the [fluent/helm-charts](https://github.com/fluent/helm-charts) `fluentd`
chart, add it to the `plugins` value instead.

## Usage

Use it in a `<parse>` section:

```xml
<source>
  @type tail
  tag   security.cef
  path      /var/log/cef.log
  pos_file  /var/log/fluentd/cef.log.pos
  <parse>
    @type cef
    # log_utc_offset    +09:00
    # parse_strict_mode true
    # output_raw_field  false
  </parse>
</source>
```

Parameters such as `parse_strict_mode` must be written inside `<parse>`;
outside it they are ignored.

### Example

Input line:

```text
Dec  5 10:00:00 fw01 CEF:0|Example|Firewall|1.0|100|Connection blocked|5|src=192.0.2.10 dst=198.51.100.5 dpt=443 act=blocked msg=Blocked by policy web-deny
```

Record (event time: `2026-12-05 10:00:00 +09:00` with `log_utc_offset +09:00`):

```json
{
  "syslog_timestamp": "Dec  5 10:00:00",
  "syslog_hostname": "fw01",
  "syslog_tag": "",
  "cef_version": "0",
  "cef_device_vendor": "Example",
  "cef_device_product": "Firewall",
  "cef_device_version": "1.0",
  "cef_device_event_class_id": "100",
  "cef_name": "Connection blocked",
  "cef_severity": "5",
  "src": "192.0.2.10",
  "dst": "198.51.100.5",
  "dpt": "443",
  "act": "blocked",
  "msg": "Blocked by policy web-deny"
}
```

Lines that do not match any supported format are emitted as
`{"raw": "<the original line>"}`.

### Supported input formats

Each line may start with a syslog `<PRI>` value (added as `syslog_pri`),
followed by one of:

| Header | Example | Added fields |
|--------|---------|--------------|
| Traditional (RFC 3164 style) | `Dec  5 10:00:00 fw01 tag CEF:0\|...` | `syslog_timestamp`, `syslog_hostname`, `syslog_tag` |
| RFC 5424 | `1 2026-12-05T10:00:00+09:00 fw01 app 1234 ID47 - CEF:0\|...` | `syslog_version`, `syslog_timestamp`, `syslog_hostname`, `syslog_tag` (APP-NAME), `syslog_procid`, `syslog_msgid`, `syslog_structured_data` |
| None | `CEF:0\|...` | - |

The syslog timestamp becomes the event time. Without one (no header, or the
RFC 5424 `-` NILVALUE) the current time is used.

The `<PRI>`, RFC 5424 and header-less formats are supported from 1.1.0.

## Parameters

| Name                      | Type    | Default                                       | Description |
|---------------------------|---------|-----------------------------------------------|-------------|
| `log_format`              | string  | `syslog`                                      | Input format. Only `syslog` is supported. |
| `log_utc_offset`          | string  | `nil`                                         | UTC offset (e.g. `+09:00`) used when the timestamp has no time zone. When unset or invalid, the system time zone is used. Ignored for timestamps that include a time zone. |
| `syslog_timestamp_format` | string  | `\w{3}\s+\d{1,2}\s\d{2}:\d{2}:\d{2}`          | Regular expression that matches the timestamp of the traditional syslog header. The default matches `Dec  5 10:00:00`. |
| `cef_version`             | integer | `0`                                           | CEF version in the `CEF:<version>` header. |
| `parse_strict_mode`       | bool    | `true`                                        | Only treat known CEF keys as keys. See below. |
| `cef_keyfilename`         | string  | `config/cef_version_0_keys.yaml`              | YAML file with the known CEF keys used in strict mode. Relative paths are resolved from the plugin directory. |
| `output_raw_field`        | bool    | `false`                                       | Also add the original line as `raw` when parsing succeeds. |
| `cef_additional_keys`     | array   | `[]`                                          | Extra keys treated as known keys in strict mode, e.g. `cef_additional_keys vendorKey1,vendorKey2`. (1.1.0+) |
| `cef_unescape`            | bool    | `false`                                       | Handle CEF escape sequences. See below. (1.2.0+) |

### Strict mode

CEF extension values may contain spaces and `=`. With `parse_strict_mode true`,
only the keys listed in `cef_keyfilename` start a new field, so for

```text
cs1=test cs2=foo hoge=fuga cs3=bar
```

`cs2` becomes `foo hoge=fuga`. With `parse_strict_mode false`, every `key=`
starts a new field, so `cs2` becomes `foo` and an extra `hoge` field with
`fuga` is added.

The default key file contains the ArcSight dictionary and the Palo Alto
Networks PAN-OS keys. In strict mode, other vendor-specific keys are appended
to the previous value (a key at the start of the extension still becomes a
field). Add them with `cef_additional_keys`, use your own key file, or set
`parse_strict_mode false`.

### Escape sequences

CEF escapes `|` and `\` in header fields, and `=` and `\` in extension
values, with a backslash, and encodes line breaks in extension values as `\n`
and `\r`. With `cef_unescape true`:

- an escaped `\|` does not end a header field, and an escaped `\=` does not
  start a new key;
- `\|` and `\\` in header fields, and `\=`, `\\`, `\|`, `\n` and `\r` in
  extension values, are unescaped. Other backslash sequences are kept.

For example, `CEF:0|Vend\|or|...|msg=a\=b cs1=C:\\temp` gives
`cef_device_vendor` = `Vend|or`, `msg` = `a=b` and `cs1` = `C:\temp`.

The default is `false`, which keeps the behaviour of 1.1.0 and earlier: escape
sequences are left in the values, and an escaped `|` or `=` can split fields
incorrectly. Enable it for new setups; the default may change in a future
major version.

## Development

The easiest way is the included [Dev Container](.devcontainer/devcontainer.json)
(VS Code / GitHub Codespaces), which sets up Ruby and runs `bundle install`:

```bash
bundle exec rake spec

# with a local coverage report (coverage/index.html)
COVERAGE=1 bundle exec rake spec
```

Without the Dev Container, any Docker host works:

```bash
docker run --rm -v "$PWD":/app -w /app ruby:3.4 \
  bash -c "bundle install && bundle exec rake spec"
```

Bug reports and pull requests are welcome on
[GitHub](https://github.com/lunardial/fluent-plugin-parser_cef).

## License

The gem is available as open source under the terms of the [MIT License](LICENSE).
