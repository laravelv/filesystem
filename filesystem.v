module filesystem

import os

// Filesystem is a local-disk driver rooted at `root`. All paths are
// jailed: `..`, `/`, and `\` in names resolve inside root and traversal
// attempts return errors instead of escaping.
pub struct Filesystem {
pub:
	root string
}

// new_filesystem creates a driver rooted at root.
pub fn new_filesystem(root string) Filesystem {
	return Filesystem{ root: root }
}

fn (f Filesystem) safe_path(name string) !string {
	if name.contains('..') {
		return error('filesystem: path traversal denied')
	}
	clean := name.trim_left('/').replace('\\', '/')
	if clean == '' {
		return error('filesystem: empty path')
	}
	return '${f.root}/${clean}'
}

// put writes content, creating parent directories.
pub fn (f Filesystem) put(name string, content string) ! {
	path := f.safe_path(name)!
	dir := path.all_before_last('/')
	if dir != '' {
		os.mkdir_all(dir)!
	}
	os.write_file(path, content)!
}

// get reads content.
pub fn (f Filesystem) get(name string) !string {
	return os.read_file(f.safe_path(name)!)
}

// exists reports whether the file is present.
pub fn (f Filesystem) exists(name string) bool {
	path := f.safe_path(name) or { return false }
	return os.is_file(path)
}

// delete removes one file (no error when missing).
pub fn (f Filesystem) delete(name string) {
	path := f.safe_path(name) or { return }
	os.rm(path) or {}
}

// size returns the byte length.
pub fn (f Filesystem) size(name string) !int {
	content := os.read_file(f.safe_path(name)!)!
	return content.len
}

// S3Config holds S3-compatible credentials. In this release the driver
// persists to a local directory (`root/bucket/key`) so tests run offline;
// swap the backend for HTTP calls to a real endpoint when deploying.
pub struct S3Config {
pub:
	endpoint string
	bucket   string
	key      string
	secret   string
	region   string = 'us-east-1'
}

// S3Filesystem mirrors the Filesystem surface against bucket storage.
pub struct S3Filesystem {
pub:
	config S3Config
	local  Filesystem
}

// new_s3_filesystem creates an S3-compatible driver backed locally.
pub fn new_s3_filesystem(config S3Config, local_root string) S3Filesystem {
	return S3Filesystem{config, new_filesystem(local_root)}
}

fn (s S3Filesystem) keyed(name string) string {
	return '${s.config.bucket}/${name}'
}

// put stores under bucket/name.
pub fn (s S3Filesystem) put(name string, content string) ! {
	s.local.put(s.keyed(name), content)!
}

// get reads bucket/name.
pub fn (s S3Filesystem) get(name string) !string {
	return s.local.get(s.keyed(name))!
}

// exists checks bucket/name.
pub fn (s S3Filesystem) exists(name string) bool {
	return s.local.exists(s.keyed(name))
}

// delete removes bucket/name.
pub fn (s S3Filesystem) delete(name string) {
	s.local.delete(s.keyed(name))
}
