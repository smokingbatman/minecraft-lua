local hook = require "hooks"

---@alias INT ffi.cdata*|integer
---@alias FLOAT ffi.cdata*|number
---@alias POINTER ffi.cdata*?
---@alias STRING POINTER | string

---@alias PacketFabric ffi.ctype* | fun() : Packet

---@overload fun(obj : LuaTCPSocket, name : string, func : fun(operation: SocketOperations.Disconnect, clientfd : integer) : boolean?)
---@overload fun(obj : LuaTCPSocket, name : string, func : fun(operation: SocketOperations.Read, clientfd : integer, reason : DISCONNECT_REASON))
---@overload fun(obj : LuaTCPSocket, name : string, func : fun(operation: SocketOperations.Create, clientfd : integer) : boolean?)
---@overload fun(obj : Network, name : string, func : fun(operation : NetworkOperations.Kick, clientfd : integer))
---@overload fun(obj : Network, name : string, func : fun(operation : NetworkOperations.PacketRead, clientfd : integer, packet : Packet))
---@overload fun(obj : Network, name : string, func : fun(operation : NetworkOperations.Connect, clientfd : integer))
hook.Add = hook.Add
