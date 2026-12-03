-- Nube Sampler - ayudante: arma la lista de samples para el explorador del plugin.
-- Un JSFX no puede listar carpetas ni escribir archivos de texto. Este script, en segundo plano, recorre
-- REAPER/Data/Nube Sampler (con sus enlaces) y escribe .explorador/indice.txt, que el plugin lee; guarda también
-- los favoritos y la última carpeta abierta, y enlaza ahí las carpetas que se arrastran al explorador.
-- La primera vez se agrega a Scripts/__startup.lua para arrancar solo con REAPER.
--
-- Memoria compartida "NubeSampler" (gmem):
--   [0] latido (time_precise): el plugin sabe si el ayudante está corriendo
--   [1] versión del índice: cambia cada vez que se reescribe; el plugin lo vuelve a leer
--   [2] número de pedido (lo sube el plugin), [3] tipo, [4] último pedido atendido
--       tipos: 1 actualizar la lista, 2 favorito sí/no (ruta en [2000]), 3 agregar carpeta (ruta absoluta en [2000]),
--              4 guardar la última carpeta (la que está en [1000])
--   [1000] largo + letras de la última carpeta (relativa a Data/Nube Sampler); la comparten todas las instancias
--   [2000] largo + letras de la ruta del pedido
--   [5] resultado del último "agregar carpeta": 1 ok, -1 no es una carpeta, -2 no se pudo enlazar
-- arranque con REAPER (antes de mirar si ya hay otro corriendo: si no, una copia que arranca con otra viva no se
-- registraba y la proxima vez que se abria REAPER no habia ayudante). Arranca como accion aparte, no con dofile:
-- gmem_attach vale para todo un script, y en __startup.lua los ayudantes cargados con dofile comparten uno; el
-- latido del de Nube Tune caia en el numero de pedido de este (una estrella se ponia y se quitaba sola) y ese leia lo
-- de este como suyo. Una linea vieja con dofile se cambia por la nueva.
local me = debug.getinfo(1, "S").source:sub(2)
local su = reaper.GetResourcePath() .. "/Scripts/__startup.lua"
if not NUBE_SAMPLER_PRUEBA then   -- las pruebas no tocan el arranque del usuario
  local f = io.open(su); local txt = f and f:read("a") or ""; if f then f:close() end
  local new = txt:gsub("\n?%-%- Nube Sampler %- ayudante %(explorador de samples del plugin%)\ndofile%(%[%[[^\n]-Nube Sampler %- ayudante%.lua%]%]%)\n?", "\n")
  if not new:find("Nube Sampler - ayudante.lua]], true)", 1, true) then
    new = new .. "\n-- Nube Sampler - ayudante (explorador de samples del plugin), como accion aparte (con dofile compartiria la\n"
              .. "-- memoria gmem de este script con otros ayudantes)\n"
              .. "do local id = reaper.AddRemoveReaScript(true, 0, [[" .. me .. "]], true); if id ~= 0 then reaper.Main_OnCommand(id, 0) end end\n"
  end
  if new ~= txt then f = io.open(su, "w"); if f then f:write(new); f:close() end end
end

reaper.gmem_attach("NubeSampler")
local hb = reaper.gmem_read(0)
if hb > 0 and math.abs(reaper.time_precise() - hb) < 1 then return end   -- ya hay uno corriendo
-- latido ya, no en el primer ciclo: una copia que arranca justo después (el arranque de REAPER y luego otro script)
-- veía el latido viejo, corrían las dos y cada pedido se atendía dos veces (una estrella se ponía y se quitaba)
reaper.gmem_write(0, reaper.time_precise())

local SEP = package.config:sub(1, 1)
local WIN = SEP == "\\"
local ROOT = reaper.GetResourcePath() .. "/Data/Nube Sampler"
local META = ROOT .. "/.explorador"
local IDX, FAVS, LAST = META .. "/indice.txt", META .. "/favoritos.txt", META .. "/ultima.txt"
local AUDIO = { wav = 1, wave = 1, aif = 1, aiff = 1, flac = 1, mp3 = 1, ogg = 1, wv = 1, opus = 1 }
local MAXDEPTH = 8

reaper.RecursiveCreateDirectory(META, 0)

