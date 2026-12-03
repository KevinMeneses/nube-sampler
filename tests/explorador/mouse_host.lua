-- Anfitrión de las pruebas con el mouse (tests/explorador/mouse.py), en un REAPER propio: abre el plugin, activa las
-- lecturas del gancho de prueba y escribe el estado en tests/out/mouse_state.txt cada 0.1 s hasta que aparece
-- tests/out/mouse_stop. Máster mudo: la escucha no sale por los parlantes.
local HERE = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local OUT = HERE .. "../out/"
local cfg = {} for l in io.lines(OUT .. "explorador.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
NUBE_SAMPLER_PRUEBA = true
dofile(cfg.DIR .. "/Nube Sampler - ayudante.lua")
reaper.gmem_attach("NubeSampler"); reaper.gmem_write(1000, 0)
local fxname = io.open(OUT .. "fx.txt"):read("l")
reaper.SetMediaTrackInfo_Value(reaper.GetMasterTrack(0), "B_MUTE", 1)
reaper.InsertTrackAtIndex(0, false); local tr = reaper.GetTrack(0, 0)
reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "zz explorador", true)
local fx = reaper.TrackFX_AddByName(tr, fxname, false, -1)
reaper.TrackFX_Show(tr, fx, 3)
reaper.gmem_write(9000, 0); reaper.gmem_write(9003, 1)        -- orden vacía: solo enciende las lecturas
local G = reaper.gmem_read
local function gs(base) local n = math.floor(G(base)); local t = {} for i = 1, n do t[i] = string.char(math.floor(G(base + i))) end return table.concat(t) end
local next_t = 0
local function loop()
  local st = io.open(OUT .. "mouse_stop"); if st then st:close(); os.remove(OUT .. "mouse_stop")
    local d = io.open(cfg.LOG, "w"); d:write("done\n"); d:close(); return end
  local cf = io.open(OUT .. "mouse_cmd.txt")       -- órdenes por el gancho (diagnóstico)
  if cf then local c, a, b = cf:read("n", "n", "n"); cf:close(); os.remove(OUT .. "mouse_cmd.txt")
    reaper.gmem_write(9000, c); reaper.gmem_write(9001, a); reaper.gmem_write(9002, b); reaper.gmem_write(9003, G(9003) + 1) end
  if reaper.time_precise() >= next_t then
    next_t = reaper.time_precise() + 0.1
    local t = {}
    for i = 9100, 9137 do t[#t + 1] = string.format("g%d=%.6g", i, G(i)) end
    t[#t + 1] = "audio=" .. tostring(reaper.Audio_IsRunning()); t[#t + 1] = "sel=" .. gs(9200); t[#t + 1] = "spath=" .. gs(9500); t[#t + 1] = "last=" .. gs(1000)
    local pk = math.max(reaper.Track_GetPeakInfo(tr, 0), reaper.Track_GetPeakInfo(tr, 1))
    t[#t + 1] = string.format("peak=%.1f", 20 * math.log(pk + 1e-12, 10))
    local n = math.floor(G(10000)); local h = {}
    for k = 0, n - 1 do local b = 10001 + k * 5
      h[#h + 1] = string.format("%.0f,%.0f,%.0f,%.0f,%.0f", G(b), G(b + 1), G(b + 2), G(b + 3), G(b + 4)) end
    t[#t + 1] = "hits=" .. table.concat(h, ";")
    local f = io.open(OUT .. "mouse_state.tmp", "w"); f:write(table.concat(t, "\n"), "\n"); f:close()
    os.rename(OUT .. "mouse_state.tmp", OUT .. "mouse_state.txt")
  end
  reaper.defer(loop)
end
loop()
