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

The syslog timestamp becomes the event time. Lines that do not match the
expected format are emitted as `{"raw": "<the original line>"}`.

### Supported input format

Each line must start with a traditional (RFC 3164 style) syslog header —
timestamp, hostname and an optional tag — followed by the CEF message:

```text
<timestamp> <hostname> [<tag>] CEF:0|Vendor|Product|Version|SignatureID|Name|Severity|Extension
```

A leading `<PRI>` value, RFC 5424 headers and CEF messages without a syslog
header are not supported yet and are emitted as `raw`.

## Parameters

| Name                      | Type    | Default                                       | Description |
|---------------------------|---------|-----------------------------------------------|-------------|
| `log_format`              | string  | `syslog`                                      | Input format. Only `syslog` is supported. |
| `log_utc_offset`          | string  | `nil`                                         | UTC offset (e.g. `+09:00`) used when the timestamp has no time zone. When unset or invalid, the system time zone is used. Ignored for timestamps that include a time zone. |
| `syslog_timestamp_format` | string  | `\w{3}\s+\d{1,2}\s\d{2}:\d{2}:\d{2}`          | Regular expression that matches the syslog timestamp. The default matches `Dec  5 10:00:00`. |
| `cef_version`             | integer | `0`                                           | CEF version in the `CEF:<version>` header. |
| `parse_strict_mode`       | bool    | `true`                                        | Only treat known CEF keys as keys. See below. |
| `cef_keyfilename`         | string  | `config/cef_version_0_keys.yaml`              | YAML file with the known CEF keys used in strict mode. Relative paths are resolved from the plugin directory. |
| `output_raw_field`        | bool    | `false`                                       | Also add the original line as `raw` when parsing succeeds. |

### Strict mode

CEF extension values may contain spaces and `=`. With `parse_strict_mode true`,
only the keys listed in `cef_keyfilename` start a new field, so for

```text
cs1=test cs2=foo hoge=fuga cs3=bar
```

`cs2` becomes `foo hoge=fuga`. With `parse_strict_mode false`, every `key=`
starts a new field, so `cs2` becomes `foo` and an extra `hoge` field with
`fuga` is added.

In strict mode, vendor-specific keys that are not in the key file are appended
to the previous value. Use your own key file, or `parse_strict_mode false`, if
your devices send such keys.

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
