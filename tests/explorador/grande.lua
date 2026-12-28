-- Biblioteca de más de 10 000 archivos: el explorador lee todas las entradas, y una del final se busca, suena y se carga.
local HERE = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local cfg = {} for l in io.lines(HERE .. "../out/explorador.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
local f = io.open(cfg.LOG, "w")
local function p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end f:write(table.concat(t, " "), "\n"); f:flush() end
local fails = 0
local function check(n, ok, got) if not ok then fails = fails + 1 end p(ok and "OK " or "MAL", n, "[" .. tostring(got) .. "]") end
p("recursos", reaper.GetResourcePath())
NUBE_SAMPLER_PRUEBA = true
local t0 = reaper.time_precise()
dofile(cfg.DIR .. "/Nube Sampler - ayudante.lua")
p(string.format("indexar: %.0f ms", (reaper.time_precise() - t0) * 1000))
reaper.gmem_attach("NubeSampler"); reaper.gmem_write(1000, 0)
local lines, files = 0, {}
for l in io.lines(reaper.GetResourcePath() .. "/Data/Nube Sampler/.explorador/indice.txt") do lines = lines + 1; if l:sub(1, 1) == "F" then files[#files + 1] = l:sub(6) end end
lines = lines - 1
reaper.SetMediaTrackInfo_Value(reaper.GetMasterTrack(0), "B_MUTE", 1)
reaper.InsertTrackAtIndex(0, false); local tr = reaper.GetTrack(0, 0)
local fx = reaper.TrackFX_AddByName(tr, io.open(HERE .. "../out/fx.txt"):read("l"), false, -1)
reaper.TrackFX_Show(tr, fx, 3)
local G, seq = reaper.gmem_read, 0
local function gs(b) local t = {} for i = 1, math.floor(G(b)) do t[i] = string.char(math.floor(G(b + i))) end return table.concat(t) end
local function cmd(c, a, b) reaper.gmem_write(9000, c); reaper.gmem_write(9001, a or 0); reaper.gmem_write(9002, b or 0); seq = seq + 1; reaper.gmem_write(9003, seq) end
local last, q, k, pk, worst, tp = files[#files], nil, 0, 0, 0, nil
-- el último cuyo nombre no aparece dentro de otro: la búsqueda tiene que dar uno solo
for j = #files, 1, -1 do local n, w = 0, files[j]:lower(); if #w < 40 and not w:find("[^%w%._ -]") then for _, x in ipairs(files) do if x:lower():find(w, 1, true) then n = n + 1 end end
  if n == 1 then last = files[j]; break end end end
q = last
local steps = {
  function() reaper.OnPlayButton(); cmd(1); return 1.5 end,
  function() check("el explorador abre", G(9100) == 1, G(9100)); check("indice de mas de 10 000", lines > 10000, lines)
    check("lee todas las entradas", G(9109) == lines, G(9109)); return 0.1 end,
  function() k = k + 1; if k <= #q then cmd(2, q:byte(k)); return 0.12, true end return 0.4 end,
  function() check("busca la ultima (" .. last .. ")", G(9101) == 1 and gs(9200):sub(-#last - 1) == "/" .. last, G(9101) .. " " .. gs(9200)); cmd(3, 907); k = 0; return 0.05 end,
  function() k = k + 1; pk = math.max(pk, reaper.Track_GetPeakInfo(tr, 0)); if k < 12 then return 0.05, true end return 0.1 end,
  function() check("se escucha (dB pico)", pk > 0.003, string.format("%.1f", 20 * math.log(pk + 1e-9, 10))); cmd(2, 13); return 1 end,
  function() check("se carga", G(9107) == 1 and gs(9500):sub(-#last) == last, gs(9500)); cmd(4, 60, 110); pk = 0; k = 0; return 0.05 end,
  function() k = k + 1; pk = math.max(pk, reaper.Track_GetPeakInfo(tr, 0)); if k < 12 then return 0.05, true end return 0.1 end,
  function() check("suena al tocar una nota (dB pico)", pk > 0.003, string.format("%.1f", 20 * math.log(pk + 1e-9, 10)))
    p(string.format("cuadro mas lento de la prueba: %.0f ms", worst * 1000)); p("FALLAS: " .. fails); p("done"); f:close() end,
}
local i, t = 1, reaper.time_precise() + 2
local function loop()
  local now = reaper.time_precise(); if tp and i > 1 then worst = math.max(worst, now - tp) end; tp = now
  if now >= t then local d, again = steps[i](); if not d then return end; if not again then i = i + 1 end; t = reaper.time_precise() + d end
  reaper.defer(loop)
end
loop()
