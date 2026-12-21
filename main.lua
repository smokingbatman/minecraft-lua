local function help()
	print('Usage: luajit main.lua [--test-flat-world | --help]')
	print('  --test-flat-world  Experimental flat-world loading test, Minecraft 26.2 (protocol 776).')
	print('                     Connect to 127.0.0.1:25565 using a stock 26.2 client.')
	print('                     Bundled registry fixture; no JAR, Java or downloads needed.')
	print('                     Other gameplay features are not available yet.')
	print('  --help, -h         Show this help.')
	print('  No arguments       Status/ping only.')
end

local flatTest = arg[1] == '--test-flat-world'
if arg[1] == '--help' or arg[1] == '-h' then
	help()
	return
elseif (arg[1] and not flatTest) or arg[2] then
	help()
	os.exit(1)
end

local Socket   = require 'libs.sockets'
local protocol = require 'libs.protocol'
local Network  = require 'core.network.network'
local Login    = require 'core.network.login2'
local item     = require 'core.types.item'
local material = require 'core.types.material'

local socket = Socket()
socket:Bind('127.0.0.1',25565)
socket:Listen()
socket:SetBlocking(false)
socket:InitPoll()
socket:SetTimeout(1000/50)

protocol.load()

local network = Network(socket)
network:Attach()

local login = Login(network)
login:Attach()

local world
if flatTest then
	world = require('core.world.server').new(network)
	world:Attach()
	print('Experimental flat-world loading test. Other gameplay features are not available yet.')
else
	print('Status/ping only. Use --test-flat-world to test world loading.')
end

item.load()
material.load()

print('Minecraft Lua 26.2 (protocol 776): 127.0.0.1:25565')

while true do
	socket:Update()
	network:Update()
	if world then world:Update() end
end

socket:Close()
