let s:build_dir_cache = {}

let s:utility_targets = [
			\ 'all', 'clean', 'test', 'install', 'package',
			\ 'edit_cache', 'rebuild_cache', 'list_install_components',
			\ 'depend', 'install/local', 'install/strip',
			\ ]

let s:temp_extensions = [
			\ 'o', 'i', 's', 'obj', 'asm', 'd', 'gcno', 'gcda',
			\ ]

function! s:CallConfigured(func_ref, args) abort
	if type(a:func_ref) == v:t_func
		return call(a:func_ref, a:args)
	endif

	if !exists('*' . a:func_ref)
		throw 'cpp_tools: function not found: ' . a:func_ref
	endif

	return call(function(a:func_ref), a:args)
endfunction

function! s:Warn(msg) abort
	echohl WarningMsg
	echom 'cpp_tools: ' . a:msg
	echohl None
endfunction

function! s:NormalizeDir(path) abort
	return substitute(fnamemodify(a:path, ':p'), '/$', '', '')
endfunction

function! cpp_tools#cmake#ProjectUsesCmake(root) abort
	return filereadable(s:NormalizeDir(a:root) . '/CMakeLists.txt')
endfunction

function! cpp_tools#cmake#GetBuildDir(root) abort
	let l:key = s:NormalizeDir(a:root) . '/'
	if has_key(s:build_dir_cache, l:key)
		return s:build_dir_cache[l:key]
	endif
	let s:build_dir_cache[l:key] = cpp_tools#cmake#CallBuildDir(a:root)
	return s:build_dir_cache[l:key]
endfunction

function! cpp_tools#cmake#CallBuildDir(root) abort
	return s:CallConfigured(g:cpp_tools_cmake_build_dir, [a:root])
endfunction

function! s:BuildDirFromCache(cache_path) abort
	if filereadable(a:cache_path)
		return fnamemodify(fnamemodify(a:cache_path, ':h'), ':p')
	endif
	return ''
endfunction

function! cpp_tools#cmake#BuildDir(root) abort
	let l:root = s:NormalizeDir(a:root)
	let l:parent = fnamemodify(l:root, ':h')

	for l:cache in glob(l:root . '/build/**/CMakeCache.txt', 0, 1)
		let l:dir = s:BuildDirFromCache(l:cache)
		if !empty(l:dir)
			return l:dir
		endif
	endfor

	for l:cache in glob(l:parent . '/build/**/CMakeCache.txt', 0, 1)
		let l:dir = s:BuildDirFromCache(l:cache)
		if !empty(l:dir)
			return l:dir
		endif
	endfor

	for l:cache in glob(l:root . '/*/CMakeCache.txt', 0, 1)
		let l:dir = s:BuildDirFromCache(l:cache)
		if !empty(l:dir)
			return l:dir
		endif
	endfor

	return ''
endfunction

function! s:GetGenerator(build_dir) abort
	let l:cache = fnamemodify(a:build_dir, ':p') . 'CMakeCache.txt'
	if !filereadable(l:cache)
		return ''
	endif

	for l:line in readfile(l:cache)
		if l:line =~# '^CMAKE_GENERATOR:'
			return split(l:line, '=', 1)[1]
		endif
	endfor
	return ''
endfunction

function! s:IsRelevantTarget(name) abort
	if index(s:utility_targets, a:name) >= 0
		return v:false
	endif

	let l:ext = fnamemodify(a:name, ':e')
	if !empty(l:ext) && index(s:temp_extensions, l:ext) >= 0
		return v:false
	endif

	return v:true
endfunction

function! s:ParseNinjaTargets(output) abort
	let l:targets = []
	let l:found = v:false
	for l:line in a:output
		if !l:found
			if l:line =~# 'All primary targets'
				let l:found = v:true
			endif
			continue
		endif
		if empty(l:line)
			continue
		endif
		let l:target = split(l:line, ':')[0]
		if !empty(l:target) && s:IsRelevantTarget(l:target)
			call add(l:targets, l:target)
		endif
	endfor
	return l:targets
endfunction

function! s:ParseMakeTargets(output) abort
	let l:targets = []
	if len(a:output) <= 1
		return l:targets
	endif

	for l:line in a:output[1:]
		let l:parts = split(l:line)
		if len(l:parts) > 1
			let l:target = l:parts[1]
			if !empty(l:target) && s:IsRelevantTarget(l:target)
				call add(l:targets, l:target)
			endif
		endif
	endfor
	return l:targets
endfunction

function! cpp_tools#cmake#ListTargets(build_dir) abort
	if !executable('cmake')
		return []
	endif

	let l:build_dir = fnamemodify(a:build_dir, ':p')
	let l:cmd = 'cmake --build ' . shellescape(l:build_dir)
				\ . ' --target help 2>&1'
	let l:output = split(system(l:cmd), "\n")
	if v:shell_error != 0
		return []
	endif

	let l:generator = s:GetGenerator(l:build_dir)
	if l:generator =~# 'Ninja'
		return s:ParseNinjaTargets(l:output)
	endif
	if l:generator =~# 'Unix Makefiles'
		return s:ParseMakeTargets(l:output)
	endif

	return filter(map(l:output, {_, v -> split(v, ':')[0]}),
				\ {_, v -> !empty(v) && s:IsRelevantTarget(v)})
