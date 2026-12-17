local hook = require "libs.hooks"

---@alias INT ffi.cdata*|integer
---@alias FLOAT ffi.cdata*|number
---@alias POINTER ffi.cdata*?
---@alias STRING POINTER | string

---@alias PacketFabric ffi.ctype* | fun() : Packet

---@overload fun(obj : LuaTCPSocket, func : fun(operation: SocketOperations.Disconnect, clientfd : integer) : boolean?)
---@overload fun(obj : LuaTCPSocket, func : fun(operation: SocketOperations.Read, clientfd : integer, reason : DISCONNECT_REASON))
---@overload fun(obj : LuaTCPSocket, func : fun(operation: SocketOperations.Create, clientfd : integer) : boolean?)
---@overload fun(obj : Network, func : fun(operation : NetworkOperations.Kick, clientfd : integer))
---@overload fun(obj : Network, func : fun(operation : NetworkOperations.ChangeState, clientfd : integer, state : connection_states))
---@overload fun(obj : Network, func : fun(operation : NetworkOperations.Connect, clientfd : integer))
hook.Add = hook.Add
