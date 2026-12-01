print("io", io)
print("buffer", buffer, buffer.create, buffer.fromstring)
print("load", load)
print("loadstring", loadstring)
print("game", game)
print("os", os)
for k,v in pairs(_G) do print(k, type(v)) end
