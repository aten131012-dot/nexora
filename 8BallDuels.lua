-- [PremiumHub port] เมนูถูกย้ายไปใช้ gui.lua (รัน gui.lua ก่อน) | ตัดหมวดหน้าหลัก/ตั้งค่าออก | ลอจิกเกมไม่ถูกแก้
-- ============================================================================
-- PremiumHub PORT  |  ตัวเชื่อม UI เดิม (WindUI / RVX UI v5)  ->  gui.lua (getgenv().PremiumHub)
-- ไม่แตะลอจิกเกม: แค่แปลงคำสั่งสร้างเมนู (Tab / Section / Toggle / Slider / Dropdown ...)
-- หมวด "หน้าหลัก/Home" และ "ตั้งค่า/Settings" ถูกตัดออก (gui.lua มีของตัวเองอยู่แล้ว)
-- ต้องรัน gui.lua ก่อน แล้วค่อยรันไฟล์นี้
-- ============================================================================
local RVXPort = (function()
	local Port = {}
	local genv = (getgenv and getgenv()) or _G
	local UIS = game:GetService("UserInputService")
	local hub = nil

	-- ---------------------------------------------------------------- hub
	function Port.waitHub(timeout)
		local t0 = os.clock()
		while true do
			local h = genv.PremiumHub
			if type(h) == "table" and type(h.AddTab) == "function" then
				hub = h
				return h
			end
			if os.clock() - t0 > (timeout or 120) then
				return nil
			end
			task.wait(0.25)
		end
	end

	local function lang()
		if hub and type(hub.GetLanguage) == "function" then
			local ok, l = pcall(hub.GetLanguage, hub)
			if ok and l then return l end
		end
		return "th"
	end

	-- ---------------------------------------------------------------- text helpers
	-- รับ string | {en=,th=} | {Title=} แล้วคืน string (ลงทะเบียนคำแปลไทยให้ gui.lua อัตโนมัติ)
	local function T(v, fallback)
		if v == nil then return fallback end
		if type(v) == "table" then
			local en, th = v.en, v.th
			local base = en or th or v.Title or v.Name or v.Text
			if base == nil then return fallback end
			base = tostring(base)
			if en ~= nil and th ~= nil and tostring(th) ~= base and hub and type(hub.AddTranslations) == "function" then
				pcall(hub.AddTranslations, hub, "th", { [base] = tostring(th) })
			end
			return base
		end
		return tostring(v)
	end

	local function esc(s)
		s = tostring(s)
		s = s:gsub("&", "&amp;")
		s = s:gsub("<", "&lt;")
		s = s:gsub(">", "&gt;")
		return s
	end

	local function normIcon(ic)
		if ic == nil then return nil end
		if type(ic) == "number" then return "rbxassetid://" .. tostring(ic) end
		ic = tostring(ic)
		if ic:match("^%d+$") then return "rbxassetid://" .. ic end
		if ic == "home" then return "house" end
		return ic
	end

	-- ชื่อแท็บที่ไม่เอา: หน้าหลัก / ตั้งค่า
	local function rawNames(v)
		if type(v) == "table" then
			return { v.en, v.th, v.Title, v.Name }
		end
		return { v }
	end
	local function isExcluded(list)
		for i = 1, 4 do
			local v = list[i]
			if v ~= nil and type(v) ~= "table" then
				local s = tostring(v)
				local l = s:lower()
				if l:match("^%s*home%s*$") or l:match("^%s*settings?%s*$") then return true end
				if s:find("หน้าหลัก", 1, true) or s:find("ตั้งค่า", 1, true) then return true end
			end
		end
		return false
	end

	-- object ว่าง: เรียกอะไรก็ได้ ไม่ error (ใช้กับแท็บที่ตัดทิ้ง)
	local function newNull()
		return setmetatable({}, {
			__index = function()
				return function() return newNull() end
			end,
		})
	end

	-- ---------------------------------------------------------------- dropdown options
	local function normOptions(list)
		local labels, idOf, labelOf, seen = {}, {}, {}, {}
		if type(list) ~= "table" then return labels, idOf, labelOf end
		for _, v in ipairs(list) do
			local id, label
			if type(v) == "table" then
				if v.id ~= nil then
					id = v.id
				else
					id = v.en or v.Title or v.Name or v.th
				end
				label = T(v)
			else
				id = v
				label = tostring(v)
			end
			if label ~= nil and not seen[label] then
				seen[label] = true
				labels[#labels + 1] = label
				idOf[label] = id
				labelOf[tostring(id)] = label
			end
		end
		return labels, idOf, labelOf
	end

	-- ---------------------------------------------------------------- section
	local function makeSection(page, titleText, open, tabObj)
		local S = {}
		local gsec, body

		local function ensure()
			if gsec then return gsec end
			gsec = page:Section(titleText, open)
			local ok, probe = pcall(function() return gsec:Frame(0) end)
			if ok and probe then
				body = probe.Parent
				pcall(function() probe:Destroy() end)
			end
			return gsec
		end

		-- สร้าง element แล้วหา "แถว" ที่เพิ่งเกิดใน body (ไว้ Destroy / จัดลำดับตอน Refresh)
		local function track(make)
			ensure()
			local before = {}
			if body then
				for _, c in ipairs(body:GetChildren()) do before[c] = true end
			end
			local res = make()
			local row = nil
			if body then
				for _, c in ipairs(body:GetChildren()) do
					if not before[c] and c:IsA("GuiObject") then row = c end
				end
			end
			return res, row
		end

		local function baseElem(row)
			local E = { Frame = row, ElementFrame = row }
			function E:Destroy()
				pcall(function() if E.Frame then E.Frame:Destroy() end end)
			end
			E.Remove = E.Destroy
			function E:Lock() end
			function E:Unlock() end
			function E:Highlight() end
			function E:SetTitle() end
			function E:SetDesc() end
			function E:SetVisible(v)
				pcall(function() E.Frame.Visible = (v ~= false) end)
			end
			return E
		end

		-- ---------------- Toggle
		function S:Toggle(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Toggle")
			local desc = T(o.Desc or o.Description)
			local v = o.Value
			if v == nil then v = o.Default end
			v = (v == true)
			local cb = o.Callback
			local E = baseElem(nil)
			E.Value = v
			local api, row = track(function()
				return gsec:Toggle({
					Name = name, Description = desc, Default = v,
					Callback = function(val)
						E.Value = val
						if cb then cb(val) end
					end,
				})
			end)
			E.Frame = row
			E.ElementFrame = row
			function E:Set(val, silent)
				val = (val == true)
				pcall(function() api:Set(val) end)
				if val == E.Value then return end
				E.Value = val
				if silent ~= true and cb then task.spawn(cb, val) end
			end
			E.SetValue = E.Set
			function E:Get() return E.Value end
			E.GetValue = E.Get
			return E
		end

		-- ---------------- Slider / Stepper
		function S:Slider(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Slider")
			local desc = T(o.Desc or o.Description)
			local v = o.Value
			local min, max, def
			if type(v) == "table" then
				min, max, def = v.Min, v.Max, v.Default
			else
				min, max = o.Min, o.Max
				def = v
				if def == nil then def = o.Default end
			end
			min = tonumber(min) or 0
			max = tonumber(max) or 100
			if max <= min then max = min + 1 end
			def = tonumber(def) or min
			local step = tonumber(o.Step) or tonumber(o.Increment)
			if not step and o.Rounding ~= nil then step = 10 ^ -(tonumber(o.Rounding) or 0) end
			step = step or 1
			if step <= 0 then step = 1 end
			local cb = o.Callback
			local E = baseElem(nil)
			E.Value = def
			local api, row = track(function()
				return gsec:Slider({
					Name = name, Description = desc, Min = min, Max = max, Default = def,
					Step = step, Suffix = o.Suffix, Format = o.Format, Live = true,
					Callback = function(val)
						E.Value = val
						if cb then cb(val) end
					end,
				})
			end)
			E.Frame = (type(api) == "table" and api.Frame) or row
			E.ElementFrame = E.Frame
			function E:Set(val, silent)
				val = tonumber(val)
				if not val then return end
				if val < min then val = min end
				if val > max then val = max end
				pcall(function() api:Set(val) end)
				if val == E.Value then return end
				E.Value = val
				if silent ~= true and cb then task.spawn(cb, val) end
			end
			E.SetValue = E.Set
			function E:Get() return E.Value end
			E.GetValue = E.Get
			return E
		end
		function S:Stepper(o)
			o = o or {}
			return S:Slider({
				Name = o.Name or o.Title, Desc = o.Desc or o.Description,
				Min = o.Min, Max = o.Max, Step = o.Step, Default = o.Default,
				Suffix = o.Suffix, Callback = o.Callback,
			})
		end

		-- ---------------- Dropdown / Segmented (รองรับ Multi และ Refresh)
		function S:Dropdown(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Dropdown")
			local desc = T(o.Desc or o.Description)
			local multi = (o.Multi == true)
			local cb = o.Callback
			local E = baseElem(nil)
			local labels, idOf, labelOf = normOptions(o.Values or o.Options)

			local initial = o.Value
			if initial == nil then initial = o.Default end
			local sel
			if multi then
				sel = {}
				if type(initial) == "table" then
					for _, x in ipairs(initial) do sel[tostring(x)] = true end
				elseif initial ~= nil then
					sel[tostring(initial)] = true
				end
			else
				if type(initial) == "table" then initial = initial[1] end
				sel = initial
			end

			local api
			local function selectedList()
				local list = {}
				for _, lb in ipairs(labels) do
					local id = idOf[lb]
					if sel[tostring(id)] then list[#list + 1] = id end
				end
				return list
			end
			local function publish()
				if multi then E.Value = selectedList() else E.Value = sel end
			end
			local function summary()
				if multi then
					local names = {}
					for _, lb in ipairs(labels) do
						if sel[tostring(idOf[lb])] then names[#names + 1] = lb end
					end
					if #names == 0 then return nil end
					local s = table.concat(names, ", ")
					local n = utf8.len(s) or #s
					if n > 34 then s = names[1] .. " +" .. tostring(#names - 1) end
					return s
				end
				if sel == nil then return nil end
				return labelOf[tostring(sel)] or tostring(sel)
			end
			local function listKey()
				local parts = {}
				for _, id in ipairs(selectedList()) do parts[#parts + 1] = tostring(id) end
				return table.concat(parts, "\1")
			end

			local function onPick(label)
				local id = idOf[label]
				if id == nil then return end
				if multi then
					local k = tostring(id)
					if sel[k] then sel[k] = nil else sel[k] = true end
					publish()
					pcall(function() api:Set(summary() or "—") end)
					if cb then cb(E.Value) end
				else
					sel = id
					publish()
					if cb then cb(id) end
				end
			end

			local function build()
				local opts = {}
				for i, lb in ipairs(labels) do opts[i] = lb end
				if #opts == 0 then opts[1] = "-" end
				local def = summary()
				local a, row = track(function()
					return gsec:Dropdown({
						Name = name, Description = desc, Options = opts, Default = def,
						Placeholder = (def == nil) and "—" or nil,
						Callback = function(label) onPick(label) end,
					})
				end)
				api = a
				E.Frame = row
				E.ElementFrame = row
			end

			publish()
			build()

			function E:Refresh(values)
				if type(values) ~= "table" then return end
				labels, idOf, labelOf = normOptions(values)
				if multi then
					local nsel = {}
					for _, lb in ipairs(labels) do
						local k = tostring(idOf[lb])
						if sel[k] then nsel[k] = true end
					end
					sel = nsel
				else
					if sel ~= nil and labelOf[tostring(sel)] == nil then sel = nil end
				end
				publish()
				local oldRow = E.Frame
				local order = nil
				if oldRow then pcall(function() order = oldRow.LayoutOrder end) end
				build()
				if oldRow then pcall(function() oldRow:Destroy() end) end
				if order and E.Frame then pcall(function() E.Frame.LayoutOrder = order end) end
			end
			E.SetValues = E.Refresh
			E.SetOptions = E.Refresh
			E.UpdateOptions = E.Refresh

			function E:Set(v, silent)
				if multi then
					local before = listKey()
					local nsel = {}
					if type(v) == "table" then
						for _, x in ipairs(v) do nsel[tostring(x)] = true end
					elseif v ~= nil then
						nsel[tostring(v)] = true
					end
					sel = nsel
					publish()
					pcall(function() api:Set(summary() or "—") end)
					if before ~= listKey() and silent ~= true and cb then task.spawn(cb, E.Value) end
				else
					if type(v) == "table" then return E:Refresh(v) end
					if v == nil then
						sel = nil
						publish()
						pcall(function() api:Set("—") end)
						return
					end
					local changed = tostring(v) ~= tostring(sel)
					sel = v
					publish()
					pcall(function() api:Set(labelOf[tostring(v)] or tostring(v)) end)
					if changed and silent ~= true and cb then task.spawn(cb, v) end
				end
			end
			E.Select = E.Set
			E.SetValue = E.Set
			function E:Get() return E.Value end
			E.GetValue = E.Get
			return E
		end
		function S:Segmented(o)
			o = o or {}
			return S:Dropdown({
				Name = o.Name or o.Title, Desc = o.Desc or o.Description,
				Options = o.Options or o.Values, Default = o.Default, Value = o.Value,
				Callback = o.Callback,
			})
		end

		-- ---------------- Button
		function S:Button(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Button")
			local desc = T(o.Desc or o.Description)
			local cb = o.Callback or o.Func
			local btn, row = track(function()
				return gsec:Button({
					Name = name, Description = desc,
					Callback = function() if cb then cb() end end,
				})
			end)
			local E = baseElem(row)
			if not E.Frame and btn then E.Frame = btn.Parent end
			function E:SetTitle(t)
				pcall(function() btn.Text = T(t, "") end)
			end
			function E:Set() end
			return E
		end

		-- ---------------- Input
		function S:Input(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Input")
			local desc = T(o.Desc or o.Description)
			local def = o.Value
			if def == nil then def = o.Default end
			def = (def == nil) and "" or tostring(def)
			local cb = o.Callback
			local E = baseElem(nil)
			E.Value = def
			local box, row = track(function()
				return gsec:Input({
					Name = name, Description = desc, Placeholder = T(o.Placeholder, ""), Default = def,
					Callback = function(text)
						E.Value = text
						if cb then cb(text) end
					end,
				})
			end)
			E.Frame = row or (box and box.Parent)
			E.ElementFrame = E.Frame
			function E:Set(v, silent)
				v = (v == nil) and "" or tostring(v)
				pcall(function() box.Text = v end)
				if v == E.Value then return end
				E.Value = v
				if silent ~= true and cb then task.spawn(cb, v) end
			end
			E.SetValue = E.Set
			function E:Get() return E.Value end
			E.GetValue = E.Get
			return E
		end

		-- ---------------- Colorpicker (พิมพ์รหัสสี #RRGGBB)
		function S:Colorpicker(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Color")
			local desc = T(o.Desc or o.Description)
			local def = o.Default
			if def == nil then def = o.Value end
			if typeof(def) ~= "Color3" then def = Color3.new(1, 1, 1) end
			local cb = o.Callback
			local E = baseElem(nil)
			E.Value = def
			local function hex(c) return "#" .. c:ToHex():upper() end
			local box, row = track(function()
				return gsec:Input({
					Name = name, Description = desc or "#RRGGBB", Placeholder = "#RRGGBB", Default = hex(def),
					Callback = function(text)
						local s = tostring(text or ""):gsub("%s+", "")
						if not s:match("^#?%x%x%x%x%x%x$") then return end
						local ok, c = pcall(Color3.fromHex, s)
						if ok and c then
							E.Value = c
							if cb then cb(c) end
						end
					end,
				})
			end)
			E.Frame = row or (box and box.Parent)
			E.ElementFrame = E.Frame
			function E:Set(c, silent)
				if typeof(c) ~= "Color3" then return end
				pcall(function() box.Text = hex(c) end)
				E.Value = c
				if silent ~= true and cb then task.spawn(cb, c) end
			end
			E.SetValue = E.Set
			function E:Get() return E.Value end
			return E
		end

		-- ---------------- Keybind (กดปุ่มแล้วกดคีย์ที่ต้องการ)
		function S:Keybind(o)
			o = o or {}
			local name = T(o.Title or o.Name, "Keybind")
			local desc = T(o.Desc or o.Description)
			local key = o.Value
			if key == nil then key = o.Default end
			if typeof(key) == "EnumItem" then key = key.Name end
			key = (key == nil) and "None" or tostring(key)
			local cb = o.Callback
			local E = baseElem(nil)
			E.Value = key
			local btn
			local listening = false
			local function label() return name .. ": " .. tostring(key) end
			local row
			btn, row = track(function()
				return gsec:Button({
					Name = label(), Description = desc,
					Callback = function()
						if listening then return end
						listening = true
						pcall(function() btn.Text = name .. ": ..." end)
						local conn
						conn = UIS.InputBegan:Connect(function(input)
							if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
							conn:Disconnect()
							listening = false
							if input.KeyCode ~= Enum.KeyCode.Escape then
								key = input.KeyCode.Name
								E.Value = key
								if cb then task.spawn(cb, key) end
							end
							pcall(function() btn.Text = label() end)
						end)
					end,
				})
			end)
			E.Frame = row or (btn and btn.Parent)
			E.ElementFrame = E.Frame
			function E:Set(k)
				if typeof(k) == "EnumItem" then k = k.Name end
				key = tostring(k)
				E.Value = key
				pcall(function() btn.Text = label() end)
			end
			E.SetValue = E.Set
			function E:Get() return E.Value end
			return E
		end

		-- ---------------- Paragraph / Label / Progress
		function S:Paragraph(o)
			o = o or {}
			local title = T(o.Title or o.Name, "")
			local desc = T(o.Desc or o.Content or o.Text or o.Description, "")
			local lbl, row = track(function() return gsec:Label(" ") end)
			local E = baseElem(row or (lbl and lbl.Parent))
			if not E.Frame then E.Frame = lbl end
			pcall(function() lbl.RichText = true end)
			local function render()
				local s
				if title ~= "" and desc ~= "" then
					s = "<b>" .. esc(title) .. "</b>\n" .. esc(desc)
				elseif title ~= "" then
					s = "<b>" .. esc(title) .. "</b>"
				else
					s = esc(desc)
				end
				pcall(function() lbl.Text = s end)
			end
			render()
			function E:SetTitle(t) title = T(t, ""); render() end
			function E:SetDesc(t) desc = T(t, ""); render() end
			function E:Set(t) desc = T(t, ""); render() end
			E.SetText = E.Set
			E.SetContent = E.SetDesc
			return E
		end
		function S:Label(text)
			if type(text) == "table" and text.en == nil and text.th == nil then
				text = text.Title or text.Text or text.Name
			end
			local lbl = track(function() return gsec:Label(T(text, " ")) end)
			local E = baseElem(lbl)
			function E:Set(t) pcall(function() lbl.Text = T(t, "") end) end
			E.SetText = E.Set
			E.SetTitle = E.Set
			E.SetDesc = E.Set
			return E
		end
		function S:Progress(o)
			o = o or {}
			local name = T(o.Name or o.Title, "")
			local min, max = tonumber(o.Min) or 0, tonumber(o.Max) or 100
			local lbl = track(function() return gsec:Label(" ") end)
			local E = baseElem(lbl)
			local function render(v)
				local frac = 0
				if max > min then frac = (v - min) / (max - min) end
				if frac < 0 then frac = 0 end
				if frac > 1 then frac = 1 end
				local filled = math.floor(frac * 20 + 0.5)
				pcall(function()
					lbl.Text = name .. "  [" .. string.rep("#", filled) .. string.rep(".", 20 - filled) .. "] " .. math.floor(frac * 100) .. "%"
				end)
			end
			render(tonumber(o.Default) or min)
			function E:Set(v) render(tonumber(v) or min) end
			E.SetValue = E.Set
			return E
		end

		function S:Divider() return baseElem(nil) end
		function S:Space() return baseElem(nil) end
		function S:Section(...) return tabObj:Section(...) end
		function S:Destroy()
			pcall(function()
				if body and body.Parent then body.Parent:Destroy() end
			end)
		end
		S.Remove = S.Destroy
		function S:Lock() end
		function S:Unlock() end
		function S:Open() end
		function S:Close() end
		function S:Expand() end
		function S:Collapse() end
		function S:SetTitle() end
		function S:SetDesc() end
		return S
	end

	-- ---------------------------------------------------------------- tab
	local function makeTab(page, titleText)
		local Tab = { Title = titleText, Page = page }
		Tab.raw = Tab
		local current = nil

		function Tab:Section(a)
			local title, open
			if type(a) == "table" and a.en == nil and a.th == nil then
				title = T(a.Title or a.Name, " ")
				open = a.Opened
				if open == nil then open = a.Open end
			else
				title = T(a, " ")
			end
			if open == nil then open = true end
			current = makeSection(page, title, open, Tab)
			return current
		end
		local function cur()
			if not current then current = makeSection(page, titleText, true, Tab) end
			return current
		end
		local forwarded = {
			"Toggle", "Slider", "Dropdown", "Button", "Input", "Colorpicker", "Keybind",
			"Paragraph", "Label", "Divider", "Space", "Segmented", "Stepper", "Progress",
		}
		for _, m in ipairs(forwarded) do
			Tab[m] = function(_, ...)
				local s = cur()
				return s[m](s, ...)
			end
		end
		function Tab:Select()
			if hub then pcall(hub.Select, hub, titleText) end
		end
		function Tab:Lock() end
		function Tab:Unlock() end
		function Tab:Destroy()
			pcall(function() page.Frame:Destroy() end)
			pcall(function() page.Button:Destroy() end)
			pcall(function() page.HeaderIcon.root:Destroy() end)
		end
		Tab.Remove = Tab.Destroy
		return Tab
	end

	-- ---------------------------------------------------------------- window
	local function notifyText(title, content)
		local a = (title ~= nil) and tostring(T(title, "")) or ""
		local b = (content ~= nil) and tostring(T(content, "")) or ""
		local text
		if a ~= "" and b ~= "" then
			text = a .. ": " .. b
		elseif a ~= "" then
			text = a
		else
			text = b
		end
		if text == "" then return end
		if hub and type(hub.Notify) == "function" then
			pcall(hub.Notify, hub, "%s", text)
		end
	end

	function Port.window(hubObj, gameName)
		hub = hubObj or hub
		local Window, UI, Group = {}, {}, {}
		local tabs, tabList, destroyed = {}, {}, {}
		local headerAdded = false
		local onDestroy = {}

		local function addTab(cfg, icon2)
			local title, ic, names
			if type(cfg) == "table" and cfg.en == nil and cfg.th == nil then
				local t = cfg.Title or cfg.Name
				title = T(t, "Tab")
				ic = cfg.Icon
				names = rawNames(t)
			else
				title = T(cfg, "Tab")
				ic = icon2
				names = rawNames(cfg)
			end
			if isExcluded(names) or isExcluded({ title }) then
				return newNull()
			end
			if tabs[title] then return tabs[title] end
			if not hub then return newNull() end
			if not headerAdded and gameName then
				headerAdded = true
				pcall(hub.AddGroup, hub, gameName)
			end
			local ok, page = pcall(hub.AddTab, hub, title, normIcon(ic))
			if not ok or not page then
				warn("[PremiumHub] AddTab failed: " .. tostring(title) .. " -> " .. tostring(page))
				return newNull()
			end
			local tab = makeTab(page, title)
			tabs[title] = tab
			tabList[#tabList + 1] = tab
			return tab
		end

		function Group:Tab(cfg, icon) return addTab(cfg, icon) end
		function Group:Section() return Group end

		local function destroyPages()
			for _, tab in ipairs(tabList) do
				pcall(function() tab:Destroy() end)
			end
			tabList, tabs = {}, {}
		end

		Window.RVXGameSection = Group
		Window.Tab = Group.Tab
		function Window:Section() return Group end
		Window.IsPC = not UIS.TouchEnabled
		Window.Destroyed = false
		function Window:Open() if hub then pcall(hub.Open, hub) end end
		function Window:Close() if hub then pcall(hub.Close, hub) end end
		function Window:Destroy()
			if Window.Destroyed then return end
			Window.Destroyed = true
			destroyPages()
			for _, fn in ipairs(onDestroy) do pcall(fn) end
		end
		function Window:OnDestroy(fn) onDestroy[#onDestroy + 1] = fn end
		function Window:Dialog(o)
			o = o or {}
			notifyText(o.Title, o.Content or o.Desc)
		end
		function Window:AddDialog(_, o)
			o = o or {}
			notifyText(o.Title, o.Content or o.Desc)
		end
		function Window:Notify(o)
			o = o or {}
			notifyText(o.Title, o.Content or o.Text)
		end
		for _, m in ipairs({
			"SetTitle", "SetName", "SetAuthor", "SetIcon", "SetTheme", "SetSize", "SetToggleKey",
			"SetUIScale", "SetBackgroundImage", "SetBackgroundImageTransparency", "Center",
			"EditOpenButton", "ToggleFullscreen", "Divider",
		}) do
			Window[m] = function() end
		end

		-- ตัวแทน WindUI (พารามิเตอร์ตัวที่ 2 ของ Init)
		function UI:Notify(o)
			o = o or {}
			notifyText(o.Title, o.Content or o.Text or o.Desc)
		end
		function UI:Popup(o)
			o = o or {}
			notifyText(o.Title, o.Content)
		end
		function UI:Gradient(x) return x end
		function UI:AddTheme() end
		function UI:SetTheme() end
		function UI:GetThemes() return {} end
		function UI:SetNotificationLower() end
		function UI:T(v)
			if type(v) == "table" then
				if lang() == "th" then return tostring(v.th or v.en or "") end
				return tostring(v.en or v.th or "")
			end
			return tostring(v)
		end
		function UI:Destroy() destroyPages() end
		Window.UI = UI

		return Window, UI
	end

	-- ตัวแทน RVX UI v5 (สำหรับไฟล์ที่สร้างหน้าต่างเอง: BladeBall, 8BallDuels)
	function Port.rvxui(hubObj, gameName)
		local Window, UI = Port.window(hubObj, gameName)
		local R = {}
		function R:Tab(name, icon) return Window.RVXGameSection:Tab(name, icon) end
		function R:Group() end
		function R:Notify(o)
			o = o or {}
			notifyText(o.Title, o.Text or o.Content)
		end
		function R:Settings() return nil end -- Settings มีใน gui.lua แล้ว
		function R:T(v) return UI:T(v) end
		function R:Destroy() Window:Destroy() end
		R.Gui = nil
		return R
	end

	-- ห่อโมดูลแบบ Init(Window, WindUI): เริ่มเองอัตโนมัติเมื่อรันไฟล์ (ต้องมี PremiumHub จาก gui.lua)
	function Port.run(mod, gameName)
		if type(mod) ~= "table" or type(mod.Init) ~= "function" then return mod end
		local origInit = mod.Init
		local started, result = false, nil
		local function start()
			if started then return result end
			started = true
			local h = Port.waitHub()
			if not h then
				warn("[PremiumHub] ไม่พบ PremiumHub: ต้องรัน gui.lua ก่อนไฟล์ " .. tostring(gameName))
				return nil
			end
			local Window, UI = Port.window(h, gameName)
			local ok, res = xpcall(origInit, function(e) return debug.traceback(tostring(e), 2) end, Window, UI)
			if not ok then
				warn("[PremiumHub] " .. tostring(gameName) .. " Init error: " .. tostring(res))
				return nil
			end
			result = res
			return res
		end
		mod.Init = function() return start() end
		task.spawn(start)
		return mod
	end

	Port.T = T
	return Port
end)()

--[[
  RVX POOL AIM  -  เส้นนำทางลงหลุม + เล็งอัตโนมัติ (อัปเดตเรียลไทม์)
  - โหมด "เส้นนำทาง": วาดเส้น  ลูกขาว -> จุดชน (ลูกผี) -> ลูกเป้า -> หลุม  แล้วคุณยิงเอง
  - โหมด "เล็งอัตโนมัติ": วาดเส้นเหมือนกัน และหมุนไม้คิวให้เล็งตรงเส้นให้เอง (ยังไม่ยิงให้)
  ข้อมูลที่ใช้: Workspace.PoolScene3D (Balls / TableModel / CueStick) ซึ่งเป็นฉาก 3D ของเกม
]]

if getgenv and getgenv().RVX_POOL then
    pcall(getgenv().RVX_POOL.stop)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")

--------------------------------------------------------------------
-- ตั้งค่า (เปลี่ยนจากปุ่มใน UI)
--------------------------------------------------------------------
local S = {
    mode = "lines", -- off | lines | auto
    group = "mine", -- mine (ตรวจจับอัตโนมัติ) | any | solid | stripe
    shoot = false, -- ยิงอัตโนมัติ (ต้องอยู่โหมดเล็งอัตโนมัติ)
    power = 0.6, -- แรงยิง 0.1 - 1.0
    depth = 0, -- เลื่อนจุดเล็งหลุมลึก/ตื้น (สตั๊ด)
    view = "all", -- all = โยงเส้นทุกลูก | best = เฉพาะช็อตที่ดีที่สุด
    blocked = "show", -- show | hide  (ช็อตที่ถูกลูกอื่นบัง)
}

local COL = {
    cue = Color3.fromRGB(255, 255, 255),
    ok = Color3.fromRGB(70, 235, 120),
    bad = Color3.fromRGB(255, 80, 90),
    pocket = Color3.fromRGB(255, 210, 60),
}

local connections, guiRoot, folder = {}, nil, nil
local alive = true

--------------------------------------------------------------------
-- อ่านฉากโต๊ะ / ลูก
--------------------------------------------------------------------
local function getScene()
    return workspace:FindFirstChild("PoolScene3D")
end

-- ขนาดโต๊ะจริง: mesh = พื้นเล่น + ขอบ  =>  กว้างเล่น = (ด้านยาว - ด้านสั้น), ยาวเล่น = 2 x กว้างเล่น
local function readTable(scene)
    local geom = { cx = 0, cz = 0, hx = 44, hz = 22, ok = false }
    local model = scene and scene:FindFirstChild("TableModel")
    if not model then
        return geom
    end
    local best
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") and (not best or d.Size.X * d.Size.Z > best.Size.X * best.Size.Z) then
            best = d
        end
    end
    if not best then
        return geom
    end
    local cf, sz = best.CFrame, best.Size
    local ex = math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z
    local ez = math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z
    local long, short = math.max(ex, ez), math.min(ex, ez)
    local w = long - short
    if w > 10 and w < 300 then
        geom.cx, geom.cz = best.Position.X, best.Position.Z
        if ex >= ez then
            geom.hx, geom.hz = w, w / 2
        else
            geom.hx, geom.hz = w / 2, w
        end
        geom.ok = true
    end
    return geom
end

local function buildPockets(g)
    local ci = 1.2 - S.depth
    local si = 0.3 - S.depth
    local list = {}
    for _, sx in ipairs({ -1, 1 }) do
        for _, sz in ipairs({ -1, 1 }) do
            list[#list + 1] = {
                pos = Vector2.new(g.cx + sx * (g.hx - ci), g.cz + sz * (g.hz - ci)),
                out = Vector2.new(sx, sz).Unit,
                side = false,
            }
        end
    end
    -- หลุมกลางโต๊ะ ตามแกนยาว
    local longX = g.hx >= g.hz
    for _, s in ipairs({ -1, 1 }) do
        if longX then
            list[#list + 1] = { pos = Vector2.new(g.cx, g.cz + s * (g.hz - si)), out = Vector2.new(0, s), side = true }
        else
            list[#list + 1] = { pos = Vector2.new(g.cx + s * (g.hx - si), g.cz), out = Vector2.new(s, 0), side = true }
        end
    end
    return list
end

local function readBalls(scene)
    local folderB = scene and scene:FindFirstChild("Balls")
    local balls, cue = {}, nil
    local y, r = 0, 1.125
    if not folderB then
        return balls, cue, y, r
    end
    for _, b in ipairs(folderB:GetChildren()) do
        if b:IsA("BasePart") and b.Transparency < 0.95 then
            local n = b:GetAttribute("BallNumber") or tonumber(string.match(b.Name, "%d+"))
            if n then
                local e = { n = n, p = Vector2.new(b.Position.X, b.Position.Z), part = b }
                balls[#balls + 1] = e
                if n == 0 then
                    cue = e
                    y = b.Position.Y
                    r = b.Size.X / 2
                end
            end
        end
    end
    return balls, cue, y, r
end

--------------------------------------------------------------------
-- คำนวณช็อต  (ลูกขาว -> ลูกผี -> ลูกเป้า -> หลุม)
--------------------------------------------------------------------
local function segDist(a, b, p)
    local ab = b - a
    local l2 = ab:Dot(ab)
    if l2 < 1e-9 then
        return (p - a).Magnitude
    end
    local t = math.clamp((p - a):Dot(ab) / l2, 0, 1)
    return (p - (a + ab * t)).Magnitude
end

-- ตรวจว่าเราเป็นลูกเต็มหรือลูกลาย จากสถานะแมตช์ของเกม (ถ้าอ่านไม่ได้จะถอยไปใช้ "ทั้งหมด")
local Grp = { val = nil, note = "ยังไม่ตรวจ", last = -1e9 }

local function normGroup(v)
    if type(v) == "string" then
        v = v:lower()
        if v:find("solid") then
            return "solid"
        elseif v:find("stripe") then
            return "stripe"
        end
    elseif type(v) == "table" then
        for _, k in ipairs({ "Group", "Type", "Kind", "Name", "Id" }) do
            local r = normGroup(rawget(v, k))
            if r then
                return r
            end
        end
    end
    return nil
end

local function isMe(v)
    if v == nil then
        return false
    end
    if v == LP.UserId or v == LP.Name or v == LP.DisplayName or v == LP then
        return true
    end
    if type(v) == "table" then
        for _, k in ipairs({ "UserId", "Name", "DisplayName", "Player" }) do
            local x = rawget(v, k)
            if x == LP.UserId or x == LP.Name or x == LP.DisplayName or x == LP then
                return true
            end
        end
    end
    return false
end

local lastGroupDump = ""

local function detectGroup()
    Grp.last = os.clock()
    if not getgc then
        Grp.note = "executor ไม่รองรับ getgc"
        return
    end
    local groupsT, seat, ident
    for _, t in ipairs(getgc(true)) do
        if type(t) == "table" then
            pcall(function()
                local g = rawget(t, "Groups")
                if not groupsT and type(g) == "table" and rawget(t, "Turn") ~= nil then
                    groupsT = t
                end
                local sv = rawget(t, "Seat")
                if not seat and type(sv) == "number" and rawget(t, "Simulation") ~= nil then
                    seat = sv
                end
                local id = rawget(t, "Identities")
                if not ident and type(id) == "table" then
                    ident = id
                end
            end)
        end
    end
    -- หาว่าเราคือที่นั่งไหน (ลองจาก Seat ก่อน แล้วค่อยดูจากชื่อ/ไอดีใน Identities)
    if ident then
        for k, v in pairs(ident) do
            if isMe(v) then
                seat = k
            end
        end
    end
    if not groupsT then
        Grp.val, Grp.note = nil, "ยังไม่พบข้อมูลกลุ่มของแมตช์"
        return
    end
    local parts, mine = {}, nil
    for k, v in pairs(groupsT.Groups) do
        parts[#parts + 1] = tostring(k) .. "=" .. tostring(normGroup(v) or v)
        if (seat ~= nil and k == seat) or isMe(k) then
            mine = normGroup(v)
        end
    end
    table.sort(parts)
    local dump = "ที่นั่งเรา=" .. tostring(seat) .. " | Groups: " .. table.concat(parts, ", ")
    if dump ~= lastGroupDump then
        lastGroupDump = dump
        print("[RVX POOL] " .. dump)
    end
    if mine then
        Grp.val, Grp.note = mine, (mine == "solid") and "คุณเป็นลูกเต็ม (1-7)" or "คุณเป็นลูกลาย (9-15)"
    else
        Grp.val, Grp.note = nil, "อ่านกลุ่มของคุณไม่ได้ (" .. #parts .. " กลุ่มในแมตช์)"
    end
end

local function effGroup()
    if S.group == "mine" then
        return Grp.val or "any"
    end
    return S.group
end

local function allowed(n, grp, remaining)
    if n == 0 then
        return false
    end
    if grp == "solid" then
        return (n >= 1 and n <= 7) or (n == 8 and remaining == 0)
    elseif grp == "stripe" then
        return (n >= 9 and n <= 15) or (n == 8 and remaining == 0)
    end
    return true
end

local function planShots(cue, balls, pockets, g, r)
    -- ตัดลูกที่จมอยู่ในหลุมแล้วออก
    local live = {}
    for _, b in ipairs(balls) do
        local inPocket = false
        for _, pk in ipairs(pockets) do
            if (b.p - pk.pos).Magnitude < 2.0 then
                inPocket = true
                break
            end
        end
        if not inPocket then
            live[#live + 1] = b
        end
    end
    -- นับลูกของเราที่เหลือ (หมดแล้วค่อยเล็งลูก 8) / โหมด "ทั้งหมด" ไม่เล็งลูก 8 จนกว่าจะเหลือลูก 8 ลูกเดียว
    local grp = effGroup()
    local remaining, nonEight = 0, 0
    for _, b in ipairs(live) do
        if b.n ~= 0 and b.n ~= 8 then
            nonEight = nonEight + 1
            if (grp == "solid" and b.n <= 7) or (grp == "stripe" and b.n >= 9) then
                remaining = remaining + 1
            end
        end
    end

    local results = {}
    for _, t in ipairs(live) do
        local okTarget = allowed(t.n, grp, remaining)
        if grp == "any" and t.n == 8 and nonEight > 0 then
            okTarget = false
        end
        if okTarget then
            local bestT -- หลุมที่ดีที่สุดของลูกนี้
            for pi, pk in ipairs(pockets) do
                local tp = pk.pos - t.p
                local dtp = tp.Magnitude
                if dtp > 0.01 then
                    local dir = tp / dtp
                    local G = t.p - dir * (2 * r)
                    local inside = math.abs(G.X - g.cx) <= g.hx - r + 0.3 and math.abs(G.Y - g.cz) <= g.hz - r + 0.3
                    if inside and dir:Dot(pk.out) > 0.3 then
                        local cg = G - cue.p
                        local dcg = cg.Magnitude
                        if dcg > 0.05 then
                            local cosCut = (cg / dcg):Dot(dir)
                            if cosCut > 0.17 then
                                local blocked = false
                                for _, o in ipairs(live) do
                                    if o ~= cue and o ~= t then
                                        if segDist(cue.p, G, o.p) < 2 * r - 0.05 or segDist(t.p, pk.pos, o.p) < 2 * r - 0.05 then
                                            blocked = true
                                            break
                                        end
                                    end
                                end
                                local cut = math.deg(math.acos(math.clamp(cosCut, -1, 1)))
                                local score = cut + 0.25 * (dcg + dtp) + (pk.side and 4 or 0) + (blocked and 1000 or 0)
                                if not bestT or score < bestT.score then
                                    bestT = { t = t, pk = pk, pi = pi, G = G, blocked = blocked, cut = cut, score = score }
                                end
                            end
                        end
                    end
                end
            end
            if bestT then
                results[#results + 1] = bestT
            end
        end
    end
    table.sort(results, function(x, y)
        return x.score < y.score
    end)
    return results
end

--------------------------------------------------------------------
-- วาดเส้น (ชิ้นส่วนฝั่งผู้เล่นเท่านั้น คนอื่นไม่เห็น)
--------------------------------------------------------------------
folder = Instance.new("Folder")
folder.Name = "RVX_PoolGuide"
folder.Parent = workspace

local function newPart(shape)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = false
    p.Material = Enum.Material.Neon
    p.Transparency = 1
    if shape then
        p.Shape = shape
    end
    p.Size = Vector3.new(0.2, 0.08, 0.2)
    p.Parent = folder
    return p
end

-- ชุดชิ้นส่วนต่อ 1 ช็อต (เพิ่มให้เองตามจำนวนลูกบนโต๊ะ)
local pool = {}
local function slot(i)
    if not pool[i] then
        pool[i] = {
            cueLine = newPart(),
            tgtLine = newPart(),
            ghost = newPart(Enum.PartType.Ball),
            pocket = newPart(Enum.PartType.Ball),
        }
    end
    return pool[i]
end

local function hideFrom(i)
    for k = i, #pool do
        for _, p in pairs(pool[k]) do
            p.Transparency = 1
        end
    end
end

local function hideAll()
    hideFrom(1)
end

local function drawLine(part, a, b, y, color, thick, transp)
    local d = b - a
    local len = d.Magnitude
    if len < 0.02 then
        part.Transparency = 1
        return
    end
    local dir = d / len
    local mid = (a + b) / 2
    part.Size = Vector3.new(len, 0.08, thick)
    part.CFrame = CFrame.fromMatrix(Vector3.new(mid.X, y, mid.Y), Vector3.new(dir.X, 0, dir.Y), Vector3.yAxis)
    part.Color = color
    part.Transparency = transp or 0.1
end

local function drawBall(part, pos, y, size, color, transp)
    part.Size = Vector3.new(size, size, size)
    part.CFrame = CFrame.new(pos.X, y, pos.Y)
    part.Color = color
    part.Transparency = transp
end

--------------------------------------------------------------------
-- เล็งอัตโนมัติ: หมุน DragAngle ของตัวควบคุมการเล็งของเกม โดยอ่านทิศไม้คิว (CueStick) กลับมาเทียบ
--------------------------------------------------------------------
local Aim = { ctrl = nil, k = nil, cal = nil, fails = 0, lastScan = -1e9, note = "", locked = false, lockedAt = 0 }

local function scanController()
    if not getgc then
        Aim.note = "executor ไม่รองรับ getgc"
        return
    end
    local found
    for _, t in ipairs(getgc(true)) do
        if type(t) == "table" then
            pcall(function()
                if
                    rawget(t, "State") ~= nil
                    and rawget(t, "Simulation") ~= nil
                    and (rawget(t, "ReadyAt") ~= nil or rawget(t, "Dragging") ~= nil)
                    and rawget(t, "DragAngle") ~= nil
                then
                    found = t
                end
            end)
            if found then
                break
            end
        end
    end
    Aim.ctrl = found
    Aim.note = found and "พบตัวควบคุมการเล็งของเกม" or "ยังไม่พบตัวควบคุมการเล็ง (ต้องอยู่ในแมตช์/ถึงตาเล่น)"
    if found then
        local keys = {}
        for k in pairs(found) do
            keys[#keys + 1] = tostring(k)
        end
        table.sort(keys)
        print("[RVX POOL] ตัวควบคุมการเล็งมีฟิลด์: " .. table.concat(keys, ", "))
    end
end

local function wrapAngle(a)
    while a > math.pi do
        a = a - 2 * math.pi
    end
    while a < -math.pi do
        a = a + 2 * math.pi
    end
    return a
end

-- ทิศที่ไม้คิวชี้อยู่ตอนนี้ (มุมบนระนาบ x,z)
local function readAimAngle(scene, cue)
    local stick = scene and scene:FindFirstChild("CueStick")
    local part = stick and (stick.PrimaryPart or stick:FindFirstChildWhichIsA("BasePart", true))
    if not part or not cue then
        return nil
    end
    local axis = Vector2.new(part.CFrame.RightVector.X, part.CFrame.RightVector.Z)
    if axis.Magnitude < 0.01 then
        return nil
    end
    axis = axis.Unit
    local toBall = cue.p - Vector2.new(part.Position.X, part.Position.Z)
    if toBall:Dot(axis) < 0 then
        axis = -axis
    end
    return math.atan2(axis.Y, axis.X)
end

local function autoAim(scene, cue, shot)
    if not Aim.locked then
        Aim.lockedAt = 0 -- เริ่มนับเวลาล็อกใหม่ทุกครั้งที่หลุดล็อก
    end
    Aim.locked = false
    if Aim.fails >= 3 then
        return
    end
    local ctrl = Aim.ctrl
    if not ctrl then
        if os.clock() - Aim.lastScan > 5 then
            Aim.lastScan = os.clock()
            scanController()
        end
        return
    end
    if type(rawget(ctrl, "DragAngle")) ~= "number" then
        Aim.note = "DragAngle ไม่ใช่ตัวเลข: เกมเวอร์ชันนี้ใช้ไม่ได้"
        Aim.fails = 3
        return
    end
    local st = rawget(ctrl, "State")
    if type(st) == "string" and st ~= "Aiming" then
        Aim.note = "สถานะเกม: " .. st .. " (รอถึงตาเล็ง)"
        return
    end
    if rawget(ctrl, "Dragging") == true then
        Aim.note = "คุณกำลังลากเล็งเอง"
        return
    end
    local cur = readAimAngle(scene, cue)
    if not cur then
        Aim.note = "อ่านทิศไม้คิวไม่ได้"
        return
    end
    local d = shot.G - cue.p
    local want = math.atan2(d.Y, d.X)

    if not Aim.k then
        -- ปรับเทียบ: ขยับ DragAngle นิดเดียว แล้ววัดว่าไม้คิวหมุนไปทางไหนเท่าไร
        if not Aim.cal then
            Aim.cal = { a0 = ctrl.DragAngle, th0 = cur, frames = 0, step = 0.15 }
            ctrl.DragAngle = Aim.cal.a0 + Aim.cal.step
            Aim.note = "กำลังปรับเทียบการเล็ง..."
            return
        end
        Aim.cal.frames = Aim.cal.frames + 1
        if Aim.cal.frames < 4 then
            return
        end
        local k = wrapAngle(cur - Aim.cal.th0) / Aim.cal.step
        Aim.cal = nil
        if math.abs(k) < 0.05 then
            Aim.fails = Aim.fails + 1
            Aim.note = "ไม้คิวไม่หมุนตาม DragAngle (ลองใหม่ " .. Aim.fails .. "/3)"
        else
            Aim.k = k
            Aim.note = string.format("ปรับเทียบแล้ว (อัตราส่วน %.2f)", k)
        end
        return
    end

    local err = wrapAngle(want - cur)
    if math.abs(err) > 0.0012 then
        Aim.lockedAt = 0
        ctrl.DragAngle = ctrl.DragAngle + (err / Aim.k) * 0.85
        Aim.note = string.format("กำลังหมุนเล็ง... (คลาดเคลื่อน %.1f°)", math.deg(err))
    else
        Aim.note = "ล็อกเป้าแล้ว: เล็งตรงเส้น"
        if Aim.lockedAt == 0 then
            Aim.lockedAt = os.clock()
        end
        Aim.locked = true
    end
end

--------------------------------------------------------------------
-- ยิงอัตโนมัติ (ลองหลายวิธีตามลำดับ แล้วเช็กว่าลูกขาวขยับจริงไหม)
--   วิธี 1: ตั้งแรง + เรียกฟังก์ชันปล่อยคิวของเกม (onDeactivated)
--   วิธี 2: จำลองการกด/ปล่อยที่แถบแรง (PowerTrack) ด้วย VirtualInputManager
--------------------------------------------------------------------
local Shoot = { note = "", method = 1, fails = 0, busy = false, cooldown = 0 }

local function findGameFn(fname, srcPart)
    local getinfo = (debug and debug.getinfo) or getinfo
    if not getgc or not getinfo then
        return nil
    end
    for _, f in ipairs(getgc()) do
        if type(f) == "function" then
            local ok, info = pcall(getinfo, f)
            if ok and info and info.name == fname and tostring(info.short_src or info.source):find(srcPart, 1, true) then
                return f
            end
        end
    end
    return nil
end

local function findPowerTrack()
    for _, d in ipairs(PlayerGui:GetDescendants()) do
        if d.Name == "PowerTrack" and d:IsA("GuiObject") and d.AbsoluteSize.Magnitude > 0 then
            return d
        end
    end
    return nil
end

local function tryMethod1(ctrl)
    for _, key in ipairs({ "Power", "ShotPower", "ChargePower", "Charge" }) do
        if type(rawget(ctrl, key)) == "number" then
            ctrl[key] = S.power
        end
    end
    pcall(function()
        ctrl.State = "Charging"
    end)
    local fn = Shoot.releaseFn or findGameFn("onDeactivated", "PoolInputController")
    Shoot.releaseFn = fn
    if not fn then
        return false, "ไม่พบฟังก์ชันปล่อยคิวของเกม"
    end
    local ok, err = pcall(fn)
    return ok, ok and "เรียกฟังก์ชันปล่อยคิวแล้ว" or tostring(err)
end

local function tryMethod2()
    local okSvc, vim = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if not okSvc or not vim then
        return false, "ไม่มี VirtualInputManager"
    end
    local track = findPowerTrack()
    if not track then
        return false, "ไม่พบแถบแรง (PowerTrack)"
    end
    local pos, size = track.AbsolutePosition, track.AbsoluteSize
    local inset = game:GetService("GuiService"):GetGuiInset()
    local vertical = size.Y >= size.X
    local function pt(frac)
        if vertical then
            return pos.X + size.X / 2, pos.Y + inset.Y + size.Y * (1 - frac)
        end
        return pos.X + size.X * frac, pos.Y + inset.Y + size.Y / 2
    end
    local x0, y0 = pt(0.02)
    local x1, y1 = pt(S.power)
    local ok, err = pcall(function()
        vim:SendMouseButtonEvent(x0, y0, 0, true, game, 0)
        task.wait(0.05)
        vim:SendMouseMoveEvent(x1, y1, game)
        task.wait(0.15)
        vim:SendMouseButtonEvent(x1, y1, 0, false, game, 0)
    end)
    return ok, ok and "จำลองการลากแถบแรงแล้ว" or tostring(err)
end

local function fireShot(cue)
    if Shoot.busy or os.clock() < Shoot.cooldown then
        return
    end
    Shoot.busy = true
    task.spawn(function()
        local before = cue.p
        local ok, msg
        if Shoot.method == 1 and Aim.ctrl then
            ok, msg = tryMethod1(Aim.ctrl)
        else
            ok, msg = tryMethod2()
        end
        task.wait(1.2)
        local scene = getScene()
        local nowCue = scene and scene:FindFirstChild("Balls") and scene.Balls:FindFirstChild("Ball0")
        local moved = nowCue and (Vector2.new(nowCue.Position.X, nowCue.Position.Z) - before).Magnitude > 0.5
        if moved then
            Shoot.note = "ยิงแล้ว (วิธี " .. Shoot.method .. ")"
            Shoot.fails = 0
            Shoot.cooldown = os.clock() + 2.5
        else
            Shoot.fails = Shoot.fails + 1
            Shoot.note = "วิธี " .. Shoot.method .. " ไม่ยิงออก: " .. tostring(msg)
            Shoot.method = (Shoot.method == 1) and 2 or 1
            Shoot.cooldown = os.clock() + (Shoot.fails >= 2 and 8 or 1)
            if Shoot.fails >= 2 then
                Shoot.fails = 0
            end
        end
        Shoot.busy = false
    end)
end

--------------------------------------------------------------------
-- UI  (RVX UI ตัวเดียวกับทุกเกมใน hub)
--------------------------------------------------------------------
local genv = (getgenv and getgenv()) or _G
local hub = genv.RVX
local pHub = RVXPort.waitHub()
if not pHub then
    error("[PremiumHub] ไม่พบ PremiumHub: ต้องรัน gui.lua ก่อนไฟล์ 8BallDuels")
end
local RvxUI = RVXPort.rvxui(pHub, "8 Ball Duels")

-- ปิดหน้าต่าง = หยุดสคริปต์ทั้งหมด (stopAll ถูกกำหนดด้านล่าง)
local stopAll
local rawDestroy, uiDead = RvxUI.Destroy, false
local function destroyWindow()
    if uiDead then
        return
    end
    uiDead = true
    pcall(rawDestroy, RvxUI)
end
RvxUI.Destroy = function()
    if uiDead then
        return
    end
    destroyWindow()
    if stopAll then
        pcall(stopAll)
    end
    local hubNow = genv.RVX
    if type(hubNow) == "table" and type(hubNow.Destroy) == "function" then
        pcall(hubNow.Destroy, "close")
    end
end
if type(hub) == "table" and type(hub.Track) == "function" then
    hub.Track(function()
        if stopAll then
            pcall(stopAll)
        end
    end)
end
guiRoot = { Destroy = destroyWindow }

local function opt(id, th)
    return { id = id, en = th, th = th }
end

local tab = RvxUI:Tab({ en = "Pool Aim", th = "เล็งพูล" }, "target")

local secAim = tab:Section({ en = "Aim", th = "การเล็ง" }, "left", "target")
secAim:Segmented({
    Name = "โหมด",
    Options = { opt("off", "ปิด"), opt("lines", "เส้นนำทาง"), opt("auto", "เล็งอัตโนมัติ") },
    Default = S.mode,
    Callback = function(v)
        S.mode = v
        Aim.k, Aim.cal, Aim.fails = nil, nil, 0
    end,
})
secAim:Segmented({
    Name = "โยงเส้นเฉพาะ",
    Options = { opt("mine", "ลูกของเรา"), opt("solid", "ลูกเต็ม"), opt("stripe", "ลูกลาย"), opt("any", "ทั้งหมด") },
    Default = S.group,
    Callback = function(v)
        S.group = v
    end,
})
secAim:Stepper({
    Name = "จุดเล็งหลุม (ลึก/ตื้น)",
    Min = -2, Max = 2, Step = 0.2, Default = S.depth,
    Callback = function(v)
        S.depth = math.clamp(tonumber(v) or 0, -2, 2)
    end,
})

local secView = tab:Section({ en = "Lines", th = "การโยงเส้น" }, "right", "eye")
secView:Segmented({
    Name = "การโยงเส้น",
    Options = { opt("all", "โยงทุกลูก"), opt("best", "เฉพาะดีที่สุด") },
    Default = S.view,
    Callback = function(v)
        S.view = v
    end,
})
secView:Segmented({
    Name = "ช็อตที่ถูกบัง",
    Options = { opt("show", "โชว์"), opt("hide", "ซ่อน") },
    Default = S.blocked,
    Callback = function(v)
        S.blocked = v
    end,
})

local secShot = tab:Section({ en = "Shoot", th = "การยิง" }, "left", "crosshair")
secShot:Toggle({
    Name = "ยิงอัตโนมัติ",
    Desc = "ใช้คู่กับโหมดเล็งอัตโนมัติ",
    Default = S.shoot,
    Callback = function(v)
        S.shoot = (v == true)
    end,
})
secShot:Stepper({
    Name = "แรงยิง",
    Min = 10, Max = 100, Step = 10, Suffix = "%", Default = math.floor(S.power * 100 + 0.5),
    Callback = function(v)
        S.power = math.clamp((tonumber(v) or 60) / 100, 0.1, 1)
    end,
})

local secInfo = tab:Section({ en = "Status", th = "สถานะ" }, "right", "activity")
local infoBox = secInfo:Paragraph({ Title = "ปิดอยู่", Text = "" })

-- ตัวแทน label เดิม: ลูปหลักเขียน .Text ทุกเฟรม -> อัปเดต UI เฉพาะตอนข้อความเปลี่ยน
local function textProxy(apply)
    local last
    return setmetatable({}, {
        __newindex = function(_, k, v)
            if k == "Text" and v ~= last then
                last = v
                pcall(apply, v)
            end
        end,
    })
end
local info1 = textProxy(function(t) infoBox:SetTitle(t) end)
local info2 = textProxy(function(t) infoBox:SetDesc(t) end)

local function noop() end
local refMode, refGroup, refView, refBlocked, refShoot = noop, noop, noop, noop, noop
local powLbl, depthLbl = {}, {} -- ค่าแรงยิง/จุดเล็งแสดงในตัว Stepper เองแล้ว

pcall(function()
    RvxUI:Settings()
end)

--------------------------------------------------------------------
-- ลูปหลัก (เรียลไทม์ทุกเฟรม)
--------------------------------------------------------------------
local prev, lastMove = {}, 0
local geomCache, geomAt = nil, -1e9

local function step()
    refMode()
    refGroup()
    refView()
    refBlocked()
    refShoot()
    powLbl.Text = math.floor(S.power * 100 + 0.5) .. "%"
    if S.group == "mine" and os.clock() - Grp.last > 3 then
        detectGroup()
    end
    depthLbl.Text = string.format("%.1f", S.depth)

    if S.mode == "off" then
        hideAll()
        info1.Text = "ปิดอยู่"
        info2.Text = ""
        return
    end
    local scene = getScene()
    if not scene or not scene:FindFirstChild("Balls") then
        hideAll()
        info1.Text = "รอโต๊ะพูล 3D... (เข้าแมตช์/เปิดมุมมอง 3D)"
        info2.Text = ""
        return
    end
    if not geomCache or os.clock() - geomAt > 2 then
        geomCache, geomAt = readTable(scene), os.clock()
    end
    local g = geomCache
    local balls, cue, y, r = readBalls(scene)
    if not cue then
        hideAll()
        info1.Text = "ไม่เห็นลูกขาว (ball in hand หรือรอแร็ค)"
        info2.Text = ""
        return
    end

    -- ลูกยังกลิ้งอยู่ไหม  (ซ่อนเส้นตอนลูกกำลังวิ่ง)
    local moving = false
    local now = {}
    for _, b in ipairs(balls) do
        now[b.n] = b.p
        local o = prev[b.n]
        if o and (o - b.p).Magnitude > 0.02 then
            moving = true
        end
    end
    prev = now
    if moving then
        lastMove = os.clock()
    end
    if os.clock() - lastMove < 0.35 then
        hideAll()
        info1.Text = "ลูกกำลังวิ่ง..."
        return
    end

    local pockets = buildPockets(g)
    -- "ลูกของเรา" แต่ยังอ่านกลุ่มไม่ได้ และมีลูกลงหลุมแล้ว (กลุ่มถูกกำหนดแล้ว) -> ไม่โยงเส้นมั่ว ให้เลือกเอง
    if S.group == "mine" and not Grp.val then
        local onTable = 0
        for _, b in ipairs(balls) do
            if b.n ~= 0 then
                local inPocket = false
                for _, pk in ipairs(pockets) do
                    if (b.p - pk.pos).Magnitude < 2.0 then
                        inPocket = true
                        break
                    end
                end
                if not inPocket then
                    onTable = onTable + 1
                end
            end
        end
        if onTable < 15 then
            hideAll()
            info1.Text = "อ่านกลุ่มของคุณไม่ได้ กดเลือก ลูกเต็ม หรือ ลูกลาย ด้านบน"
            info2.Text = "กลุ่ม: " .. Grp.note
            return
        end
    end
    local shots = planShots(cue, balls, pockets, g, r)
    if S.blocked == "hide" then
        local clear = {}
        for _, sh in ipairs(shots) do
            if not sh.blocked then
                clear[#clear + 1] = sh
            end
        end
        shots = clear
    end
    local shot = shots[1]
    if not shot then
        hideAll()
        info1.Text = "ไม่พบช็อตที่ลงหลุมตรงๆ (ลองเปลี่ยนเป้าหมาย)"
        info2.Text = S.mode == "auto" and Aim.note or ""
        return
    end

    local lineY = y + 0.02
    local count = (S.view == "all") and #shots or 1
    for i = 1, count do
        local sh = shots[i]
        local sl = slot(i)
        local isBest = (i == 1)
        local ok = not sh.blocked
        local tgtColor = ok and COL.ok or COL.bad
        -- ลูกขาว -> จุดชน(ลูกผี)
        drawLine(sl.cueLine, cue.p, sh.G, lineY, ok and COL.cue or COL.bad, isBest and 0.24 or 0.12, isBest and 0.05 or 0.45)
        drawBall(sl.ghost, sh.G, y, 2 * r, COL.cue, isBest and 0.55 or 0.8)
        -- ลูกเป้า -> หลุม
        drawLine(sl.tgtLine, sh.t.p, sh.pk.pos, lineY, tgtColor, isBest and 0.24 or 0.14, isBest and 0.05 or 0.35)
        drawBall(sl.pocket, sh.pk.pos, y, isBest and 1.5 or 1.0, COL.pocket, isBest and 0.2 or 0.55)
    end
    hideFrom(count + 1)

    local clearCount = 0
    for _, sh in ipairs(shots) do
        if not sh.blocked then
            clearCount = clearCount + 1
        end
    end
    info1.Text = string.format(
        "ดีที่สุด: ลูก #%d -> หลุมที่ %d (ตัดมุม %d°)%s\nโยงเส้นแล้ว %d ลูก  |  ลงได้ตรงๆ %d ลูก",
        shot.t.n, shot.pi, math.floor(shot.cut + 0.5), shot.blocked and " ถูกบัง!" or "", count, clearCount
    )

    local grpNote = (S.group == "mine") and ("กลุ่ม: " .. Grp.note .. "\n") or ""
    if S.mode == "auto" then
        autoAim(scene, cue, shot)
        local line = grpNote .. "เล็งอัตโนมัติ: " .. Aim.note
        if S.shoot then
            if shot.blocked then
                Shoot.note = "ไม่ยิง: ช็อตที่ดีที่สุดถูกบัง"
            elseif Aim.locked and Aim.lockedAt > 0 and os.clock() - Aim.lockedAt > 0.3 then
                fireShot(cue)
            elseif not Aim.locked then
                Shoot.note = "รอเล็งให้ตรงก่อน"
            end
            line = line .. "\nยิงอัตโนมัติ: " .. Shoot.note
        end
        info2.Text = line
    else
        info2.Text = grpNote .. (g.ok and "" or "ใช้ขนาดโต๊ะมาตรฐาน 88x44")
    end
end

connections[#connections + 1] = RunService.RenderStepped:Connect(function()
    if alive then
        local ok, err = pcall(step)
        if not ok then
            warn("[RVX POOL]", err)
        end
    end
end)

local stopped = false
local api = {
    stop = function()
        if stopped then
            return
        end
        stopped = true
        alive = false
        for _, c in ipairs(connections) do
            pcall(function()
                c:Disconnect()
            end)
        end
        pcall(function()
            folder:Destroy()
        end)
        pcall(function()
            guiRoot:Destroy()
        end)
    end,
}
stopAll = api.stop
if getgenv then
    getgenv().RVX_POOL = api
end
print("[RVX POOL] โหลดแล้ว")