endfunction

function! cpp_tools#cmake#SelectTarget(targets) abort
	if empty(a:targets)
		return ''
	endif
	if len(a:targets) == 1
		return a:targets[0]
	endif

	let l:choices = map(copy(a:targets), {i, t -> printf('%d: %s', i + 1, t)})
	let l:idx = inputlist(l:choices)
	if l:idx < 1
		return ''
	endif
	return a:targets[l:idx - 1]
endfunction

function! s:ResolveTargetVariables(lines, target) abort
	let l:vars = [a:target]
	for l:line in a:lines
		let l:m = matchlist(l:line,
					\ '\vset\s*\(\s*([A-Za-z_][A-Za-z0-9_]*)\s+"([^"]+)"\s*\)')
		if !empty(l:m) && l:m[2] ==# a:target && index(l:vars, '${' . l:m[1] . '}') < 0
			call add(l:vars, '${' . l:m[1] . '}')
		endif
		let l:m = matchlist(l:line,
					\ '\vset\s*\(\s*([A-Za-z_][A-Za-z0-9_]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\)')
		if !empty(l:m) && l:m[2] ==# a:target && index(l:vars, '${' . l:m[1] . '}') < 0
			call add(l:vars, '${' . l:m[1] . '}')
		endif
	endfor
	return l:vars
endfunction

function! s:TargetTokenMatches(token, names) abort
	return index(a:names, a:token) >= 0
endfunction

function! s:FindCommandEnd(lines, start_idx, open_col) abort
	let l:depth = 0
	let l:started = v:false
	for l:i in range(a:start_idx, len(a:lines) - 1)
		let l:line = a:lines[l:i]
		let l:col = a:start_idx == l:i ? a:open_col : 0
		while l:col < strlen(l:line)
			let l:ch = l:line[l:col]
			if l:ch ==# '('
				let l:depth += 1
				let l:started = v:true
			elseif l:ch ==# ')'
				let l:depth -= 1
				if l:started && l:depth == 0
					return [l:i, l:col]
				endif
			endif
			let l:col += 1
		endwhile
	endfor
	return [-1, -1]
endfunction

function! s:CommandTargetToken(line) abort
	let l:m = matchlist(a:line,
				\ '\v(add_executable|add_library|target_sources)\s*\(\s*([^ )]+)')
	if empty(l:m)
		return ''
	endif
	return l:m[2]
endfunction

function! s:FindSetBlock(lines, var_name) abort
	for l:idx in range(len(a:lines))
		let l:line = a:lines[l:idx]
		if l:line !~# '\vset\s*\(\s*' . a:var_name . '\s'
			continue
		endif
		if l:line =~# '\vset\s*\(\s*' . a:var_name . '\s+"'
			continue
		endif

		let l:open_col = stridx(l:line, '(')
		let [l:end_idx, l:end_col] = s:FindCommandEnd(a:lines, l:idx, l:open_col)
		if l:end_idx >= 0
			return [l:idx, l:end_idx, l:end_col, 'set']
		endif
	endfor
	return []
endfunction

function! s:FindSetVarsInBlock(block) abort
	let l:vars = []
	let l:pos = 0
	while v:true
		let l:m = matchlist(a:block, '\v\$\{([A-Za-z_][A-Za-z0-9_]*)\}', l:pos)
		if empty(l:m)
			break
		endif
		if index(l:vars, l:m[1]) < 0
			call add(l:vars, l:m[1])
		endif
		let l:next = match(a:block, '\v\$\{' . l:m[1] . '\}', l:pos)
		if l:next < 0
			break
		endif
		let l:pos = l:next + 1
	endwhile
	return l:vars
endfunction

function! s:SetBlockLooksLikeSources(lines, location) abort
	let [l:start_idx, l:end_idx] = a:location[0 : 1]
	let l:block = join(a:lines[l:start_idx : l:end_idx], ' ')
	return l:block =~# '\v\.(c|cc|cpp|cxx|h|hpp|hxx)\>'
endfunction

function! s:PreferSourceSetLocation(lines, locations) abort
	for l:loc in a:locations
		if s:SetBlockLooksLikeSources(a:lines, l:loc)
			return l:loc
		endif
	endfor
	return a:locations[0]
endfunction

