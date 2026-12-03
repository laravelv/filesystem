module filesystem

import os

fn test_local_filesystem() {
	dir := os.join_path(os.temp_dir(), 'laravel_v_pkg_fs_test')
	os.rmdir_all(dir) or {}
	f := new_filesystem(dir)
	f.put('hello.txt', 'hi') or { panic(err) }
	assert f.exists('hello.txt')
	assert (f.get('hello.txt') or { '' }) == 'hi'
	f.delete('hello.txt')
	assert !f.exists('hello.txt')
	os.rmdir_all(dir) or {}
}
