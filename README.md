# laravel-v/filesystem

Filesystem abstraction for Laravel V (`import filesystem`). `Filesystem`
roots all paths under one directory; `S3Filesystem` mirrors the surface
against bucket-style storage.

## Install

```sh
mkdir -p .vmodules
git clone https://github.com/laravel-v/filesystem .vmodules/filesystem
git -C .vmodules/filesystem checkout v0.1.0
```

## Use

```v
import filesystem

f := filesystem.new_filesystem('storage/app')
f.put('hello.txt', 'hi')!
text := f.get('hello.txt')!
```
