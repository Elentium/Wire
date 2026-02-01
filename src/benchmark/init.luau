--!strict
local Wire = require(".")
-- you can add those if needed
-- local GoodSignal = require(script.GoodSignal)
-- local SignalPlus = require(script.SignalPlus)
-- local FastSignal = require(script.FastSignal)

local ITERATIONS = 100000
local CONNECTIONS_PER_SIGNAL = 10

print("--- STARTING PERFORMANCE TEST ---")

local function testFire()
	-- Setup
	local wireId = Wire.signal()
	-- local gSig = GoodSignal.new()
	-- local sPlus = SignalPlus() -- SignalPlus is a function that returns a table
	-- local fSig = FastSignal.new()

	for i = 1, CONNECTIONS_PER_SIGNAL do
		Wire.connect(wireId, function() end)
		-- gSig:Connect(function() end)
		-- sPlus:Connect(function() end)
		-- fSig:Connect(function() end)
	end

	-- Wire Benchmark
	local startWire = os.clock()
	for i = 1, ITERATIONS do
		Wire.fireAsync(wireId)
	end
	local timeWire = os.clock() - startWire

	-- -- GoodSignal Benchmark
	-- local startGSig = os.clock()
	-- for i = 1, ITERATIONS do
	-- 	gSig:Fire()
	-- end
	-- local timeGSig = os.clock() - startGSig

	-- -- SignalPlus Benchmark
	-- local startSPlus = os.clock()
	-- for i = 1, ITERATIONS do
	-- 	sPlus:Fire()
	-- end
	-- local timeSPlus = os.clock() - startSPlus

	-- -- FastSignal Benchmark
	-- local startFSig = os.clock()
	-- for i = 1, ITERATIONS do
	-- 	fSig:Fire()
	-- end
	-- local timeFSig = os.clock() - startFSig

	print(string.format("Fire Test (%d iterations):", ITERATIONS))
	print(string.format("  Wire:       %.6f", timeWire))
	-- print(string.format("  SignalPlus: %.6f", timeSPlus))
	-- print(string.format("  GoodSignal: %.6f", timeGSig))
	-- print(string.format("  FastSignal: %.6f", timeFSig))
end

local function testDisconnect()
	local listSize = 1000
	local wireId = Wire.signal()
	-- local gSig = GoodSignal.new()
	-- local sPlus = SignalPlus()
	-- local fSig = FastSignal.new()

	local wCons = {}

	-- Wire
	for i = 1, listSize do
		wCons[i] = Wire.connect(wireId, function() end)
	end
	local startWire = os.clock()
	for i = 1, listSize do
		wCons[i]:disconnect()
	end
	local timeWire = os.clock() - startWire

	-- -- GoodSignal
	-- for i = 1, listSize do
	-- 	gCons[i] = gSig:Connect(function() end)
	-- end
	-- local startGSig = os.clock()
	-- for i = 1, listSize do
	-- 	gCons[i]:Disconnect()
	-- end
	-- local timeGSig = os.clock() - startGSig

	-- -- SignalPlus
	-- for i = 1, listSize do
	-- 	pCons[i] = sPlus:Connect(function() end)
	-- end
	-- local startSPlus = os.clock()
	-- for i = 1, listSize do
	-- 	pCons[i]:Disconnect()
	-- end
	-- local timeSPlus = os.clock() - startSPlus

	-- -- FastSignal
	-- for i = 1, listSize do
	-- 	fConns[i] = fSig:Connect(function() end)
	-- end
	-- local startFSig = os.clock()
	-- for i = 1, listSize do
	-- 	fConns[i]:Disconnect()
	-- end
	-- local timeFSig = os.clock() - startFSig

	print(string.format("\nDisconnect Test (%d items):", listSize))
	print(string.format("  Wire:       %.6f", timeWire))
	-- print(string.format("  SignalPlus: %.6f", timeSPlus))
	-- print(string.format("  GoodSignal: %.6f", timeGSig))
	-- print(string.format("  FastSignal: %.6f", timeFSig))
end

testFire()
testDisconnect()
print("--- TEST COMPLETE ---")
