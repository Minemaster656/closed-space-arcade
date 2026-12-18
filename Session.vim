let SessionLoad = 1
let s:so_save = &g:so | let s:siso_save = &g:siso | setg so=0 siso=0 | setl so=-1 siso=-1
let v:this_session=expand("<sfile>:p")
doautoall SessionLoadPre
silent only
silent tabonly
cd /mnt/sdb1/work/dev/Godot/closed_space_arcade
if expand('%') == '' && !&modified && line('$') <= 1 && getline(1) == ''
  let s:wipebuf = bufnr('%')
endif
let s:shortmess_save = &shortmess
set shortmess+=aoO
badd +5 ~/vimwiki/index.md
badd +38 term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198856:/usr/bin/zsh
badd +141 term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198858:/usr/bin/zsh
badd +5 ~/vimwiki/Дела.md
badd +40 ~/vimwiki/Записная\ книжка.md
argglobal
%argdel
$argadd ~/vimwiki/Записная\ книжка.md
edit ~/vimwiki/Записная\ книжка.md
let s:save_splitbelow = &splitbelow
let s:save_splitright = &splitright
set splitbelow splitright
wincmd _ | wincmd |
vsplit
1wincmd h
wincmd w
wincmd _ | wincmd |
split
1wincmd k
wincmd w
let &splitbelow = s:save_splitbelow
let &splitright = s:save_splitright
wincmd t
let s:save_winminheight = &winminheight
let s:save_winminwidth = &winminwidth
set winminheight=0
set winheight=1
set winminwidth=0
set winwidth=1
exe 'vert 1resize ' . ((&columns * 66 + 95) / 190)
exe '2resize ' . ((&lines * 32 + 23) / 46)
exe 'vert 2resize ' . ((&columns * 123 + 95) / 190)
exe '3resize ' . ((&lines * 10 + 23) / 46)
exe 'vert 3resize ' . ((&columns * 123 + 95) / 190)
argglobal
if bufexists(fnamemodify("term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198856:/usr/bin/zsh", ":p")) | buffer term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198856:/usr/bin/zsh | else | edit term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198856:/usr/bin/zsh | endif
if &buftype ==# 'terminal'
  silent file term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198856:/usr/bin/zsh
endif
balt ~/vimwiki/index.md
setlocal foldmethod=manual
setlocal foldexpr=0
setlocal foldmarker={{{,}}}
setlocal foldignore=#
setlocal foldlevel=99
setlocal foldminlines=1
setlocal foldnestmax=20
setlocal foldenable
let s:l = 38 - ((37 * winheight(0) + 21) / 43)
if s:l < 1 | let s:l = 1 | endif
keepjumps exe s:l
normal! zt
keepjumps 38
normal! 05|
wincmd w
argglobal
balt ~/vimwiki/Дела.md
setlocal foldmethod=manual
setlocal foldexpr=0
setlocal foldmarker={{{,}}}
setlocal foldignore=#
setlocal foldlevel=99
setlocal foldminlines=1
setlocal foldnestmax=20
setlocal foldenable
silent! normal! zE
sil! 27,38fold
sil! 39,44fold
sil! 48,59fold
sil! 62,68fold
sil! 74,77fold
sil! 94,100fold
sil! 105,110fold
sil! 111,115fold
let &fdl = &fdl
let s:l = 44 - ((25 * winheight(0) + 16) / 32)
if s:l < 1 | let s:l = 1 | endif
keepjumps exe s:l
normal! zt
keepjumps 44
normal! 014|
wincmd w
argglobal
if bufexists(fnamemodify("term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198858:/usr/bin/zsh", ":p")) | buffer term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198858:/usr/bin/zsh | else | edit term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198858:/usr/bin/zsh | endif
if &buftype ==# 'terminal'
  silent file term:///mnt/sdb1/work/dev/Godot/closed_space_arcade//198858:/usr/bin/zsh
endif
balt ~/vimwiki/index.md
setlocal foldmethod=manual
setlocal foldexpr=0
setlocal foldmarker={{{,}}}
setlocal foldignore=#
setlocal foldlevel=99
setlocal foldminlines=1
setlocal foldnestmax=20
setlocal foldenable
let s:l = 141 - ((9 * winheight(0) + 5) / 10)
if s:l < 1 | let s:l = 1 | endif
keepjumps exe s:l
normal! zt
keepjumps 141
normal! 03|
wincmd w
3wincmd w
exe 'vert 1resize ' . ((&columns * 66 + 95) / 190)
exe '2resize ' . ((&lines * 32 + 23) / 46)
exe 'vert 2resize ' . ((&columns * 123 + 95) / 190)
exe '3resize ' . ((&lines * 10 + 23) / 46)
exe 'vert 3resize ' . ((&columns * 123 + 95) / 190)
tabnext 1
if exists('s:wipebuf') && len(win_findbuf(s:wipebuf)) == 0 && getbufvar(s:wipebuf, '&buftype') isnot# 'terminal'
  silent exe 'bwipe ' . s:wipebuf
endif
unlet! s:wipebuf
set winheight=1 winwidth=20
let &shortmess = s:shortmess_save
let &winminheight = s:save_winminheight
let &winminwidth = s:save_winminwidth
let s:sx = expand("<sfile>:p:r")."x.vim"
if filereadable(s:sx)
  exe "source " . fnameescape(s:sx)
endif
let &g:so = s:so_save | let &g:siso = s:siso_save
nohlsearch
doautoall SessionLoadPost
unlet SessionLoad
" vim: set ft=vim :
