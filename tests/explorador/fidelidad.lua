-- La escucha del explorador con un archivo largo (pasa varias vueltas por el anillo de 32768 frames): graba lo que sale
-- (grabador.jsfx después del sampler) y lo guarda para compararlo con el archivo (fidelidad.py). REAPER propio, máster mudo.
local HERE = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local cfg = {} for l in io.lines(HERE .. "../out/explorador.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
local f = io.open(cfg.LOG, "w")
local function p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end f:write(table.concat(t, " "), "\n"); f:flush() end
NUBE_SAMPLER_PRUEBA = true
dofile(cfg.DIR .. "/Nube Sampler - ayudante.lua")
reaper.gmem_attach("NubeSampler"); reaper.gmem_write(1000, 0)
local fxname = io.open(HERE .. "../out/fx.txt"):read("l")
reaper.SetMediaTrackInfo_Value(reaper.GetMasterTrack(0), "B_MUTE", 1)
reaper.InsertTrackAtIndex(0, false); local tr = reaper.GetTrack(0, 0)
reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "zz explorador", true)
local fx = reaper.TrackFX_AddByName(tr, fxname, false, -1)
reaper.TrackFX_AddByName(tr, "JS:Nube Sampler Dev/grabador.jsfx", false, -1)
reaper.TrackFX_Show(tr, fx, 3)
local G = reaper.gmem_read
local seq = 0
local function cmd(c, a) reaper.gmem_attach("NubeSampler"); reaper.gmem_write(9000, c); reaper.gmem_write(9001, a or 0); seq = seq + 1; reaper.gmem_write(9003, seq) end
local K = { down = 1685026670, enter = 13, esc = 27 }
local target = cfg.FILE                 -- nombre del archivo dentro de Nube/
local steps, i, t = {}, 1, reaper.time_precise() + 1.5
steps[#steps + 1] = function() cmd(1); return 0.5 end
steps[#steps + 1] = function() cmd(2, K.enter); return 0.4 end          -- entra a Nube
-- bajar hasta el archivo pedido sin escucharlo ("Escuchar al elegir" apagado)
steps[#steps + 1] = function() cmd(3, 910); return 0.3 end
for _ = 1, 20 do
  steps[#steps + 1] = function()
    reaper.gmem_attach("NubeSampler")
    local n = math.floor(G(9200)); local s = {} for k = 1, n do s[k] = string.char(math.floor(G(9200 + k))) end
    if table.concat(s) == "Nube/" .. target then return 0 end
    cmd(2, K.down); return 0.15
  end
end
steps[#steps + 1] = function()
  reaper.gmem_attach("NubeRec"); reaper.gmem_write(1, 0); reaper.gmem_write(0, 1)
  cmd(3, 907); return tonumber(cfg.SECS) end                            -- Escuchar, y grabar
steps[#steps + 1] = function()
  reaper.gmem_attach("NubeRec"); reaper.gmem_write(0, 0)
  local n = math.floor(G(1)); p("grabadas", n, "srate", G(2))
  local out = io.open(cfg.RAW, "wb")
  local buf = {}
  for k = 0, n - 1 do buf[#buf + 1] = string.pack("<f", G(16 + k)); if #buf == 4096 then out:write(table.concat(buf)); buf = {} end end
  out:write(table.concat(buf)); out:close()
  reaper.gmem_attach("NubeSampler"); p("escuchando aun", G(9105), "pos", G(9106), "largo", G(9115))
  cmd(2, K.esc); return 0.5 end
steps[#steps + 1] = function() p("done"); f:close(); return nil end
local function loop()
  if reaper.time_precise() >= t then
    local d = steps[i](); i = i + 1
    if not d then return end
    t = reaper.time_precise() + d
  end
  reaper.defer(loop)
end
loop()
