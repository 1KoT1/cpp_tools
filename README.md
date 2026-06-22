# cpp_tools

A collection of Vim tools for C++ development. The plugin automates repetitive editing tasks so you can stay in the editor while working on a codebase.

The plugin does **not** define any key mappings. That avoids clashes with your own maps, `<Leader>` choice, and other plugins—you assign shortcuts yourself in `vimrc` (see each command below).

**Dependency:** some defaults rely on [UltiSnips](https://github.com/SirVer/ultisnips). Install it where a command requires it, or override that command's `g:` options in its customization section below.

## Installation

### vim-plug

```vim
Plug '1KoT1/cpp_tools'
```

Run `:PlugInstall` (or `:PlugUpdate` after restart).

### Manual

```sh
git clone https://github.com/1KoT1/cpp_tools.git \
  ~/.vim/pack/plugins/start/cpp_tools
```

If `:help cpp_tools` does not work:

```vim
:helptags ALL
" or
:helptags /path/to/cpp_tools/doc
```

## Commands

| Command | Description |
|---------|-------------|
| [`:CppToolsCreateClass`](#cpptoolscreateclass) | Create a matching `.h` / `.cpp` pair for a C++ class |

## CppToolsCreateClass

Create header and source files for a C++ class. Aborts if either target file already exists.

### Usage

1. Add to open file a line:

   ```
   create class [Namespaces] ClassName
   ```

2. Run `:CppToolsCreateClass` (see [Keymap](#keymap) below—using a mapping is strongly recommended).
3. On success the line is removed from the buffer (and saved when the buffer has a file name and is modifiable).
4. The `.cpp` file is written first, then the `.h` file is created and opened.
5. If the project uses CMake (`CMakeLists.txt` in the project root) and `g:cpp_tools_create_class_update_cmake` is enabled, the created `.cpp` is added to a cmake target (see [CMake integration](#cmake-integration)).

| Part | Description |
|------|-------------|
| `create class` | Required prefix |
| `Namespaces` | Optional `ns1::ns2::...` (any depth) |
| `ClassName` | Required class name |

Examples:

```
create class Widget
create class foo::bar Widget
```

With default path builders, `create class foo::bar Widget` creates:

```
{root}/include/foo/bar/Widget.h
{root}/src/foo/bar/Widget.cpp
```

`{root}` comes from `g:cpp_tools_project_root` (default: `getcwd()`).

### Keymap

**Strongly recommended:** map this command in your `vimrc`. The plugin will not do it for you, and typing the full command name on every class is tedious.

Example (`<Leader>` must be set earlier in your config, e.g. `let mapleader = ","`):

```vim
nnoremap <leader>c :CppToolsCreateClass<CR>
```

Pick any keys that fit your workflow; `<leader>c` is only an example.

### Customization

Each option may be a `Funcref` or a `String` naming a callable (autoload function or built-in such as `getcwd`).

| Variable | Role | Default |
|----------|------|---------|
| `g:cpp_tools_project_root` | Project root | `'getcwd'` |
| `g:cpp_tools_create_class_header_path` | Header path | `'cpp_tools#HeaderPath'` |
| `g:cpp_tools_create_class_source_path` | Source path | `'cpp_tools#SourcePath'` |
| `g:cpp_tools_create_class_fill_source` | Write `.cpp` | `'cpp_tools#FillSource'` |
| `g:cpp_tools_create_class_fill_header` | Write `.h` (UltiSnips `cla` by default) | `'cpp_tools#FillHeader'` |
| `g:cpp_tools_create_class_update_cmake` | Add `.cpp` to a cmake target after creation | `1` |
| `g:cpp_tools_cmake_build_dir` | CMake build directory | `'cpp_tools#cmake#BuildDir'` |

### CMake integration

When `g:cpp_tools_create_class_update_cmake` is non-zero and `CMakeLists.txt` exists in the project root:

1. After both `.h` and `.cpp` are created, the plugin finds a configured cmake build directory (cached per session).
2. It runs `cmake --build <dir> --target help` to list targets.
3. Utility targets (`all`, `clean`, `install`, …) and intermediate file targets (`.o`, `.i`, `.s`, …) are filtered out.
4. If several targets remain, you pick one via `inputlist`; a single target is used automatically.
5. The plugin finds the target in `CMakeLists.txt` and appends the `.cpp` path (relative to that file).

The default build-directory search looks for `CMakeCache.txt` in direct subdirectories of the project root and its parent directory (`build/`, `cmake-build-*`, etc.). Override with `g:cpp_tools_cmake_build_dir`.

If cmake integration fails (no build dir, no targets, user cancelled selection), a warning is shown and the created files are kept.

Limitations:

- Requires an already configured cmake build directory.
- Supports `add_executable`, `add_library`, `target_sources`, and `set(SRC …)` used from those commands.
- Does not handle `file(GLOB …)` or other generated source lists.

Disable cmake step:

```vim
let g:cpp_tools_create_class_update_cmake = 0
```

Custom build directory:

```vim
function! MyCmakeBuildDir(root)
  return a:root . '/../build'
endfunction
let g:cpp_tools_cmake_build_dir = 'MyCmakeBuildDir'
```

Fixed project root:

```vim
function! MyProjectPath(root, namespaces, class_name)
  return '/path/to/my/project'
endfunction
let g:cpp_tools_project_root = 'MyProjectPath'
```

Custom header path:

```vim
function! MyHeaderPath(root, namespaces, class_name)
  return a:root . '/headers/' . a:class_name . '.h'
endfunction
let g:cpp_tools_create_class_header_path = 'MyHeaderPath'
```

Header without UltiSnips:

```vim
function! MyFillHeader(path, namespaces, class_name)
  call writefile(['#pragma once', ''], a:path)
  execute 'edit' fnameescape(a:path)
endfunction
let g:cpp_tools_create_class_fill_header = 'MyFillHeader'
```

## Documentation

Full help inside Vim:

```vim
:help cpp_tools
:help :CppToolsCreateClass
```

See also `doc/cpp_tools.txt`.
