# Changelog

## Unreleased

## 0.2.0 — 2026-12-01

- Add an update panel with daily checks, release notes and explicit installation.
- Validate update archives and checksums, retain backups, and atomically replace the app.
- Add compatible release archive and checksum generation.
- Remember file-opening applications by file type and serialize preference writes.
- Fix bookmark context actions to use the selected folder.
- Include the installation wrapper and documentation in release archives.

Known limitation: the built-in updater does not authenticate to private GitHub
repositories. Download this private release through authenticated GitHub access.

## Initial source import

- Import the existing Gooba Shell source into a standalone repository.
- Add an installation entry point with dependency checks and optional package installation.
- Document local components, deployment boundaries, and Git version management.

The imported project described itself as 0.1.0. No release tag has been created;
this snapshot includes subsequent local development whose release history has
not yet been reconstructed.
