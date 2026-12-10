# Agent Guide — laravelv/filesystem

Standalone filesystem package. `safe_path` must keep every operation inside
the root — test path traversal (`..`) AND symlink escape when touching it.
`S3Filesystem` is a real SigV4 client (`net.s3`); keep the key-jailing
identical to `Filesystem.safe_path`.

Verify: `v vet . && v test .` (plus stock 0.5.3 loop before push).
