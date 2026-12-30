-- DiscordFix 11.1 - blob loader for winws2 Lua strategies
-- Maps short blob names to captured packet files in bin\
-- Based on Flowseal/zapret-discord-youtube blobs.lua (adapted to DiscordFix bin set)

local log = DLOG or print

local blobs = {
	ACTIVE_DISCORD   = "discord-ip-discovery-with-port.bin",
	quic_google      = "quic_initial_www_google_com.bin",
	quic_google2     = "quic_initial_www_google_com_2.bin",
	quic_google3     = "quic_initial_www_google_com_3.bin",
	stun             = "stun.bin",
	stun2            = "stun2.bin",
	tls_4pda         = "tls_clienthello_4pda_to.bin",
	tls_onetrust     = "tls_clienthello_max_ru.bin",
	tls_google       = "tls_clienthello_www_google_com.bin",
	tls_google2      = "tls_clienthello_www_google_com_2.bin",
	tls_google3      = "tls_clienthello_www_google_com_3.bin",
}

local folders = { "", "bin/" }
local exedir = os.getenv("EXEDIR")
if exedir and exedir ~= "" then
	table.insert(folders, exedir .. "/")
	table.insert(folders, exedir .. "/bin/")
end

local function load(file)
	local errors = {}

	for _, folder in ipairs(folders) do
		local path = folder .. file
		local f, err = io.open(path, "rb")

		if f then
			local data, read_error = f:read("*a")
			f:close()

			if not data then
				return nil, path .. ": " .. tostring(read_error)
			end
			return data, path
		end

		table.insert(errors, tostring(err))
	end

	return nil, table.concat(errors, "; ")
end

local names = {}
for name in pairs(blobs) do
	table.insert(names, name)
end
table.sort(names)

local count = 0
local problems = {}

for _, name in ipairs(names) do
	local data, path = load(blobs[name])

	if not data then
		table.insert(problems, name .. " : " .. path)
	elseif data == "" then
		table.insert(problems, name .. " : " .. path .. " is empty")
	else
		if _G[name] ~= nil then
			log("blobs.lua: WARNING: '" .. name .. "' already exists and will be overwritten")
		end

		_G[name] = data
		count = count + 1
		log("blobs.lua: " .. name .. " = " .. path .. " (" .. #data .. " bytes)")
	end
end

if #problems > 0 then
	error("blobs.lua: " .. #problems .. " of " .. #names .. " blobs failed:\n  " ..
		table.concat(problems, "\n  "), 0)
end

log("blobs.lua: " .. count .. " blobs loaded")