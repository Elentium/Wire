--[[
    Wire V0.0.4 [by IAMNOTULTRA3]
    BindableEvent + BindableFunction implementation library for Roblox

	Recommendations:
	- Use `fireAsync` only for connections that yield, if they do not yield, use `fire` instead as it is way more performant
	- Use `fireSafe` to call connections that can error, it will not crash the entire operation but will warn you about the error

	Benchmark comparasion(Wire, Goodsignal, SignalPlus, Fastsignal):
	Fire Test (100000 iterations):
		Wire:       0.490325 s
		SignalPlus: 0.587276 s
		GoodSignal: 0.551632 s
		FastSignal: 0.677434 s
	Disconnect Test (1000 items):
		Wire:       0.000069 s
		SignalPlus: 0.000075 s
		GoodSignal: 0.015541 s
		FastSignal: 0.000094 s


	GITHUB: "https://github.com/Elentium/Wire"
	WALLY: "elentium/wire@0.0.4"
]]
--!strict
--!optimize 2
-- // Constants \\ --
local THREAD_SPAWN = task.spawn -- task.spawn | task.defer | coroutine.resume(fastest but unsafe)

-- // Types \\ --
type Function<PARAMS... = (), RETURNS... = ()> = (PARAMS...) -> RETURNS...

export type WireConnection = {
	--[[
        [1] = fn: Function<...any, ()>,
        [2] = next: WireConnection?,
        [3] = prev: WireConnection?,
        [4] = signalEntityID: number,
		[5] = connected: boolean
    ]]
	[number]: any,
	disconnect: (self: WireConnection) -> (),
}

export type Wire = {
	-- // constructors
	signal: () -> number,
	request: (callback: Function<...any, ...any>?) -> number,

	-- // signal methods
	connect: (entityID: number, callback: Function<...any, ()>) -> WireConnection,
	connectParallel: (entityID: number, callback: (...any) -> ()) -> WireConnection,
	once: (entityID: number, callback: Function<...any, ()>) -> WireConnection,
	onceParallel: (entityID: number, callback: Function<...any, ()>) -> WireConnection,
	fire: (entityID: number, ...any) -> (),
	fireAsync: (entityID: number, ...any) -> (),
	fireSafe: (entityID: number, ...any) -> (),
	await: (entityID: number) -> ...any,
	disconnectAll: (entityID: number) -> (),

	-- // request methods
	invoke: (entityID: number, ...any) -> (),
	onInvoke: (entityID: number, callback: Function<...any, ...any>) -> (),
	destroyRequest: (entityID: number) -> (),
}

-- // Static \\ --
local Wire = {}
local SignalHeads: { [number]: WireConnection? } = {}
local SignalTails: { [number]: WireConnection? } = {}
local Requests: { [number]: Function<...any, ...any> } = {}
local Entities = 0
local FreeThread: thread? = nil

-- // Globals Localization \\ --
local desynchronize = task.desynchronize
local synchronize = task.synchronize
local coroutineRunning = coroutine.running
local coroutineYield = coroutine.yield
local coroutineStatus = coroutine.status
local coroutineCreate = coroutine.create
local taskSpawn = task.spawn

-- // Functions \\ --
local function acquireThreadAndCallHandler(fn: Function<...any, ()>, thread: thread, ...: any): ()
	fn(...)
	FreeThread = thread
end

local function runnerThread(fn: Function<...any, ()>, thread: thread, ...: any): ()
	-- inline for even better performance
	fn(...)
	FreeThread = thread
	while true do
		acquireThreadAndCallHandler(coroutineYield())
	end
end

local function connectionDisconnector(self: WireConnection): ()
	-- connected = false
	self[5] = false

	local next = self[2]
	local prev = self[3]
	-- if next then
	if next then
		-- next.prev = prev
		next[3] = prev

	-- if not next then
	else
		-- tail = prev (if no next means we are the tail)
		SignalTails[self[4]] = prev
	end
	-- if prev then
	if prev then
		-- prev.next = next
		prev[2] = next
	-- if not prev then
	else
		-- head = next (if no prev means we are the head)
		SignalHeads[self[4]] = next
	end
end

local function createConnection(entityID: number, callback: Function<...any, ()>): WireConnection
	local connection: WireConnection = {
		[1] = callback,
		[2] = nil,
		[3] = nil,
		[4] = entityID,
		[5] = true,
	} :: WireConnection
	connection.disconnect = connectionDisconnector
	local signalTail = SignalTails[entityID]
	-- if tail then
	if signalTail then
		-- tail.next = connection
		signalTail[2] = connection
		-- connection.prev = tail
		connection[3] = signalTail
	else
		-- head = connection(if no tail exists means no head exists either)
		SignalHeads[entityID] = connection
	end
	SignalTails[entityID] = connection

	return connection
end

local function onceConnection(entityID: number, callback: Function<...any, ()>): WireConnection
	local connection: WireConnection
	connection = createConnection(entityID, function(...): ()
		-- check if the connection is still connected
		if connection[5] then
			connectionDisconnector(connection)
		end
		callback(...)
	end)
	return connection
end

-- // API \\ --
--[[
	@description creates a new entity ID for signals
	@returns the new entity ID
]]
function Wire.signal(): number
	Entities += 1
	return Entities
end

