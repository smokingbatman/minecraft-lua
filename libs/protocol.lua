local dt                   = require 'libs.datatypes'
local mio                  = require 'libs.mio'
local json                 = require 'libs.json'
local ffi                  = require 'ffi'
local stringBuffer         = require 'string.buffer'
local Stream               = require 'libs.stream'

---@class protocol
local protocol             = {}

---@enum connection_states
protocol.states            = {
	handshaking = 0,
	status = 1
}

protocol.defaultState      = protocol.states.handshaking
protocol.defaultProtocol   = 777

---@type table<integer, true?>
protocol.allowedProtocols  = {
	[protocol.defaultProtocol] = true
}

---string = packet string id (eg set_connection_state)
---@type table<connection_states, {toServer : table<string, PacketFabric>, toClient : table<string, PacketFabric>}>
protocol.packets           = {}

---@type table<connection_states, table<integer, {toServer : table<integer, string>, toClient : table<string, integer>}>>
protocol.mappings          = {
	[protocol.defaultState] = {
		[protocol.defaultProtocol] = {}
	}
}

---@type table<integer, string>
protocol.minecraftVersions = {}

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
			protocolMappings[isToServer and tonumber(k) or packetName] = isToServer and packetName or tonumber(k)
		end
	end
end

---@param tab table
---@param protocolVersion integer
function protocol.parseMappings(tab, protocolVersion)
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
	for _, v in ipairs(mio.entries('./protocols')) do
		local match = string.match(v, '^(%d+)%.json$')

		if match and tonumber(match) then
			local file = io.open('./protocols/' .. v)

			if file then
				protocol.allowedProtocols[tonumber(match)] = true
				local tab = json.decode(file:read("*a"))
				protocol.parseMappings(tab, tonumber(match) or 0)
				print('Loaded protocol mappings from protocol', tonumber(match))
				file:close()
			end
		end
	end
end

function protocol.loadVersions()
	local file = io.open('./data/protocolVersions.json', 'r')

	if file then
		local tab = json.decode(file:read('*a'))

		for k, v in ipairs(tab) do
			local protocolVersion = v.version
			local minecraftVersion = v.minecraftVersion

			if protocol.allowedProtocols[protocolVersion] then
				protocol.minecraftVersions[protocolVersion] = minecraftVersion
				print('Loaded version', protocolVersion)
			end
		end

		file:close()
	end
end

function protocol.load()
	protocol.loadMappings()
	protocol.loadVersions()
	protocol.loadPackets()
end

function protocol.loadPackets()
	for _, v in ipairs(mio.entries('./packets')) do
		local match = string.match(v, '^(.-)%.lua$')
		if match and match then
			require('packets/' .. match)
			print('Loaded packet', v)
		end
	end
end

---Maps packet id to packet fabric
---@param protocolVersion integer
---@param connectionState integer
---@param id integer
---@overload fun(protocolVersion : integer, connectionState : integer, isToServer : false, id : string) : integer
---@return PacketFabric?
function protocol.map(protocolVersion, connectionState, id)
	local mappings = protocol.mappings[connectionState] and protocol.mappings[connectionState][protocolVersion] and
		protocol.mappings[connectionState][protocolVersion].toServer

	---@type string?
	local mappedId = mappings and mappings[id]

	if not mappedId then return end

	local packetGroup = protocol.packets[connectionState] and
		protocol.packets[connectionState].toServer

	---@type PacketFabric?
	local packet = packetGroup and packetGroup[mappedId]

	return packet
end

---Maps packet to its id
---@param protocolVersion integer
---@param connectionState integer
---@param packetName string
function protocol.mapId(protocolVersion, connectionState, packetName)
	local mappings = protocol.mappings[connectionState] and protocol.mappings[connectionState][protocolVersion] and
		protocol.mappings[connectionState][protocolVersion].toClient

	return mappings and mappings[packetName]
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

	local packetFabric = protocol.map(protocolVersion, connectionState, id)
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

---@param socket LuaTCPSocket
---@param csock integer
---@param protocolVersion integer
---@param connectionState INT?
---@param packet Packet
function protocol.Write(socket, csock, protocolVersion, connectionState, packet)
	local id = protocol.mapId(protocolVersion, tonumber(connectionState) or -1, packet.name)

	if not id then return false end

	local buff = dt.encode.varInt(id)

	local stream = Stream(buff)

	packet:Encode(stream)

	local totalLength = #buff

	socket:Write(csock, dt.encode.varInt(totalLength))
	socket:Write(csock, buff)

	return true
end

return protocol
