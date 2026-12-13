local dt                 = require 'datatypes'
local mio                = require 'mio'
local json               = require 'json'
local ffi                = require 'ffi'

---@class protocol
local protocol           = {}

---@enum connection_states
protocol.states          = {
	handshaking = 0,
	status = 1
}

protocol.defaultState    = protocol.states.handshaking
protocol.defaultProtocol = 777

---string = packet string id (eg set_connection_state)
---@type table<connection_states, {toServer : table<string, PacketFabric>, toClient : table<string, PacketFabric>}>
protocol.packets         = {}

---@type table<connection_states, table<integer, {toServer : table<integer, string>, toClient : table<integer, string>}>>
protocol.mappings        = {
	[protocol.defaultState] = {
		[protocol.defaultProtocol] = {}
	}
}

-- mapper .types.packet[2][1].type[2].mappings
-- switch .types.packet[2][2].type[2].fields

---@param tab table
---@param isToServer boolean
---@param connectionState integer
---@param protocolVersion integer
local function parseMappings(tab, isToServer, connectionState, protocolVersion)
	---Really uggly but works
	local mapper = tab.types and tab.types.packet and tab.types.packet[2] and tab.types.packet[2][1] and
		tab.types.packet[2][1].type and tab.types.packet[2][1].type[2] and tab.types.packet[2][1].type[2].mappings

	if not mapper then return end
	local switch = tab.types and tab.types.packet and tab.types.packet[2] and tab.types.packet[2][1] and
		tab.types.packet[2][2].type and tab.types.packet[2][2].type[2] and tab.types.packet[2][2].type[2].fields
	if not switch then return end

	protocol.mappings[connectionState] = protocol.mappings[connectionState] or {}
	protocol.mappings[connectionState][protocolVersion] = protocol.mappings[connectionState][protocolVersion] or {}
	local protocolMappings = protocol.mappings[connectionState][protocolVersion]
		[(isToServer and "toServer" or "toClient")] or {}
	protocol.mappings[connectionState][protocolVersion][(isToServer and "toServer" or "toClient")] = protocolMappings

	for k, v in pairs(mapper) do
		local packetName = switch[v]

		if packetName and tonumber(k) then
			protocolMappings[tonumber(k)] = packetName
		end
	end
end

---@param tab table
---@param protocolVersion integer
function protocol.parse(tab, protocolVersion)
	for k, v in pairs(tab) do
		local connectionState = protocol.states[k]

		if connectionState then
			if v.toServer then
				parseMappings(v.toServer, true, connectionState, protocolVersion)
			end

			if v.toClient then
				parseMappings(v.toClient, false, connectionState, protocolVersion)
			end
		end
	end
end

---@param packet PacketFabric
---@param name string
---@param group connection_states
---@param toServer boolean
---@param toClient boolean
function protocol.addPacket(packet, name, group, toServer, toClient)
	local category = protocol.packets[group] or {}
	protocol.packets[group] = category

	if toServer then
		category.toServer = category.toServer or {}

		category.toServer[name] = packet
	end

	if toClient then
		category.toClient = category.toClient or {}

		category.toClient[name] = packet
	end
end

function protocol.loadMappings()
	local dir = mio.openDir('./protocols')

	for _, v in ipairs(mio.entries(dir)) do
		local match = string.match(v, '^(%d+)%.json$')

		if match and tonumber(match) then
			local file = io.open('./protocols/' .. v)

			if file then
				local tab = json.decode(file:read("*a"))
				protocol.parse(tab, tonumber(match) or 0)
			end
		end
	end
end

function protocol.loadPackets()
	local dir = mio.openDir('./packets')

	for _, v in ipairs(mio.entries(dir)) do
		local match = string.match(v, '^(.-)%.lua$')
		if match and match then
			print('Loaded packet', v)
			require('packets/' .. match)
		end
	end
end

---@param protocolVersion integer
---@param connectionState integer
---@param isToServer boolean
---@param id integer
---@return PacketFabric?
function protocol.map(protocolVersion, connectionState, isToServer, id)
	local mappings = protocol.mappings[connectionState] and protocol.mappings[connectionState][protocolVersion] and
		protocol.mappings[connectionState][protocolVersion][(isToServer and "toServer" or "toClient")]

	---@type string?
	local mappedId = mappings and mappings[id]

	if not mappedId then return end

	local packetGroup = protocol.packets[connectionState] and
		protocol.packets[connectionState][(isToServer and "toServer" or "toClient")]

	---@type PacketFabric?
	local packet = packetGroup and packetGroup[mappedId]

	return packet
end

local threeBytes = ffi.new('char[3]', 0)

---@param socket LuaTCPSocket
---@param csock integer
---@param protocolVersion integer
---@param connectionState integer
---@return false | Packet | nil # False - Cant read
local function readProtocol(socket, csock, protocolVersion, connectionState)
	local buff = socket:Peek(csock, 3 + 5) -- up to 3 + up to 5 bytes

	if connectionState == protocol.states.handshaking then
		--TODO: Check and do stuff with Legacy Server Ping
	end

	---Shitty code, need to refactor
	local oldestBuffLength = #buff
	local length = dt.decode.varInt(buff, true)
	local oldBuffLength = #buff
	local id = dt.decode.varInt(buff, true)
	local newBuffLength = #buff

	if not length or not id then
		return
	end

	if length ~= bit.band(0x1fffff, length) then
		return false -- Invalid packet length
	end

	local packetFabric = protocol.map(protocolVersion, connectionState, true, id)
	if not packetFabric then return false end

	local packet = packetFabric()
	---@cast packet Packet

	if packet then
		packet.length = length - (oldBuffLength - newBuffLength)
		socket:Recv(csock, threeBytes, (oldestBuffLength - newBuffLength), 0) --Read length + packetID from buffer
	end


	return packet or false
end

---Starts reading packet.
---@param socket LuaTCPSocket
---@param csock integer
---@param protocolVersion INT?
---@param connectionState INT?
---@return Packet | false | nil
function protocol.Read(socket, csock, protocolVersion, connectionState)
	protocolVersion = tonumber(protocolVersion) or protocol.defaultProtocol
	connectionState = tonumber(connectionState) or protocol.defaultState

	return readProtocol(socket, csock, protocolVersion, connectionState)
end

return protocol
