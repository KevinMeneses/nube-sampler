-- Zonas desde el explorador, en un REAPER propio (tests/explorador/zonas.sh): cargar un sample, agregar otros con
-- "+ Zona" y tocar la nota de cada zona por la cola del teclado en pantalla. Imprime la tabla de zonas.
local HERE = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local cfg = {} for l in io.lines(HERE .. "../out/zonas.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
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
reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "zz zonas", true)
local fx = reaper.TrackFX_AddByName(tr, fxname, false, -1)
reaper.TrackFX_Show(tr, fx, 3)

local G = reaper.gmem_read
local function gs(base) local n = math.floor(G(base)); local t = {} for i = 1, n do t[i] = string.char(math.floor(G(base + i))) end return table.concat(t) end
local seq = 0
local function cmd(c, a, b) reaper.gmem_write(9000, c); reaper.gmem_write(9001, a or 0); reaper.gmem_write(9002, b or 0); seq = seq + 1; reaper.gmem_write(9003, seq) end
local function sel() return gs(9200) end
local function peak() return math.max(reaper.Track_GetPeakInfo(tr, 0), reaper.Track_GetPeakInfo(tr, 1)) end
local function zones()
  local t = {} for k = 0, G(9300) - 1 do local b = 9301 + k * 5
    t[#t + 1] = string.format("raiz %d rango %d-%d inicio %d largo %d", G(b), G(b + 1), G(b + 2), G(b + 3), G(b + 4)) end
  return table.concat(t, " | ")
end
-- fila de la carpeta Nube en la raiz (la biblioteca puede tener carpetas del usuario)
local function nube_row()
  local names, k = {}, 0
  local root = reaper.GetResourcePath() .. "/Data/Nube Sampler"
  while true do local d = reaper.EnumerateSubdirectories(root, k); if not d then break end
    if d:sub(1, 1) ~= "." then names[#names + 1] = d end; k = k + 1 end
  table.sort(names, function(a, b) return a:lower() < b:lower() end)
  for j, d in ipairs(names) do if d == "Nube" then return j - 1 end end
  return 0
end
-- en Nube: 0 Bajo, 1 Clap, 2 Hat abierto, 3 Hat cerrado, 4 Kick, 5 Rim, 6 Snare
local played, maxpk, smp = {}, 0, 0
local n = 0
local function sample(stepsn) return function() maxpk = math.max(maxpk, peak()); n = n + 1; if n < stepsn then return -1 end; n = 0; return 0.02 end end
local ztab = ""
local function play_zone(k)
  return {
    function() local root = G(9301 + k * 5); maxpk = 0; played[k] = -1; cmd(4, root, 110); return 0.05 end,
    function() played[k] = math.max(played[k], G(9143) == k and 1 or 0); maxpk = math.max(maxpk, peak()); smp = (smp or 0) + 1; if smp < 12 then return -1 end; smp = 0; return 0.03 end,
    function()
      check(string.format("la nota de la zona %d (raiz %d) toca esa zona", k + 1, G(9301 + k * 5)), played[k] == 1, "suena la zona " .. G(9143) + 1)
      check(string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.001)
      cmd(4, G(9301 + k * 5), 0); return 0.4 end,
  }
end
local steps = {
  function() reaper.OnPlayButton(); cmd(1); return 0.8 end,   -- con el transporte andando el audio no se cierra aunque esta ventana no este al frente (el master va en silencio)
  function() p("audio corriendo: " .. tostring(reaper.Audio_IsRunning())); return 0.1 end,
  function() cmd(3, 2000 + nube_row(), 0); return 0.3 end,
  function() cmd(3, 2000 + nube_row(), 1); return 0.5 end,
  function() check("en Nube", G(9101) == 14, G(9101)); cmd(3, 2004); return 0.3 end,
  function() check("elegido el kick", sel() == "Nube/Bateria - Kick.wav", sel()); cmd(3, 908); return 1.0 end,
  function() check("Cargar: kick cargado (modo clasico)", G(9144) == 1 and G(9141) == 0, "LOADED " .. G(9144) .. " ZONES " .. G(9141)); cmd(5, 3); return 0.3 end,
  function()
    check("Clasico -> Kit: el kick queda en el pad 1", G(9148) == 3 and G(9300) == 1 and G(9420) == 0 and G(9305) == 28800, "zonas " .. G(9300) .. " pad1 " .. G(9420))
    maxpk = 0; cmd(4, 36, 110); return 0.05 end,
  sample(15),
  function() check(string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.01); cmd(4, 36, 0); cmd(5, 0); return 0.3 end,
  function() check("y de vuelta a Clasico sigue cargado", G(9148) == 0 and G(9144) == 1, "LOADED " .. G(9144)); cmd(1); return 0.6 end,
  function() cmd(3, 2006); return 0.3 end,
  function() check("elegido el snare", sel() == "Nube/Bateria - Snare.wav", sel()); cmd(3, 909); return 1.0 end,
  function() p("tras + Zona (snare): ZONES " .. G(9141) .. " zonas " .. G(9300) .. " SN " .. G(9142) .. ": " .. zones()); cmd(3, 2001); return 0.3 end,
  function() check("elegido el clap", sel() == "Nube/Bateria - Clap.wav", sel()); cmd(3, 909); return 1.0 end,
  function()
    p("tras + Zona (clap): ZONES " .. G(9141) .. " zonas " .. G(9300) .. " SN " .. G(9142) .. ": " .. zones())
    check("hay 3 zonas: el kick que estaba cargado, el snare y el clap", G(9300) == 3, G(9300))
    check("modo zonas", G(9141) == 1, G(9141))
    return 0.3 end,
}
for k = 0, 2 do for _, s in ipairs(play_zone(k)) do steps[#steps + 1] = s end end
local more = {
  function() ztab = zones(); cmd(5, 3); return 0.3 end,
  function()
    check("Zonas -> Kit: las 3 zonas en los pads 1-3", G(9148) == 3 and G(9300) == 3 and G(9420) >= 0 and G(9421) >= 0 and G(9422) >= 0 and G(9423) < 0,
          G(9420) .. " " .. G(9421) .. " " .. G(9422) .. " " .. G(9423))
    check("pad 1 = el kick (el primero que se cargo)", G(9301 + G(9420) * 5 + 4) == 28800, G(9301 + G(9420) * 5 + 4))
    maxpk = 0; cmd(4, 37, 110); return 0.05 end,
  sample(15),
  function() check("pad 2 suena: " .. string.format("y se oye (pico %.1f dB)", 20 * math.log(maxpk + 1e-12, 10)), maxpk > 0.01); cmd(4, 37, 0); cmd(5, 2); return 0.3 end,
  function() check("Kit -> Zonas: las mismas zonas con sus rangos", G(9148) == 2 and zones() == ztab, zones()); return 0.1 end,
}
for _, s in ipairs(more) do steps[#steps + 1] = s end
steps[#steps + 1] = function() reaper.OnStopButton(); p("FALLAS: " .. fails); p("done"); f:close(); return nil end

local i, t = 1, reaper.time_precise() + 1.5
local function loop()
  if reaper.time_precise() >= t then
    local d = steps[i](); if d and d < 0 then d = 0.03 else i = i + 1 end   -- negativo = repetir el paso
    if not d then return end
    t = reaper.time_precise() + d
  end
  reaper.defer(loop)
end
loop()
