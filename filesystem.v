module filesystem

import net.s3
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
	full := '${f.root}/${clean}'
	// Symlink escape: resolve the closest existing ancestor and require it
	// to stay under the (resolved) root. A symlink inside root pointing
	// outside, or a symlinked root itself, is denied.
	root_real := os.real_path(f.root)
	root_check := if root_real == '' {
		os.abs_path(f.root).replace('\\', '/')
	} else {
		root_real.replace('\\', '/')
	}
	root_norm := root_check.trim_right('/')
	mut probe := full
	for {
		if os.is_file(probe) || os.is_dir(probe) {
			break
		}
		parent := probe.all_before_last('/')
		if parent == '' || parent == probe {
			probe = f.root
			break
		}
		probe = parent
	}
	resolved := os.real_path(probe)
	if resolved == '' {
		return error('filesystem: path unavailable')
	}
	res_norm := resolved.replace('\\', '/')
	under_root := res_norm == root_norm || res_norm.starts_with(root_norm + '/')
	// When the root (or tail) does not exist yet, the nearest existing
	// ancestor sits ABOVE the root. Nonexistent components cannot be
	// symlinks, so the lexical check below carries the jail; a symlink
	// strictly between root and the file would surface as an existing
	// ancestor below the root and is denied above.
	above_root := root_norm.starts_with(res_norm + '/')
	if !under_root && !above_root {
		return error('filesystem: path escapes root')
	}
	// Belt and suspenders for not-yet-created tails: the joined absolute
	// path must also sit under the root.
	joined := os.abs_path(full).replace('\\', '/')
	if joined != root_norm && !joined.starts_with(root_norm + '/') {
		return error('filesystem: path escapes root')
	}
	return full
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

// S3Config holds S3-compatible credentials. `endpoint` accepts a full URL
// (`https://s3.fr-par.scw.cloud`), `host:port` for local MinIO-style
// testing, or '' for AWS with `region`. Never commit these values —
// `S3Config.from_env` reads the standard `S3_*/AWS_*` variables.
pub struct S3Config {
pub:
	endpoint string
	bucket   string
	key      string
	secret   string
	region   string = 'us-east-1'
}

// S3Filesystem speaks REAL S3-compatible storage (AWS SigV4 via `net.s3`):
// PUT/GET/HEAD/DELETE, prefix listing, presigned download URLs, and
// multipart upload for large payloads. Object keys are jailed exactly like
// local paths (`..` rejected). Every operation hits the network and returns
// its error — there is no local mirror anymore (use `Filesystem` for disk).
@[heap]
pub struct S3Filesystem {
pub:
	config S3Config
mut:
	client s3.Client
	made   bool
}

fn s3_creds(c S3Config) s3.Credentials {
	return s3.Credentials{
		access_key_id:     c.key
		secret_access_key: c.secret
		region:            c.region
		bucket:            c.bucket
		endpoint:          c.endpoint
	}
}

// new_s3_filesystem creates a real S3-backed driver. Credentials are NOT
// validated here (no network on construction); the first operation fails
// closed on bad config.
pub fn new_s3_filesystem(config S3Config) &S3Filesystem {
	return &S3Filesystem{
		config: config
		client: s3.new_client(s3_creds(config))
		made:   true
	}
}

// new_s3_filesystem_from_env builds credentials from the standard
// `S3_*/AWS_*` environment variables (see `s3.Credentials.from_env`).
pub fn new_s3_filesystem_from_env() &S3Filesystem {
	creds := s3.Credentials.from_env()
	return &S3Filesystem{
		config: S3Config{
			endpoint: creds.endpoint
			bucket:   creds.bucket
			key:      creds.access_key_id
			secret:   creds.secret_access_key
			region:   creds.region
		}
		client: s3.new_client(creds)
		made:   true
	}
}

fn (s S3Filesystem) keyed(name string) !string {
	if name.contains('..') {
		return error('filesystem: path traversal denied')
	}
	clean := name.trim_left('/').replace('\\', '/')
	if clean == '' {
		return error('filesystem: empty path')
	}
	return clean
}

// put stores content at key (in-memory upload; use `put_large` past ~100MiB).
pub fn (mut s S3Filesystem) put(name string, content string) ! {
	s.client.put(s.keyed(name)!, content.bytes(), s3.PutOptions{
		bucket: s.config.bucket
	})!
}

// put_large uploads via multipart (streamed parts, works past memory scale).
pub fn (mut s S3Filesystem) put_large(name string, content string) ! {
	s.client.upload_bytes_multipart(s.keyed(name)!, content.bytes(), s3.PutOptions{
		bucket: s.config.bucket
	})!
}

// get reads key fully into memory.
pub fn (mut s S3Filesystem) get(name string) !string {
	return s.client.get_string(s.keyed(name)!, s3.GetOptions{
		bucket: s.config.bucket
	})!
}

// exists reports presence via HEAD (false on 404 AND on network errors —
// use `stat` when you must distinguish).
pub fn (mut s S3Filesystem) exists(name string) bool {
	key := s.keyed(name) or { return false }
	return s.client.exists(key, s3.StatOptions{
		bucket: s.config.bucket
	}) or { return false }
}

// size returns the byte length via HEAD.
pub fn (mut s S3Filesystem) size(name string) !i64 {
	return s.client.size(s.keyed(name)!, s3.StatOptions{
		bucket: s.config.bucket
	})!
}

// delete removes key (S3 deletes are idempotent).
pub fn (mut s S3Filesystem) delete(name string) ! {
	s.client.delete(s.keyed(name)!, s3.StatOptions{
		bucket: s.config.bucket
	})!
}

// list returns up to `max_keys` object keys under prefix.
pub fn (mut s S3Filesystem) list(prefix string, max_keys int) ![]string {
	res := s.client.list(s3.ListOptions{
		bucket:   s.config.bucket
		prefix:   prefix
		max_keys: max_keys
	})!
	mut out := []string{}
	for o in res.objects {
		out << o.key
	}
	return out
}

// presigned_url returns a time-limited GET URL for key (no network call —
// pure SigV4, safe to unit-test offline).
pub fn (mut s S3Filesystem) presigned_url(name string, expires_seconds int) !string {
	return s.client.presign(s.keyed(name)!, s3.PresignOptions{
		bucket:     s.config.bucket
		expires_in: expires_seconds
	})!
}
