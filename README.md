# laravelv/filesystem

[![CI](https://github.com/laravelv/filesystem/actions/workflows/ci.yml/badge.svg)](https://github.com/laravelv/filesystem/actions/workflows/ci.yml) [![Version](https://img.shields.io/github/v/tag/laravelv/filesystem)](https://github.com/laravelv/filesystem/releases)

Filesystem abstraction for Laravel V (`import laravelv.filesystem`).
`Filesystem` roots all paths under one directory (traversal- and
symlink-jailed); `S3Filesystem` is a real SigV4 S3-compatible client
(put/get/delete/size/list/presigned URLs/multipart).

## Install

```sh
mkdir -p .vmodules/laravelv
git clone https://github.com/laravelv/filesystem .vmodules/laravelv/filesystem
git -C .vmodules/laravelv/filesystem checkout v0.7.1
```

## Use

```v
import laravelv.filesystem

f := filesystem.new_filesystem('storage/app')
f.put('hello.txt', 'hi')!
text := f.get('hello.txt')!
```

## License

MIT — see [LICENSE](LICENSE).
