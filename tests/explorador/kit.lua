-- Modo Kit desde el explorador, en un REAPER propio (tests/explorador/zonas.sh kit): "Kit con la carpeta", tocar los
-- pads, choke de los hats, one-shot, "Pad N y seguir" y "Al pad N" (reemplazar un pad junta el audio de los demas).
local HERE = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local cfg = {} for l in io.lines(HERE .. "../out/kit.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
local f = io.open(cfg.LOG, "w")
local function p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end f:write(table.concat(t, " "), "\n"); f:flush() end
local fails = 0
local function check(name, ok, got) if not ok then fails = fails + 1 end p(ok and "OK " or "MAL", name, got ~= nil and ("[" .. tostring(got) .. "]") or "") end

NUBE_SAMPLER_PRUEBA = true
dofile(cfg.DIR .. "/Nube Sampler - ayudante.lua")
reaper.gmem_attach("NubeSampler")
reaper.gmem_write(1000, 0)
local fxname = io.open(HERE .. "../out/fx.txt"):read("l")
reaper.SetMediaTrackInfo_Value(reaper.GetMasterTrack(0), "B_MUTE", 1)
reaper.InsertTrackAtIndex(0, false); local tr = reaper.GetTrack(0, 0)
reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "zz kit", true)
local fx = reaper.TrackFX_AddByName(tr, fxname, false, -1)
reaper.TrackFX_Show(tr, fx, 3)

