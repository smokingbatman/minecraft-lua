local hook     = require "libs.hooks"
local ffi      = require "ffi"
local protocol = require 'libs.protocol'
---@class socket_state : ffi.cdata*
---@field protocol INT
---@field state connection_states
---@field time INT --Last time since packet received


---@class ffi.C
---@field time fun(tloc : POINTER): ffi.cdata*
local c = ffi.C

ffi.cdef([[
	struct socket_state {
		int32_t protocol;
		uint32_t time;
		uint8_t state;
	};

	long time(long *tloc);
]])

---@class Network
---@field socket LuaTCPSocket
---@field clients table<integer, socket_state>
---@field packets table<integer, Packet?>
---@field packetHandler table
local NETWORK = {}
NETWORK.__index = NETWORK

---@enum NetworkOperations
NETWORK.operations = {
	Kick = 0,
	Connect = 1,
	ChangeState = 2
}

---@param csock INT
function NETWORK:Kick(csock)
	self.socket:ForceCloseClientSocket(csock)
end

local TIME_UNTIL_KICK = 20

function NETWORK:Update()
	local time = c.time(nil)
	for k, v in pairs(self.clients) do
		if time - TIME_UNTIL_KICK > v.time then
			if self.worldTest then
				print(string.format('[network/WARN] fd=%d inactivity timeout (state=%d)',k,tonumber(v.state)))
			end
			self:Kick(k)
		end
	end
end

---@param csock integer
---@param state connection_states
function NETWORK:ChangeState(csock, state)
	self.clients[csock].state = state

	hook.RunMultiple(self, self.operations.ChangeState, csock, state)
end

---@param csock integer
---@param version integer
function NETWORK:SetProtocol(csock, version)
	self.clients[csock].protocol = version
end

---@param csock integer
---@param version integer?
---@param state integer?
function NETWORK:Add(csock, version, state)
	---@class socket_state
	local struct = ffi.new('struct socket_state', version or protocol.defaultProtocol, c.time(nil),
		state or protocol.defaultState)

	self.clients[csock] = struct

	hook.RunMultiple(self, self.operations.Connect, csock)
end

-- Continuous movement/input packets would produce a log line every tick.
local quietPackets = {
	packet_tick_end=true, packet_position=true, packet_position_look=true,
	packet_look=true, packet_flying=true, packet_player_input=true,
	packet_vehicle_move=true, packet_steer_boat=true
}

function NETWORK:TryReadPacket(csock, packet)
	local success, res = pcall(packet.Read, packet, self.socket, csock)

	if not success then
		print(string.format('[network/ERROR] fd=%d decode %s: %s',csock,packet.name,tostring(res)))
		if self.clients[csock] then self:Kick(csock) end

		return
	end

	if res and self.clients[csock] then
		self.clients[csock].time = c.time(nil)
		self.packets[csock] = nil

		if self.debugPackets and not quietPackets[packet.name] then
			print(string.format('[network/DEBUG] fd=%d <- %s (%d body bytes)',csock,packet.name,packet.length))
		end
		local handled, result = pcall(hook.RunNamed, self.packetHandler, packet.name, csock, packet)
		if not handled then
			print(string.format('[network/ERROR] fd=%d handler %s: %s',csock,packet.name,tostring(result)))
		elseif result == false and self.worldTest and self.clients[csock]
			and self.clients[csock].state >= protocol.states.login then
			print(string.format('[network/WARN] fd=%d handler rejected %s',csock,packet.name))
		end
		if not handled or result == false then
			if self.clients[csock] then self:Kick(csock) end

			return
		end
	end
end

function NETWORK:WritePacket(csock, packet)
	local state = self.clients[csock]

	if not state then return false end
	return protocol.Write(self.socket, csock, tonumber(state.protocol) or 0, state.state, packet)
end

function NETWORK:Attach()
	hook.Add(self.socket, function(operation, clientfd, reason)
		clientfd = tonumber(clientfd) --[[@as integer]]


		if operation == self.socket.operations.Create then
			self:Add(clientfd)
		elseif operation == self.socket.operations.Disconnect then
			self.clients[clientfd] = nil
			self.packets[clientfd] = nil

			hook.RunMultiple(self, self.operations.Kick, clientfd, reason)
		elseif operation == self.socket.operations.Read then
			local packet = self.packets[clientfd]
			local client = self.clients[clientfd]

			if not client then
				return
			end


			if packet then
				self:TryReadPacket(clientfd, packet)
			else
				local success, res = pcall(protocol.Read, self.socket, clientfd, client.protocol, client.state)
				if success and res then
					self.packets[clientfd] = res
					self:TryReadPacket(clientfd, res)
				elseif not success or res == false then
					if not success or self.worldTest then
						print(string.format('[network/WARN] fd=%d packet header rejected (state=%d): %s',clientfd,tonumber(client.state),tostring(res)))
					end
					if self.clients[clientfd] then self:Kick(clientfd) end
				end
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
		packetHandler = {},
		socket = socket
	}, NETWORK)
end

return Network
