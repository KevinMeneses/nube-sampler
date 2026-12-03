-- Prueba del explorador sin mouse, en un REAPER propio (tests/explorador/run.sh): maneja el plugin por gmem (gancho de
-- prueba en @gfx), lee su estado y el nivel de la pista. El máster va en silencio: la escucha no sale por los parlantes.
local HERE = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local cfg = {} for l in io.lines(HERE .. "../out/explorador.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
local f = io.open(cfg.LOG, "w")
local function p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end f:write(table.concat(t, " "), "\n"); f:flush() end
local fails = 0
local function check(name, ok, got) if not ok then fails = fails + 1 end p(ok and "OK " or "MAL", name, got ~= nil and ("[" .. tostring(got) .. "]") or "") end

NUBE_SAMPLER_PRUEBA = true
local LASTF = reaper.GetResourcePath() .. "/Data/Nube Sampler/.explorador/ultima.txt"
local lf = io.open(LASTF); local last_before = lf and lf:read("a"); if lf then lf:close() end
dofile(cfg.DIR .. "/Nube Sampler - ayudante.lua")
reaper.gmem_attach("NubeSampler")
reaper.gmem_write(1000, 0)   -- arrancar en la raiz (no en la ultima carpeta del usuario)
local fxname = io.open(HERE .. "../out/fx.txt"):read("l")
reaper.SetMediaTrackInfo_Value(reaper.GetMasterTrack(0), "B_MUTE", 1)
reaper.InsertTrackAtIndex(0, false); local tr = reaper.GetTrack(0, 0)
reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "zz explorador", true)
local fx = reaper.TrackFX_AddByName(tr, fxname, false, -1)
reaper.TrackFX_Show(tr, fx, 3)

local G = reaper.gmem_read
local function gs(base) local n = math.floor(G(base)); local t = {} for i = 1, n do t[i] = string.char(math.floor(G(base + i))) end return table.concat(t) end
local seq = 0
local function cmd(c, a, b) reaper.gmem_write(9000, c); reaper.gmem_write(9001, a or 0); reaper.gmem_write(9002, b or 0); seq = seq + 1; reaper.gmem_write(9003, seq) end
local K = { up = 30064, down = 1685026670, enter = 13, esc = 27, left = 1818584692, bs = 8 }
local function key(k) cmd(2, K[k] or k) end
local function peak() return math.max(reaper.Track_GetPeakInfo(tr, 0), reaper.Track_GetPeakInfo(tr, 1)) end
local function db(x) return 20 * math.log(x + 1e-12, 10) end
local function sel() return gs(9200) end
local function favtxt()
  local ff = io.open(reaper.GetResourcePath() .. "/Data/Nube Sampler/.explorador/favoritos.txt")
  local txt = ff and ff:read("a") or ""; if ff then ff:close() end; return txt
end

