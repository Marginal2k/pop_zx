-- Prince of Persia in MAME: boot the disk, start a game, and leave every level through its
-- own exit (REXIT, with SP from STACK, as EEXIT does) a few seconds after it starts, so that
-- every level-to-level path runs: cutscenes, loading screens, the next level, the ending.
-- A HALT with interrupts off is a hang: reported at once.
-- Environment: PL_PROGS = "name org rexit stack path;..." (rexit/stack 0 = not a level),
-- PL_PASS (a level password: typed in the menu's password screen once it waits for a key at
-- PL_WAITK (O is let go when the menu's SCREEN, PL_SCREEN, is 0); one exit, then the end),
-- PL_IDLE (1 = no key in the menu: the demo runs; the test ends when it gives way), PL_OUT (report), PL_SKIP (1 = SPACE after each exit: the cutscenes are skipped), PL_STAY (seconds in a level before its exit), PL_LIMIT (seconds one
-- program may last before it counts as stuck), PL_END (seconds to run on after the ending).
local cpu = manager.machine.devices[':maincpu']
local space = cpu.spaces['program']
local out = os.getenv('PL_OUT')
local stay = tonumber(os.getenv('PL_STAY') or '8')
local limit = tonumber(os.getenv('PL_LIMIT') or '120')
local tail = tonumber(os.getenv('PL_END') or '60')
local skip = os.getenv('PL_SKIP') == '1'
local idle = os.getenv('PL_IDLE') == '1'
local demo_seen = false
local pass = os.getenv('PL_PASS') or ''
local typed_pass, exited = false, false
local queue, queue_at, qheld = nil, 0, nil
local waitk = tonumber(os.getenv('PL_WAITK') or '0')
local screen = tonumber(os.getenv('PL_SCREEN') or '0')
local waitk_at
local progs = {}
for name, org, rexit, stack, path in string.gmatch(os.getenv('PL_PROGS'), '([^;%s]+) (%d+) (%d+) (%d+) ([^;]+)') do
	local f = io.open(path, 'rb'); local data = f:read(2048); f:close()
	table.insert(progs, {name = name, org = tonumber(org), rexit = tonumber(rexit), stack = tonumber(stack), data = data})
end

local log = {}
local function say(text)
	table.insert(log, string.format('%7.1f  %s', manager.machine.time:as_double(), text))
	local o = io.open(out, 'w'); o:write(table.concat(log, '\n') .. '\n'); o:close()
end

local function fields(want)
	local list = {}
	for _, port in pairs(manager.machine.ioport.ports) do
		for name, f in pairs(port.fields) do
			if name:sub(1, #want) == want then table.insert(list, f) end
		end
	end
	return list
end

local function which()
	local best, score = nil, 0
	for _, p in ipairs(progs) do
		local same = 0
		for i = 0, #p.data - 1 do
			if space:read_u8(p.org + i) == p.data:byte(i + 1) then same = same + 1 end
		end
		if same > score then best, score = p, same end
	end
	if best and score >= #best.data * 0.85 then return best end
	return nil
end

local st = cpu.state
local cur
local since, forced, held, next_look, ending_at, last_key = 0, {}, nil, 0, nil, 0
local stage = 0
local hold_for = 0.15

sub = emu.add_machine_frame_notifier(function()
	local t = manager.machine.time:as_double()
	-- the password, a key at a time: 0.15 s down, 0.25 s up
	if queue then
		if not qheld and t >= queue_at then
			if #queue == 0 then queue = nil
			else
				qheld = fields(table.remove(queue, 1))
				for _, f in ipairs(qheld) do f:set_value(1) end
				queue_at = t + 0.15
			end
		elseif qheld and t >= queue_at then
			for _, f in ipairs(qheld) do f:clear_value() end
			qheld = nil
			queue_at = t + 0.25
		end
	end
	-- 128K menu: cursor down to 128 BASIC, ENTER, RUN
	if stage == 0 and t >= 5 then held = fields('CAPS SHIFT'); for _, f in ipairs(fields('6 ')) do table.insert(held, f) end
		for _, f in ipairs(held) do f:set_value(1) end; stage = 1 end
	if stage == 1 and t >= 5.2 then for _, f in ipairs(held) do f:clear_value() end; held = nil; stage = 2 end
	if stage == 2 and t >= 6 then manager.machine.natkeyboard:post_coded('{ENTER}'); stage = 3 end
	if stage == 3 and t >= 8 then manager.machine.natkeyboard:post_coded('RUN{ENTER}'); stage = 4 end

	if st['HALT'] and st['HALT'].value ~= 0 and st['IFF1'].value == 0 then
		say(string.format('HANG: HALT with interrupts off, PC=%04X SP=%04X in %s', st['PC'].value, st['SP'].value, cur and cur.name or '?'))
		manager.machine.video:snapshot()
		manager.machine:exit()
		return
	end

	if t >= next_look then
		next_look = t + 0.25
		local p = which()
		if p and p ~= cur then
			cur, since = p, t
			say('in ' .. p.name)
			if p.name == 'ending' then ending_at = t end
			if pass ~= '' and exited and p.rexit > 0 then ending_at = t - tail + 3 end
			if p.name == 'demo' then demo_seen = true
			elseif idle and demo_seen then ending_at = t - tail + 5 end
		end
		if cur and t - since > limit and not ending_at then
			say(string.format('STUCK in %s for %d s, PC=%04X', cur.name, limit, st['PC'].value))
			for _, p in ipairs(progs) do
				local same = 0
				for i = 0, #p.data - 1 do
					if space:read_u8(p.org + i) == p.data:byte(i + 1) then same = same + 1 end
				end
				say(string.format('  %s %d/%d', p.name, same, #p.data))
			end
			manager.machine.video:snapshot()
			manager.machine:exit()
			return
		end
	end

	-- the intro: SPACE; the menu: P (right) starts a game; PL_SKIP=1: SPACE after a level's
	-- exit too (skips the cutscenes: the key leaves them by another way)
	local after_exit = skip and cur and forced[cur.name]
	-- a key is held 0.15 s (O: until the password screen, at most 15 s), then let go before any other
	if held and stage >= 4 and t - last_key > hold_for then
		for _, f in ipairs(held) do f:clear_value() end
		held = nil
	end
	local press
	if pass ~= '' and cur and cur.name == 'menu' then
		-- PL_PASS: O (left) to the password screen, then the password
		local at_waitk = st['PC'].value >= waitk and st['PC'].value < waitk + 8
		local left = space:read_u8(screen) == 0             -- the prince has left the screen
		if held and hold_for > 1 and left then              -- let O go before the password screen
			for _, f in ipairs(held) do f:clear_value() end
			held = nil
		end
		if at_waitk and not waitk_at then waitk_at = t end
		if not typed_pass and not left and t - since < 15 then press = 'o '
		elseif not typed_pass and waitk_at and t > waitk_at + 1 and at_waitk then
			typed_pass = true
			say('password ' .. pass)
			queue = {}
			for c in pass:lower():gmatch('.') do table.insert(queue, c .. ' ') end
			table.insert(queue, 'ENTER')
			queue_at = t
		elseif skip and typed_pass and not queue then
			press = 'SPACE'             -- PL_SKIP: the cutscene the menu plays before the level
		end
	elseif cur and not idle and (cur.name == 'menu' or (cur.name == 'intro' and t - since > 8) or after_exit) then
		-- the intro: SPACE; the menu: P (right) starts a game; PL_SKIP: SPACE after an exit
		press = cur.name == 'menu' and 'p ' or 'SPACE'
	end
	if press and not held and not queue and stage >= 4 and t - last_key > 0.5 then
		last_key = t
		hold_for = press == 'o ' and 15 or 0.15
		held = fields(press)
		for _, f in ipairs(held) do f:set_value(1) end
	end

	-- a level: its exit after PL_STAY seconds, at a moment with interrupts on
	if cur and cur.rexit > 0 and not forced[cur.name] and t - since > stay and st['IFF1'].value ~= 0 then
		forced[cur.name] = true
		exited = true
		local sp = space:read_u8(cur.stack) + 256 * space:read_u8(cur.stack + 1)
		manager.machine.video:snapshot()
		say(string.format('exit %s (PC was %04X, SP := %04X, PC := %04X)', cur.name, st['PC'].value, sp, cur.rexit))
		st['SP'].value = sp
		st['PC'].value = cur.rexit
	end

	if ending_at and t > ending_at + tail then
		manager.machine.video:snapshot()
		say('END')
		manager.machine:exit()
	end
end)
