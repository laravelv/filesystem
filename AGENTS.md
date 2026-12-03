# Agent Guide — laravel-v/filesystem

Standalone filesystem package. `safe_path` must keep every operation inside
the root — test path traversal (`..`) when touching it. The S3 mirror is a
local-backed stand-in; keep both surfaces identical.

Verify: `v vet . && v test .` (plus stock 0.5.2 loop before push).