local G = reaper.gmem_read
local function gs(base) local n = math.floor(G(base)); local t = {} for i = 1, n do t[i] = string.char(math.floor(G(base + i))) end return table.concat(t) end
local seq = 0
local function cmd(c, a, b) reaper.gmem_write(9000, c); reaper.gmem_write(9001, a or 0); reaper.gmem_write(9002, b or 0); seq = seq + 1; reaper.gmem_write(9003, seq) end
local function sel() return gs(9200) end
local function peak() return math.max(reaper.Track_GetPeakInfo(tr, 0), reaper.Track_GetPeakInfo(tr, 1)) end
local function pz(pad) return math.floor(G(9420 + pad)) end                 -- zona del pad (-1 = vacio)
local function zf(z, k) return G(9301 + z * 5 + k) end                       -- 0 raiz, 1 desde, 2 hasta, 3 inicio, 4 largo
local function playing(z) return z >= 0 and G(9450 + z) == 1 end
local function nube_row()
  local names, k = {}, 0
  local root = reaper.GetResourcePath() .. "/Data/Nube Sampler"
  while true do local d = reaper.EnumerateSubdirectories(root, k); if not d then break end
    if d:sub(1, 1) ~= "." then names[#names + 1] = d end; k = k + 1 end
  table.sort(names, function(a, b) return a:lower() < b:lower() end)
  for j, d in ipairs(names) do if d == "Nube" then return j - 1 end end
  return 0
end
-- en Nube (14 archivos): 0 Bajo, 1 Clap, 2 Hat abierto, 3 Hat cerrado, 4 Kick, 5 Rim, 6 Snare, ...
local maxpk, n, kick_len = 0, 0, 0
local function sample(stepsn) return function() maxpk = math.max(maxpk, peak()); n = n + 1; if n < stepsn then return -1 end; n = 0; return 0.02 end end
local steps = {
  function() reaper.OnPlayButton(); cmd(1); return 0.8 end,   -- con el transporte andando el audio no se cierra aunque esta ventana no este al frente (el master va en silencio)
  function() p("audio corriendo: " .. tostring(reaper.Audio_IsRunning())); return 0.1 end,
  function() cmd(3, 2000 + nube_row(), 0); return 0.3 end,
  function() cmd(3, 2000 + nube_row(), 1); return 0.5 end,
  function() check("en Nube", G(9101) == 14, G(9101)); cmd(3, 2004); return 0.3 end,
  function() check("elegido el kick", sel() == "Nube/Bateria - Kick.wav", sel()); cmd(3, 915); return 1.5 end,
  function()
    check("Kit con la carpeta: modo Kit", G(9145) == 1 and G(9148) == 3, G(9148))
    check("y cierra el explorador", G(9100) == 0, G(9100))
    local full = 0; for k = 0, 15 do if pz(k) >= 0 then full = full + 1 end end
    check("14 pads con sonido (los 14 audios de la carpeta, en orden)", full == 14 and pz(13) >= 0 and pz(14) < 0, full)
    local ok = true; for k = 0, 13 do local z = pz(k); if z < 0 or zf(z, 0) ~= 36 + k or zf(z, 1) ~= 36 + k or zf(z, 2) ~= 36 + k then ok = false end end
    check("cada pad en su nota (36 + pad), rango de una nota", ok)
    kick_len = zf(pz(4), 4)
    check("pad 5 = el kick (28800 cuadros)", kick_len == 28800, kick_len)
    maxpk = 0; cmd(4, 40, 110); return 0.05 end,
  function() check("nota 40: suena el pad 5", playing(pz(4)), G(9450 + pz(4))); return 0.02 end,
  sample(15),
  function() check(string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.01); cmd(4, 40, 0); return 0.8 end,
  -- one-shot y choke: hat abierto (pad 3, nota 38) sigue al soltar; el cerrado (pad 4, nota 39) lo corta
  function() cmd(4, 38, 110); return 0.05 end,
  function() cmd(4, 38, 0); return 0.15 end,
  function() check("one-shot: el hat abierto sigue sonando al soltar", playing(pz(2)), G(9450 + pz(2))); cmd(4, 39, 110); return 0.04 end,
  function()
    check("choke: el hat cerrado corta al abierto", not playing(pz(2)) and playing(pz(3)), string.format("abierto %d cerrado %d", G(9450 + pz(2)), G(9450 + pz(3))))
    cmd(4, 39, 0); p("SHOT pads"); return 1.5 end,
  -- reemplazar pads desde el explorador
  function() cmd(1); return 0.6 end,
  function() check("abre en Nube", G(9101) == 14, G(9101)); cmd(3, 2006); return 0.3 end,
  function() p("SHOT explorador"); return 1.5 end,
  function() check("elegido el snare", sel() == "Nube/Bateria - Snare.wav", sel()); cmd(3, 909); return 1.0 end,
  function()
    check("Pad 1 y seguir: el pad 1 tiene el snare (21600)", pz(0) >= 0 and zf(pz(0), 4) == 21600, pz(0) >= 0 and zf(pz(0), 4) or -1)
    check("pasa al pad 2 y el explorador sigue abierto", G(9146) == 1 and G(9100) == 1, "pad " .. G(9146) + 1)
    check("siguen 14 pads", G(9300) == 14, G(9300))
    cmd(3, 2001); return 0.3 end,
  function() check("elegido el clap", sel() == "Nube/Bateria - Clap.wav", sel()); cmd(3, 908); return 1.0 end,
  function()
    check("Al pad 2: el pad 2 tiene el clap (24000) y se cierra", pz(1) >= 0 and zf(pz(1), 4) == 24000 and G(9100) == 0, pz(1) >= 0 and zf(pz(1), 4) or -1)
    -- el audio quedo junto: cada zona empieza donde termina la anterior + 64 ceros, sin solaparse
    local zs = {} for z = 0, G(9300) - 1 do zs[#zs + 1] = { zf(z, 3), zf(z, 4) } end
    table.sort(zs, function(a, b) return a[1] < b[1] end)
    local ok, at = true, 64
    for _, z in ipairs(zs) do if z[1] ~= at then ok = false end; at = z[1] + z[2] + 64 end
    check("audio de los pads junto, sin huecos ni solapes", ok, "SN " .. G(9142) .. " fin " .. at)
    maxpk = 0; cmd(4, 40, 110); return 0.05 end,
  function() check("el kick (pad 5) sigue sonando bien tras reemplazar otros", playing(pz(4)) and zf(pz(4), 4) == kick_len, G(9450 + pz(4))); return 0.02 end,
  sample(15),
  function() check(string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.01); cmd(4, 40, 0); return 0.3 end,
  -- cambiar de modo no pierde nada: Kit -> Zonas -> Clasico -> Kit
  function() cmd(5, 2); return 0.3 end,
  function()
    check("a Zonas: siguen las 14 zonas", G(9148) == 2 and G(9300) == 14, "modo " .. G(9148) .. " zonas " .. G(9300))
    maxpk = 0; cmd(4, 40, 110); return 0.05 end,
  function() check("en Zonas la nota 40 toca el kick", playing(pz(4)), G(9450 + pz(4))); return 0.02 end,
  sample(15),
  function() check(string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.01); cmd(4, 40, 0); cmd(5, 0); return 0.3 end,
  function() check("a Clasico: siguen las 14 zonas", G(9148) == 0 and G(9300) == 14, "modo " .. G(9148) .. " zonas " .. G(9300)); cmd(5, 3); return 0.3 end,
  function()
    local full = 0; for k = 0, 15 do if pz(k) >= 0 then full = full + 1 end end
    check("de vuelta al Kit: los mismos 14 pads", G(9148) == 3 and full == 14, full)
    check("pad 1 snare, pad 2 clap, pad 5 kick", zf(pz(0), 4) == 21600 and zf(pz(1), 4) == 24000 and zf(pz(4), 4) == kick_len,
          zf(pz(0), 4) .. " " .. zf(pz(1), 4) .. " " .. zf(pz(4), 4))
    maxpk = 0; cmd(4, 37, 110); return 0.05 end,
  function() check("nota 37 toca el clap (pad 2)", playing(pz(1)), G(9450 + pz(1))); return 0.02 end,
  sample(15),
  function() check(string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.01); cmd(4, 37, 0); return 0.3 end,
  function() reaper.OnStopButton(); p("FALLAS: " .. fails); p("done"); f:close(); return nil end,
}
local i, t = 1, reaper.time_precise() + 1.5
local function loop()
  if reaper.time_precise() >= t then
    local w = io.open(cfg.LOG .. ".wait"); if w then w:close(); return reaper.defer(loop) end   -- esperando una captura
    local d = steps[i](); if d and d < 0 then d = 0.03 else i = i + 1 end   -- negativo = repetir el paso
    if not d then return end
    t = reaper.time_precise() + d
  end
  reaper.defer(loop)
end
loop()