local function read_lines(p)
  local t, f = {}, io.open(p)
  if f then for l in f:lines() do l = l:gsub("\r$", ""); if l ~= "" then t[#t + 1] = l end end f:close() end
  return t
end
local function write_file(p, s) local f = io.open(p, "wb"); if f then f:write(s); f:close(); return true end end

local favs = {}
for _, l in ipairs(read_lines(FAVS)) do favs[l] = true end
local function save_favs()
  local t = {} for k in pairs(favs) do t[#t + 1] = k end table.sort(t)
  write_file(FAVS, table.concat(t, "\n") .. (#t > 0 and "\n" or ""))
end

local function gstr(base)
  local n = math.floor(reaper.gmem_read(base)); local t = {}
  for i = 1, n do t[i] = string.char(math.floor(reaper.gmem_read(base + i)) & 255) end   -- bytes (UTF-8)
  return table.concat(t)
end
local function gput(base, s)
  for i = 1, #s do reaper.gmem_write(base + i, s:byte(i)) end
  reaper.gmem_write(base, #s)
end

local function lower(s) return s:lower() end
local function list_dir(dir)
  local subs, files = {}, {}
  reaper.EnumerateSubdirectories(dir, -1); reaper.EnumerateFiles(dir, -1)   -- -1: volver a leer la carpeta
  local i = 0
  while true do
    local d = reaper.EnumerateSubdirectories(dir, i); if not d then break end
    if d:sub(1, 1) ~= "." then subs[#subs + 1] = d end
    i = i + 1
  end
  i = 0
  while true do
    local f = reaper.EnumerateFiles(dir, i); if not f then break end
    local ext = f:match("%.([^.]+)$")
    if f:sub(1, 1) ~= "." and ext and AUDIO[ext:lower()] then files[#files + 1] = f end
    i = i + 1
  end
  local cmp = function(a, b) return lower(a) < lower(b) end
  table.sort(subs, cmp); table.sort(files, cmp)
  return subs, files
end

-- una línea por entrada, en orden de árbol (carpetas primero): "D*02 nombre" = carpeta, favorita, profundidad 2
local function build()
  local out = { "NUBEIDX 1" }
  local function walk(dir, rel, depth)
    if depth > MAXDEPTH then return end
    local subs, files = list_dir(dir)
    for _, d in ipairs(subs) do
      local r = rel == "" and d or (rel .. "/" .. d)
      out[#out + 1] = string.format("D%s%02d %s", favs[r] and "*" or "-", depth, d)
      walk(dir .. "/" .. d, r, depth + 1)
    end
    for _, f in ipairs(files) do
      local r = rel == "" and f or (rel .. "/" .. f)
      out[#out + 1] = string.format("F%s%02d %s", favs[r] and "*" or "-", depth, f)
    end
  end
  walk(ROOT, "", 0)
  return table.concat(out, "\n") .. "\n"
end

local last_idx
local function reindex(force)
  local s = build()
  local f = io.open(IDX, "rb"); local old = f and f:read("a"); if f then f:close() end
  if force or s ~= old or not last_idx then
    if s ~= old then write_file(IDX, s) end
    last_idx = s
    reaper.gmem_write(1, (math.floor(reaper.gmem_read(1)) % 1000000) + 1)
  end
end

local function is_dir(p)
  reaper.EnumerateSubdirectories(p, -1); reaper.EnumerateFiles(p, -1)   -- REAPER guarda los listados: releer
  return reaper.EnumerateSubdirectories(p, 0) ~= nil or reaper.EnumerateFiles(p, 0) ~= nil
end
local function shq(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
-- enlaza una carpeta cualquiera dentro de Data/Nube Sampler (así también la ve el selector de REAPER)
local function add_folder(p)
  p = p:gsub("[/\\]+$", "")
  if not is_dir(p) then return -1 end
  local norm = function(s) return (s:gsub("\\", "/")):lower() end
  if norm(p):sub(1, #ROOT + 1) == norm(ROOT) .. "/" or norm(p) == norm(ROOT) then return 1 end  -- ya está adentro
  local base = p:match("([^/\\]+)$") or "Carpeta"
  local name, k = base, 2
  while reaper.file_exists(ROOT .. "/" .. name) or is_dir(ROOT .. "/" .. name) do name = base .. " " .. k; k = k + 1 end
  local dst = ROOT .. "/" .. name
  if WIN then
    os.execute('mklink /J "' .. dst:gsub("/", "\\") .. '" "' .. p:gsub("/", "\\") .. '" >NUL 2>&1')
  else
    os.execute("ln -s " .. shq(p) .. " " .. shq(dst))
  end
  return is_dir(dst) and 1 or -2
end

-- última carpeta: del archivo a la memoria compartida
do
  local l = read_lines(LAST)[1]
  if l and reaper.gmem_read(1000) == 0 then gput(1000, l) end
end
reindex(true)

local done = math.floor(reaper.gmem_read(2))
reaper.gmem_write(4, done)
local function loop()
  reaper.gmem_write(0, reaper.time_precise())
  local id = math.floor(reaper.gmem_read(2))
  if id ~= done then
    done = id
    local t = math.floor(reaper.gmem_read(3))
    if t == 1 then
      reindex(false)
    elseif t == 2 then
      local r = gstr(2000)
      if r ~= "" then favs[r] = (not favs[r]) or nil; save_favs(); reindex(false) end
    elseif t == 3 then
      local r = add_folder(gstr(2000)); reaper.gmem_write(5, r)
      if r == 1 then reindex(false) end
    elseif t == 4 then
      write_file(LAST, gstr(1000) .. "\n")
    end
    reaper.gmem_write(4, id)
  end
  reaper.defer(loop)
end
loop()
