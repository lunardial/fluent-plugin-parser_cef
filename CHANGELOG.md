# Changelog

All notable changes to this project are documented in this file.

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
