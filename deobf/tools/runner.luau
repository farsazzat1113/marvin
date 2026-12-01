
-- ==== runner ====
local co = coroutine.create(function()
  local ok, err = xpcall(__loader, function(e) __dumpX(); return tostring(e) .. '\n' .. debug.traceback('', 1) end)
  print0('INNER_RESULT', ok, tostring(err):sub(1, 2000))
end)
local yields = 0
local _, _ = coroutine.resume(co)
local ok, err = coroutine.resume(co)
while coroutine.status(co) == 'suspended' and yields < 500 do
  yields += 1
  ok, err = coroutine.resume(co)
end
print0('OUTER', ok, tostring(err), coroutine.status(co), 'yields=' .. yields)
