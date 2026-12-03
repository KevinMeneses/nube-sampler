-- Prueba del ayudante en un REAPER propio: índice, favorito, última carpeta, agregar carpeta.
-- Uso: herramientas/reaper_propio.sh tests/explorador/ayudante_test.lua <log>   (LOG y DIR por tests/out/explorador.txt)
local cfg = {} for l in io.lines(debug.getinfo(1, "S").source:sub(2):match("(.*/)") .. "../out/explorador.txt") do local k, v = l:match("^(%w+)=(.*)$"); if k then cfg[k] = v end end
local f = io.open(cfg.LOG, "w")
local function p(...) local t = {} for i, v in ipairs({...}) do t[i] = tostring(v) end f:write(table.concat(t, " "), "\n"); f:flush() end
NUBE_SAMPLER_PRUEBA = true
reaper.gmem_attach("NubeSampler"); for i = 0, 3000 do reaper.gmem_write(i, 0) end
local ROOT = reaper.GetResourcePath() .. "/Data/Nube Sampler"
local IDX = ROOT .. "/.explorador/indice.txt"
local t0 = reaper.time_precise()
dofile(cfg.DIR .. "/Nube Sampler - ayudante.lua")
p("indexar", string.format("%.3f s", reaper.time_precise() - t0), "version", reaper.gmem_read(1))
local function lines() local t = {} for l in io.lines(IDX) do t[#t + 1] = l end return t end
local L = lines(); p("lineas", #L, L[1], L[2], L[3]); p("ultima", L[#L])
local function put(s) for i = 1, #s do reaper.gmem_write(2000 + i, s:byte(i)) end reaper.gmem_write(2000, #s) end
local function req(t) reaper.gmem_write(3, t); reaper.gmem_write(2, reaper.gmem_read(2) + 1) end
local step, ts, v0 = 0, reaper.time_precise(), reaper.gmem_read(1)
local function wait() return reaper.gmem_read(4) == reaper.gmem_read(2) end
local function loop()
  if reaper.time_precise() - ts < 0.2 or not wait() then return reaper.defer(loop) end
  ts = reaper.time_precise(); step = step + 1
  if step == 1 then put("Nube/Keys - Rhodes C4.wav"); req(2)
  elseif step == 2 then
    local fav; for _, l in ipairs(lines()) do if l:find("Keys - Rhodes C4", 1, true) then fav = l end end
    p("favorito", fav, "version cambio", reaper.gmem_read(1) ~= v0)
    put("Nube/Keys - Rhodes C4.wav"); req(2)
  elseif step == 3 then
    local fav; for _, l in ipairs(lines()) do if l:find("Keys - Rhodes C4", 1, true) then fav = l end end
    p("favorito quitado", fav)
    local s = "Nube baja/ep"; for i = 1, #s do reaper.gmem_write(1000 + i, s:byte(i)) end reaper.gmem_write(1000, #s); req(4)
  elseif step == 4 then
    local fl = io.open(ROOT .. "/.explorador/ultima.txt"); p("ultima.txt", fl and fl:read("l")); if fl then fl:close() end
    put(cfg.ADD); req(3)
  elseif step == 5 then
    p("agregar carpeta", reaper.gmem_read(5))
    local n = 0; for _, l in ipairs(lines()) do if l:find("^D%-00 zz_prueba_carpeta") then n = n + 1 end end
    p("carpeta en indice", n, "lineas", #lines())
    put("/no/existe"); req(3)
  elseif step == 6 then
    p("agregar inexistente", reaper.gmem_read(5))
    os.remove(ROOT .. "/zz_prueba_carpeta"); req(1)
  elseif step == 7 then
    p("tras quitar", #lines()); p("done"); f:close(); return
  end
  reaper.defer(loop)
end
loop()