--[[
	@description creates a new entity ID for requests and stores the callback for later invocation
	@optional @param callback: Function<...any, ...any> the callback to be called when the request is invoked
	@returns the new entity ID
]]
function Wire.request(callback: Function<...any, ...any>?): number
	Entities += 1
	Requests[Entities] = callback
	return Entities
end

--[[
	@description creates a new connection to a signal
	@param entityID: number the entity ID of the signal
	@param callback: Function<...any, ()> the callback to be called when the signal is fired
	@returns the new connection
]]
Wire.connect = createConnection

--[[
	@description creates a new connection to a signal that will run in parallel
	@param entityID: number the entity ID of the signal
	@param callback: (...any) -> () the callback to be called when the signal is fired
	@returns the new connection
]]
function Wire.connectParallel(entityID: number, callback: (...any) -> ()): WireConnection
	return createConnection(entityID, function(...: any): ()
		desynchronize()
		callback(...)
		synchronize()
	end)
end

--[[
	@description creates a new connection to a signal that will be called only once (auto disconnects after signal is fired)
	@param entityID: number the entity ID of the signal
	@param callback: Function<...any, ()> the callback to be called when the signal is fired
	@returns the new connection
]]
Wire.once = onceConnection

--[[
	@description creates a new connection to a signal that will run in parallel and be called only once (auto disconnects after signal is fired)
	@param entityID: number the entity ID of the signal
	@param callback: Function<...any, ()> the callback to be called when the signal is fired
	@returns the new connection
]]
function Wire.onceParallel(entityID: number, callback: Function<...any, ()>): WireConnection
	return onceConnection(entityID, function(...): ()
		desynchronize()
		callback(...)
		synchronize()
	end)
end

--[[
	@description awaits for a signal to be fired and returns the result
	@param entityID: number the entity ID of the signal
	@returns the result of the signal
]]
function Wire.await(entityID: number): ...any
	local co = coroutineRunning()
	onceConnection(entityID, function(...: any): ()
		if coroutineStatus(co) == "suspended" then
			taskSpawn(co, ...)
		end
	end)
	return coroutineYield()
end

--[[
	@description calls all connections listeners sequentially
	@param entityID: number the entity ID of the signal
	@param ...: any the arguments to be passed to the signal
	@returns nothing
]]
function Wire.fire(entityID: number, ...: any): ()
	local current = SignalHeads[entityID]
	local tail = SignalTails[entityID]
	while current do
		-- if current.connected then
		if current[5] then
			-- current.callback(...)
			current[1](...)
		end
		if current == tail then
			-- exit if current is the tail
			break
		end
		-- current = current.next
		current = current[2]
	end
end

--[[
	@description calls all connections listeners in a separate coroutine thread
	@param entityID: number the entity ID of the signal
	@param ...: any the arguments to be passed to the signal
	@returns nothing
]]
function Wire.fireAsync(entityID: number, ...: any): ()
	local current = SignalHeads[entityID]
	local tail = SignalTails[entityID]
	while current do
		-- if current.connected then
		if current[5] then
			local thread = FreeThread :: thread
			if not thread then
				thread = coroutineCreate(runnerThread)
			end
			FreeThread = nil
			-- THREAD_SPAWN(FreeThread :: thread, current.callback, ...)
			THREAD_SPAWN(thread, current[1], thread, ...)
		end
		if current == tail then
			-- exit if current is the tail
			break
		end
		-- current = current.next
		current = current[2]
	end
end

--[[
	@description calls all connections listeners sequentially
	@param entityID: number the entity ID of the signal
	@param ...: any the arguments to be passed to the signal
	@returns nothing
]]
function Wire.fireSafe(entityID: number, ...: any): ()
	local current = SignalHeads[entityID]
	local tail = SignalTails[entityID]
	while current do
		-- if current.connected then
		if current[5] then
			local success, err = pcall(current[1], ...)
			if not success then
				warn(`Error calling connection callback {entityID}: {err}, traceback: {debug.traceback()}`)
			end
		end
		if current == tail then
			-- exit if current is the tail
			break
		end
		-- current = current.next
		current = current[2]
	end
end

--[[
	@description disconnects all connections from a signal, can also act as a destructor for the signal
	@param entityID: number the entity ID of the signal
	@returns nothing
]]
function Wire.disconnectAll(entityID: number): ()
	local current = SignalHeads[entityID]
	while current do
		-- current.connected = false
		current[5] = false
		-- current = current.next
		current = current[2]
	end
	-- head = nil
	SignalHeads[entityID] = nil
	-- tail = nil
	SignalTails[entityID] = nil
end

--[[
	@description sets a new callback for a request
	@param entityID: number the entity ID of the request
	@param callback: Function<...any, ...any> the new callback
	@returns nothing
]]
function Wire.onInvoke(entityID: number, callback: Function<...any, ...any>): ()
	Requests[entityID] = callback
end

--[[
	@description invokes a request and returns the result
	@param entityID: number the entity ID of the request
	@param ...: any the arguments to be passed to the request
	@returns the result of the request
]]
function Wire.invoke(entityID: number, ...: any): ...any
	local request = Requests[entityID]
	if not request then
		error(`Invoke handler does not exist for entity ID: {entityID}`)
	end

	return request(...)
end

--[[
	@description destroys a request and removes the callback from the requests table
	@param entityID: number the entity ID of the request
	@returns nothing
]]
function Wire.destroyRequest(entityID: number): ()
	Requests[entityID] = nil
end

return Wire :: Wire
