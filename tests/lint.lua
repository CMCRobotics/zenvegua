-- Checks the platform-neutral core for constructs outside the Lua 5.1 subset and for
-- platform references. Backends (zenvegua/backend/) and tests are exempt.
-- Usage: lua5.1 tests/lint.lua   (exit status 1 on any finding)
local here = (arg and arg[0] or ""):match("(.*/)") or "./"
local core_dir = here .. "../zenvegua"

local RULES = {
  { "goto", "%f[%w_]goto%f[^%w_]", "goto is Lua 5.2+" },
  { "integer division", "//", "// is Lua 5.3+" },
  { "shift", "<<", "bitwise shift is Lua 5.3+" },
  { "shift", ">>", "bitwise shift is Lua 5.3+" },
  { "bitwise and", "&", "bitwise and is Lua 5.3+" },
  { "bitwise or", "|", "bitwise or is Lua 5.3+" },
  { "bitwise xor/not", "~", "bitwise ~ is Lua 5.3+ (~= is fine)" },
  { "love", "%f[%w_]love%.", "core must not reference love.*" },
  { "io", "%f[%w_]io%.", "core must not use io" },
  { "os", "%f[%w_]os%.", "core must not use os" },
  { "ffi", "%f[%w_]ffi%f[^%w_]", "core must not use FFI" },
  { "utf8", "%f[%w_]utf8%.", "utf8 library is not in Lua 5.1" },
  { "bit lib", "%f[%w_]bit%.", "bit library is LuaJIT-only" },
  { "jit", "%f[%w_]jit%.", "jit library is LuaJIT-only" },
  { "koreader", "%f[%w_]ffi/", "core must not require KOReader modules" },
}

-- Removes string literals and comments so only code is searched.
local function code_of(line)
  local s = line:gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
  s = s:gsub("%-%-.*$", "")
  s = s:gsub("~=", "")
  return s
end

local function list_lua(dir)
  local files = {}
  local p = io.popen('find "' .. dir .. '" -name "*.lua" -not -path "*/backend/*" | sort')
  for line in p:lines() do files[#files + 1] = line end
  p:close()
  return files
end

local findings = 0
for _, path in ipairs(list_lua(core_dir)) do
  local f = assert(io.open(path, "r"))
  local lineno = 0
  for line in f:lines() do
    lineno = lineno + 1
    local code = code_of(line)
    for _, rule in ipairs(RULES) do
      if code:find(rule[2]) then
        findings = findings + 1
        print(string.format("%s:%d: %s (%s)", path, lineno, rule[1], rule[3]))
      end
    end
  end
  f:close()
end

if findings == 0 then
  print("lint: core is Lua 5.1 clean and platform-neutral")
end
os.exit(findings == 0 and 0 or 1)
