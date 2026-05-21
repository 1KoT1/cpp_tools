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
