local hook                  = require 'libs.hooks'
local protocol              = require 'libs.protocol'
local json                  = require 'libs.json'

local MAX_TIME_BEFORE_CLOSE = 10

---@class login_socket : ffi.cdata*
---@field time integer
---@field state integer

---@class Login
---@field sockets table<integer, login_state>
---@field network Network
---@field template JSON_TEMPLATE
local LOGIN                 = {}
LOGIN.__index               = LOGIN

---@enum login_state
LOGIN.states                = {
	handshaked = 0,    -- Basically just started, for every connection state

	statusRequest = 0, -- wait for Status Request
	statusPingRequest = 1 -- Wait for ping request
}

LOGIN.templateConstructor   = {
	online = false,
	kind = "Java",
	version = {
		name = "%q",
		protocol = "%i"
	},
	raw = {
		description = "%q",
		players = {
			max = "%u",
			online = "%u"
		},
		version = {
			name = "%q",
			protocol = "%i"
		},
		enforcesSecureChat = false,
		contact = "%q"
	},
	motd = "%q",
	latency = 0,
	players = {
		max = "%u",
		online = "%u",
		sample = "null" -- TODO:Serve sample too
	},
	-- favicon = "%q",
	enforcesSecureChat = false,
	contact = "%q",
	forge_data = "null",
	is_modded = false
}

LOGIN.defaultState          = LOGIN.states.handshaked

---@param csock integer
---@param state login_state
function LOGIN:Add(csock, state)
	self.sockets[csock] = state
end

---@param csock INT
function LOGIN:Kick(csock)
	self.sockets[csock] = nil
	self.network:Kick(csock)
end

function LOGIN:Attach()
	hook.Add(self.network, 'Login', function(operation, clientfd)
		if operation == self.network.operations.Kick then
			self.sockets[clientfd] = nil
		end
	end)

	hook.Add(self.network.packetHandler, 'packet_set_protocol', function(clientfd, packet)
		local state = packet.NextState
		if state ~= 1 and state ~= 2 and state ~= 3 or not protocol.allowedProtocols[packet.ProtocolVersion] then
			self.network:Kick(clientfd)
			return
		end

		self.network:SetProtocol(clientfd, packet.ProtocolVersion)
		self.network:ChangeState(clientfd, state)

		self:Add(clientfd, self.states.handshaked)
	end)

	hook.Add(self.network.packetHandler, 'packet_ping_start', function(clientfd, packet)
		if self.sockets[clientfd] ~= self.states.statusRequest then
			return false
		end

		---@class packet_server_info
		local newPacket = protocol.packets[protocol.states.status].toClient['packet_server_info']()

		--TEST DATA
		do
			local NAME = "Minecraft Lua"
			local PLAYERS = math.random(0, 9)
			local MAX_PLAYERS = 10
			local protocolVersion = self.network.clients[clientfd].protocol
			local minecraftVersion = protocol.minecraftVersions[protocolVersion] or "Unknown"

			local DESCRIPTION = "Minecraft lua server!"
			local CONTACTS = "minecraft-lua devs"

			local MOTD = "MOTD SUCKS"
			local FAVICON = "null"

			local data = self.template.data

			data.version.name = minecraftVersion
			data.version.protocol = protocolVersion
			data.raw.description = DESCRIPTION
			data.raw.players.max = MAX_PLAYERS
			data.raw.players.online = PLAYERS
			data.raw.version.name = minecraftVersion
			data.raw.version.protocol = protocolVersion
			data.raw.contact = CONTACTS
			data.motd = MOTD
			data.players.max = MAX_PLAYERS
			data.players.online = PLAYERS
			-- data.favicon = FAVICON
			data.contact = CONTACTS
		end

		newPacket.Response = self.template:Encode()
		self.network:WritePacket(clientfd, newPacket)

		self.sockets[clientfd] = self.states.statusPingRequest
	end)

	hook.Add(self.network.packetHandler, 'packet_ping', function(clientfd, packet)
		if self.sockets[clientfd] ~= self.states.statusPingRequest then return false end
		self.network:WritePacket(clientfd, packet)

		return false
	end)
end

---@return Login
---@param network Network
function Login(network)
	return setmetatable({ sockets = {}, network = network, template = json.createTemplate(LOGIN.templateConstructor) },
		LOGIN)
end

return Login
