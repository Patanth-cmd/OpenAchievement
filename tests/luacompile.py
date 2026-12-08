import sys, pathlib
try:
    from lupa import lua51 as L
    ver = "5.1"
except ImportError:
    import lupa as L
    ver = "default"
rt = L.LuaRuntime()
print("Lua", rt.eval("_VERSION"), f"({ver})")
compile_ = rt.eval("function(src, name) local f, err = loadstring and loadstring(src, name) or load(src, name); return err end")
ok = True
for p in sys.argv[1:]:
    path = pathlib.Path(p)
    err = compile_(path.read_text(encoding="utf-8"), "@" + path.name)
    print(path.name, "OK" if err is None else "ERROR: " + str(err))
    ok = ok and err is None
sys.exit(0 if ok else 1)