-- pasos: cada uno devuelve los segundos de espera antes del siguiente (nil = fin)
local fav_path, z0, maxpk, cur_nube, word = nil, 0, 0, -1, "rhodes"
local function sample_peak() maxpk = math.max(maxpk, peak()); return 0.05 end
local steps = {
  function() reaper.OnPlayButton(); cmd(1); return 0.6 end,   -- con el transporte andando el audio no se cierra aunque esta ventana no este al frente
  function()
    check("abre el explorador", G(9100) == 1)
    check("lee el indice (entradas)", G(9109) > 50, G(9109))
    check("raiz: las carpetas (4 de fabrica o mas)", G(9101) >= 4, G(9101))
    -- la biblioteca es la de REAPER y puede tener carpetas del usuario: elegir Nube por su lugar (orden del ayudante)
    local names, k = {}, 0
    local root = reaper.GetResourcePath() .. "/Data/Nube Sampler"
    while true do local d = reaper.EnumerateSubdirectories(root, k); if not d then break end
      if d:sub(1, 1) ~= "." then names[#names + 1] = d end; k = k + 1 end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    local n = 0; for j, d in ipairs(names) do if d == "Nube" then n = j - 1 end end
    cmd(3, 2000 + n)
    p("SHOT raiz"); return 1.5 end,
  function() check("elegida: Nube", sel() == "Nube", sel()); key("enter"); return 0.4 end,
  function()
    cur_nube = G(9104)
    check("Enter en una carpeta: entra (14 archivos)", G(9101) == 14 and cur_nube >= 0, G(9101))
    check("ultima carpeta compartida = Nube", gs(1000) == "Nube", gs(1000))
    key("down"); maxpk = 0; return 0.05 end,
  sample_peak, sample_peak, sample_peak, sample_peak, sample_peak, sample_peak,
  function()
    check("flecha abajo: elige el siguiente", sel() == "Nube/Bateria - Clap.wav", sel())
    check("y lo escucha (suena)", G(9105) == 1 or G(9106) > 0, G(9106))
    check("nivel de la escucha en la pista (dB pico)", db(maxpk) > -40, string.format("%.1f", db(maxpk)))
    check("largo leido del archivo", G(9115) > 1000, G(9115))
    p("SHOT escuchando")
    return 1.5 end,
  function() key("down"); return 0.3 end,
  function()
    check("otra flecha: cambia a lo siguiente y suena", sel() == "Nube/Bateria - Hat abierto.wav" and G(9105) == 1, sel() .. " " .. G(9105))
    key("esc"); return 0.5 end,
  function() check("Esc para la escucha", G(9105) == 0, G(9105)); return 2.0 end,
  function()
    local pk = peak(); check("silencio tras Esc (medidor de la pista, dB)", db(pk) < -80, string.format("%.1f", db(pk)))
    key("enter"); return 0.6 end,
  function()
    check("Enter en un archivo: lo carga", G(9107) == 1 and gs(9500) == "Nube Sampler/Nube/Bateria - Hat abierto.wav", gs(9500))
    check("y cierra el explorador (vuelve al sampler)", G(9100) == 0, G(9100))
    cmd(1); return 0.6 end,
  function() check("abrir de nuevo: la misma carpeta", G(9100) == 1 and G(9104) == cur_nube, G(9104)); return 0.2 end,
  function() key(("r"):byte()); return 0.12 end, function() key(("h"):byte()); return 0.12 end,
  function() key(("o"):byte()); return 0.12 end, function() key(("d"):byte()); return 0.12 end,
  function() key(("e"):byte()); return 0.12 end, function() key(("s"):byte()); return 0.4 end,
  function()
    check("escribir busca en toda la biblioteca", G(9103) == 1 and G(9101) >= 1 and sel():find("Rhodes") ~= nil, G(9101) .. " " .. sel())
    p("SHOT buscar"); return 1.5 end,
  function() key("esc"); return 0.3 end,
  function()
    check("Esc limpia la busqueda y vuelve a la carpeta", G(9103) == 0 and G(9104) == cur_nube, G(9103))
    key("left"); return 0.3 end,
  function()
    check("flecha izquierda: sube y deja marcada la carpeta de origen", G(9104) == -1 and sel() == "Nube", sel())
    key("down"); return 0.3 end,
  function() key("enter"); return 0.3 end,
  function()
    check("entra a Nube baja (ep primero)", sel() == "Nube baja/ep", sel())
    key("enter"); return 0.3 end,
  function() key("down"); return 0.3 end,
  function()
    check("dentro de ep: ep_039", sel() == "Nube baja/ep/ep_039.wav", sel())
    cmd(3, 912); return 1.5 end,
  function()
    check("Zonas con la carpeta: 17 zonas", G(9108) == 17, G(9108))
    z0 = G(9108); cmd(3, 909); return 1.0 end,
  function()
    check("+ Zona agrega una", G(9108) == z0 + 1, G(9108))
    fav_path = sel(); cmd(3, 2100 + G(9102)); return 1.0 end,
  function()
    check("estrella: queda favorito (lo guarda el ayudante)", G(9114) == 1, G(9114))
    check("favoritos.txt tiene la ruta", favtxt():find(fav_path, 1, true) ~= nil, fav_path)
    cmd(3, 2199); return 0.5 end,
  function()
    check("vista Favoritos: lo muestra", G(9103) == 2 and G(9101) >= 1, G(9101))
    p("SHOT favoritos"); return 1.5 end,
  function() cmd(3, 2100 + G(9102)); return 1.0 end,
  function()
    check("quitar la estrella lo saca de favoritos.txt", favtxt():find(fav_path, 1, true) == nil)
    check("zonas de clic dentro del limite", G(9113) < 600, G(9113))
    cmd(3, 904); return 0.4 end,
  function()
    check("Cerrar", G(9100) == 0)
    if last_before then local w = io.open(LASTF, "w"); w:write(last_before); w:close() else os.remove(LASTF) end
    reaper.OnStopButton(); p("FALLAS: " .. fails); p("done"); f:close(); return nil end,
}
local i, t = 1, reaper.time_precise() + 1.5
local function loop()
  if reaper.time_precise() >= t then
    local w = io.open(cfg.LOG .. ".wait"); if w then w:close(); return reaper.defer(loop) end   -- esperando una captura
    local d = steps[i](); i = i + 1
    if not d then return end
    t = reaper.time_precise() + d
  end
  reaper.defer(loop)
end
loop()
