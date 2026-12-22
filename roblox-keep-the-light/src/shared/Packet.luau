-- Packs creature positions into a small buffer: 8 bytes each, sent ten times a second.
local Packet = {}

function Packet.write(yaw, creatures)
	local data = buffer.create(3 + 8 * #creatures)
	buffer.writeu16(data, 0, math.floor(yaw % 360 * 100))
	buffer.writeu8(data, 2, #creatures)
	for index, creature in creatures do
		local at = 3 + (index - 1) * 8
		buffer.writeu16(data, at, creature.id % 65536)
		buffer.writei16(data, at + 2, math.round(math.clamp(creature.x, -320, 320) * 100))
		buffer.writei16(data, at + 4, math.round(math.clamp(creature.z, -320, 320) * 100))
		buffer.writeu8(data, at + 6, creature.kind + (if creature.lit then 16 else 0) + (if creature.hitting then 32 else 0))
		buffer.writeu8(data, at + 7, math.clamp(math.ceil(creature.hp / creature.maxHp * 255), 0, 255))
	end
	return data
end

function Packet.read(data)
	local yaw = buffer.readu16(data, 0) / 100
	local list = {}
	for index = 1, buffer.readu8(data, 2) do
		local at = 3 + (index - 1) * 8
		local flags = buffer.readu8(data, at + 6)
		list[index] = {
			id = buffer.readu16(data, at),
			x = buffer.readi16(data, at + 2) / 100,
			z = buffer.readi16(data, at + 4) / 100,
			kind = flags % 16,
			lit = bit32.btest(flags, 16),
			hitting = bit32.btest(flags, 32),
			hp = buffer.readu8(data, at + 7) / 255,
		}
	end
	return yaw, list
end

return Packet
