# laravelv/filesystem

Filesystem abstraction for Laravel V (`import laravelv.filesystem`).
`Filesystem` roots all paths under one directory; `S3Filesystem` mirrors
the surface against bucket-style storage.

## Install

```sh
mkdir -p .vmodules/laravelv
git clone https://github.com/laravelv/filesystem .vmodules/laravelv/filesystem
git -C .vmodules/laravelv/filesystem checkout v0.1.0
```

## Use

```v
import laravelv.filesystem

f := filesystem.new_filesystem('storage/app')
f.put('hello.txt', 'hi')!
text := f.get('hello.txt')!
```