function! s:FindTargetCommand(lines, target) abort
	let l:names = s:ResolveTargetVariables(a:lines, a:target)
	for l:idx in range(len(a:lines))
		let l:line = a:lines[l:idx]
		if l:line !~# '\v(add_executable|add_library|target_sources)\s*\('
			continue
		endif

		let l:token = s:CommandTargetToken(l:line)
		if empty(l:token) || !s:TargetTokenMatches(l:token, l:names)
			continue
		endif

		let l:open_col = stridx(l:line, '(')
		let [l:end_idx, l:end_col] = s:FindCommandEnd(a:lines, l:idx, l:open_col)
		if l:end_idx < 0
			continue
		endif

		let l:cmd_block = join(a:lines[l:idx : l:end_idx], "\n")
		let l:set_locations = []
		for l:var in s:FindSetVarsInBlock(l:cmd_block)
			let l:set_loc = s:FindSetBlock(a:lines, l:var)
			if !empty(l:set_loc)
				call add(l:set_locations, l:set_loc)
			endif
		endfor
		if !empty(l:set_locations)
			return s:PreferSourceSetLocation(a:lines, l:set_locations)
		endif
		return [l:idx, l:end_idx, l:end_col, 'command']
	endfor

	return []
endfunction

function! s:InsertSourceLine(lines, end_idx, end_col, rel_path) abort
	let l:line = a:lines[a:end_idx]
	let l:before = strpart(l:line, 0, a:end_col)
	if !empty(trim(l:before))
		let a:lines[a:end_idx] = l:before . ' ' . a:rel_path
					\ . strpart(l:line, a:end_col)
		return a:lines
	endif

	let l:indent = ''
	if a:end_idx > 0
		let l:indent = matchstr(a:lines[a:end_idx - 1], '^\s*')
	endif
	call insert(a:lines, l:indent . a:rel_path, a:end_idx)
	return a:lines
endfunction

function! s:RelativeSourcePath(cmake_file, cpp_path) abort
	let l:from_parts = split(fnamemodify(a:cmake_file, ':h:p'), '/')
	let l:to_parts = split(fnamemodify(a:cpp_path, ':p'), '/')
	while len(l:from_parts) > 0 && len(l:to_parts) > 0
				\ && l:from_parts[0] ==# l:to_parts[0]
		call remove(l:from_parts, 0)
		call remove(l:to_parts, 0)
	endwhile
	if empty(l:from_parts)
		return join(l:to_parts, '/')
	endif
	return repeat('../', len(l:from_parts)) . join(l:to_parts, '/')
endfunction

function! cpp_tools#cmake#FindTargetCMakeFile(root, target) abort
	let l:root = fnamemodify(a:root, ':p')
	for l:cmake_file in glob(l:root . '**/CMakeLists.txt', 0, 1)
		let l:lines = readfile(l:cmake_file)
		if !empty(s:FindTargetCommand(l:lines, a:target))
			return l:cmake_file
		endif
	endfor
	return ''
endfunction

function! cpp_tools#cmake#AddSourceToTarget(cmake_file, target, cpp_path) abort
	let l:lines = readfile(a:cmake_file)
	let l:rel_path = s:RelativeSourcePath(a:cmake_file, a:cpp_path)
	let l:file_text = join(l:lines, "\n")
	if l:file_text =~# '\<' . escape(l:rel_path, '/.') . '\>'
		return v:true
	endif

	let l:location = s:FindTargetCommand(l:lines, a:target)
	if empty(l:location)
		return v:false
	endif

	let [l:start_idx, l:end_idx, l:end_col, l:kind] = l:location
	let l:lines = s:InsertSourceLine(l:lines, l:end_idx, l:end_col, l:rel_path)

	call writefile(l:lines, a:cmake_file)
	return v:true
endfunction

function! cpp_tools#cmake#AddCppToProject(root, cpp_path) abort
	try
		if !cpp_tools#cmake#ProjectUsesCmake(a:root)
			return
		endif

		let l:build_dir = cpp_tools#cmake#GetBuildDir(a:root)
		if empty(l:build_dir)
			call s:Warn('cmake build directory not found, skipping CMakeLists.txt update')
			return
		endif
		if !executable('cmake')
			call s:Warn('cmake executable not found, skipping CMakeLists.txt update')
			return
		endif

		let l:targets = cpp_tools#cmake#ListTargets(l:build_dir)
		if empty(l:targets)
			call s:Warn('no cmake targets found, skipping CMakeLists.txt update')
			return
		endif

		let l:target = cpp_tools#cmake#SelectTarget(l:targets)
		if empty(l:target)
			call s:Warn('cmake target not selected, skipping CMakeLists.txt update')
			return
		endif

		let l:cmake_file = cpp_tools#cmake#FindTargetCMakeFile(a:root, l:target)
		if empty(l:cmake_file)
			call s:Warn('target "' . l:target . '" not found in CMakeLists.txt files')
			return
		endif

		if !cpp_tools#cmake#AddSourceToTarget(l:cmake_file, l:target, a:cpp_path)
			call s:Warn('failed to add source to target "' . l:target . '" in ' . l:cmake_file)
			return
		endif

		echom 'Added ' . a:cpp_path . ' to cmake target ' . l:target
					\ . ' in ' . l:cmake_file
	catch
		call s:Warn(v:exception)
	endtry
endfunction
