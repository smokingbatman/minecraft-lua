local hook     = require "hooks"
local ffi      = require "ffi"
local protocol = require 'protocol'
---@class socket_state : ffi.cdata*
---@field protocol INT
---@field state connection_states
---@field time INT --Last time since packet received

ffi.cdef([[struct socket_state {
	int32_t protocol;
	uint32_t time;
	uint8_t state;
}]])

---@class Network
---@field socket LuaTCPSocket
---@field clients table<integer, socket_state>
---@field packets table<integer, Packet?>
local NETWORK = {}
NETWORK.__index = NETWORK

---@enum NetworkOperations
NETWORK.operations = {
	Kick = 0,
	Connect = 1,
	PacketRead = 2
}

---@param csock INT
function NETWORK:Kick(csock)
	self.socket:ForceCloseClientSocket(csock)
end

local TIME_UNTIL_KICK = 20

function NETWORK:Update()
	local time = os.time()
	for k, v in pairs(self.clients) do
		if time - TIME_UNTIL_KICK > v.time then
			self:Kick(k)
		end
	end
end

---@param csock integer
---@param version integer?
---@param state integer?
function NETWORK:Add(csock, version, state)
	---@class socket_state
	local struct = ffi.new('struct socket_state', version or protocol.defaultProtocol, os.time(),
		state or protocol.defaultState)

	self.clients[csock] = struct

	hook.Run(self, self.operations.Connect, csock)
end

function NETWORK:Attach()
	hook.Add(self.socket, function(operation, clientfd, reason)
		clientfd = tonumber(clientfd) --[[@as integer]]

		if operation == self.socket.operations.Create then
			self:Add(clientfd)
		elseif operation == self.socket.operations.Disconnect then
			self.clients[clientfd] = nil
			self.packets[clientfd] = nil

			hook.Run(self, self.operations.Kick, clientfd)
		elseif operation == self.socket.operations.Read then
			local packet = self.packets[clientfd]
			local client = self.clients[clientfd]

			if not client then
				return
			end

			if packet and packet:Read(self.socket, clientfd) then
				self.clients[clientfd].time = os.time()

				hook.Run(self, self.operations.PacketRead, clientfd, packet)
			elseif not packet then
				local res = protocol.Read(self.socket, clientfd, client.protocol, client.state)

				if res then
					self.packets[clientfd] = res
				elseif res == false then
					self:Kick(clientfd)
				end
			end
		end
	end)

	hook.Add(self, function(operation, clientfd, packet)
		if operation == self.operations.PacketRead then
			clientfd = tonumber(clientfd) or 0

			if not packet then return end

			---@cast packet Packet
			if packet.name == "packet_set_protocol" then
				---@cast packet packet_set_protocol
				local state = self.clients[clientfd]

				state.protocol = packet.ProtocolVersion
				state.state = packet.NextState

				return true
			end
		end
	end)
end

---@param socket LuaTCPSocket
---@return Network
function Network(socket)
	return setmetatable({
		clients = {},
		packets = {},
		socket = socket
	}, NETWORK)
end

return Network
