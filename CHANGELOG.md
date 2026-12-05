# Changelog

All notable changes to this project are documented in this file.

## 1.2.0 - 2026-12-05

### Added

- `cef_unescape` option to handle CEF escape sequences: escaped `|` in
  header fields and escaped `=` in extension values no longer act as
  separators, and `\|` `\\` (header) and `\=` `\\` `\|` `\n` `\r`
  (extension) are unescaped. Defaults to `false`, which keeps the 1.1.0
  output (#14).

### Removed

- The outdated `.rubocop.yml`, which current RuboCop rejects and which was
  shipped in the gem (#15).

## 1.1.0 - 2026-12-05

### Added

- Lines with a syslog `<PRI>` value (added as `syslog_pri`), an RFC 5424
  header (adds `syslog_version`, `syslog_procid`, `syslog_msgid` and
  `syslog_structured_data`; APP-NAME goes to `syslog_tag`) or no syslog
  header (starting with `CEF:`) are now parsed instead of being emitted
  as `raw` (#3, #8, #12; based on #4).
- Palo Alto Networks PAN-OS keys in the default key file (#6, #12).
- `cef_additional_keys` option to add known keys for strict mode (#12).

### Fixed

- Strict mode: when the first extension key was not a known key, the
  whole extension was dropped. Such a key now becomes a field (#12).
- Timestamps ending in `Z` are read as UTC (#12).

## 1.0.1 - 2026-12-05

### Fixed

- The gem can be installed on Ruby 3.x and later again:
  `required_ruby_version` is now `>= 2.7` instead of `~> 2.1`, which
  limited 1.0.0 to Ruby 2.x (#10; also requested in #7, #9).

### Changed

- CI moved from Travis CI to GitHub Actions and runs on Ruby 2.7 and
  3.1 - 4.0 (#10).
- Releases are published from GitHub Actions via RubyGems Trusted
  Publishing (#10).
- Gem metadata now includes `source_code_uri`, `bug_tracker_uri` and
  `rubygems_mfa_required`, and the summary and description were
  rewritten (#10).
- README rewritten; the parameter `syslog_timestamp_format` was
  documented under a wrong name (#10).

No change to parsing behaviour.

## 1.0.0 - 2017-12-03

### Changed

- Migrated to the Fluentd v0.14 plugin API; requires Fluentd v0.14 or
  later (#1).

## 0.3.1 - 2017-02-23

### Changed

- Required Ruby version changed from 2.0 to 2.1.

## 0.3.0 - 2017-02-23

### Changed

- Invalid UTF-8 characters are replaced with `?`.

## 0.2.0 - 2017-01-06

### Added

- `log_utc_offset` option and support for timestamps with a time zone.

## 0.1.1 - 2016-12-06

- Code quality fixes.

## 0.1.0 - 2016-12-05

- Initial release.
