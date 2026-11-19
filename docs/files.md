# Gooba Files validation

The initial implementation uses a separate Quickshell window and GIO worker process.
The automated suite covers local browsing/search, multi-selection and tabs, image/text
previews, exclusive file creation, copy/move/rename conflicts, directory recursion,
symlink preservation, cancellation, ZIP round-trips, malicious archive paths and links,
bookmark persistence, and loading the complete window with its actual backend.

Live-session checks to perform: Super+E after selecting Gooba Files in Default apps;
clipboard exchange with Thunar; dragging selected files between panes; moving a temporary
file to Trash and restoring it; removable and authenticated GVfs locations. These require
the host Wayland/session bus, which the development sandbox cannot access.
