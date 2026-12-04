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

local __RVX_MODULE = (function()
-- 99 Nights in the Forest - RVX Hub game module
-- Converted from: Foxname 99night.txt
-- Uses the shared RVX Hub Window/WindUI; does not create a second Window.

local NineNight = {}

function NineNight.Init(Window, WindUI)
	if not Window or not WindUI then
		warn("[RVX Hub] 99 Nights: Window/WindUI was not provided")
		return
	end

task.spawn(function()
	local okBody, errBody = xpcall(function()
	do
		local StarterGui = game:GetService("StarterGui")
		local genv = getgenv and getgenv() or _G

		-- จำเซิร์ฟเวอร์ที่รันอยู่ (ไม่ใช่แค่ true/false) เพื่อให้รันใหม่ได้เมื่อย้ายจากล็อบบี้เข้าเกม
		local sessionId = (game.JobId ~= "" and game.JobId) or tostring(game.PlaceId)
		if genv.Fn_Running == sessionId or genv.fn_running == sessionId then
			warn("[Fn] Script is already running.")

			pcall(function()
				StarterGui:SetCore("SendNotification", { Title = "Foxname ss2", Text = "Script already running.", Duration = 6 })
			end)

			return
		end


		pcall(function()
			StarterGui:SetCore("SendNotification", { Title = "Foxname ss2", Text = "Loading Script...", Duration = 6 })
		end)
	end

	local lib
	lib = WindUI
	local RunService, localPlayer
	local Players = game:GetService("Players")
	RunService = game:GetService("RunService")
	localPlayer = Players.LocalPlayer
	local player = localPlayer
	local ReplicatedStorage
	ReplicatedStorage = game:GetService("ReplicatedStorage")
	game:GetService("Lighting")
	local HttpService, Workspace, tbl, str, str2, fn, theme, str3, n2, fn2
	local flag, fn3, v2, n3, v3, v4, v5, v6, v7, v8
	local v9, v10, v11, v12, configManager, json, flag2, flag3, fn4, fn5
	local fn6, fn7, fn8, fn9

	do
		local UserInputService = game:GetService("UserInputService")
		HttpService = game:GetService("HttpService")
		Workspace = game:GetService("Workspace")
		game:GetService("ProximityPromptService")
		local ContentProvider = game:GetService("ContentProvider")
		local request_ = http_request or request or syn and syn.request
		local request_2

		if request_ then
			request_2 = request_
		else
			request_2 = fluxus and fluxus.request
		end

		local v = getcustomasset or getsynasset

		local fn10 = makefolder or function()
		end

		local tbl2 = { Fetch = function(arg, arg2)
			local tbl2 = arg2 or {}
			local rootDir = tbl2.RootDir or "Assets"
			local str4 = rootDir .. "/" .. (tbl2.SubDir or "Data")
			local attempts = tbl2.Attempts or 3
			local minimumSize = tbl2.MinimumSize or 120
			local proxy = tbl2.Proxy or ""
			local forceUpdate = tbl2.ForceUpdate or false

			if not isfolder(rootDir) then
				fn10(rootDir)
			end

			if not isfolder(str4) then
				fn10(str4)
			end

			local tbl3 = {}
			local tbl4 = {}

			for k, v13 in pairs(arg) do
				local str5 = v13 .. (v13:find("?") and "&" or "?") .. "v=" .. tostring(os.time())
				local str6 = tostring(k):gsub("[^%w_%-]", "")
				local match = v13:match("%.([%w]+)$") or "png"
				local str7 = string.format("%s/%s.%s", str4, str6, match)
				local ok, result = pcall(readfile, str7)

				if forceUpdate or not ok or not result or #result < minimumSize then
					if request_2 then
						for i = 1, attempts do
							local v14 = request_2({ Url = proxy .. str5, Method = "GET" })

							if v14 and v14.StatusCode == 200 and v14.Body and #v14.Body >= minimumSize then
								writefile(str7, v14.Body)
								break
							else
								task.wait(0.25)
							end
						end
					end
				end

				if isfile(str7) then
					local ok2, result2 = pcall(v, str7)

					if ok2 and result2 then
						tbl3[k] = { id = result2, ext = match }
						tbl4[#tbl4 + 1] = result2
					end
				end
			end

			if #tbl4 > 0 then
				task.spawn(function()
					pcall(function()
						ContentProvider:PreloadAsync(tbl4)
					end)
				end)
			end

			return tbl3
		end }

		tbl = {}

		task.spawn(function()
			local ok, result = pcall(function()
				return tbl2.Fetch({
					owner_icon = "https://raw.githubusercontent.com/caomod2077/test-public/refs/heads/main/Kh%C3%B4ng%20C%C3%B3%20Ti%C3%AAu%20%C4%90%E1%BB%816_20260326105044.png",
					afkar_icon = "https://raw.githubusercontent.com/afkar-gg/bot-proxy/refs/heads/main/IMG-20250523-WA0002.jpg",
				}, { ForceUpdate = false })
			end)

			if ok and type(result) == "table" then
				tbl = result
			end
		end)

		lib:AddTheme({
			Name = "Mid Summer",
			Accent = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFD194"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FF7E5F"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF5F6D"), Transparency = 0 },
			}, { Rotation = 45 }),
			Dialog = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFF3E0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FFE0B2"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FFD194"), Transparency = 0 },
			}, { Rotation = 45 }),
			Outline = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FF8C42"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FF7E5F"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF6A88"), Transparency = 0 },
			}, { Rotation = 45 }),
			Text = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#6B4226"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#8B4513"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#A0522D"), Transparency = 0 },
			}, { Rotation = 45 }),
			Placeholder = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#D9B08C"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#C68642"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#B5651D"), Transparency = 0 },
			}, { Rotation = 45 }),
			Background = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFE5B4"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FFC87C"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FFAA5C"), Transparency = 0 },
			}, { Rotation = 45 }),
			Button = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFAA5C"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FF7E5F"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF5F6D"), Transparency = 0 },
			}, { Rotation = 45 }),
			Icon = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FF7F50"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FF6A88"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF5F6D"), Transparency = 0 },
			}, { Rotation = 45 }),
		})

		lib:AddTheme({
			Name = "Lunar Moon",
			Accent = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#232526"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#636363"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#E0E0E0"), Transparency = 0 },
			}, { Rotation = 90 }),
			Dialog = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#1C1C1C"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#3A3A3A"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#636363"), Transparency = 0 },
			}, { Rotation = 90 }),
			Outline = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#B0B0B0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#C0C0C0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#E0E0E0"), Transparency = 0 },
			}, { Rotation = 90 }),
			Text = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFFFFF"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#D9D9D9"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#BFBFBF"), Transparency = 0 },
			}, { Rotation = 90 }),
			Placeholder = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#A0A0A0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#B0B0B0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#C0C0C0"), Transparency = 0 },
			}, { Rotation = 90 }),
			Background = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#101010"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#3A3A3A"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#636363"), Transparency = 0 },
			}, { Rotation = 90 }),
			Button = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#3A3A3A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#636363"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#A2A2A2"), Transparency = 0 },
			}, { Rotation = 90 }),
			Icon = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#C0C0C0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#E0E0E0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FFFFFF"), Transparency = 0 },
			}, { Rotation = 90 }),
		})

		lib:AddTheme({
			Name = "Winter Frost",
			Accent = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#D0E8F2"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#A0D4F2"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#70C0F2"), Transparency = 0 },
			}, { Rotation = 45 }),
			Dialog = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#E0F7FF"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#B0EFFF"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#80E7FF"), Transparency = 0 },
			}, { Rotation = 45 }),
			Outline = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#70C0F2"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#50B0E0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#30A0D0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Text = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#0D3B66"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#145DA0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#1E81B0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Placeholder = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#7FB3D5"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#5FA2C5"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#3F91B5"), Transparency = 0 },
			}, { Rotation = 45 }),
			Background = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#E6F0FA"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#CDE0F5"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#B4D1F0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Button = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#50B0E0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#30A0D0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#108FC0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Icon = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#30A0D0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#108FC0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#0D81B0"), Transparency = 0 },
			}, { Rotation = 45 }),
		})

		lib:AddTheme({
			Name = "Elegant Night",
			Accent = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#3B0D5C"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#6A1B9A"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#9C27B0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Dialog = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#1A001A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#3D003D"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#6A006A"), Transparency = 0 },
			}, { Rotation = 45 }),
			Outline = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#9C27B0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#7B1FA2"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#6A1B9A"), Transparency = 0 },
			}, { Rotation = 45 }),
			Text = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFFFFF"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#E0E0E0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#C0C0C0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Placeholder = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#B0A0B5"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#9C8FA0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#7B6F8C"), Transparency = 0 },
			}, { Rotation = 45 }),
			Background = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#10001A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#1A0033"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#30004D"), Transparency = 0 },
			}, { Rotation = 45 }),
			Button = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#6A1B9A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#9C27B0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#B55BC5"), Transparency = 0 },
			}, { Rotation = 45 }),
			Icon = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#9C27B0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#B55BC5"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#D084E0"), Transparency = 0 },
			}, { Rotation = 45 }),
		})

		lib:AddTheme({
			Name = "Lunar Abyss",
			Accent = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#0D0D1A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#1A1A33"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#2E2E5C"), Transparency = 0 },
			}, { Rotation = 90 }),
			Dialog = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#101026"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#1A1A3D"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#333366"), Transparency = 0 },
			}, { Rotation = 90 }),
			Outline = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#2E2E5C"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#404080"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#5050A0"), Transparency = 0 },
			}, { Rotation = 90 }),
			Text = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#A0A0FF"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#C0C0FF"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#E0E0FF"), Transparency = 0 },
			}, { Rotation = 90 }),
			Placeholder = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#6060A0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#8080C0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#A0A0E0"), Transparency = 0 },
			}, { Rotation = 90 }),
			Background = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#0A0A1A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#1A1A33"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#2E2E5C"), Transparency = 0 },
			}, { Rotation = 90 }),
			Button = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#404080"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#5050A0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#6060C0"), Transparency = 0 },
			}, { Rotation = 90 }),
			Icon = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#6060C0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#8080E0"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#A0A0FF"), Transparency = 0 },
			}, { Rotation = 90 }),
		})

		lib:AddTheme({
			Name = "Lunar Eclipse",
			Accent = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#33001A"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#660033"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#99004D"), Transparency = 0 },
			}, { Rotation = 45 }),
			Dialog = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#1A0014"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#330028"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#66003F"), Transparency = 0 },
			}, { Rotation = 45 }),
			Outline = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#99004D"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#CC3366"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF6699"), Transparency = 0 },
			}, { Rotation = 45 }),
			Text = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#FFE6F0"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FFB3CC"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF80A0"), Transparency = 0 },
			}, { Rotation = 45 }),
			Placeholder = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#CC6699"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#FF99CC"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FFB3D9"), Transparency = 0 },
			}, { Rotation = 45 }),
			Background = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#1A0014"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#330028"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#66003F"), Transparency = 0 },
			}, { Rotation = 45 }),
			Button = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#66003F"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#99004D"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#CC3366"), Transparency = 0 },
			}, { Rotation = 45 }),
			Icon = lib:Gradient({
				["0"] = { Color = Color3.fromHex("#99004D"), Transparency = 0 },
				["50"] = { Color = Color3.fromHex("#CC3366"), Transparency = 0 },
				["100"] = { Color = Color3.fromHex("#FF6699"), Transparency = 0 },
			}, { Rotation = 45 }),
		})

		str = "__autosave"
		str2 = "rbxassetid://133610205520685"
		local udim2 = UDim2.fromOffset(680, 620)
		local udim22 = UDim2.fromOffset(580, 350)
		local function fn11(I)if makefolder and isfolder and not isfolder(I)then pcall(makefolder,I);end;end
		local function fn12(k,a)if not isfile or not readfile or not isfile(k)then return a;end;local K,S=pcall(function()return  HttpService :JSONDecode(readfile(k));end);return K and type(S)=="table"and S or a;end

		-- The original source referenced this helper without defining it.
		-- Keep config loading safe inside the RVX module.
		local function validConfigName(name)
			if type(name) ~= "string" then
				return false
			end
			name = name:match("^%s*(.-)%s*$")
			if name == "" or #name > 64 then
				return false
			end
			return not name:find("[\\/:*?\"<>|]")
		end

		local function fn13(arg, arg2)
			if type(writefile) ~= "function" then
				return false
			end

			return (pcall(function()
				writefile(arg, HttpService:JSONEncode(arg2))
			end))
		end

		fn = function(I)I=tostring(I or""):match("^%s*(.-)%s*$");if I==""then return nil;end;if I:match("^%d+$")then return"rbxassetid://"..I;end;return I;end
		fn11("WindUI")
		fn11("WindUI/99NightsInTheForest")
		fn11("Foxname_99Nights")
		local json2 = fn12("Foxname_99Nights/WindowPrefs.json", {})
		theme = json2.Theme or "Elegant Night"
		str3 = fn(json2.BackgroundImage) or "rbxassetid://133610205520685"
		n2 = math.clamp(tonumber(json2.BackgroundImageTransparency) or 0.6, 0, 1)

		if not lib:GetThemes()[theme] then
			theme = "Elegant Night"
		end

		fn2 = function(...) end
		flag = true
		local touchEnabled = UserInputService.TouchEnabled

		if player and player.OsPlatform then
			local osPlatform = player.OsPlatform

			if osPlatform == Enum.Platform.IOS or osPlatform == Enum.Platform.Android then
				touchEnabled = true
			end
		end

		local function fn14(arg, arg2, arg3)
			local n = #arg
			local str4 = ""

			for i = 1, n do
				local n4 = (i - 1) / math.max(n - 1, 1)
				local n5 = math.floor(arg2.R * 255 + (arg3.R * 255 - arg2.R * 255) * n4)
				local n6 = math.floor(arg2.G * 255 + (arg3.G * 255 - arg2.G * 255) * n4)
				local n7 = math.floor(arg2.B * 255 + (arg3.B * 255 - arg2.B * 255) * n4)
				local format = string.format
				local str5 = arg:sub(i, i)
				str4 ..= format("<font color=\"rgb(%d,%d,%d)\">%s</font>", n5, n6, n7, str5)
			end

			return str4
		end

		local color = Color3.fromRGB
		fn3 = function(title, content, icon, duration)
			if getgenv().__FN99Notifications == false then
				return
			end
			pcall(function()
				lib:Notify({
					Title = tostring(title or ""),
					Content = tostring(content or ""),
					Icon = icon,
					Duration = tonumber(duration) or 3,
				})
			end)
		end

		v2 = Window
		v2.IsPC = not touchEnabled
		n3 = 0.9

		-- RVX Hub: use the shared game section/window instead of creating a second WindUI window.
		local rvxGameSection = Window.RVXGameSection or Window:Section({
			Title = "99 Nights",
			Icon = "trees",
			Opened = true,
		})

		-- Keep the original tab variables so the existing 99 Nights systems remain intact.
		v6 = rvxGameSection:Tab({ Title = "หลัก", Icon = "terminal" })
		v7 = rvxGameSection:Tab({ Title = "นำของ", Icon = "package-open" })
		v8 = rvxGameSection:Tab({ Title = "วาร์ป", Icon = "map-pin" })
		v9 = rvxGameSection:Tab({ Title = "ผู้เล่น", Icon = "user" })
		v10 = rvxGameSection:Tab({ Title = "อื่นๆ", Icon = "sparkles" })
		v11 = rvxGameSection:Tab({ Title = "ต้นไม้", Icon = "tree-pine" })
		v12 = rvxGameSection:Tab({ Title = "ตั้งค่า 99 Nights", Icon = "settings" })
		-- จดว่ารันแล้วหลังสร้างแท็บสำเร็จเท่านั้น ถ้ารอบก่อนพังกลางทางจะรันใหม่ได้
		do
			local genvRun = getgenv and getgenv() or _G
			local sessionRun = (game.JobId ~= "" and game.JobId) or tostring(game.PlaceId)
			genvRun.Fn_Running = sessionRun
			genvRun.fn_running = sessionRun
		end
		configManager = v2.ConfigManager
		v2.PendingFlags = v2.PendingFlags or {}
		local json3 = fn12("WindUI/99NightsInTheForest/autosave-state.json", { enabled = true })
		json = fn12("WindUI/99NightsInTheForest/autoload-state.json", { enabled = false, name = "" })
		flag2 = json3.enabled ~= false
		flag3 = true
		local flag4 = false
		local autosave = (type(configManager) == "table" or type(configManager) == "userdata") and type(configManager.CreateConfig) == "function" and configManager:CreateConfig("__autosave") or nil
		fn4 = function(...) end
		fn5 = function(...) end

		fn6 = function()
			if not flag2 or flag3 then
				return
			end

			if autosave then
				if v2.PendingFlags then
					for k, pendingFlag in pairs(v2.PendingFlags) do
						autosave:Register(k, pendingFlag)
					end
				end

				pcall(function()
					autosave:Save()
				end)
			end

			if v2 and v2.GetFlags and v2.GetFlags then
				local ok, result = pcall(function()
					return v2:GetFlags()
				end)

				if ok and type(result) == "table" then
					local fn15 = nil

					fn15 = function(arg, arg2)
						if arg2 > 8 then
							return nil
						end
						local kind = typeof(arg)
						if kind == "EnumItem" then
							return arg.Name
						end

						if kind == "string" or kind == "number" or kind == "boolean" then
							return arg
						end

						if kind ~= "table" then
							return nil
						end
						local tbl3 = {}

						for k, v15 in pairs(arg) do
							local v16 = fn15(v15, arg2 + 1)

							if v16 ~= nil then
								tbl3[k] = v16
							end
						end

						return tbl3
					end

					local v15 = fn13
					local v16 = fn15(result, 0)
					v15("WindUI/99NightsInTheForest/autosave-flags.json", v16)
				end
			end
		end

		fn7 = function()
			task.spawn(function()
				task.wait(0.05)
				flag3 = true

				if v2.PendingFlags and autosave then
					for k, pendingFlag in pairs(v2.PendingFlags) do
						autosave:Register(k, pendingFlag)
					end
				end

				local path = flag2 and autosave and isfile and autosave.Path and isfile(autosave.Path)
				local flag5 = false

				if path then
					flag5 = pcall(function()
						autosave:Load()
					end)

					if flag5 then
						fn3("คอนฟิก", "กู้คืนการบันทึกอัตโนมัติแล้ว", "check", 3)
					end
				end

				if not flag5 and configManager and json.enabled and validConfigName(json.name) then
					selectedConfigName = json.name

					if pcall(function()
						local v15 = configManager:CreateConfig(json.name)

						if v2.PendingFlags then
							for k, pendingFlag in pairs(v2.PendingFlags) do
								v15:Register(k, pendingFlag)
							end
						end

						v15:Load()
					end) then
						fn3("คอนฟิก", "โหลดอัตโนมัติ: " .. json.name, "check", 3)
					end
				end

				task.delay(0.5, function()
					flag3 = false
					fn6()
				end)
			end)
		end

		fn8 = function()
			if not flag2 or flag4 then
				return
			end
			flag4 = true

			task.delay(0.75, function()
				flag4 = false
				fn6()
			end)
		end

		local function fn15(I)local k={};for a,K in pairs(I or{})do k[a]=K;end;return k;end
		local TH_REV = {
			["ออร่าต่อสู้"] = "Combat Aura",
			["ออร่าสังหาร"] = "Kill Aura",
			["ระยะออร่าสังหาร"] = "Kill Aura Range",
			["ออร่าปืน"] = "Gun Aura",
			["ระยะออร่าปืน"] = "Gun Aura Range",
			["ออร่าตัดต้นไม้"] = "Tree Aura",
			["ระยะออร่าตัดไม้"] = "Chop Aura Range",
			["ชนิดต้นไม้"] = "Tree Type",
			["ควบคุมสัตว์"] = "Creature Control",
			["สตันกวางอัตโนมัติ"] = "Auto Stun Deer",
			["สตันนกฮูกอัตโนมัติ"] = "Auto Stun Owl",
			["สตันแกะตัวผู้อัตโนมัติ"] = "Auto Stun Ram",
			["สตันแมวอัตโนมัติ"] = "Auto Stun Cat",
			["การเอาชีวิตรอด"] = "Survival",
			["อมตะ"] = "Godmode",
			["กันโดนโจมตี"] = "Anti Hit",
			["ระบบอัตโนมัติทั่วไป"] = "General Automation",
			["เลือกระบบอัตโนมัติ"] = "Select Auto",
			["เพชรไม่เพียงพอ"] = "Gem shortage",
			["รับทราบ"] = "Got it",
			["อัตโนมัติ"] = "Auto",
			["ชุบชีวิตเพื่อนร่วมทีมอัตโนมัติ (ผ้าพันแผล)"] = "Auto Revive Team(bandage)",
			["เก็บเด็กอัตโนมัติ"] = "Auto Grab Children",
			["แปรรูปทรัพยากร"] = "Resource Processing",
			["เลือกเชื้อเพลิง"] = "Choose Fuel",
			["เติมเชื้อเพลิงอัตโนมัติ"] = "Auto Fuel",
			["ปรุงอาหารอัตโนมัติ"] = "Auto Cook",
			["เลือกเครื่องย่อยของ"] = "Choose Scrapper",
			["ย่อยของอัตโนมัติ"] = "Auto Scrapper",
			["สังเวยอัตโนมัติ"] = "Auto Sacrifice",
			["ความหิว"] = "Hunger",
			["เลือกอาหารเพื่อแก้หิว"] = "Select Food to Fill Hunger",
			["ระดับความหิวที่เริ่มกิน"] = "Hunger Threshold",
			["กินอัตโนมัติ"] = "Auto Eat",
			["มินิเกม"] = "Minigames",
			["จับปลาทันที"] = "Instant Catch Fish",
			["ทำมินิเกมเชื่องสัตว์ทันที"] = "Instant Taming Minigame",
			["ผ่านมินิเกมเขาวงกตทันที"] = "Instant Complete 3 Minigame Maze",
			["เครื่องมือหีบสมบัติ"] = "Chest Tools",
			["เลือกหีบที่จะวาร์ปไป"] = "Choose Chest To Teleport",
			["รีเซ็ตรายการหีบ"] = "Reset Chest List",
			["วาร์ปไปที่หีบ"] = "Teleport To Chest",
			["เปิดหีบทั้งหมด"] = "Open All Chests",
			["เปิดหีบทั้งหมดอัตโนมัติ"] = "Auto Open All Chests",
			["ตั้งค่าการนำของ"] = "Bring Settings",
			["วางไอเท็มที่"] = "Drop Item To",
			["โหมดการนำของ"] = "Bring Mode",
			["ไอเท็มแอดมิน"] = "Admin Only Items",
			["รวมไอเท็มจากโฟลเดอร์แอดมินในฐานข้อมูล"] = "Include items from admin folder in database",
			["รีเฟรชฐานข้อมูลไอเท็ม"] = "Refresh Item Database",
			["กำลังโหลดข้อมูลไอเท็ม.."] = "Getting Item Data..",
			["โหลดข้อมูลไอเท็มแล้ว"] = "Item Data Loaded",
			["สถานที่"] = "Locations",
			["วาร์ปไปกองไฟ"] = "Tp to Campfire",
			["วาร์ปไปจุดตกปลา"] = "Tp to Fish",
			["วาร์ปไปอาคารสกิล"] = "Tp to Skills Building",
			["วาร์ปไปป้อมปราการ"] = "Tp to Stronghold",
			["วาร์ปไปโรงงานเครื่องมือ"] = "Tp to ToolWorkshop",
			["วาร์ปไปจุดสังเวย"] = "Tp to Sacrifice area",
			["วาร์ปไปวิหารน้ำแข็ง"] = "Tp to Ice Temple",
			["วาร์ปไปร้านเสื้อผ้าหิมะ"] = "Tp to Snow Clothing Shop",
			["วาร์ปไปศูนย์วิจัย"] = "Tp to Research Facility",
			["วาร์ปไปด่านวิจัย"] = "Tp to Research Outpost",
			["วาร์ปผู้เล่น"] = "Player Teleport",
			["เลือกผู้เล่น"] = "Select Player",
			["วาร์ปไปหาผู้เล่นที่เลือก"] = "Tp to Selected Player",
			["วาร์ป NPC"] = "NPC Teleport",
			["เลือก NPC"] = "Select NPC",
			["วาร์ปไปหา NPC"] = "Tp to NPC",
			["รีเฟรชรายชื่อ NPC"] = "Refresh NPC List",
			["ภาพต้นไม้"] = "Tree Visuals",
			["แถบเลือดต้นไม้"] = "Tree Health Bar",
			["ตัวสร้างต้นไม้"] = "Tree Builder",
			["รูปทรง"] = "Shape",
			["ระยะห่าง"] = "Spacing",
			["ขนาด"] = "Size",
			["ความสูง"] = "Height",
			["ความเร็ว"] = "Speed",
			["จุดเริ่มต้น"] = "Origin",
			["แสดงตัวอย่างการปลูก"] = "Showcase plant",
			["ปลูกต้นไม้ (ไม่จำกัด)"] = "Build Plant (Inf Tree)",
			["ใช้ต้นกล้าจากไอเท็มเพื่อปลูกต้นไม้ตามรูปทรงที่เลือก"] = "Consumes saplings from Items to plant trees in a shape pattern",
			["การเคลื่อนที่"] = "Movement",
			["ตั้งความเร็วเดิน"] = "Set WalkSpeed",
			["ความเร็วเดินอัตโนมัติ"] = "Auto WalkSpeed",
			["ตั้งแรงกระโดด"] = "Set JumpPower",
			["แรงกระโดดอัตโนมัติ"] = "Auto JumpPower",
			["ตั้งความเร็วบิน"] = "Set Fly Speed",
			["เปิดโหมดบิน"] = "Fly Toggle",
			["ทะลุสิ่งกีดขวาง"] = "Noclip",
			["กับดักผู้เล่น"] = "Player Trap",
			["วิธีใช้"] = "How to use",
			["ต้องมีกับดักหมีจึงจะใช้ได้ วางไว้ใกล้ ๆ แล้วเลือกผู้เล่นและเปิดใช้งาน"] = "You need a Bear Trap to kill people. Place one nearby, then select a player and toggle kill.",
			["เลือกผู้เล่น "] = "choose player",
			["สังหารผู้เล่น"] = "Kill player",
			["สนุก"] = "Fun",
			["เร็ว ๆ นี้"] = "soon",
			["กำลังจะมาเร็ว ๆ นี้"] = "coming soon",
			["โลกและประสิทธิภาพ"] = "World & Performance",
			["ซ่อนต้นไม้ใหญ่"] = "Hide Big Trees",
			["นำทั่งตีเหล็กไปที่โรงงาน"] = "Bring Anvil to Workshop",
			["โหมดคลีนสุด"] = "Ultra Clean Mode",
			["ลบพื้นผิว อนุภาค เงา ภูมิประเทศ และเครื่องประดับ เพื่อเพิ่ม FPS"] = "Removes textures, particles, shadows, terrain, and accessories to boost FPS.",
			["สว่างเต็มที่"] = "Full Bright",
			["ไม่มีหมอก"] = "No Fog",
			["กันตกโลก"] = "Anti Void",
			["กดโต้ตอบทันที"] = "Instant Proximity Prompt",
			["ขยายแผนที่"] = "Expand Map",
			["กันหลุดเมื่อ AFK"] = "Anti AFK",
			["คอนฟิก"] = "Config",
			["ใช้คอนฟิกไม่ได้"] = "Config unavailable",
			["WindUI เวอร์ชันนี้ไม่รองรับ ConfigManager"] = "This WindUI build did not provide ConfigManager.",
			["ชื่อคอนฟิก"] = "Config Name",
			["พิมพ์ชื่อคอนฟิก..."] = "Type config name...",
			["สร้างคอนฟิก"] = "Create Config",
			["เลือกคอนฟิก"] = "Select Config",
			["โหลดคอนฟิกอัตโนมัติ"] = "Auto Load Config",
			["บันทึกคอนฟิกอัตโนมัติ"] = "Auto Save Config",
			["โหลดคอนฟิก"] = "Load Config",
			["เขียนทับคอนฟิก"] = "Overwrite Config",
			["ลบคอนฟิก"] = "Delete Config",
			["รีเฟรชรายการคอนฟิก"] = "Refresh Config List",
			["หน้าต่างเมนู"] = "Interface",
			["ปุ่มเปิด/ปิดเมนู"] = "Toggle UI Key",
			["ขนาดเมนู"] = "UI Scale",
			["ค่าเริ่มต้น: 0.9"] = "Default: 0.9",
			["การแจ้งเตือน"] = "Notifications",
			["จัดหน้าต่างกลางจอ"] = "Center Window",
			["รูปลักษณ์"] = "Appearance",
			["เลือกธีม"] = "Select Theme",
			["ใช้ธีม"] = "Apply Theme",
			["ID / ลิงก์พื้นหลัง"] = "Background ID / URL",
			["ID ไฟล์ หรือลิงก์รูป https://"] = "Asset ID or https:// image URL",
			["ความโปร่งใสพื้นหลัง"] = "Background Transparency",
			["0 คือทึบ และ 1 คือโปร่งใสทั้งหมด"] = "0 is solid and 1 is fully transparent",
			["คืนค่าพื้นหลังเริ่มต้น"] = "Restore Default Background",
			["เกี่ยวกับ"] = "About",
			["กำลังโหลดข้อมูลไอเท็มเบื้องหลัง..."] = "Script is getting item data in background...",
			["ฐานข้อมูลไอเท็มพร้อมใช้งานแล้ว"] = "Bring item database is ready to use.",
		}
		local function fn16o(t)
			t = tostring(t or "Control")
			if TH_REV[t] then return TH_REV[t] end
			if t:sub(1, #"เลือก ") == "เลือก " then return "Select " .. t:sub(#"เลือก " + 1) end
			if t:sub(1, #"นำ ") == "นำ " then return "Bring " .. t:sub(#"นำ " + 1) end
			return t
		end
		local function fn16(I)local k=fn16o(I):gsub("[^%w]+","_"):gsub("^_+",""):gsub("_+$","");return k~=""and k or"Control";end
		local str4 = "Select All"
		local function fn17(I)return type(I)=="table"and(I.Value or I.Title)or I;end

		local function fn18(arg)
			local tbl3 = {}
			local v15 = ipairs
			local tbl4 = arg or {}

			for _, v16 in v15(tbl4) do
				table.insert(tbl3, v16)
			end

			return tbl3
		end

		local function fn19(arg)
			local tbl3 = { "Select All" }
			local v15 = ipairs
			arg = arg or {}

			for _, v16 in v15(arg) do
				local v17 = fn17(v16)

				if v17 and v17 ~= str4 then
					table.insert(tbl3, v16)
				end
			end

			return tbl3
		end

		local function fn20(arg)
			local v15 = pairs
			local tbl3 = arg or {}

			for k, v16 in v15(tbl3) do
				if (type(k) == "number" and fn17(v16) or v16 == true and k or nil) == str4 then
					return true
				end
			end

			return false
		end

		local function fn21(arg, arg2)
			if not fn20(arg) then
				return arg
			end
			local tbl3 = {}
			local v15 = ipairs
			arg2 = arg2 or {}

			for _, v16 in v15(arg2) do
				local flag5 = type(v16) == "table" and v16.Locked == true
				local flag6 = type(v16) == "table" and v16.Type == "Divider"
				local v17 = fn17(v16)

				if not flag5 and not flag6 and v17 ~= nil and v17 ~= str4 then
					table.insert(tbl3, v17)
				end
			end

			return tbl3
		end

		fn9 = function(arg, arg2)
			if not arg or arg.__FoxnameConfigTracked then
				return arg
			end
			arg.__FoxnameConfigTracked = true

			for _, v15 in ipairs({ "Toggle", "Dropdown", "Slider", "Input", "Colorpicker", "Keybind" }) do
				local v16 = arg[v15]

				if v16 then
					arg[v15] = function(arg3, arg4, ...)
						local flag5 = type(arg4) == "table" and fn15(arg4) or arg4

						if type(flag5) == "table" and not flag5.Flag and arg2 then
							flag5.Flag = arg2 .. "_" .. v15 .. "_" .. fn16(flag5.Title)
						end

						local v17 = nil

						if v15 == "Dropdown" and type(flag5) == "table" and flag5.Multi then
							v17 = fn18(flag5.Values)
							flag5.Values = fn19(v17)
						end

						local userCallback = type(flag5) == "table" and flag5.Callback or nil
						if type(userCallback) == "function" then
							flag5.Callback = function(...)
								return userCallback(...)
							end
						end

						local v18 = table.pack(...)
						local v19 = v16
						v18.n = 3 + v18.n - 1
						table.move(v18, 1, v18.n, 3, v18)
						v18[1] = arg3
						v18[2] = flag5
						local v20 = v19(table.unpack(v18, 1, v18.n))

						if v20 and type(flag5) == "table" and flag5.Flag then
							v2.PendingFlags = v2.PendingFlags or {}
							v2.PendingFlags[flag5.Flag] = v20

							if autosave then
								autosave:Register(flag5.Flag, v20)
							end
						end

						if v17 and v20 and v20.Refresh then
							local refresh = v20.Refresh

							v20.Refresh = function(arg5, arg6)
								v17 = fn18(arg6)
								return refresh(arg5, fn19(v17))
							end
						end

						return v20
					end
				end
			end

			for _, v15 in ipairs({ "Button", "Paragraph", "Divider", "Space" }) do
				local v16 = arg[v15]

				if v16 then
					arg[v15] = function(arg3, arg4, ...)
						local v17 = table.pack(...)
						local v18 = v16
						v17.n = 3 + v17.n - 1
						table.move(v17, 1, v17.n, 3, v17)
						v17[1] = arg3
						v17[2] = arg4
						return v18(table.unpack(v17, 1, v17.n))
					end
				end
			end

			return arg
		end

		local function fn22(arg, arg2)
			if not arg or arg.__FoxnameTabTracked then
				return
			end
			arg.__FoxnameTabTracked = true
			local section = arg.Section

			if section then
				arg.Section = function(arg3, arg4, ...)
					print("[99Nights] สร้างหมวด:", type(arg4) == "table" and tostring(arg4.Title) or tostring(arg4))
					local flag5 = type(arg4) == "table"
					local configFlagKey

					if flag5 then
						configFlagKey = arg4.ConfigFlagKey or (arg4.Title and fn16o(arg4.Title))
					else
						configFlagKey = flag5
					end

					configFlagKey = configFlagKey or "Section"
					local flag6 = type(arg4) == "table" and fn15(arg4) or arg4

					if type(flag6) == "table" then
						flag6.ConfigFlagKey = nil
					end

					local v15 = table.pack(...)
					local v16 = section
					v15.n = 3 + v15.n - 1
					table.move(v15, 1, v15.n, 3, v15)
					v15[1] = arg3
					v15[2] = flag6
					return fn9(v16(table.unpack(v15, 1, v15.n)), arg2 and arg2 .. "_" .. fn16(configFlagKey) or nil)
				end
			end

			for _, v15 in ipairs({
				"Toggle",
				"Dropdown",
				"Slider",
				"Input",
				"Colorpicker",
				"Keybind",
				"Button",
				"Paragraph",
				"Divider",
				"Space",
			}) do
				local v16 = arg[v15]

				if v16 then
					arg[v15] = function(arg3, arg4, ...)
						local v17 = table.pack(...)
						local v18 = v16
						v17.n = 3 + v17.n - 1
						table.move(v17, 1, v17.n, 3, v17)
						v17[1] = arg3
						v17[2] = arg4
						return v18(table.unpack(v17, 1, v17.n))
					end
				end
			end
		end

		fn22(v6, "Main")
		fn22(v7, "Bring")
		fn22(v8, "Teleport")
		fn22(v9, "LocalPlayer")
		fn22(v10, "Misc")
		fn22(v11, "Tree")
		fn22(v12, "Settings")
	end

	do
		local items = Workspace:WaitForChild("Items", 5) or Workspace:FindFirstChild("Items") or Workspace
		local tbl2 = {}

		for k in pairs(lib:GetThemes()) do
			table.insert(tbl2, k)
		end

		local function fn10(arg)
			if #arg == 0 then
				return
			end
			local cFrame = (localPlayer.Character or localPlayer.CharacterAdded:Wait()):WaitForChild("HumanoidRootPart").CFrame

			if _G.ItemToPos == "Campfire" then
				cFrame = CFrame.new(0, 18, 0)
			elseif _G.ItemToPos == "Scrapper" then
				local scrapper = Workspace.Map.Campground:FindFirstChild("Scrapper")
				scrapper = scrapper and scrapper:FindFirstChildWhichIsA("BasePart")

				if scrapper then
					cFrame = scrapper.CFrame + Vector3.new(0, 15, 0)
				end
			end

			local requestStartDraggingItem = ReplicatedStorage.RemoteEvents.RequestStartDraggingItem
			local stopDraggingItem = ReplicatedStorage.RemoteEvents.StopDraggingItem

			for _, child in ipairs(items:GetChildren()) do
				if child:IsA("Model") and child.PrimaryPart and not string.find(string.lower(child.Name), "chest", 1, true) and table.find(arg, child.Name) then
					local primaryPart = child.PrimaryPart

					pcall(function()
						requestStartDraggingItem:FireServer(child)
					end)

					child:PivotTo(cFrame + Vector3.new(0, 2, 0))
					primaryPart.AssemblyLinearVelocity = Vector3.new(0, -25, 0)

					pcall(function()
						stopDraggingItem:FireServer(child)
					end)
				end
			end
		end

		local function fn11(arg)
			if #arg == 0 then
				return
			end
			local cFrame = (localPlayer.Character or localPlayer.CharacterAdded:Wait()):WaitForChild("HumanoidRootPart").CFrame

			if _G.ItemToPos == "Campfire" then
				cFrame = CFrame.new(0, 18, 0)
			elseif _G.ItemToPos == "Scrapper" then
				local scrapper = Workspace.Map.Campground:FindFirstChild("Scrapper")
				scrapper = scrapper and scrapper:FindFirstChildWhichIsA("BasePart")

				if scrapper then
					cFrame = scrapper.CFrame + Vector3.new(0, 15, 0)
				end
			end

			local requestStartDraggingItem = ReplicatedStorage.RemoteEvents.RequestStartDraggingItem
			local stopDraggingItem = ReplicatedStorage.RemoteEvents.StopDraggingItem

			for _, child in ipairs(items:GetChildren()) do
				if child:IsA("Model") and child.PrimaryPart and not string.find(string.lower(child.Name), "chest", 1, true) and table.find(arg, child.Name) then
					local primaryPart = child.PrimaryPart

					pcall(function()
						requestStartDraggingItem:FireServer(child)
					end)

					child:PivotTo(cFrame + Vector3.new(0, 2, 0))
					primaryPart.AssemblyLinearVelocity = Vector3.new(0, -25, 0)

					pcall(function()
						stopDraggingItem:FireServer(child)
					end)

					task.wait(0.05)
				end
			end
		end
	end

	local localPlayer2
	localPlayer2 = game.Players.LocalPlayer

	if not localPlayer2.Character then
		localPlayer2.CharacterAdded:Wait()
	end

	game.ReplicatedStorage:WaitForChild("RemoteEvents", 5)
	localPlayer2:WaitForChild("Inventory", 5)

	do
		local characters = workspace:WaitForChild("Characters", 5)
		_G.KillAura = false
		_G.KillAuraRange = 100
		_G.GunAura = false
		_G.GunAuraRange = 150
		_G.ChopAura = false
		_G.ChopAuraRange = 100
		_G.ChopTreeType = {}
		v6:Space()

		local v = v6:Section({
			Title = "ออร่าต่อสู้",
			ConfigFlagKey = "Kill Aura",
			Icon = "swords",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Include
		overlapParams.FilterDescendantsInstances = { characters }
		overlapParams.MaxParts = 0
		getgenv()
		require(localPlayer2.PlayerScripts:WaitForChild("Client"))
		local tbl2 = { ["Lost Child"] = true, Pelt = true, Deer = true, PeltTrader = true, Ram = true, Owl = true }

		local function fn10(arg)
			for k in pairs(tbl2) do
				if string.find(arg, k, 1, true) then
					return true
				end
			end

			return false
		end

		local function fn11(arg)
			local model = arg:FindFirstAncestorOfClass("Model")

			while model and model.Parent ~= characters do
				local parent = model.Parent
				model = parent and parent:IsA("Model") and parent or parent and parent:FindFirstAncestorOfClass("Model")
			end

			return model
		end

		local function fn12(arg)
			local parent = arg

			while parent and parent ~= Workspace do
				if parent:IsA("Model") then
					local attribute = parent:GetAttribute("Resource")
					if attribute == "IceBlock" or attribute == "MeteorNode" then
						return parent, attribute
					end
				end

				parent = parent.Parent
			end

			return fn11(arg), nil
		end

		-- ส่งคำสั่งตีระยะประชิดไปที่เซิร์ฟเวอร์ (ใช้ร่วมกับออร่าตัดต้นไม้)
		_G.__FN99MeleeHit = function(target)
			local rs = game:GetService("ReplicatedStorage")
			local re = rs:FindFirstChild("RemoteEvents")
			local remote = re and (re:FindFirstChild("ToolDamageObject") or re:FindFirstChild("DamageObject"))
			if not remote then
				return false, "noremote"
			end

			local okC, ClientModule = pcall(function()
				return require(localPlayer2.PlayerScripts:WaitForChild("Client"))
			 end)

			local tool
			if okC and ClientModule then
				pcall(function()
					tool = ClientModule.InventoryHandler.GetCurrentlyEquipped()
				end)
			end
			if typeof(tool) ~= "Instance" then
				return false, "notool"
			end

			local hitId
			if okC and ClientModule then
				pcall(function()
					hitId = ClientModule.EnemyHandler.GetHitRegId()
				end)
			end
			if hitId == nil then
				hitId = tostring(math.floor(os.clock() * 1000)) .. "_" .. tostring(localPlayer2.UserId)
			end

			local part = target:IsA("BasePart") and target
				or target.PrimaryPart
				or target:FindFirstChildWhichIsA("BasePart", true)
			if not part then
				return false, "nopart"
			end

			return pcall(function()
				if remote:IsA("RemoteFunction") then
					remote:InvokeServer(target, tool, hitId, part.CFrame)
				else
					remote:FireServer(target, tool, hitId, part.CFrame)
				end
			end)
		end

		v:Toggle({
			Title = "ออร่าสังหาร",
			Default = false,
			Callback = function(state)
				_G.KillAura = state
				local genvK = getgenv()
				genvK.__FN99KillRun = (genvK.__FN99KillRun or 0) + 1
				local run = genvK.__FN99KillRun
				if not state then
					return
				end

				task.spawn(function()
					local lastWarn = 0
					while _G.KillAura and getgenv().__FN99KillRun == run do
						local char = localPlayer2.Character
						local root = char and char:FindFirstChild("HumanoidRootPart")

						if root then
							overlapParams.FilterDescendantsInstances = { characters }
							local range = tonumber(_G.KillAuraRange) or 100
							local seen, count = {}, 0

							for _, part in ipairs(workspace:GetPartBoundsInRadius(root.Position, range, overlapParams)) do
								local model = fn11(part)
								if model and not seen[model] then
									seen[model] = true

									if model:IsA("Model") and model:HasTag("NPC")
										and not fn10(model.Name)
										and not model:GetAttribute("Dead")
										and not model:GetAttribute("NotAttackable")
										and not model:GetAttribute("NotDamageable") then
										local ok, reason = _G.__FN99MeleeHit(model)

										if reason == "noremote" then
											fn3("ออร่าสังหาร", "ไม่พบคำสั่งโจมตีของเกม", "triangle-alert", 4)
											_G.KillAura = false
											break
										elseif reason == "notool" then
											if os.clock() - lastWarn > 5 then
												fn3("ออร่าสังหาร", "ถืออาวุธไว้ในมือก่อน", "triangle-alert", 3)
												lastWarn = os.clock()
											end
											break
										end

										count = count + 1
										if count >= 6 then
											break
										end
									end
								end
							end
						end

						task.wait(0.15)
					end
				end)
			end,
		})

		v:Slider({
			Title = "ระยะออร่าสังหาร",
			Step = 1,
			Value = { Min = 0, Max = 150, Default = 100 },
			Callback = function(I)_G.KillAuraRange=tonumber(I);end,
		})

		local genv = getgenv()
		genv.__FN99LiveGunAuraVersion = (genv.__FN99LiveGunAuraVersion or 0) + 1
		genv.__FN99GunReloadFixVersion = (genv.__FN99GunReloadFixVersion or 0) + 1
		local Client = require(localPlayer2.PlayerScripts:WaitForChild("Client"))
		local v13 = nil
		local n = 0
		local overlapParams2 = OverlapParams.new()
		overlapParams2.FilterType = Enum.RaycastFilterType.Include
		overlapParams2.FilterDescendantsInstances = { characters }
		overlapParams2.MaxParts = 0

		local function fn13(arg, arg2, arg3)
			if type(arg) ~= "table" or not arg3 and rawget(arg, "Equipped") ~= true then
				return false
			end
			local character = localPlayer2.Character
			local value = rawget(arg, "RealModel")
			local value2 = rawget(arg, "Model")
			return typeof(value) == "Instance" and value == arg2 and value:IsDescendantOf(localPlayer2) and value:GetAttribute("ToolName") == "Firearm" and typeof(value2) == "Instance" and typeof(character) == "Instance" and value2:IsDescendantOf(character) and value2:FindFirstChild("Barrel", true) ~= nil
		end

		local function fn14()
			local v14 = Client.InventoryHandler.GetCurrentlyEquipped()
			if typeof(v14) ~= "Instance" or v14:GetAttribute("ToolName") ~= "Firearm" then
				v13 = nil
				return nil
			end
			local v15 = Client.InventoryHandler.GetCurrentlyEquippedClass()
			local value = type(v15) == "table" and rawget(v15, "Tool") or nil
			if fn13(value, v14, true) then
				v13 = value
				return value
			end

			if fn13(v13, v14, false) then
				return v13
			end
			v13 = nil
			if os.clock() - n < 1 then
				return nil
			end
			n = os.clock()
			if type(getgc) ~= "function" then
				return nil
			end
			local ok, result = pcall(getgc, true)
			if not ok or type(result) ~= "table" then
				return nil
			end

			for _, v16 in ipairs(result) do
				if fn13(v16, v14, false) then
					local v17 = getmetatable(v16)
					if type(rawget(v16, "Reload") or type(v17) == "table" and rawget(v17, "Reload")) == "function" then
						v13 = v16
						return v16
					end
				end
			end

			return nil
		end

		local function fn15(arg)
			local n4 = tonumber(_G.GunAuraRange) or 150
			local tbl3 = {}
			overlapParams2.FilterDescendantsInstances = { characters }
			local v14 = nil
			local v15 = nil

			for _, v16 in ipairs(Workspace:GetPartBoundsInRadius(arg, n4, overlapParams2)) do
				local model = v16:FindFirstAncestorOfClass("Model")

				while model and model.Parent ~= characters do
					local parent = model.Parent
					model = parent and parent:IsA("Model") and parent or parent and parent:FindFirstAncestorOfClass("Model")
				end

				if not (not model or tbl3[model]) then
					tbl3[model] = true

					if not (not model:IsA("Model") or not model:HasTag("NPC") or model:GetAttribute("NotAttackable") or model:GetAttribute("NotDamageable") or model:GetAttribute("Destroyed") or model:GetAttribute("Dead") or model:GetAttribute("Lost") or model:GetAttribute("CanBeBagged") or model:GetAttribute("Tamed") and model.Name ~= "Chick") then
						local head = model:FindFirstChild("Head")

						if head and not head:IsA("BasePart") then
							head = head:FindFirstChildWhichIsA("BasePart", true)
						end

						local humanoidRootPart = head or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)

						if humanoidRootPart and humanoidRootPart:IsA("BasePart") then
							local magnitude = (humanoidRootPart.Position - arg).Magnitude

							if magnitude <= n4 then
								n4 = magnitude
								v14 = humanoidRootPart
								v15 = model
							end
						end
					end
				end
			end

			return v15, v14, n4
		end

		local function fn16(arg)
			if type(arg) ~= "table" or type(rawget(arg, "Ammo")) ~= "number" or type(rawget(arg, "MagazineSize")) ~= "number" or arg.Ammo >= arg.MagazineSize then
				return
			end
			local value = rawget(arg, "RealModel")
			if typeof(value) ~= "Instance" then
				return
			end
			local now = os.clock()
			if now < (tonumber(rawget(arg, "__FN99NextReloadAttempt")) or 0) then
				return
			end
			arg.__FN99NextReloadAttempt = now + 0.2
			local attribute = value:GetAttribute("ServerReloading")

			if not attribute then
				attribute = (value:GetAttribute("AmmoType") or "RifleAmmo") == "Energy"
			end

			if attribute then
				return
			end
			arg.Reloading = true

			local ok, result = pcall(function()
				return Client.Events.RequestReloadFirearm:InvokeServer(value)
			end)

			arg.Reloading = false

			if ok and type(result) == "table" and result.Success == true and type(result.Ammo) == "number" then
				arg.Ammo = result.Ammo
				arg.__FN99NextReloadAttempt = 0
				local num = tonumber(value:GetAttribute("ReloadFinishTime"))

				if num and num > time() then
					value:SetAttribute("ReloadFinishTime", time())
				end

				local v14 = getmetatable(arg)
				local value2 = rawget(arg, "UpdateAmmo") or type(v14) == "table" and rawget(v14, "UpdateAmmo")

				if type(value2) == "function" then
					pcall(value2, arg)
				end
			end
		end

		local function fn17(arg)
			local v14 = getmetatable(arg)
			local value = rawget(arg, "UpdateAmmo") or type(v14) == "table" and rawget(v14, "UpdateAmmo")

			if type(value) == "function" then
				pcall(value, arg)
			end
		end

		local function fn18(arg, arg2, arg3)
			if type(arg) ~= "table" or typeof(arg2) ~= "Instance" or typeof(arg3) ~= "Instance" or not arg2:IsDescendantOf(characters) or not arg3:IsDescendantOf(arg2) then
				return false
			end
			local value = rawget(arg, "RealModel")
			if typeof(value) ~= "Instance" or not value:IsDescendantOf(localPlayer2) then
				return false
			end
			local attribute = value:GetAttribute("AmmoType") or "RifleAmmo"

			if attribute == "Energy" then
				if not Client.EnergyResourceClient.CanUseEnergy(arg.EnergyCost) then
					return false
				end
			elseif type(rawget(arg, "Ammo")) ~= "number" or arg.Ammo <= 0 then
				fn16(arg)
				if type(rawget(arg, "Ammo")) ~= "number" or arg.Ammo <= 0 then
					return false
				end
			end

			local n4 = math.max(tonumber(rawget(arg, "FireRate")) or 1, 0.08)
			if time() < (tonumber(rawget(arg, "LastFired")) or 0) + n4 then
				return false
			end
			arg.LastFired = time()
			local v14 = Client.ProjectileClass.GetProjectileId()

			local ok, result = pcall(function()
				return Client.Events.RegisterProjectile:InvokeServer(value, v14)
			end)

			if not ok or type(result) ~= "table" or result.Success ~= true then
				return false
			end

			if attribute == "Energy" then
				Client.EnergyResourceClient.ConsumeEnergy(arg.EnergyCost)
			else
				arg.Ammo = math.max(0, arg.Ammo - 1)
				fn17(arg)
			end

			local n5 = tonumber(rawget(arg, "ProjectileDamage")) or tonumber(value:GetAttribute("ProjectileDamage")) or 0

			if arg3.Name == "Head" and not rawget(arg, "ExplosionRadius") then
				n5 *= Client.GlobalSettings.HeadshotMultiplier or 1
			end

			local flag4 = localPlayer2:GetAttribute("Class") == "Cyborg"

			if flag4 then
				flag4 = (localPlayer2:GetAttribute("ClassLevel") or 1) >= 2
			end

			if flag4 and attribute == "Energy" then
				n5 *= 1.25
			end

			if arg2:HasTag("Turret") then
				n5 *= Client.GlobalSettings.TurretRangedDamageMultiplier or 1
			end

			local num = tonumber(rawget(arg, "ExplosionRadius")) or tonumber(value:GetAttribute("ExplosionRadius"))
			local v15, ok2, result2

			if num then
				local v16 = Client.EnemyHandler.GetHitRegId()
				local v17
				v17, v15 = Client.EnemyHandler.ApplyLocalDamage(arg2, Client.CombatUtility.GetExplosiveDamage(n5, 0, num), v16)

				ok2, result2 = pcall(function()
					return Client.Events.ExplosiveProjectileDamageEnemy:InvokeServer({ { Model = arg2, Distance = 0 } }, v14, v16, arg3.Position)
				end)
			else
				local v16
				v16, v15 = Client.EnemyHandler.ApplyLocalDamage(arg2, n5)
				if not v16 then
					return false
				end

				ok2, result2 = pcall(function()
					return Client.Events.ProjectileDamageEnemy:InvokeServer(arg2, v14, v16, arg3)
				end)
			end

			ok2 = ok2 and type(result2) == "table" and result2.Success == true

			if not ok2 and type(v15) == "function" then
				pcall(v15)
			end

			if ok2 and attribute ~= "Energy" and type(rawget(arg, "Ammo")) == "number" and arg.Ammo <= 0 then
				task.spawn(fn16, arg)
			end

			return ok2
		end

		v:Toggle({
			Title = "ออร่าปืน",
			Default = false,
			Callback = function(state)
				_G.GunAura = state
				genv.__FN99GunAuraRun = (genv.__FN99GunAuraRun or 0) + 1
				local run = genv.__FN99GunAuraRun
				if not state then
					return
				end

				task.spawn(function()
					local lastWarn = 0
					while _G.GunAura and genv.__FN99GunAuraRun == run do
						local char = localPlayer2.Character
						local root = char and char:FindFirstChild("HumanoidRootPart")

						if root then
							local gun = fn14()
							if gun then
								local model, part = fn15(root.Position)
								if model and part then
									pcall(fn18, gun, model, part)
								end
							elseif os.clock() - lastWarn > 6 then
								fn3("ออร่าปืน", "ถือปืนไว้ในมือก่อน", "triangle-alert", 3)
								lastWarn = os.clock()
							end
						end

						task.wait(0.05)
					end
				end)
			end,
		})

		v:Slider({
			Title = "ระยะออร่าปืน",
			Step = 1,
			Value = { Min = 10, Max = 500, Default = 150 },
			Callback = function(I)_G.GunAuraRange=tonumber(I)or 150;end,
		})
	end

	do
		local v = v6:Section({ Title = "ออร่าตัดต้นไม้", Icon = "axe", Box = true, BoxBorder = true, Opened = true })

		v:Slider({
			Title = "ระยะออร่าตัดไม้",
			Step = 1,
			Value = { Min = 50, Max = 150, Default = 100 },
			Callback = function(I)_G.ChopAuraRange=tonumber(I);end,
		})

		local tbl2 = {}
		local function fn10(I)return I and(I:IsA("Model"))and I:GetAttribute("Resource")=="Tree"and(I:GetAttribute("AllowTool_GenericAxe")==true or I:GetAttribute("AllowTool_Chainsaw")==true or I:FindFirstChild("Trunk")and(I:FindFirstChild("HitRegisters")));end

		local function fn11()
			local tbl3 = {}

			for k in pairs(tbl2) do
				table.insert(tbl3, k)
			end

			table.sort(tbl3, function(arg, arg2)
				return string.lower(arg) < string.lower(arg2)
			end)

			return tbl3
		end

		local function fn12(arg)
			if not arg then
				return
			end

			if fn10(arg) then
				tbl2[arg.Name] = true
			end

			local now = os.clock()

			for _, descendant in ipairs(arg:GetDescendants()) do
				if fn10(descendant) then
					tbl2[descendant.Name] = true
				end

				if os.clock() - now >= 0.002 then
					task.wait()
					now = os.clock()
				end
			end
		end

		local map = workspace:FindFirstChild("Map")

		if map then
			fn12(map:FindFirstChild("Foliage"))
			fn12(map:FindFirstChild("Landmarks"))
		end

		v:Dropdown({
			Title = "ชนิดต้นไม้",
			Flag = "Main_TreeAura_Dropdown_Tree_Type_v2",
			Values = fn11(),
			Value = { "Select All" },
			Multi = true,
			Callback = function(I)_G.ChopTreeType=I;end,
		})

		local function fn13(...) end

		if getgenv().__FN99TreeCatalogConnections then
			for _, fN99TreeCatalogConnection in ipairs(getgenv().__FN99TreeCatalogConnections) do
				pcall(function()
					fN99TreeCatalogConnection:Disconnect()
				end)
			end
		end

		getgenv().__FN99TreeCatalogConnections = {}
		local function fn14(k)if not k then return;end;table.insert(getgenv().__FN99TreeCatalogConnections,k.DescendantAdded:Connect(function(k)local a=k:IsA("Model")and k or(k:FindFirstAncestorOfClass("Model"));task.defer(function() fn13 (a);end);end));end

		if map then
			fn14(map:FindFirstChild("Foliage"))
			fn14(map:FindFirstChild("Landmarks"))
		end

		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Include
		overlapParams.MaxParts = 0
		getgenv()

		local function fn15(arg, arg2)
			while arg and arg ~= arg2 do
				if fn10(arg) then
					return arg
				end
				arg = arg.Parent
			end

			return nil
		end

		local function chopWanted(name)
			local sel = _G.ChopTreeType
			if type(sel) ~= "table" then
				return true
			end
			for k, val in pairs(sel) do
				local picked = nil
				if type(val) == "string" then
					picked = val
				elseif val == true and type(k) == "string" then
					picked = k
				end
				if picked and (picked == "Select All" or picked == name) then
					return true
				end
			end
			return false
		end

		v:Toggle({
			Title = "ออร่าตัดต้นไม้",
			Default = false,
			Callback = function(state)
				_G.ChopAura = state
				local genvC = getgenv()
				genvC.__FN99ChopRun = (genvC.__FN99ChopRun or 0) + 1
				local run = genvC.__FN99ChopRun
				if not state then
					return
				end

				task.spawn(function()
					local lastWarn = 0
					while _G.ChopAura and getgenv().__FN99ChopRun == run do
						local char = game:GetService("Players").LocalPlayer.Character
						local root = char and char:FindFirstChild("HumanoidRootPart")
						local mapNow = workspace:FindFirstChild("Map")

						if root and mapNow then
							local roots = {}
							for _, folderName in ipairs({ "Foliage", "Landmarks" }) do
								local folder = mapNow:FindFirstChild(folderName)
								if folder then
									table.insert(roots, folder)
								end
							end
							overlapParams.FilterDescendantsInstances = roots

							local range = tonumber(_G.ChopAuraRange) or 100
							local seen, count = {}, 0

							for _, part in ipairs(workspace:GetPartBoundsInRadius(root.Position, range, overlapParams)) do
								local tree = fn15(part, mapNow)
								if tree and not seen[tree] and chopWanted(tree.Name) then
									seen[tree] = true
									local ok, reason = _G.__FN99MeleeHit(tree)

									if reason == "noremote" then
										fn3("ออร่าตัดต้นไม้", "ไม่พบคำสั่งตัดไม้ของเกม", "triangle-alert", 4)
										_G.ChopAura = false
										break
									elseif reason == "notool" then
										if os.clock() - lastWarn > 5 then
											fn3("ออร่าตัดต้นไม้", "ถือขวานไว้ในมือก่อน", "triangle-alert", 3)
											lastWarn = os.clock()
										end
										break
									end

									count = count + 1
									if count >= 8 then
										break
									end
								end
							end
						end

						task.wait(0.2)
					end
				end)
			end,
		})
	end

	v6:Space()

	local v13 = v6:Section({
		Title = "ควบคุมสัตว์",
		ConfigFlagKey = "Stun",
		Icon = "zap",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	v13:Toggle({
		Title = "สตันกวางอัตโนมัติ",
		Default = false,
		Callback = function(I)_G.AutoStunDeer=I;if not I then return;end;task.spawn(function()local I,k=game:GetService("ReplicatedStorage").RemoteEvents:WaitForChild("MonsterHitByTorch"),workspace:WaitForChild("Characters");while _G.AutoStunDeer do task.wait(0.1);local a=k:FindFirstChild("Deer");if a then local k={[1]=a};pcall(function()I:InvokeServer(unpack(k));end);end;end;end);end,
	})

	v13:Toggle({
		Title = "สตันนกฮูกอัตโนมัติ",
		Default = false,
		Callback = function(I)_G.AutoStunOwl=I;if not I then return;end;task.spawn(function()local I,k=game:GetService("ReplicatedStorage").RemoteEvents:WaitForChild("MonsterHitByTorch"),workspace:WaitForChild("Characters");while _G.AutoStunOwl do task.wait(0.1);local a=k:FindFirstChild("Owl");if a then local k={[1]=a};pcall(function()I:InvokeServer(unpack(k));end);end;end;end);end,
	})

	v13:Toggle({
		Title = "สตันแกะตัวผู้อัตโนมัติ",
		Default = false,
		Callback = function(I)_G.AutoStunRam=I;if not I then return;end;task.spawn(function()local I,k=game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("MonsterHitByTorch"),workspace:WaitForChild("Characters");while _G.AutoStunRam do task.wait(0.1);local a;for K,K in ipairs(k:GetChildren())do if K.Name=="Ram"then a=K;break;end;end;if a then local k={a};pcall(function()I:InvokeServer(unpack(k));end);end;end;end);end,
	})

	v13:Toggle({
		Title = "สตันแมวอัตโนมัติ",
		Default = false,
		Callback = function(I)_G.AutoStunCat=I;if not I then return;end;task.spawn(function()local I,k=game:GetService("ReplicatedStorage").RemoteEvents:WaitForChild("MonsterHitByTorch"),workspace:WaitForChild("Characters");while _G.AutoStunCat do task.wait(0.1);local a=k:FindFirstChild("Cat");if a then local k={a};pcall(function()I:InvokeServer(unpack(k));end);end;end;end);end,
	})

	do
		local flag4 = false
		local flag5 = false

		local tbl2 = {
			NPCProjectileDamagePlayer = true,
			ClientTriggerNPCAttack = true,
			CheckLightningDamage = true,
			JungleSpikeTrapDamage = true,
			TriggerArrowTrap = true,
			HitByBatScream = true,
			DamagePlayer = true,
		}

		local function fn10(arg)
			if tbl2[arg] then
				return true
			end
			local v = string.lower(arg)
			if v:find("lightningdamage", 1, true) or v:find("spiketrapdamage", 1, true) or v:find("arrowtrap", 1, true) or v:find("batscream", 1, true) or v:find("projectileplayer", 1, true) or v:find("damageplayer", 1, true) or v:find("npcdamage", 1, true) or v:find("triggerattack", 1, true) then
				return true
			end
			return false
		end

		local function fn11()
			if flag5 then
				return
			end
			flag5 = true

			if typeof(hookfunction) == "function" then
				pcall(function()
					local v = nil

					local function fn12(arg, ...)
						if flag4 and arg and fn10(tostring(arg.Name)) then
							return
						end
						local v14 = table.pack(...)
						return v(arg, table.unpack(v14, 1, v14.n))
					end

					v = hookfunction
					v = v(Instance.new("RemoteEvent").FireServer, fn12)
				end)

				pcall(function()
					local v = nil

					local function fn12(arg, ...)
						if flag4 and arg and fn10(tostring(arg.Name)) then
							return
						end
						return v(arg, ...)
					end

					v = hookfunction
					v = v(Instance.new("RemoteFunction").InvokeServer, fn12)
				end)
			end

			if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
				local v = nil

				local function fn12(arg, ...)
					local v14 = getnamecallmethod()

					if (v14 == "FireServer" or v14 == "InvokeServer") and flag4 then
						local str4 = tostring(arg.Name)
						if fn10(str4) then
							return
						end
					end

					return v(arg, ...)
				end

				v = hookmetamethod
				v = v(game, "__namecall", fn12)
			elseif typeof(hookfunction) == "function" and typeof(getrawmetatable) == "function" and typeof(getnamecallmethod) == "function" then
				local v = getrawmetatable(game)

				if v and v.__namecall then
					local v14 = nil

					local function fn12(arg, ...)
						local v15 = getnamecallmethod()

						if (v15 == "FireServer" or v15 == "InvokeServer") and flag4 then
							local str4 = tostring(arg.Name)
							if fn10(str4) then
								return
							end
						end

						return v14(arg, ...)
					end

					v14 = hookfunction
					v14 = v14(v.__namecall, fn12)
				end
			end
		end
	end

	v6:Space()

	local v14 = v6:Section({
		Title = "การเอาชีวิตรอด",
		ConfigFlagKey = "Godmode",
		Icon = "shield",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	v14:Button({
		Title = "อมตะ",
		Callback = function() v2 :Dialog({Title="Survival",Content="Godmode was patched, please use anti hit (you can still get damaged by hunger)",Icon="shield-alert",Buttons={{Title="OK",Icon="check",Variant="Primary",Callback=function()end}}});end,
	})

	v14:Toggle({
		Title = "กันโดนโจมตี",
		Default = false,
		Callback = function(state)
			_G.AntiHit = state
			local genvA = getgenv()
			genvA.__FN99AntiHitRun = (genvA.__FN99AntiHitRun or 0) + 1
			local run = genvA.__FN99AntiHitRun
			if not state then
				return
			end

			task.spawn(function()
				local rs = game:GetService("ReplicatedStorage")
				local stun = rs:WaitForChild("RemoteEvents"):WaitForChild("MonsterHitByTorch")
				while _G.AntiHit and getgenv().__FN99AntiHitRun == run do
					local char = game:GetService("Players").LocalPlayer.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					local chars = workspace:FindFirstChild("Characters")

					if root and chars then
						for _, model in ipairs(chars:GetChildren()) do
							if model:IsA("Model") and model:HasTag("NPC") then
								local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
								if part and (part.Position - root.Position).Magnitude <= 45 then
									pcall(function()
										stun:InvokeServer(model)
									end)
								end
							end
						end
					end

					task.wait(0.1)
				end
			end)
		end,
	})
	v6:Space()
	local v15

	v15 = v6:Section({
		Title = "ระบบอัตโนมัติทั่วไป",
		ConfigFlagKey = "Auto",
		Icon = "bot",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	v15:Dropdown({
		Title = "เลือกระบบอัตโนมัติ",
		Values = {
			"Collect Coins",
			"Collect Flowers",
			"Plants Seed Box",
			"Collect Ammo",
			"Collect Diamond",
			"Plants Tree",
			"Auto Day",
		},
		Value = { "" },
		Multi = true,
		Callback = function(I)_G.TypeAuto=I;end,
	})

	local ReplicatedStorage2
	ReplicatedStorage2 = game:GetService("ReplicatedStorage")

	do
		local items = workspace:FindFirstChild("Items")
		local requestConsumeItem = ReplicatedStorage2:FindFirstChild("RemoteEvents") and ReplicatedStorage2.RemoteEvents:FindFirstChild("RequestConsumeItem")

		local tbl2 = {
			["Collect Coins"] = function(arg)
				if arg.Name == "Coin Stack" then
					local requestCollectCoints = ReplicatedStorage2:FindFirstChild("RemoteEvents") and ReplicatedStorage2.RemoteEvents:FindFirstChild("RequestCollectCoints")

					if requestCollectCoints then
						pcall(function()
							requestCollectCoints:InvokeServer(arg)
						end)
					end
				end
			end,
			["Plants Seed Box"] = function(arg)
				if arg.Name == "Seed Box" then
					local requestPlantSeeds = ReplicatedStorage2:FindFirstChild("RemoteEvents") and ReplicatedStorage2.RemoteEvents:FindFirstChild("RequestPlantSeeds")

					if requestPlantSeeds then
						pcall(function()
							requestPlantSeeds:InvokeServer(arg)
						end)
					end
				end
			end,
			["Plants Tree"] = function(arg)
				if arg.Name == "Sapling" and arg:FindFirstChild("HitBox") then
					local requestPlantItem = ReplicatedStorage2:FindFirstChild("RemoteEvents") and ReplicatedStorage2.RemoteEvents:FindFirstChild("RequestPlantItem")

					if requestPlantItem then
						pcall(function()
							requestPlantItem:InvokeServer(arg, arg.HitBox.Position)
						end)
					end
				end
			end,
			["Collect Ammo"] = function(arg)
				if requestConsumeItem and items and arg:IsDescendantOf(items) and arg.Name:find("Ammo") then
					pcall(function()
						requestConsumeItem:InvokeServer(arg)
					end)
				end
			end,
			["Collect Diamond"] = function(arg)
				local requestTakeDiamonds = ReplicatedStorage2:FindFirstChild("RemoteEvents") and ReplicatedStorage2.RemoteEvents:FindFirstChild("RequestTakeDiamonds")

				if requestTakeDiamonds and arg.Name == "Diamond" then
					pcall(function()
						requestTakeDiamonds:FireServer(arg)
					end)
				end
			end,
		}
	end

	do
		local CollectionService = game:GetService("CollectionService")
		local requestPickFlower = ReplicatedStorage2:FindFirstChild("RemoteEvents") and ReplicatedStorage2.RemoteEvents:FindFirstChild("RequestPickFlower")
		local obj = setmetatable({}, { __mode = "k" })
		local obj2 = setmetatable({}, { __mode = "k" })

		local function fn10(arg)
			if arg:IsA("Model") then
				return arg:GetPivot().Position
			end

			if arg:IsA("BasePart") then
				return arg.Position
			end
			local basePart = arg:FindFirstChildWhichIsA("BasePart", true)
			return basePart and basePart.Position or nil
		end

		local function fn11()
			if not requestPickFlower or not requestPickFlower:IsA("RemoteFunction") then
				return
			end
			local character = localPlayer.Character
			character = character and character:FindFirstChild("HumanoidRootPart")
			if not character then
				return
			end
			local v = nil
			local now = os.clock()
			local n = 40

			for _, v16 in ipairs(CollectionService:GetTagged("Flower")) do
				local flag4 = v16.Name == "Flower" and v16:IsDescendantOf(workspace) and not obj[v16]

				if flag4 then
					flag4 = (obj2[v16] or 0) <= now
				end

				if flag4 then
					local ok, result = pcall(fn10, v16)

					if ok and result then
						local magnitude = (result - character.Position).Magnitude

						if magnitude <= n then
							v = v16
							n = magnitude
						end
					end
				end
			end

			if not v then
				return
			end

			local ok, result = pcall(function()
				return requestPickFlower:InvokeServer(v)
			end)

			if ok and type(result) == "table" and result.Success == true then
				obj[v] = true
			else
				obj2[v] = os.clock() + 3
			end
		end
	end

	game:GetService("VirtualInputManager")
	game:GetService("GuiService")

	do
		local playerGui = localPlayer:WaitForChild("PlayerGui")
		local remoteEvents = ReplicatedStorage:WaitForChild("RemoteEvents")
		local craftItem = remoteEvents:FindFirstChild("CraftItem")
		local requestStartDraggingItem = remoteEvents:FindFirstChild("RequestStartDraggingItem")
		local stopDraggingItem = remoteEvents:FindFirstChild("StopDraggingItem")
		local requestBagStoreItem = remoteEvents:FindFirstChild("RequestBagStoreItem")
		local equipItemHandle = remoteEvents:FindFirstChild("EquipItemHandle")

		local tbl2 = {
			"Old Bed",
			"Crafting Bench 2",
			"Regular Bed",
			"Crafting Bench 3",
			"Good Bed",
			"Crafting Bench 4",
			"Giant Bed",
		}

		local tbl3 = { Coal = true, ["Fuel Canister"] = true, ["Oil Barrel"] = true, Biofuel = true }

		local tbl4 = {
			["Broken Fan"] = true,
			["Sheet Metal"] = true,
			Bolt = true,
			["Metal Chair"] = true,
			["Broken Microwave"] = true,
			["Old Car Engine"] = true,
			["Old Radio"] = true,
			WashingMachine = true,
			["Cultist Gem"] = true,
			Tyre = true,
			["Gem of the Forest Fragment"] = true,
			["UFO Junk"] = true,
			["UFO Component"] = true,
			Chair = true,
		}

		_G.AutoDayMoveItem = function(arg, arg2)
			if not _G.AutoStart then
				return
			end

			if not arg or not arg:IsDescendantOf(Workspace) then
				return
			end
			local primaryPart = arg:IsA("Model") and (arg.PrimaryPart or arg:FindFirstChildWhichIsA("BasePart") or arg:FindFirstChild("Handle")) or arg
			if not primaryPart or not primaryPart:IsA("BasePart") then
				return
			end

			if arg:IsA("Model") and not arg.PrimaryPart then
				pcall(function()
					arg.PrimaryPart = primaryPart
				end)
			end

			if not (typeof(sethiddenproperty) == "function") then
				return
			end

			pcall(function()
				if not arg:IsDescendantOf(Workspace) then
					return
				end
				sethiddenproperty(primaryPart, "NetworkOwnershipRule", Enum.NetworkOwnership.Manual)
				requestStartDraggingItem:FireServer(arg)

				if arg:IsA("Model") then
					arg:SetPrimaryPartCFrame(CFrame.new(arg2))
				else
					primaryPart.CFrame = CFrame.new(arg2)
				end

				if not arg:IsDescendantOf(Workspace) then
					pcall(function()
						sethiddenproperty(primaryPart, "NetworkOwnershipRule", Enum.NetworkOwnership.Automatic)
					end)

					return
				end

				stopDraggingItem:FireServer(arg)
				task.wait(0.2)

				pcall(function()
					sethiddenproperty(primaryPart, "NetworkOwnershipRule", Enum.NetworkOwnership.Automatic)
				end)
			end)
		end

		local function fn10(arg)
			if not _G.AutoStart then
				return arg.Position
			end
			local position = arg.Position
			_G.AutoDayStatus = "Expanding map..."
			_G.AutoDayExpanding = true

			task.spawn(function()
				while _G.AutoDayExpanding and _G.AutoStart do
					local map = Workspace:FindFirstChild("Map")
					map = map and map:FindFirstChild("Campground")
					map = map and map:FindFirstChild("Scrapper")
					local pivot

					if not map then
						pivot = nil
					else
						pivot = map:IsA("Model") and map:GetPivot() or map:IsA("BasePart") and map.CFrame

						if not pivot then
							pivot = map:FindFirstChildWhichIsA("BasePart")
							pivot = pivot and pivot.CFrame
						end

						pivot = pivot and pivot.Position + Vector3.new(0, 5, 0) or nil
					end

					local items = Workspace:FindFirstChild("Items")

					if items then
						for _, child in ipairs(items:GetChildren()) do
							if not (not _G.AutoDayExpanding or not _G.AutoStart) then
								if child.Name == "Log" or child.Name == "Coal" then
									_G.AutoDayMoveItem(child, Vector3.new(0, 19, 0))
									task.wait(0.03)
									continue
								elseif child.Name == "Cultist Gem" and pivot then
									local primaryPart = child:IsA("Model") and (child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")) or child

									if primaryPart and primaryPart:IsA("BasePart") and child:IsDescendantOf(Workspace) then
										arg.CFrame = primaryPart.CFrame + Vector3.new(0, 5, 0)
										task.wait(1)

										if _G.AutoStart then
											if child:IsDescendantOf(Workspace) then
												_G.AutoDayMoveItem(child, pivot)
											end

											task.wait(0.5)
											continue
										end
									else
										continue
									end
								else
									if (tbl4[child.Name] or tbl3[child.Name]) and pivot then
										_G.AutoDayMoveItem(child, pivot)
										task.wait(0.03)
									end

									continue
								end
							end

							break
						end
					end

					task.wait(0.75)
				end
			end)

			local n = 0
			local n4 = 0

			while n <= 1400 do
				if _G.AutoStart then
					arg.CFrame = CFrame.new(position.X + n * math.cos(n4), 85, position.Z + n * math.sin(n4))
					n4 += 0.17453292519943295
					n += 1.25
					task.wait(0.05)
					continue
				end

				break
			end

			_G.AutoDayExpanding = false
			_G.AutoDayStatus = "Map expand done"
			return position
		end

		local function fn11(arg, arg2, arg3)
			if not _G.AutoStart then
				return
			end
			arg3 = arg3 or 3
			local now = tick()

			while tick() - now < arg3 do
				if not _G.AutoStart then
					return
				end

				if (arg.Position - arg2).Magnitude > 1 then
					arg.CFrame = CFrame.new(arg2)
				end

				task.wait(0.1)
			end

			if not _G.AutoStart then
				return
			end

			if (arg.Position - arg2).Magnitude > 1 then
				arg.CFrame = CFrame.new(arg2)
			end
		end

		local function fn12()
			if not _G.AutoStart then
				return
			end

			if not (typeof(fireproximityprompt) == "function") then
				return
			end
			_G.AutoDayStatus = "Opening chests..."
			local items = Workspace:FindFirstChild("Items")
			if not items then
				return
			end
			local tbl5 = {}

			for _, child in pairs(items:GetChildren()) do
				if not _G.AutoStart then
					return
				end

				if string.find(child.Name, "Chest") and child.Name ~= "Stronghold Diamond Chest" then
					for _, descendant in pairs(child:GetDescendants()) do
						if descendant:IsA("ProximityPrompt") then
							table.insert(tbl5, descendant)
						end
					end
				end
			end

			for _, v in ipairs(tbl5) do
				if not _G.AutoStart then
					return
				end

				if v and v:IsA("ProximityPrompt") and v.Enabled then
					pcall(function()
						v.HoldDuration = 0
						fireproximityprompt(v, 1)
					end)

					task.wait()
				end
			end
		end

		local function fn13()
			if not _G.AutoStart then
				return
			end
			_G.AutoDayStatus = "Pulling items..."
			local items = Workspace:FindFirstChild("Items")
			if not items then
				return
			end
			local map = Workspace:FindFirstChild("Map")
			map = map and map:FindFirstChild("Campground")
			map = map and map:FindFirstChild("CraftingBench")
			local pivot

			if not map then
				pivot = nil
			else
				pivot = map:IsA("Model") and map:GetPivot() or map:IsA("BasePart") and map.CFrame

				if not pivot then
					pivot = map:FindFirstChildWhichIsA("BasePart")
					pivot = pivot and pivot.CFrame
				end

				pivot = pivot and pivot.Position + Vector3.new(0, 12, 0) or nil
			end

			local map2 = Workspace:FindFirstChild("Map")
			local campground = map2 and map2:FindFirstChild("Campground")
			campground = campground and campground:FindFirstChild("Scrapper")

			if campground then
				local pivot2 = campground:IsA("Model") and campground:GetPivot() or campground:IsA("BasePart") and campground.CFrame

				if not pivot2 then
					pivot2 = campground:FindFirstChildWhichIsA("BasePart")
					pivot2 = pivot2 and pivot2.CFrame
				end

				if pivot2 then
				end
			end

			for _, child in ipairs(items:GetChildren()) do
				if _G.AutoStart then
					if tbl3[child.Name] then
						_G.AutoDayMoveItem(child, Vector3.new(0, 19, 0))
					elseif child.Name == "Log" then
						if pivot then
							_G.AutoDayMoveItem(child, pivot)
						end
					elseif tbl4[child.Name] then
						if pivot then
							_G.AutoDayMoveItem(child, pivot)
						end
					end

					task.wait(0.03)
					continue
				end

				break
			end
		end

		local function fn14()
			if not _G.AutoStart then
				return
			end
			_G.AutoDayStatus = "Collecting children..."
			local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
			local humanoidRootPart = character and character:WaitForChild("HumanoidRootPart", 5)
			if not humanoidRootPart then
				return
			end
			local inventory = localPlayer:FindFirstChild("Inventory")
			if not inventory then
				return
			end
			local v = nil
			local v16, v17, v18 = ipairs(inventory:GetChildren())
			local v19 = table.pack(L_1())

			if v19[1] then
				v = v19[3]
			end

			if not v then
				return
			end
			local tbl5 = {}

			for _, child in ipairs(Workspace.Characters:GetChildren()) do
				if not _G.AutoStart then
					return
				end

				if child:IsA("Model") and child:GetAttribute("Lost") == true and child.PrimaryPart then
					table.insert(tbl5, { Model = child, CFrame = child.PrimaryPart.CFrame })
				end
			end

			local map = Workspace:FindFirstChild("Map")
			map = map and map:FindFirstChild("Campground")
			local craftingBench = map and map:FindFirstChild("CraftingBench")
			local pivot

			if not craftingBench then
				pivot = nil
			elseif craftingBench:IsA("Model") then
				pivot = craftingBench:GetPivot()
			elseif craftingBench:IsA("BasePart") then
				pivot = craftingBench.CFrame
			else
				pivot = craftingBench:FindFirstChildWhichIsA("BasePart")
				pivot = pivot and pivot.CFrame or nil
			end

			for i, v20 in ipairs(tbl5) do
				if _G.AutoStart then
					_G.AutoDayStatus = "Collecting child " .. i .. "/" .. #tbl5 .. "..."

					pcall(function()
						humanoidRootPart.CFrame = v20.CFrame + Vector3.new(0, 3, 0)
					end)

					task.wait(0.8)

					if _G.AutoStart then
						pcall(function()
							requestBagStoreItem:InvokeServer(v, v20.Model)
						end)

						task.wait(1.2)

						if _G.AutoStart then
							if pivot and humanoidRootPart then
								humanoidRootPart.CFrame = pivot + Vector3.new(0, 12, 0)
							end

							task.wait(1.5)
							continue
						end
					end
				end

				break
			end
		end

		local function fn15()
			local interface = playerGui:FindFirstChild("Interface")
			interface = interface and interface:FindFirstChild("CraftingTable")
			interface = interface and interface:FindFirstChild("Materials")
			local gemAmount = interface and interface:FindFirstChild("GemAmount")
			return tonumber(gemAmount and gemAmount.Text) or 0
		end

		local function fn16()
			if not _G.AutoStart then
				return
			end

			if not craftItem then
				_G.AutoDayStatus = "CraftItem remote not found"
				return
			end
			local v = fn15()
			local flag4 = v >= 3

			if not flag4 then
				_G.AutoDayStatus = "Low gems (" .. v .. "/3) — skipping Bench 4 + Giant Bed"
				fn3("วันอัตโนมัติ", "มีเพชรเพียง " .. v .. "/3 จะข้ามโต๊ะคราฟต์ 4 และเตียงยักษ์", "alert-triangle", 8)

				pcall(function()
					v2:AddDialog("AutoDayGemWarning", {
						Title = "เพชรไม่เพียงพอ",
						Description = "You only have " .. v .. " / 3 Gem of the Forest fragments.\nCrafting Bench 4 and Giant Bed will be skipped. Beds will NOT be auto-placed.",
						AutoDismiss = true,
						OutsideClickDismiss = true,
						FooterButtons = { OK = { Title = "รับทราบ", Variant = "Primary", Order = 1, Callback = function()end } },
					})
				end)
			end

			for _, v16 in ipairs(tbl2) do
				if _G.AutoStart then
					if not flag4 and (v16 == "Crafting Bench 4" or v16 == "Giant Bed") then
						_G.AutoDayStatus = "Skipping " .. v16 .. " (not enough gems)"
						task.wait(0.2)
						continue
					else
						_G.AutoDayStatus = "Crafting: " .. v16

						if not pcall(function()
							craftItem:InvokeServer(v16)
						end) then
							_G.AutoDayStatus = "Failed to craft: " .. v16
							break
						else
							task.wait(1)
							continue
						end
					end
				end

				break
			end

			if _G.AutoStart then
				_G.AutoDayStatus = "Crafting sequence done"
			end
		end

		local tbl5 = { "Strong Axe", "Poison Spear", "Spear", "Good Axe" }
		local requestHotbarItem = remoteEvents:FindFirstChild("RequestHotbarItem")

		local function fn17()
			if not _G.AutoStart then
				return
			end

			if not (typeof(fireproximityprompt) == "function") then
				return
			end
			_G.AutoDayStatus = "Picking up weapon..."
			local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
			local humanoidRootPart = character and character:WaitForChild("HumanoidRootPart", 5)
			if not humanoidRootPart then
				return
			end
			local items = Workspace:FindFirstChild("Items")
			if not items then
				return
			end

			for _, v in ipairs(tbl5) do
				if not _G.AutoStart then
					return
				end

				for _, child in ipairs(items:GetChildren()) do
					if not _G.AutoStart then
						return
					end

					if child.Name == v and child:IsDescendantOf(Workspace) then
						local primaryPart = child:IsA("Model") and (child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart") or child:FindFirstChild("Handle")) or child

						if primaryPart then
							local cFrame = humanoidRootPart.CFrame

							pcall(function()
								humanoidRootPart.CFrame = primaryPart.CFrame + Vector3.new(0, 5, 0)
							end)

							task.wait(0.5)
							if not _G.AutoStart then
								return
							end

							if child:IsDescendantOf(Workspace) then
								task.wait(0.5)
								if not _G.AutoStart then
									return
								end
								local v16 = nil

								for _, descendant in ipairs(child:GetDescendants()) do
									if descendant:IsA("ProximityPrompt") then
										v16 = descendant
										break
									end
								end

								if v16 then
									pcall(function()
										v16.HoldDuration = 0
										fireproximityprompt(v16, 1)
									end)
								elseif requestHotbarItem then
									pcall(function()
										requestHotbarItem:InvokeServer(child)
									end)
								end

								task.wait(1)
							end

							if not _G.AutoStart then
								return
							end

							pcall(function()
								humanoidRootPart.CFrame = cFrame
							end)

							local inventory = localPlayer:FindFirstChild("Inventory")

							if inventory and inventory:FindFirstChild(v) then
								if equipItemHandle then
									pcall(function()
										equipItemHandle:FireServer("FireAllClients", inventory[v])
									end)
								end

								return
							end
						end
					end
				end
			end
		end

		local function fn18()
			_G.AutoStart = false

			pcall(function()
				if Library and Library.Toggles and Library.Toggles["Auto Day"] then
					Library.Toggles["Auto Day"]:SetValue(false)
				elseif _G._AutoDayToggleRef and _G._AutoDayToggleRef.SetValue then
					_G._AutoDayToggleRef:SetValue(false)
				end
			end)
		end

		_G.AutoDayRun = function()
			local character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
			character = character and character:WaitForChild("HumanoidRootPart", 5)
			if not character then
				_G.AutoDayStatus = "No character"
				return
			end
			_G.AutoDayStatus = "Starting Auto Day..."
			local v = fn10(character)
			if not _G.AutoStart then
				return
			end
			fn11(character, v, 3)
			if not _G.AutoStart then
				return
			end
			fn12()
			if not _G.AutoStart then
				return
			end
			fn17()
			if not _G.AutoStart then
				return
			end
			fn14()
			if not _G.AutoStart then
				return
			end
			_G.AutoDayStatus = "Final sweep + crafting..."
			local flag4 = false
			local flag5 = false

			task.spawn(function()
				fn16()
				flag4 = true
			end)

			task.spawn(function()
				fn13()
				flag5 = true
			end)

			while not (flag4 and flag5) do
				if not _G.AutoStart then
					return
				end
				task.wait(0.3)
			end

			if not _G.AutoStart then
				return
			end
			_G.AutoDayStatus = "Auto Day complete!"
			fn3("วันอัตโนมัติ", "ทำครบลำดับแล้ว ปิดระบบวันอัตโนมัติให้อัตโนมัติ", "check", 8)
			task.wait(0.5)
			fn18()
		end
	end

	_G.AutoToggleRef = v15:Toggle({
		Title = "อัตโนมัติ",
		Default = false,
		Callback = function(state)
			_G.AutoStart = state
			if state and _G.AutoDayRun then
				task.spawn(function()
					local ok, err = pcall(_G.AutoDayRun)
					if not ok then
						warn("[99Nights] AutoDay:", err)
						_G.AutoStart = false
					end
				end)
			end
		end,
	})
	_G._AutoDayToggleRef = _G.AutoToggleRef

	v15:Toggle({
		Title = "ชุบชีวิตเพื่อนร่วมทีมอัตโนมัติ (ผ้าพันแผล)",
		Default = false,
		Callback = function(I)getgenv().AutoRevive=I;if not I then return;end;local I,k=game:GetService("Players").LocalPlayer,workspace:WaitForChild("Characters",9000000000);task.spawn(function()while getgenv().AutoRevive do task.wait(1);local a=I:FindFirstChild("Inventory");if not a then continue;end;if not a:FindFirstChild("Bandage")then continue;end;for I,a in pairs(k:GetChildren())do if string.find(a.Name,"Body")and(a:FindFirstChild("HumanoidRootPart"))then I=a.HumanoidRootPart:FindFirstChild("ProximityAttachment");if I and(I:FindFirstChild("ProximityInteraction"))then fireproximityprompt(I.ProximityInteraction);task.wait(0.5);end;end;end;end;end);end,
	})

	v15:Space()

	v15:Toggle({
		Title = "เก็บเด็กอัตโนมัติ",
		Default = false,
		Callback = function(k)_G.AutoGrabChildren=k;getgenv().__FN99GrabChildrenRunId=(getgenv().__FN99GrabChildrenRunId or 0)+1;local a=getgenv().__FN99GrabChildrenRunId;if not k then return;end;task.spawn(function()local k,K=game:GetService("ReplicatedStorage"),game:GetService("CollectionService");local S=k:WaitForChild("TempStorage");local l=k:WaitForChild("RemoteEvents"):WaitForChild("RequestBagStoreItem");local H=setmetatable({},{__mode="k"});local t={};local function v()local x= localPlayer :FindFirstChild("Inventory");if not x then return nil;end;local n,p=-1;for Z,T in ipairs(x:GetChildren())do if T:IsA("Model")and(T:HasTag("ItemBag")or T:GetAttribute("ToolName")=="Item Bag")then local x,R=tonumber(T:GetAttribute("Capacity"))or 0, localPlayer :FindFirstChild("ItemBag");Z=R and#R:GetChildren()or 0;R=x-math.max(tonumber(T:GetAttribute("NumberItems"))or 0,Z);if R>n then n,p=R,T;end;end;end;return p,n;end;local function x(n)return n:IsA("Model")and n.Parent== Workspace :FindFirstChild("Characters")and n:GetAttribute("CanBeBagged")==true and(n:GetAttribute("Lost")==true or n:GetAttribute("NPCType")=="Lost Child"or(K:HasTag(n,"ChildNPC")));end;local function K(n)return n.PrimaryPart or(n:FindFirstChild("HumanoidRootPart"))or(n:FindFirstChild("Head"))or(n:FindFirstChildWhichIsA("BasePart"));end;k=nil;while _G.AutoGrabChildren and getgenv().__FN99GrabChildrenRunId==a do local n= localPlayer .Character;local p,Z,T,R=n and(n:FindFirstChild("HumanoidRootPart")), Workspace :FindFirstChild("Characters"),v();if not p or not Z then task.wait(0.5);continue;end;if not T then if k~="bag"then  fn3 ("Auto Grab Children","No item bag found in inventory.","triangle-alert",4);k="bag";end;task.wait(1);continue;elseif R<=0 then if k~="full"then  fn3 ("Auto Grab Children",T.Name.." is full.","triangle-alert",4);k="full";end;task.wait(1);continue;end;k=nil;n={};for k,k in ipairs(Z:GetChildren())do if x(k)and not H[k]then R=K(k);if R and(R:IsA("BasePart"))then table.insert(n,{Model=k,Part=R,Distance=(R.Position-p.Position).Magnitude});end;end;end;table.sort(n,function(k,K)return k.Distance<K.Distance;end);local k=n[1];if not k then R,n={}, localPlayer :FindFirstChild("ItemBag");if n then for K,v in ipairs(n:GetChildren())do K=v:GetAttribute("KidId");if K then R[K]=true;end;end;end;for K,v in ipairs(Z:GetChildren())do K=v:GetAttribute("KidId");if K then R[K]=true;end;end;local K,v= Workspace :FindFirstChild("Map")and( Workspace .Map:FindFirstChild("Landmarks"));local x=1/0;if K then for n,Z in ipairs(K:GetChildren())do n=Z:GetAttribute("KidId");local K=n and(t[n]or 0)or 1/0;if n and not R[n]and os.clock()-K>=1.5 and K<x then x,v=K,Z;end;end;end;if v then t[v:GetAttribute("KidId")]=os.clock();local K,t,x,n=p.CFrame,p.AssemblyLinearVelocity,p.AssemblyAngularVelocity,v:GetPivot().Position;pcall(function() localPlayer :RequestStreamAroundAsync(n,3);end);if _G.AutoGrabChildren and getgenv().__FN99GrabChildrenRunId==a and p.Parent then p.CFrame=CFrame.new(n+Vector3.new(0,5,0));p.AssemblyLinearVelocity=Vector3.new(0.0,0.0,0.0);p.AssemblyAngularVelocity=Vector3.new(0.0,0.0,0.0);task.wait(0.2);if p.Parent then p.CFrame=K;p.AssemblyLinearVelocity=t;p.AssemblyAngularVelocity=x;end;end;task.wait(0.2);else task.wait(0.5);end;continue;end;local K,t=k.Model,p.CFrame;local v,x=K.Parent,false;if(not pcall(function()p.CFrame=k.Part.CFrame+Vector3.new(0,3,0);task.wait(0.45);if not _G.AutoGrabChildren or getgenv().__FN99GrabChildrenRunId~=a or not K:IsDescendantOf( Workspace )then return;end;if K.PrimaryPart then K.PrimaryPart.AssemblyLinearVelocity=Vector3.new(0.0,0.0,0.0);end;K.Parent=S;local k=l:InvokeServer(T,K);x=type(k)=="table"and k.Success==true;end)or not x)and K.Parent==S then K.Parent=v;end;if p.Parent then p.CFrame=t;end;if x then H[K]=true; fn3 ("Grabbed Lost Child",K.Name.." \226\134\146 "..T.Name,"check",2);end;task.wait(x and 0.35 or 0.8);end;end);end,
	})

	v15:Space()
	v6:Space()
	local ReplicatedStorage3, items

	do
		local v = v6:Section({
			Title = "แปรรูปทรัพยากร",
			ConfigFlagKey = "Auto",
			Icon = "factory",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		ReplicatedStorage3 = game:GetService("ReplicatedStorage")
		local remoteEvents = ReplicatedStorage3:WaitForChild("RemoteEvents")
		items = workspace:WaitForChild("Items")

		local function fn10(arg, arg2, arg3)
			if not remoteEvents or not remoteEvents:FindFirstChild("RequestStartDraggingItem") then
				return
			end
			local tbl2 = {}

			for _, v16 in ipairs(arg) do
				tbl2[v16] = true
			end

			for _, child in ipairs(items:GetChildren()) do
				if child:IsA("Model") and tbl2[child.Name] then
					local primaryPart = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
					local particleEmitter = child:FindFirstChild("ParticleEmitter", true)

					if primaryPart and (not particleEmitter or particleEmitter.Enabled == false) and arg3 then
						pcall(function()
							remoteEvents.RequestStartDraggingItem:FireServer(child)
						end)

						child:SetPrimaryPartCFrame(arg2)
						task.wait()
					end
				end
			end
		end

		_G.AutoFuelB = { "Log", "Coal", "Oil Barrel", "Fuel Canister", "Biofuel" }
		_G.AutoFuel = false

		v:Dropdown({
			Title = "เลือกเชื้อเพลิง",
			Values = { "Log", "Coal", "Oil Barrel", "Fuel Canister", "Biofuel" },
			Multi = true,
			AllowNone = true,
			Value = _G.AutoFuelB,
			Callback = function(I)_G.AutoFuelB=I;end,
		})

		v:Toggle({
			Title = "เติมเชื้อเพลิงอัตโนมัติ",
			Default = false,
			Callback = function(k)_G.AutoFuel=k;if not k then return;end;task.spawn(function()if MV_OBFUSCATED then MV_OMIT(function()while _G.AutoFuel do local k={};for a,a in ipairs(_G.AutoFuelB)do k[a]=true;end;for a,a in ipairs( items :GetChildren())do if a:IsA("Model")and k[a.Name]then local k,K=a.PrimaryPart or(a:FindFirstChildWhichIsA("BasePart")),a:FindFirstChild("ParticleEmitter",true);if k and(not K or K.Enabled==false)and _G.AutoFuel then pcall(function() remoteEvents .RequestStartDraggingItem:FireServer(a);end);a:SetPrimaryPartCFrame(CFrame.new(0,18,0));task.wait();end;end;end;task.wait(0.5);end;end)();else while _G.AutoFuel do local k={};for a,a in ipairs(_G.AutoFuelB)do k[a]=true;end;for a,a in ipairs( items :GetChildren())do if a:IsA("Model")and k[a.Name]then local k,K=a.PrimaryPart or(a:FindFirstChildWhichIsA("BasePart")),a:FindFirstChild("ParticleEmitter",true);if k and(not K or K.Enabled==false)and _G.AutoFuel then pcall(function() remoteEvents .RequestStartDraggingItem:FireServer(a);end);a:SetPrimaryPartCFrame(CFrame.new(0,18,0));task.wait();end;end;end;task.wait(0.5);end;end;end);end,
		})

		v:Space()
		_G.AutoFood = false
		v:Toggle({
			Title = "ปรุงอาหารอัตโนมัติ",
			Default = false,
			Callback = function(state)
				_G.AutoFood = state
				if not state then
					return
				end
				task.spawn(function()
					while _G.AutoFood do
						pcall(fn10, { "Morsel", "Steak" }, CFrame.new(0, 18, 0), true)
						task.wait(1)
					end
				end)
			end,
		})
		v:Space()
		_G.AutoScrapperH = false

		local tbl2 = {
			"Log",
			"Chair",
			"Broken Fan",
			"Sheet Metal",
			"Bolt",
			"Metal Chair",
			"Broken Microwave",
			"Old Car Engine",
			"Old Radio",
			"Washing Machine",
			"Cultist Gem",
			"Tyre",
			"UFO Junk",
			"UFO Component",
		}

		local autoScrapper = {}

		for _, v16 in ipairs(tbl2) do
			if v16 ~= "Log" then
				table.insert(autoScrapper, v16)
			end
		end

		_G.AutoScrapper = autoScrapper

		v:Dropdown({
			Title = "เลือกเครื่องย่อยของ",
			Values = tbl2,
			Multi = true,
			AllowNone = true,
			Value = autoScrapper,
			Callback = function(I)_G.AutoScrapper=I;end,
		})

		v:Toggle({
			Title = "ย่อยของอัตโนมัติ",
			Default = false,
			Callback = function(k)_G.AutoScrapperH=k;if not k then return;end;task.spawn(function()if MV_OBFUSCATED then MV_OMIT(function()while _G.AutoScrapperH do local k=workspace.Map.Campground:FindFirstChild("Scrapper");local a=k and(k:FindFirstChildWhichIsA("BasePart"));local K,S=a and a.CFrame*CFrame.new(0,18,0)or(CFrame.new()),{};for l,l in ipairs(_G.AutoScrapper)do S[l]=true;end;for l,l in ipairs( items :GetChildren())do if l:IsA("Model")and S[l.Name]then a,k=l.PrimaryPart or(l:FindFirstChildWhichIsA("BasePart")),l:FindFirstChild("ParticleEmitter",true);if a and(not k or k.Enabled==false)and _G.AutoScrapperH then pcall(function() remoteEvents .RequestStartDraggingItem:FireServer(l);end);l:SetPrimaryPartCFrame(K);task.wait();end;end;end;task.wait(0.6);end;end)();else while _G.AutoScrapperH do local k=workspace.Map.Campground:FindFirstChild("Scrapper");local a=k and(k:FindFirstChildWhichIsA("BasePart"));local k,K=a and a.CFrame*CFrame.new(0,18,0)or(CFrame.new()),{};for S,S in ipairs(_G.AutoScrapper)do K[S]=true;end;for S,l in ipairs( items :GetChildren())do if l:IsA("Model")and K[l.Name]then a,S=l.PrimaryPart or(l:FindFirstChildWhichIsA("BasePart")),l:FindFirstChild("ParticleEmitter",true);if a and(not S or S.Enabled==false)and _G.AutoScrapperH then pcall(function() remoteEvents .RequestStartDraggingItem:FireServer(l);end);l:SetPrimaryPartCFrame(k);task.wait();end;end;end;task.wait(0.6);end;end;end);end,
		})

		v:Space()
		v:Toggle({ Title = "สังเวยอัตโนมัติ", Default = false, Callback = function(state)
			if state then
				fn3("สังเวยอัตโนมัติ", "ฟังก์ชันนี้ยังไม่พร้อมใช้งาน", "info", 3)
			end
		end })
	end

	v6:Space()

	local v16 = v6:Section({
		Title = "ความหิว",
		ConfigFlagKey = "Auto",
		Icon = "utensils",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	_G.TypeFoodToFill = "Carrot"

	v16:Dropdown({
		Title = "เลือกอาหารเพื่อแก้หิว",
		Values = { "Carrot", "Berry", "Cooked Morsel", "Cooked Steak" },
		Value = "Carrot",
		Callback = function(I)_G.TypeFoodToFill=I;end,
	})

	hunger = 150

	v16:Slider({
		Title = "ระดับความหิวที่เริ่มกิน",
		Step = 1,
		Value = { Min = 1, Max = 200, Default = 100 },
		Callback = function(I)hunger=tonumber(I);end,
	})

	_G.AutoEat = false

	v16:Toggle({
		Title = "กินอัตโนมัติ",
		Default = false,
		Callback = function(k)_G.AutoEat=k;if not k then return;end;task.spawn(function()local k= ReplicatedStorage3 .RemoteEvents.RequestConsumeItem;local a= ReplicatedStorage3 .RemoteEvents.RequestStartDraggingItem;local K= localPlayer .Character and( localPlayer .Character:FindFirstChild("HumanoidRootPart"));local function S(l)if not K then return;end;if not(l.PrimaryPart or(l:FindFirstChildWhichIsA("BasePart")))then return;end;l:PivotTo(K.CFrame+Vector3.new(0,3,0));repeat if not l:IsDescendantOf( Workspace )then break;end;pcall(function()a:FireServer(l);end);pcall(function()k:InvokeServer(l);end);task.wait(0.05);until not l:IsDescendantOf( Workspace )or( localPlayer :GetAttribute("Hunger")or 0)>=200;end;while _G.AutoEat do if( localPlayer :GetAttribute("Hunger")or 0)<=tonumber(hunger)then for k,k in ipairs( items :GetChildren())do if k.Name==_G.TypeFoodToFill and(k:IsA("Model"))then S(k);break;end;end;end;task.wait(0.3);end;end);end,
	})

	v16:Space()

	do
		local v = v6:Section({
			Title = "มินิเกม",
			ConfigFlagKey = "Other",
			Icon = "ellipsis",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		v:Space()

		local function fn10(arg, arg2)
			if type(getgc) ~= "function" then
				return nil
			end
			local ok, result = pcall(getgc, true)
			if not ok or type(result) ~= "table" then
				return nil
			end

			for _, v17 in ipairs(result) do
				if type(v17) ~= "table" then
					continue
				end
				local value = rawget(v17, "RealModel")
				if typeof(value) == "Instance" and value:GetAttribute("ToolName") == arg and arg2(v17) then
					return v17
				end
			end

			return nil
		end

		v:Toggle({
			Title = "จับปลาทันที",
			Flag = "Main_Other_Toggle_100_Catch_fish",
			Default = false,
			Callback = function(state)
				if state then
					fn3("จับปลาทันที", "ฟังก์ชันนี้ยังไม่พร้อมใช้งาน", "info", 3)
				end
			end,
		})

		v:Toggle({
			Title = "ทำมินิเกมเชื่องสัตว์ทันที",
			Flag = "Main_Other_Toggle_100_Successful_Taming_Flute",
			Default = false,
			Callback = function(state)
				if state then
					fn3("ทำมินิเกมเชื่องสัตว์ทันที", "ฟังก์ชันนี้ยังไม่พร้อมใช้งาน", "info", 3)
				end
			end,
		})

		v:Button({
			Title = "ผ่านมินิเกมเขาวงกตทันที",
			Locked = false,
			Callback = function()local I=game:GetService("ReplicatedStorage");local k,a=I:FindFirstChild("RemoteEvents")and(I.RemoteEvents:FindFirstChild("CarnivalCompleteBasketballGallery")),workspace:FindFirstChild("Map")and(workspace.Map:FindFirstChild("Landmarks"));I=a and(a:FindFirstChild("Halloween Carnival"));a=I and(I:FindFirstChild("Games"));if not k or not a then return;end;I={"Basketball Hoop","Ring Toss","Shooting Gallery","Maze Entrance"};for K,K in ipairs(I)do local I=a:FindFirstChild(K);if I then pcall(function()k:FireServer(I);end);task.wait(0.2);end;end;end,
		})
	end

	v6:Space()

	do
		local v = v6:Section({
			Title = "เครื่องมือหีบสมบัติ",
			ConfigFlagKey = "Chest",
			Icon = "lock",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		local tbl2 = {}
		local tbl3 = {}
		local v17 = nil
		_G.AutoOpenAllChests = false

		local function fn10(arg, arg2)
			if #arg ~= #arg2 then
				return true
			end

			for i = 1, #arg do
				if arg[i] ~= arg2[i] then
					return true
				end
			end

			return false
		end

		local function fn11()
			local items2 = workspace:FindFirstChild("Items")
			if not items2 then
				return
			end
			local tbl4 = {}
			local tbl5 = {}
			local tbl6 = {}
			local children = items2:GetChildren()

			for i, child in ipairs(children) do
				if child:IsA("Model") and child.Name:find("Chest") then
					for _, descendant in pairs(child:GetDescendants()) do
						if descendant:IsA("ProximityPrompt") then
							local name = child.Name
							tbl6[name] = (tbl6[name] or 0) + 1
							local str4 = name .. " (" .. tbl6[name] .. ")"
							table.insert(tbl4, str4)
							tbl5[str4] = child
							break
						end
					end
				end

				if i % 40 == 0 then
					task.wait()
				end
			end

			table.sort(tbl4)

			if fn10(tbl2, tbl4) then
				tbl2 = tbl4
				tbl3 = tbl5

				if v17 then
					v17:Refresh(tbl2)

					if #tbl2 > 0 then
						v17:Select(tbl2[1])
					else
						v17:Select("None")
					end
				end
			end
		end

		task.spawn(function()
			while v2 and not v2.Destroyed do
				task.wait(20)
				fn11()
			end
		end)

		v17 = v:Dropdown({
			Title = "เลือกหีบที่จะวาร์ปไป",
			Values = tbl2,
			Value = "None",
			Multi = false,
			AllowNone = true,
			Callback = function(I)_G.ChestV=I;end,
		})

		v:Button({
			Title = "รีเซ็ตรายการหีบ",
			Callback = function()
				tbl2 = {}
				tbl3 = {}
				_G.ChestV = nil
				if v17 then
					v17:Refresh({ "None" })
				end
				fn11()
			end,
		})

		v:Button({
			Title = "วาร์ปไปที่หีบ",
			Callback = function()
				local chest = _G.ChestV and tbl3[_G.ChestV]
				if not chest or not chest.Parent then
					fn3("วาร์ปไปที่หีบ", "ยังไม่ได้เลือกหีบ", "triangle-alert", 2)
					return
				end
				local char = localPlayer.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root then
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = chest:GetPivot() + Vector3.new(0, 5, 0)
				end
			end,
		})

		v:Button({
			Title = "เปิดหีบทั้งหมด",
			Callback = function()local I={};for k,k in pairs(workspace.Items:GetChildren())do if string.find(k.Name,"Chest")and k.Name~="Stronghold Diamond Chest"then for a,a in pairs(k:GetDescendants())do if a:IsA("ProximityPrompt")then table.insert(I,a);end;end;end;end;for k,k in ipairs(I)do if k and(k:IsA("ProximityPrompt"))and k.Enabled then pcall(function()k.HoldDuration=0;fireproximityprompt(k,1);if typeof(chestLooted)=="function"then chestLooted();end;end);task.wait(0.05);end;end;end,
		})

		v:Toggle({
			Title = "เปิดหีบทั้งหมดอัตโนมัติ",
			Default = false,
			Callback = function(state)
				_G.AutoOpenAllChests = state
				local g = getgenv()
				g.__FN99OpenRun = (g.__FN99OpenRun or 0) + 1
				local run = g.__FN99OpenRun
				if not state then
					return
				end

				task.spawn(function()
					while _G.AutoOpenAllChests and getgenv().__FN99OpenRun == run do
						local itemsFolder = workspace:FindFirstChild("Items")
						if itemsFolder then
							for _, chest in ipairs(itemsFolder:GetChildren()) do
								if string.find(chest.Name, "Chest") and chest.Name ~= "Stronghold Diamond Chest" then
									for _, d in ipairs(chest:GetDescendants()) do
										if d:IsA("ProximityPrompt") and d.Enabled then
											pcall(function()
												d.HoldDuration = 0
												fireproximityprompt(d, 1)
											end)
											task.wait(0.05)
										end
									end
								end
							end
						end
						task.wait(3)
					end
				end)
			end,
		})
	end

	v6:Space()

	getgenv().TypeSelect = {
		Resources = {
			"Log",
			"Chair",
			"Sapling",
			"Diamond",
			"Cultist",
			"Crossbow Cultist",
			"Alien",
			"Hologram Emitter",
		},
		Food = {
			"Morsel",
			"Cooked Morsel",
			"Steak",
			"Cooked Steak",
			"Berry",
			"Carrot",
			"Cake",
			"Chilli",
			"Stew",
			"Meat? Sandwich",
			"Corn",
			"Pumpkin",
		},
		Fuel = { "Coal", "Oil Barrel", "Fuel Canister", "Biofuel" },
		Metal = {
			"Broken Fan",
			"Sheet Metal",
			"Bolt",
			"Metal Chair",
			"Broken Microwave",
			"Old Car Engine",
			"Old Radio",
			"WashingMachine",
			"Cultist Gem",
			"Tyre",
			"Gem of the Forest Fragment",
			"UFO Junk",
			"UFO Component",
		},
		Tool = {
			"Old Flashlight",
			"Strong Flashlight",
			"Good Axe",
			"Strong Axe",
			"Chainsaw",
			"Good Sack",
			"Giant Sack",
			"Kunai",
			"Morningstar",
			"Wildfire",
			"Infernal Sack",
			"Defense Blueprint",
			"Bear Trap Blueprint",
			"Lava Mine Blueprint",
			"MedKit",
			"Bandage",
			"Spear",
			"Poison Spear",
			"Thorn Body",
			"Obsidiron Body",
			"Obsidiron Hammer",
			"Obsidiron Boots",
			"Cultist King Mace",
		},
		Gun = {
			"Revolver",
			"Revolver Ammo",
			"Rifle",
			"Rifle Ammo",
			"Tactical Shotgun",
			"Raygun",
			"Laser Canon",
			"Crossbow",
			"Infernal Crossbow",
			"Leather Body",
			"Iron Body",
			"Alien Amour",
		},
		Other = {
			"Halloween Candle",
			"Meteor Shard",
			"Gold Shard",
			"Raw Obsidiron Ore",
			"Scalding Obsidiron Ingot",
			"Obsidiron Ingot",
			"Anvil Front",
			"Anvil Base",
			"Anvil Back",
			"Sacrifice Totem",
			"Bunny Foot",
			"Wolf Pelt",
			"Alpha Wolf Pelt",
			"Bear Pelt",
			"Wolf Corpse",
			"Alpha Wolf Corpse",
			"Bear Corpse",
			"Polar Bear Pelt",
			"Coin Stack",
			"Arctic Wolf Pelt",
			"Mammoth Tusk",
			"Cultist King Antler",
			"Scorpion Shell",
		},
	}

	local fn10

	do
		local tbl2 = { "Fuel", "Resources", "Metal", "Food", "Tool", "Gun", "Other" }
		local tbl3 = {}

		for _, v in ipairs(tbl2) do
			for _, v17 in ipairs(getgenv().TypeSelect[v]) do
				tbl3[v17] = v
			end
		end

		local tbl4 = {
			"morsel",
			"steak",
			"ribs",
			"cake",
			"apple",
			"stew",
			"sandwich",
			"corn",
			"carrot",
			"lollypop",
			"chowder",
			"pumpkin",
			"jelly",
			"dinner",
			"berry",
			"chilli",
			"stuffing",
			"turkey",
			"potato",
			"casserole",
			"pepper",
			"juice",
			"strawberry",
			"meat",
			"eel",
			"lionfish",
			"shark",
			"swordfish",
			"salmon",
			"mackerel",
			"clownfish",
			"char",
			"candy",
			"chocolate",
			"fish",
			"honeycomb",
			"egg",
			"mre",
			"fruit",
			"drink",
			"soup",
			"pie",
			"burger",
			"snack",
		}

		local tbl5 = {
			"gun",
			"revolver",
			"rifle",
			"shotgun",
			"cannon",
			"raygun",
			"crossbow",
			"ammo",
			"blowpipe",
			"flamethrower",
			"pelter",
			"dissolve ray",
			"blaster",
			"laser",
			"bow",
			"pistol",
			"launcher",
		}

		local tbl6 = {
			"axe",
			"sack",
			"flashlight",
			"spear",
			"sword",
			"shield",
			"katana",
			"kunai",
			"morningstar",
			"hammer",
			"staff",
			"dagger",
			"mace",
			"scythe",
			"trident",
			"trap",
			"flute",
			"rod",
			"helmet",
			"medkit",
			"meds kit",
			"bandage",
			"blueprint",
			"tablet",
			"recipe",
			"paint",
			"watering can",
			"boots",
			"armour",
			"armor",
			"body",
			"cloak",
			"shuriken",
			"shovel",
			"skates",
			"spanner",
			"grenade",
			"dynamite",
			"scanner",
			"claws",
			"pickaxe",
			"sickle",
			"vest",
			"key",
			"tool",
			"kit",
			"pack",
			"pouch",
		}

		local tbl7 = {
			"metal",
			"microwave",
			"washing machine",
			"washingmachine",
			"tyre",
			"radio",
			"car engine",
			"gears",
			"ufo component",
			"ufo junk",
			"ufo scrap",
			"broken fan",
			"super bolt",
			"bolt",
			"iron",
			"steel",
			"copper",
			"bronze",
			"scrap",
			"part",
			"wire",
			"circuit",
			"chip",
		}

		local tbl8 = {
			"log",
			"plank",
			"sapling",
			"pelt",
			"diamond",
			"feather",
			"shell",
			"antler",
			"tusk",
			"gem",
			"shard",
			"ore",
			"ingot",
			"fur tuft",
			"flower",
			"petal",
			"bulb",
			"mandrake",
			"dripleaf",
			"vine",
			"acorn",
			"seed",
			"wood",
			"stone",
			"rock",
			"crystal",
			"leather",
			"bone",
			"fossil",
			"relic",
			"artifact",
			"totem",
			"fragment",
			"essence",
		}

		local function fn11(arg, arg2)
			for _, v in ipairs(arg2) do
				if string.find(arg, v, 1, true) then
					return true
				end
			end

			return false
		end

		local tbl9 = {}

		local function fn12(arg, arg2)
			if tbl3[arg] then
				return tbl3[arg]
			end

			if tbl9[arg] then
				return tbl9[arg]
			end
			local str4 = nil

			if arg2 then
				str4 = nil

				if arg2:GetAttribute("RestoreHunger") ~= nil then
					str4 = "Food"
				end

				local flag4 = not str4
				local flag5

				if flag4 then
					flag5 = arg2:GetAttribute("AmmoType") ~= nil or arg2:GetAttribute("ProjectileDamage") ~= nil
				else
					flag5 = flag4
				end

				if flag5 then
					str4 = "Gun"
				end

				local str5 = tostring(arg2:GetAttribute("ToolName") or "")

				if not str4 and str5 == "Firearm" then
					str4 = "Gun"
				end

				if not str4 and (arg2:GetAttribute("Interaction") == "Tool" or str5 ~= "") then
					str4 = "Tool"
				end

				if not str4 and arg2:GetAttribute("FuelValue") ~= nil then
					str4 = "Fuel"
				end
			end

			if not str4 then
				local v = string.lower(arg)

				if fn11(v, tbl4) then
					str4 = "Food"
				elseif v == "coal" or v == "biofuel" or string.find(v, "fuel", 1, true) or string.find(v, "oil barrel", 1, true) then
					str4 = "Fuel"
				elseif fn11(v, tbl5) then
					str4 = "Gun"
				elseif fn11(v, tbl6) then
					str4 = "Tool"
				elseif fn11(v, tbl7) then
					str4 = "Metal"
				elseif fn11(v, tbl8) then
					str4 = "Resources"
				else
					str4 = "Other"
				end
			end

			tbl9[arg] = str4
			return str4
		end

		local tbl10 = {}

		for _, v in ipairs(tbl2) do
			tbl10[v] = {}

			for _, v17 in ipairs(getgenv().TypeSelect[v]) do
				table.insert(tbl10[v], v17)
			end
		end

		local tbl11 = {}
		local tbl12 = {}
		local tbl13 = {}
		local tbl14 = {}

		local function fn13()
			for _, v in ipairs(tbl2) do
				tbl11[v] = {}
				tbl12[v] = false
				tbl14[v] = tbl14[v] or {}
				local v17 = ipairs
				local tbl15 = tbl10[v] or {}

				for _, v18 in v17(tbl15) do
					tbl11[v][v18] = true
				end
			end
		end

		fn13()

		local function fn14(arg, arg2)
			if type(arg) ~= "string" or arg == "" then
				return false
			end

			if string.find(string.lower(arg), "chest", 1, true) then
				return false
			end

			for _, v in ipairs(tbl2) do
				if tbl11[v][arg] then
					return false
				end
			end

			local v = fn12(arg, arg2)
			tbl11[v][arg] = true
			tbl12[v] = true
			return true
		end

		local function fn15(arg)
			local tbl15 = {}
			local tbl16 = {}

			for k in pairs(tbl11[arg]) do
				if string.find(string.lower(k), "chest", 1, true) then
					tbl11[arg][k] = nil
				else
					table.insert(tbl15, k)
					tbl16[k] = string.lower(k)
				end
			end

			table.sort(tbl15, function(arg2, arg3)
				return tbl16[arg2] < tbl16[arg3]
			end)

			getgenv().TypeSelect[arg] = tbl15
			tbl12[arg] = false
			return tbl15
		end

		local function fn16()
			for _, v in ipairs(tbl2) do
				fn15(v)
			end
		end

		local flag4 = false
		local flag5 = false

		fn10 = function(arg, arg2)
			if flag4 then
				if type(arg2) == "function" then
					task.spawn(function()
						while flag4 do
							task.wait(0.1)
						end

						arg2()
					end)
				end

				return
			end

			flag4 = true

			task.spawn(function()
				pcall(function()
					local children = items:GetChildren()

					for i, child in ipairs(children) do
						fn14(child.Name, child)

						if i % 15 == 0 then
							task.wait()
						end
					end

					if flag5 then
						local foryxeAdminV3 = ReplicatedStorage3:FindFirstChild("ForyxeAdmin_V3")
						foryxeAdminV3 = foryxeAdminV3 and foryxeAdminV3:FindFirstChild("EnumHandler")
						foryxeAdminV3 = foryxeAdminV3 and foryxeAdminV3:FindFirstChild("Enums")
						foryxeAdminV3 = foryxeAdminV3 and foryxeAdminV3:FindFirstChild("itemnames")
						foryxeAdminV3 = foryxeAdminV3 and foryxeAdminV3:GetAttribute("EnumValues")

						if type(foryxeAdminV3) == "string" then
							local v = string.split(foryxeAdminV3, "\\")

							for i, v17 in ipairs(v) do
								fn14(v17)

								if i % 15 == 0 then
									task.wait()
								end
							end
						end
					end

					for _, v in ipairs(tbl2) do
						if tbl12[v] then
							local v17 = fn15(v)
							local v18 = tbl13[v]

							if v18 then
								task.wait(0.02)
								v18:Refresh(v17)
								v18:Select(tbl14[v] or {})
							end
						end
					end
				end)

				flag4 = false

				if type(arg2) == "function" then
					task.wait(0.1)
					arg2()
				end
			end)
		end

		fn16()
		v7:Space()
		_G.ItemToPos = "Player"

		local v = v7:Section({
			Title = "ตั้งค่าการนำของ",
			ConfigFlagKey = "Settings",
			Icon = "settings",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		v:Dropdown({
			Title = "วางไอเท็มที่",
			Values = { "Player", "Campfire", "Scrapper" },
			Value = "Player",
			Callback = function(I)_G.ItemToPos=I;end,
		})

		_G.BringWithoutTPMode = "Normal"

		v:Dropdown({
			Title = "โหมดการนำของ",
			Values = { "Normal", "Fast" },
			Value = "Normal",
			Callback = function(I)_G.BringWithoutTPMode=I;end,
		})

		v:Toggle({
			Title = "ไอเท็มแอดมิน",
			Desc = "รวมไอเท็มจากโฟลเดอร์แอดมินในฐานข้อมูล",
			Value = false,
			Type = "Checkbox",
			Callback = function(state)
				flag5 = state == true
				fn10()
			end,
		})

		v:Button({ Title = "รีเฟรชฐานข้อมูลไอเท็ม", Icon = "refresh-cw", Callback = function()
			fn10()
		end })
		v7:Space()

		local tbl15 = {
			Fuel = "flame",
			Resources = "logs",
			Metal = "wrench",
			Food = "beef",
			Tool = "hammer",
			Gun = "crosshair",
			Other = "package",
		}

		for i, v17 in ipairs(tbl2) do
			local v18 = getgenv().TypeSelect[v17]
			v7:Space()

			local v19 = v7:Section({
				Title = v17,
				ConfigFlagKey = v17 .. " Section",
				Icon = tbl15[v17] or "box",
				Box = true,
				BoxBorder = true,
				Opened = true,
			})

			tbl13[v17] = v19:Dropdown({
				Title = "เลือก " .. v17,
				Values = v18,
				Value = {},
				Multi = true,
				AllowNone = true,
				Callback = function(selected)
					local list = {}
					if type(selected) == "table" then
						for _, item in pairs(selected) do
							local name = type(item) == "table" and (item.Value or item.Title) or item
							if type(name) == "string" then
								table.insert(list, name)
							end
						end
					elseif type(selected) == "string" then
						table.insert(list, selected)
					end
					tbl14[v17] = list
				end,
			})

			v19:Button({
				Title = "นำ " .. v17,
				Desc = "นำ " .. v17 .. " ที่เลือกทั้งหมด",
				Callback = function()
					local names = {}
					local wantAll = false
					for _, name in ipairs(tbl14[v17] or {}) do
						if name == "Select All" then
							wantAll = true
						else
							names[name] = true
						end
					end
					if wantAll then
						for _, name in ipairs(getgenv().TypeSelect[v17] or {}) do
							names[name] = true
						end
					end

					if next(names) == nil then
						pcall(function()
							lib:Notify({ Title = "นำของ", Content = "ยังไม่ได้เลือกไอเท็ม", Duration = 3 })
						end)
						return
					end

					task.spawn(function()
						local itemsFolder = Workspace:FindFirstChild("Items")
						local char = localPlayer.Character
						local root = char and char:FindFirstChild("HumanoidRootPart")
						local remotes = ReplicatedStorage:FindFirstChild("RemoteEvents")
						local startDrag = remotes and remotes:FindFirstChild("RequestStartDraggingItem")
						local stopDrag = remotes and remotes:FindFirstChild("StopDraggingItem")
						if not (itemsFolder and root and startDrag and stopDrag) then
							warn("[99Nights] bring: missing Items/HumanoidRootPart/RemoteEvents")
							return
						end

						local target = root.CFrame
						if _G.ItemToPos == "Campfire" then
							target = CFrame.new(0, 18, 0)
						elseif _G.ItemToPos == "Scrapper" then
							local map = Workspace:FindFirstChild("Map")
							local camp = map and map:FindFirstChild("Campground")
							local scr = camp and camp:FindFirstChild("Scrapper")
							local part = scr and scr:FindFirstChildWhichIsA("BasePart", true)
							if part then
								target = part.CFrame + Vector3.new(0, 15, 0)
							end
						end

						local fast = _G.BringWithoutTPMode == "Fast"
						for _, child in ipairs(itemsFolder:GetChildren()) do
							if names[child.Name] and child:IsA("Model")
								and not string.find(string.lower(child.Name), "chest", 1, true) then
								local part = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart", true)
								if part then
									pcall(function() startDrag:FireServer(child) end)
									pcall(function() child:PivotTo(target + Vector3.new(0, 2, 0)) end)
									pcall(function() part.AssemblyLinearVelocity = Vector3.new(0, -25, 0) end)
									pcall(function() stopDrag:FireServer(child) end)
									if not fast then
										task.wait(0.05)
									end
								end
							end
						end
					end)
				end,
			})

			if i % 2 == 0 then
				RunService.Heartbeat:Wait()
			end
		end

		task.spawn(function()
			pcall(function()
				lib:Notify({
					Title = "กำลังโหลดข้อมูลไอเท็ม..",
					Content = "กำลังโหลดข้อมูลไอเท็มเบื้องหลัง...",
					Duration = 3,
					Icon = "database",
				})
			end)

			task.wait(1.5)

			pcall(function()
				lib:Notify({
					Title = "โหลดข้อมูลไอเท็มแล้ว",
					Content = "ฐานข้อมูลไอเท็มพร้อมใช้งานแล้ว",
					Duration = 3,
					Icon = "check-circle",
				})
			end)
		end)

		if getgenv().__FN99BringItemConnection then
			pcall(function()
				getgenv().__FN99BringItemConnection:Disconnect()
			end)
		end

		local childAdded = items.ChildAdded

		getgenv().__FN99BringItemConnection = childAdded:Connect(function(arg)
			fn14(arg.Name, arg)
		end)
	end

	RunService.Heartbeat:Wait()

	local v17 = v8:Section({
		Title = "สถานที่",
		ConfigFlagKey = "Teleport",
		Icon = "map-pin",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	v17:Button({
		Title = "วาร์ปไปกองไฟ",
		Locked = false,
		Callback = function()local I=game:GetService("Players").LocalPlayer;if I and I.Character and(I.Character:FindFirstChild("HumanoidRootPart"))then I.Character:PivotTo(CFrame.new(0,9,0));end;end,
	})

	v17:Button({
		Title = "วาร์ปไปจุดตกปลา",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map")and(workspace.Map:FindFirstChild("Landmarks"))and(workspace.Map.Landmarks:FindFirstChild("Fishing Hut"));if a and K then a.CFrame=K:GetPivot().Position and(CFrame.new(K:GetPivot().Position))or K.CFrame;elseif not K then  fn3 ("No Fishing Hut","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปอาคารสกิล",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("Skills Building"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No Skills Building","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปป้อมปราการ",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("Stronghold"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No Stronghold","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปโรงงานเครื่องมือ",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("ToolWorkshop"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No ToolWorkshop","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปจุดสังเวย",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");if not K then return  fn3 ("No Sacrifice","Map not found","warning",2);end;k=K:FindFirstChild("Landmarks");if not k then return  fn3 ("No Sacrifice","Landmarks not found","warning",2);end;K=k:FindFirstChild("Volcano");if not K then return  fn3 ("No Sacrifice","Volcano not found","warning",2);end;k=K:FindFirstChild("Functional");if not k then return  fn3 ("No Sacrifice","Functional not found","warning",2);end;K=k:FindFirstChild("Sacrifice");if not K then return  fn3 ("No Sacrifice","Sacrifice not found","warning",2);end;if a then k=if K:IsA("BasePart")then K else if K:IsA("Model")then K.PrimaryPart or(K:FindFirstChildWhichIsA("BasePart"))else nil;if k then a.CFrame=k.CFrame+Vector3.new(0,5,0);else  fn3 ("No Sacrifice","Cannot find part inside Sacrifice model","warning",2);end;end;end,
	})

	v17:Button({
		Title = "วาร์ปไปวิหารน้ำแข็ง",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("Ice Temple"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No Ice Temple","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปร้านเสื้อผ้าหิมะ",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("Snow Clothing Shop"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No Snow Clothing Shop","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปศูนย์วิจัย",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("Research Facility"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No Research Facility","Please expand map","warning",2);end;end,
	})

	v17:Button({
		Title = "วาร์ปไปด่านวิจัย",
		Locked = false,
		Callback = function()local k=game.Players.LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),workspace:FindFirstChild("Map");k=K and(K:FindFirstChild("Landmarks"))and(K.Landmarks:FindFirstChild("Research Outpost"));if a and k then a.CFrame=k.PrimaryPart and k.PrimaryPart.CFrame or(k:GetPivot());else  fn3 ("No Research Outpost","Please expand map","warning",2);end;end,
	})

	v8:Space()

	do
		local v = v8:Section({
			Title = "วาร์ปผู้เล่น",
			ConfigFlagKey = "Player",
			Icon = "users",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		local tbl2 = {}
		local dropdown = nil

		local function fn11()
			tbl2 = {}
			local v18 = ipairs
			local Players2 = game:GetService("Players")

			for _, player_ in v18(Players2:GetPlayers()) do
				table.insert(tbl2, player_.Name)
			end

			if dropdown then
				dropdown:Refresh(tbl2)
			end
		end

		fn11()
		game:GetService("Players").PlayerAdded:Connect(fn11)
		game:GetService("Players").PlayerRemoving:Connect(fn11)
		dropdown = v.Dropdown

		dropdown = dropdown(v, {
			Title = "เลือกผู้เล่น",
			Values = tbl2,
			Value = "None",
			Callback = function(I)_G.SelectedTpPlayer=I;end,
		})

		v:Button({
			Title = "วาร์ปไปหาผู้เล่นที่เลือก",
			Callback = function()local k=game:GetService("Players").LocalPlayer;local a,K=k.Character and(k.Character:FindFirstChild("HumanoidRootPart")),_G.SelectedTpPlayer and(game:GetService("Players"):FindFirstChild(_G.SelectedTpPlayer));k=K and K.Character and(K.Character:FindFirstChild("HumanoidRootPart"));if a and k then a.CFrame=k.CFrame+Vector3.new(0,3,0);else  fn3 ("Teleport","Invalid player or no character","warning",2);end;end,
		})
	end

	do
		local v = v8:Section({
			Title = "วาร์ป NPC",
			ConfigFlagKey = "NPC",
			Icon = "bot",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		local tbl2 = {}
		local dropdown = nil

		local function fn11()
			tbl2 = {}
			local characters = workspace:FindFirstChild("Characters")

			if characters then
				for _, child in ipairs(characters:GetChildren()) do
					if child:IsA("Model") and not table.find(tbl2, child.Name) then
						table.insert(tbl2, child.Name)
					end
				end
			end

			table.sort(tbl2)

			if #tbl2 == 0 then
				table.insert(tbl2, "None")
			end
		end

		local function fn12()
			fn11()

			if dropdown then
				dropdown:Refresh(tbl2)
			end
		end

		fn11()
		dropdown = v.Dropdown

		dropdown = dropdown(v, {
			Title = "เลือก NPC",
			Values = tbl2,
			Value = "None",
			Callback = function(I)_G.SelectedTpNpc=I;end,
		})

		v:Button({
			Title = "วาร์ปไปหา NPC",
			Callback = function()local k=_G.SelectedTpNpc;if not k or k=="None"then return  fn3 ("Tp to NPC","No NPC selected","warning",2);end;local a=workspace:FindFirstChild("Characters");local K=a and(a:FindFirstChild(k));local a,S=K and(K:FindFirstChild("HumanoidRootPart")or K.PrimaryPart or(K:FindFirstChildWhichIsA("BasePart"))),game.Players.LocalPlayer.Character and(game.Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart"));if S and a then S.CFrame=a.CFrame; fn3 ("Tp to NPC","Teleported to "..k,"info",2);else  fn3 ("Tp to NPC","Target NPC or part not found","warning",2);end;end,
		})

		v:Button({ Title = "รีเฟรชรายชื่อ NPC", Callback = function()
			fn12()
		end })
	end

	do
		local function fn11()
			if _G.TreePreviewParts then
				for _, treePreviewPart in ipairs(_G.TreePreviewParts) do
					treePreviewPart:Destroy()
				end
			end

			_G.TreePreviewParts = {}
		end

		local function fn12(arg)
			fn11()
			if not _G.ShowcasePlant then
				return
			end

			for _, v in ipairs(arg) do
				local part = Instance.new("Part")
				part.Size = Vector3.new(0.5, 0.5, 0.5)
				part.Shape = Enum.PartType.Ball
				part.Material = Enum.Material.Neon
				part.Color = Color3.fromRGB(0, 255, 120)
				part.Anchored = true
				part.CanCollide = false
				part.Position = Vector3.new(v.X, _G.ShapeHeight or 0, v.Z)
				part.Parent = Workspace
				table.insert(_G.TreePreviewParts, part)
			end
		end

		local function fn13()
			if not _G.ShowcasePlant then
				return
			end
			local shape = _G.Shape
			local v = getgenv().TreeShapes[shape]
			if not v then
				return
			end
			local position

			if _G.PositionsChosenShape == "Player" then
				local character = localPlayer.Character

				if character and character:FindFirstChild("HumanoidRootPart") then
					position = character.HumanoidRootPart.Position
				else
					position = Vector3.zero
				end
			elseif _G.PositionsChosenShape == "Last Planted" and _G.LastPlantPos then
				position = _G.LastPlantPos
			else
				position = Workspace:WaitForChild("Map"):WaitForChild("Campground"):WaitForChild("MainFire"):GetPivot().Position
			end

			local v18 = v(position, _G.ShapeRadius or 20, _G.ShapeSpacing or 1)
			fn12(v18)
		end
	end

	getgenv().TreeShapes = {
		Square = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)
			local num2 = tonumber(arg3)

			for i = -num, num, num2 do
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + i, 0, arg.Z - num)
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + i, 0, arg.Z + num)
			end

			for i = -num + num2, num - num2, num2 do
				tbl2[#tbl2 + 1] = Vector3.new(arg.X - num, 0, arg.Z + i)
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + num, 0, arg.Z + i)
			end

			return tbl2
		end,
		Circle = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)
			local n = math.floor(6.2831853071795862 * num / tonumber(arg3))
			local n4 = 6.2831853071795862 / n

			for i = 0, n - 1 do
				local n5 = n4 * i
				local n6 = #tbl2 + 1
				local z = arg.Z
				tbl2[n6] = Vector3.new(arg.X + num * math.cos(n5), 0, z + num * math.sin(n5))
			end

			return tbl2
		end,
		Spiral = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)
			local num2 = tonumber(arg3)
			local n = 0
			local n4 = 0

			while n < num do
				local n5 = #tbl2 + 1
				local z = arg.Z
				tbl2[n5] = Vector3.new(arg.X + n * math.cos(n4), 0, z + n * math.sin(n4))
				n4 += 0.2
				n += num2 / 6.2831853071795862
			end

			return tbl2
		end,
		Triangle = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)
			local num2 = tonumber(arg3)

			for i = -num, num, num2 do
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + i, 0, arg.Z + num)
			end

			for i = 0, num, num2 do
				tbl2[#tbl2 + 1] = Vector3.new(arg.X - num + i, 0, arg.Z + num - i)
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + num - i, 0, arg.Z + num - i)
			end

			return tbl2
		end,
		Diamond = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)

			for i = -num, num, tonumber(arg3) do
				local n = num - math.abs(i)
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + i, 0, arg.Z + n)
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + i, 0, arg.Z - n)
			end

			return tbl2
		end,
		Heart = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)

			for i = 0, 3.1415926535897931, tonumber(arg3) / 20 do
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + num * 16 * math.sin(i) ^ 3 * 0.1, 0, arg.Z + num * (13 * math.cos(i) - 5 * math.cos(2 * i) - 2 * math.cos(3 * i) - math.cos(4 * i)) * 0.1)
			end

			return tbl2
		end,
		Cross = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)

			for i = -num, num, tonumber(arg3) do
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + i, 0, arg.Z)
				tbl2[#tbl2 + 1] = Vector3.new(arg.X, 0, arg.Z + i)
			end

			return tbl2
		end,
		Star = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)
			tonumber(arg3)

			for i = 0, 9 do
				local n = i % 2 == 0 and num or num * 0.5
				local n4 = 0.62831853071795862 * i
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + n * math.cos(n4), 0, arg.Z + n * math.sin(n4))
			end

			return tbl2
		end,
		Pentagon = function(arg, arg2, arg3)
			local tbl2 = {}
			local num = tonumber(arg2)
			tonumber(arg3)

			for i = 0, 4 do
				local n = i * 1.2566370614359172
				tbl2[#tbl2 + 1] = Vector3.new(arg.X + num * math.cos(n), 0, arg.Z + num * math.sin(n))
			end

			return tbl2
		end,
	}

	do
		local flag4 = true
		local tbl2 = {}
		local tbl3 = {}

		local function createBillboardGui()
			local assets = ReplicatedStorage2:FindFirstChild("Assets")
			assets = assets and assets:FindFirstChild("Interface")
			assets = assets and assets:FindFirstChild("HealthBars")
			assets = assets and assets:FindFirstChild("HealthBar")
			if assets then
				return assets:Clone()
			end
			local billboardGui = Instance.new("BillboardGui")
			billboardGui.Name = "HealthBar"
			billboardGui.Size = UDim2.new(4, 0, 0.8, 0)
			billboardGui.AlwaysOnTop = true
			billboardGui.MaxDistance = 300
			billboardGui.LightInfluence = 0
			local imageButton = Instance.new("ImageButton")
			imageButton.Name = "HealthBar"
			imageButton.Size = UDim2.new(0.8, 0, 0.5, 0)
			imageButton.Position = UDim2.new(0.5, 0, 0.5, 0)
			imageButton.AnchorPoint = Vector2.new(0.5, 0.5)
			imageButton.BackgroundColor3 = Color3.fromRGB(43, 43, 43)
			imageButton.BorderSizePixel = 0
			imageButton.Parent = billboardGui
			local uiStroke = Instance.new("UIStroke")
			uiStroke.Color = Color3.fromRGB(20, 20, 20)
			uiStroke.Thickness = 1
			uiStroke.Parent = imageButton
			local imageButton2 = Instance.new("ImageButton")
			imageButton2.Name = "Bar"
			imageButton2.Size = UDim2.new(1, 0, 1, 0)
			imageButton2.Position = UDim2.new(0, 0, 0.5, 0)
			imageButton2.AnchorPoint = Vector2.new(0, 0.5)
			imageButton2.BackgroundColor3 = Color3.fromRGB(0, 170, 0)
			imageButton2.BorderSizePixel = 0
			imageButton2.Parent = imageButton

			for i = 1, 4 do
				local frame = Instance.new("Frame")
				frame.Name = "HealthLine"
				frame.Size = UDim2.new(0, 1, 1, 0)
				frame.Position = UDim2.new(i * 0.2, 0, 0.5, 0)
				frame.AnchorPoint = Vector2.new(0.5, 0.5)
				frame.BackgroundColor3 = Color3.fromRGB(43, 43, 43)
				frame.BorderSizePixel = 0
				frame.ZIndex = 2
				frame.Parent = imageButton
			end

			return billboardGui
		end

		local function fn11(arg, arg2)
			if not arg or not arg.Parent or not arg2 or not arg2.Parent then
				return
			end
			local attribute = arg:GetAttribute("Health")
			if not attribute then
				arg2.Enabled = false
				return
			end
			local attribute2 = arg:GetAttribute("MaxHealth") or arg:GetAttribute("_FoxnameMaxHealth")

			if not attribute2 or attribute2 <= 0 then
				arg:SetAttribute("_FoxnameMaxHealth", attribute)
				attribute2 = attribute
			end

			local hitRegisters = arg:FindFirstChild("HitRegisters")

			if hitRegisters then
				local n = 0

				for k, v in pairs(hitRegisters:GetAttributes()) do
					if type(v) == "number" and (k:sub(1, 6) == "Local_" or k:find("Damage")) then
						n += v
					end
				end

				attribute = math.max(0, attribute - n)
			end

			local n = math.clamp(attribute / attribute2, 0, 1)
			local healthBar = arg2:FindFirstChild("HealthBar")
			local bar = healthBar and healthBar:FindFirstChild("Bar")

			if bar then
				bar.Size = UDim2.new(n, 0, 1, 0)

				if n <= 0.25 then
					bar.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
				else
					bar.BackgroundColor3 = Color3.fromRGB(0, 170, 0)
				end
			end

			if attribute < attribute2 and attribute > 0 then
				arg2.Enabled = true
			else
				arg2.Enabled = false
			end
		end

		local function fn12(arg)
			if not arg or not arg:IsA("Model") then
				return
			end

			if not (arg:GetAttribute("Resource") == "Tree" or string.find(string.lower(arg.Name), "tree", 1, true)) then
				return
			end
			local trunk = arg:FindFirstChild("Trunk") or arg.PrimaryPart or arg:FindFirstChildWhichIsA("BasePart")
			if not trunk then
				return
			end

			if tbl2[arg] then
				pcall(function()
					tbl2[arg]:Destroy()
				end)

				tbl2[arg] = nil
			end

			local v = createBillboardGui()
			if not v then
				return
			end
			v.Name = "TreeCustomHealthBar"
			v.Adornee = trunk
			local half = trunk.Size.Y / 2
			local lo, hi = -half + 1, half - 1
			local offsetY = -half + 4.5
			if hi >= lo then
				offsetY = math.clamp(offsetY, lo, hi)
			else
				offsetY = 0 -- ต้นไม้เตี้ยมาก ใช้จุดกึ่งกลาง (กัน math.clamp ผิดพลาด)
			end
			v.StudsOffset = Vector3.new(0, offsetY, 0)
			v.Enabled = false
			v.Parent = trunk
			tbl2[arg] = v
			fn11(arg, v)

			local connection = arg:GetAttributeChangedSignal("Health"):Connect(function()
				if flag4 then
					fn11(arg, v)
				end
			end)

			local connection2 = arg.AncestryChanged:Connect(function(child, parent)
				if not parent then
					if tbl2[arg] then
						pcall(function()
							tbl2[arg]:Destroy()
						end)

						tbl2[arg] = nil
					end
				end
			end)

			table.insert(tbl3, connection)
			table.insert(tbl3, connection2)
		end

		local function fn13(arg)
			flag4 = arg

			for _, v in ipairs(tbl3) do
				if v and typeof(v.Disconnect) == "function" then
					v:Disconnect()
				end
			end

			table.clear(tbl3)

			for _, v in pairs(tbl2) do
				if v and v.Parent then
					pcall(function()
						v:Destroy()
					end)
				end
			end

			table.clear(tbl2)
			if not arg then
				return
			end
			local map = Workspace:FindFirstChild("Map")
			map = map and map:FindFirstChild("Foliage")

			if map then
				for _, child in ipairs(map:GetChildren()) do
					pcall(fn12, child)
				end

				local connection = map.ChildAdded:Connect(function(child)
					if flag4 then
						task.wait(0.1)
						pcall(fn12, child)
					end
				end)

				table.insert(tbl3, connection)
			end

			local connection = Workspace.DescendantAdded:Connect(function(descendant)
				if flag4 and descendant:IsA("Model") and (descendant:GetAttribute("Resource") == "Tree" or string.find(string.lower(descendant.Name), "tree", 1, true)) then
					task.wait(0.1)
					pcall(fn12, descendant)
				end
			end)

			table.insert(tbl3, connection)
		end

		v11:Space()

		v11:Section({
			Title = "ภาพต้นไม้",
			ConfigFlagKey = "Visuals",
			Icon = "eye",
			Box = true,
			BoxBorder = true,
			Opened = true,
		}):Toggle({ Title = "แถบเลือดต้นไม้", Default = true, Value = true, Callback = function(state)
		fn13(state == true)
	end })

		fn13(true)
	end

	v11:Space()

	local v18 = v11:Section({
		Title = "ตัวสร้างต้นไม้",
		ConfigFlagKey = "Settings",
		Icon = "sprout",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	v18:Space()

	_G.Shape = _G.Shape or "Circle"
	_G.ShapeSpacing = _G.ShapeSpacing or 1
	_G.ShapeRadius = _G.ShapeRadius or 20
	_G.ShapeHeight = _G.ShapeHeight or 4
	_G.PositionsChosenShape = _G.PositionsChosenShape or "Center"
	_G.PlantSpeed = _G.PlantSpeed or "Instant"

	v18:Dropdown({
		Title = "รูปทรง",
		Values = { "Square", "Circle", "Spiral", "Triangle", "Diamond", "Heart", "Cross", "Star", "Pentagon" },
		Value = "Circle",
		Callback = function(v)
			_G.Shape = v
		end,
	})

	v18:Slider({
		Title = "ระยะห่าง",
		Step = 0.1,
		Value = { Min = 0.2, Max = 10, Default = 1 },
		Callback = function(v)
			_G.ShapeSpacing = tonumber(v) or 1
		end,
	})

	v18:Slider({
		Title = "ขนาด",
		Step = 1,
		Value = { Min = 5, Max = 200, Default = 20 },
		Callback = function(v)
			_G.ShapeRadius = tonumber(v) or 20
		end,
	})

	v18:Input({
		Title = "ความสูง",
		Value = "4",
		InputIcon = "chevron-up",
		Type = "Input",
		Placeholder = "",
		Callback = function(v)
			_G.ShapeHeight = tonumber(v) or 4
		end,
	})

	v18:Dropdown({
		Title = "ความเร็ว",
		Values = { "Instant", "Fast", "Normal", "Slow" },
		Value = "Instant",
		Callback = function(I)_G.PlantSpeed=I;end,
	})

	v18:Dropdown({
		Title = "จุดเริ่มต้น",
		Values = { "Center", "Player", "Last Planted" },
		Value = "Center",
		Callback = function(v)
			_G.PositionsChosenShape = v
		end,
	})

	v18:Button({
		Title = "ปลูกต้นไม้ (ไม่จำกัด)",
		Desc = "ใช้ต้นกล้าจากไอเท็มเพื่อปลูกต้นไม้ตามรูปทรงที่เลือก",
		Callback = function()local k=nil;if _G.PositionsChosenShape=="Player"then local a= localPlayer .Character;k=if a and(a:FindFirstChild("HumanoidRootPart"))then a.HumanoidRootPart.Position else(Vector3.new(0.0,0.0,0.0));else k=if _G.PositionsChosenShape=="Last Planted"and _G.LastPlantPos then _G.LastPlantPos else  Workspace :WaitForChild("Map"):WaitForChild("Campground"):WaitForChild("MainFire"):GetPivot().Position;end;local a=getgenv().TreeShapes[_G.Shape];if not a then return;end;local K,S,l=a(k,_G.ShapeRadius or 20,_G.ShapeSpacing or 1),game:GetService("ReplicatedStorage"), Workspace :FindFirstChild("Items");a=S:WaitForChild("TempStorage");local function H()if not l then return nil;end;for t,t in pairs(l:GetChildren())do if t.Name=="Sapling"and(t:FindFirstChild("HitBox"))and(t:HasTag("Plantable"))then return t;end;end;return nil;end;local function l(t)local v,x,n,p=RaycastParams.new(), Workspace .Map:FindFirstChild("Ground"), Workspace .Map:FindFirstChild("Snow"),{};if x then table.insert(p,x);end;if n then table.insert(p,n);end;v.FilterDescendantsInstances=p;v.FilterType=Enum.RaycastFilterType.Include;v.IgnoreWater=true;p=workspace:Raycast(t+Vector3.new(0,20,0),Vector3.new(0,-80,0),v);return p and p.Position or nil;end;_G.LastPlantIdx=0;local t=0;local v=0;for x,n in ipairs(K)do local K=H();if not K then _G.LastPlantPos=Vector3.new(n.X,_G.ShapeHeight or 4,n.Z);_G.LastPlantIdx=x; fn3 ("Tree","No more saplings! Planted "..t..". Last pos saved.","warning",3);break;end;k=Vector3.new(n.X,_G.ShapeHeight or 4,n.Z);local H,n=l(k)or k,K.Parent;K.Parent=a;local k;if pcall(function()k=S.RemoteEvents.RequestPlantItem:InvokeServer(K,H);end)and k and k.Success then t+=1;_G.LastPlantPos=H;_G.LastPlantIdx=x;else v+=1;end;if _G.PlantSpeed=="Fast"then task.wait(0.02);elseif _G.PlantSpeed=="Normal"then task.wait(0.05);elseif _G.PlantSpeed=="Slow"then task.wait(0.1);end;end; fn3 ("Tree","Planted "..t.." trees"..(v>0 and", "..v.." failed"or""),"check",4);end,
	})

	_G.Speed = 27
	_G.SpeedT = false
	_G.JumpPower = 50
	_G.JumpPowerT = false
	RunService.Heartbeat:Wait()

	do
		local v = v9:Section({
			Title = "การเคลื่อนที่",
			ConfigFlagKey = "Player",
			Icon = "user",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		v:Slider({
			Title = "ตั้งความเร็วเดิน",
			Step = 1,
			Value = { Min = 27, Max = 430, Default = 27 },
			Callback = function(I)_G.Speed=I;end,
		})

		v:Toggle({
			Title = "ความเร็วเดินอัตโนมัติ",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				_G.SpeedT = state
				local g = getgenv()
				g.__FN99SpeedRun = (g.__FN99SpeedRun or 0) + 1
				local run = g.__FN99SpeedRun
				local plr = game:GetService("Players").LocalPlayer
				local function hum()
					return plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
				end

				if state then
					local h = hum()
					if h and g.__FN99OrigWalkSpeed == nil then
						g.__FN99OrigWalkSpeed = h.WalkSpeed
					end
					task.spawn(function()
						while _G.SpeedT and getgenv().__FN99SpeedRun == run do
							local h2 = hum()
							if h2 then
								h2.WalkSpeed = _G.Speed
							end
							task.wait()
						end
					end)
				else
					local h = hum()
					if h and g.__FN99OrigWalkSpeed then
						h.WalkSpeed = g.__FN99OrigWalkSpeed
					end
					g.__FN99OrigWalkSpeed = nil
				end
			end,
		})

		v:Slider({
			Title = "ตั้งแรงกระโดด",
			Step = 1,
			Value = { Min = 27, Max = 320, Default = 50 },
			Callback = function(k)_G.JumpPower=k;if not _G.JumpPowerT then return;end;k= localPlayer .Character;if k and(k:FindFirstChildOfClass("Humanoid"))then local I=k:FindFirstChildOfClass("Humanoid");if I.UseJumpPower then I.JumpPower=_G.JumpPower;else I.JumpHeight=_G.JumpPower;end;end;end,
		})

		v:Toggle({
			Title = "แรงกระโดดอัตโนมัติ",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				_G.JumpPowerT = state
				local g = getgenv()
				local plr = game:GetService("Players").LocalPlayer

				if g.__FN99JumpConn then
					g.__FN99JumpConn:Disconnect()
					g.__FN99JumpConn = nil
				end

				local function getHum()
					return plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
				end
				local function apply(h)
					if not h then
						return
					end
					if g.__FN99OrigJump == nil then
						g.__FN99OrigJump = { UseJumpPower = h.UseJumpPower, Value = h.UseJumpPower and h.JumpPower or h.JumpHeight }
					end
					if h.UseJumpPower then
						h.JumpPower = _G.JumpPower
					else
						h.JumpHeight = _G.JumpPower
					end
				end

				if state then
					apply(getHum())
					g.__FN99JumpConn = plr.CharacterAdded:Connect(function(c)
						local h = c:WaitForChild("Humanoid", 10)
						task.wait(0.05)
						if _G.JumpPowerT then
							apply(h)
						end
					end)
				else
					local h, o = getHum(), g.__FN99OrigJump
					if h and o then
						if h.UseJumpPower then
							h.JumpPower = o.UseJumpPower and o.Value or 50
						else
							h.JumpHeight = (not o.UseJumpPower) and o.Value or 7.2
						end
					end
					g.__FN99OrigJump = nil
				end
			end,
		})

		local localPlayer3 = game.Players.LocalPlayer
		local UserInputService = game:GetService("UserInputService")
		local currentCamera = workspace.CurrentCamera
		local character = localPlayer3.Character or localPlayer3.CharacterAdded:Wait()
		local humanoid = character:WaitForChild("Humanoid")
		local humanoidRootPart = character:WaitForChild("HumanoidRootPart")
		local flag4 = false

		if UserInputService then
			flag4 = table.find({ Enum.Platform.Android, Enum.Platform.IOS }, UserInputService:GetPlatform()) ~= nil
		end

		local tbl2 = { f = 0, b = 0, l = 0, r = 0 }

		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end

			if _G.SetSpeedFly and type(_G.SetSpeedFly) == "number" then
				if input.KeyCode == Enum.KeyCode.W then
					tbl2.f = _G.SetSpeedFly
				elseif input.KeyCode == Enum.KeyCode.S then
					tbl2.b = -_G.SetSpeedFly
				elseif input.KeyCode == Enum.KeyCode.A then
					tbl2.l = -_G.SetSpeedFly
				elseif input.KeyCode == Enum.KeyCode.D then
					tbl2.r = _G.SetSpeedFly
				end
			end
		end)

		UserInputService.InputEnded:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end

			if input.KeyCode == Enum.KeyCode.W then
				tbl2.f = 0
			elseif input.KeyCode == Enum.KeyCode.S then
				tbl2.b = 0
			elseif input.KeyCode == Enum.KeyCode.A then
				tbl2.l = 0
			elseif input.KeyCode == Enum.KeyCode.D then
				tbl2.r = 0
			end
		end)

		_G.SetSpeedFly = 100
		_G.StartFly = false
		local tbl3 = { Active = false, PreviousPlatformStand = false, Velocity = nil, Gyro = nil }

		Fly = function(startFly)
			_G.StartFly = startFly

			do
				local c = localPlayer3.Character
				if c then
					humanoid = c:FindFirstChildOfClass("Humanoid") or humanoid
					humanoidRootPart = c:FindFirstChild("HumanoidRootPart") or humanoidRootPart
				end
			end

			if not _G.StartFly then
				if not tbl3.Active then
					return
				end

				if tbl3.Velocity and tbl3.Velocity.Parent then
					tbl3.Velocity:Destroy()
				end

				if tbl3.Gyro and tbl3.Gyro.Parent then
					tbl3.Gyro:Destroy()
				end

				humanoid.PlatformStand = tbl3.PreviousPlatformStand == true
				tbl3.Active = false
				tbl3.Velocity = nil
				tbl3.Gyro = nil
				return
			end

			if not tbl3.Active then
				tbl3.Active = true
				tbl3.PreviousPlatformStand = humanoid.PlatformStand
			end

			while _G.StartFly do
				if tbl3.Velocity and tbl3.Velocity.Parent and tbl3.Gyro and tbl3.Gyro.Parent then
					local velocity = tbl3.Velocity
					local gyro = tbl3.Gyro
					velocity.MaxForce = Vector3.new(9e9, 9e9, 9e9)
					gyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
					humanoid.PlatformStand = true
					gyro.CFrame = CFrame.new(humanoidRootPart.Position, humanoidRootPart.Position + currentCamera.CFrame.LookVector)
					local vector

					if flag4 then
						local moveVector = require(localPlayer3.PlayerScripts:WaitForChild("PlayerModule"):WaitForChild("ControlModule")):GetMoveVector()
						vector = Vector3.zero

						if moveVector.Magnitude > 0 then
							vector = (currentCamera.CFrame.RightVector * moveVector.X + currentCamera.CFrame.LookVector * -moveVector.Z) * _G.SetSpeedFly
						end
					else
						vector = currentCamera.CFrame.LookVector * (tbl2.f + tbl2.b) + currentCamera.CFrame.RightVector * (tbl2.r + tbl2.l)
					end

					velocity.Velocity = vector
				else
					local bodyVelocity = Instance.new("BodyVelocity")
					local bodyGyro = Instance.new("BodyGyro")
					bodyVelocity.Name = "VelocityHandler"
					bodyVelocity.Parent = humanoidRootPart
					bodyVelocity.MaxForce = Vector3.zero
					bodyVelocity.Velocity = Vector3.zero
					bodyGyro.Name = "GyroHandler"
					bodyGyro.Parent = humanoidRootPart
					bodyGyro.MaxTorque = Vector3.zero
					bodyGyro.P = 1000
					bodyGyro.D = 50
					tbl3.Velocity = bodyVelocity
					tbl3.Gyro = bodyGyro
				end

				task.wait()
			end
		end

		v:Slider({
			Title = "ตั้งความเร็วบิน",
			Step = 1,
			Value = { Min = 30, Max = 500, Default = 100 },
			Callback = function(I)_G.SetSpeedFly=I;end,
		})

		v:Toggle({ Title = "เปิดโหมดบิน", Type = "Toggle", Default = false, Callback = function(I)Fly(I);end })
		v:Toggle({
			Title = "ทะลุสิ่งกีดขวาง",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				local genv3 = getgenv()
				_G.Noclip = state
				if genv3.__FN99NoclipConn then
					genv3.__FN99NoclipConn:Disconnect()
					genv3.__FN99NoclipConn = nil
				end
				if state then
					genv3.__FN99NoclipConn = RunService.Stepped:Connect(function()
						local char = localPlayer.Character
						if char then
							for _, part in ipairs(char:GetDescendants()) do
								if part:IsA("BasePart") then
									part.CanCollide = false
								end
							end
						end
					end)
				end
			end,
		})
	end

	v10:Space()

	do
		local v = v10:Section({
			Title = "กับดักผู้เล่น",
			ConfigFlagKey = "Trap",
			Icon = "skull",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		v:Paragraph({
			Title = "วิธีใช้",
			Desc = "ต้องมีกับดักหมีจึงจะใช้ได้ วางไว้ใกล้ ๆ แล้วเลือกผู้เล่นและเปิดใช้งาน",
			Image = "info",
			ImageSize = 20,
			Locked = false,
		})

		v:Space()
		local tbl2 = {}
		local v19 = ipairs
		local Players2 = game:GetService("Players")

		for _, player_ in v19(Players2:GetPlayers()) do
			table.insert(tbl2, player_.Name)
		end

		v:Dropdown({
			Title = "เลือกผู้เล่น ",
			Values = tbl2,
			Value = "None",
			Callback = function(I)_G.PlayersTrollChoseCharacter=I;end,
		})

		v:Toggle({
			Title = "สังหารผู้เล่น",
			Type = "Toggle",
			Default = false,
			Callback = function(I)_G.AutoTrapPlayers=I;if not I then return;end;task.spawn(function()while _G.AutoTrapPlayers do local I=game.Players[_G.PlayersTrollChoseCharacter];local k=I and I.Character and(I.Character:FindFirstChild("HumanoidRootPart"));if not k then task.wait(0.5);continue;end;for a,a in ipairs(workspace:GetDescendants())do if a.Name=="Bear Trap"and(a:IsA("Model"))and a.PrimaryPart and a.Parent.Name=="Structures"then local K=a.PrimaryPart;if K then pcall(function()sethiddenproperty(K,"NetworkOwnershipRule",Enum.NetworkOwnership.Manual);end);getgenv().Network=getgenv().Network or{BaseParts={},Velocity=Vector3.new(14,14,14)};if not table.find(getgenv().Network.BaseParts,K)then table.insert(getgenv().Network.BaseParts,K);end;a:PivotTo(k.CFrame*CFrame.new(0,0,-1));task.wait(0.05);game.ReplicatedStorage.RemoteEvents.RequestStartDraggingItem:FireServer(a);I=a:FindFirstChildWhichIsA("ProximityPrompt",true);if I then fireproximityprompt(I);end;task.wait(0.05);game.ReplicatedStorage.RemoteEvents.StopDraggingItem:FireServer(a);table.remove(getgenv().Network.BaseParts,table.find(getgenv().Network.BaseParts,K));pcall(function()sethiddenproperty(K,"NetworkOwnershipRule",Enum.NetworkOwnership.Automatic);end);end;end;end;task.wait(0.1);end;end);end,
		})
	end

	v10:Space()

	v10:Section({
		Title = "สนุก",
		ConfigFlagKey = "Fun",
		Icon = "sparkles",
		Box = true,
		BoxBorder = true,
		Opened = true,
	}):Paragraph({ Title = "เร็ว ๆ นี้", Desc = "กำลังจะมาเร็ว ๆ นี้", Icon = "lock", Locked = true })

	v10:Space()

	do
		local v = v10:Section({
			Title = "โลกและประสิทธิภาพ",
			ConfigFlagKey = "Others",
			Icon = "ellipsis",
			Box = true,
			BoxBorder = true,
			Opened = true,
		})

		v:Space()

		v:Button({
			Title = "ซ่อนต้นไม้ใหญ่",
			Callback = function()local k=workspace:FindFirstChild("Map")and(workspace.Map:FindFirstChild("Foliage"));if not k then return;end;local a=0;for K,K in ipairs(k:GetChildren())do if K.Name=="TreeBig1"or K.Name=="TreeBig2"or K.Name=="TreeBig3"then K:Destroy();a+=1;end;end; fn3 ("Hide Big Trees",a.." big trees removed.","check",3);end,
		})

		local tbl2 = { "Anvil Base", "Anvil Back", "Anvil Front" }

		v:Button({
			Title = "นำทั่งตีเหล็กไปที่โรงงาน",
			Callback = function()task.spawn(function()local k=workspace.Map.Landmarks.ToolWorkshop_MeteorShower:FindFirstChild("Functional");local a=k and(k:FindFirstChild("AnvilHologram"));if not a then k=workspace.Map.Landmarks.ToolWorkshop:FindFirstChild("Functional");a=k and(k:FindFirstChild("AnvilHologram"));end;if not a then warn("Kh\195\180ng t\195\172m th\225\186\165y AnvilHologram \225\187\159 c\225\186\163 hai khu v\225\187\177c, \196\145\225\187\163i ho\225\186\183c ki\225\187\131m tra map...");repeat task.wait(0.5);k=workspace.Map.Landmarks.ToolWorkshop_MeteorShower:FindFirstChild("Functional");a=k and(k:FindFirstChild("AnvilHologram"));if not a then k=workspace.Map.Landmarks.ToolWorkshop:FindFirstChild("Functional");a=k and(k:FindFirstChild("AnvilHologram"));end;until a;end;for K,S in ipairs( tbl2 )do k=workspace.Items:FindFirstChild(S);if k and(k:IsA("Model"))and k.PrimaryPart then local S=k.PrimaryPart;pcall(function()sethiddenproperty(S,"NetworkOwnershipRule",Enum.NetworkOwnership.Manual);end);getgenv().Network=getgenv().Network or{BaseParts={},Velocity=Vector3.new(14,14,14)};if not table.find(getgenv().Network.BaseParts,S)then table.insert(getgenv().Network.BaseParts,S);end;S.CFrame=a.CFrame+Vector3.new(0,20,0);task.wait(0.05); ReplicatedStorage3 .RemoteEvents.RequestStartDraggingItem:FireServer(k);task.wait(0.05); ReplicatedStorage3 .RemoteEvents.StopDraggingItem:FireServer(k);K=table.find(getgenv().Network.BaseParts,S);if K then table.remove(getgenv().Network.BaseParts,K);end;pcall(function()sethiddenproperty(S,"NetworkOwnershipRule",Enum.NetworkOwnership.Automatic);end);end;end;end);end,
		})

		game:GetService("Lighting")

		local function fn11(arg)
			for _, descendant in ipairs(arg:GetDescendants()) do
				if descendant:IsA("Decal") or descendant:IsA("Texture") then
					descendant:Destroy()
				elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Trail") or descendant:IsA("Fire") or descendant:IsA("Smoke") or descendant:IsA("Light") then
					descendant.Enabled = false
				elseif descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui") or descendant:IsA("SurfaceLight") then
					descendant:Destroy()
				elseif descendant:IsA("MeshPart") then
					descendant.TextureID = ""
					descendant.Reflectance = 0
					descendant.Material = Enum.Material.Plastic
					descendant.Color = Color3.fromRGB(127, 127, 127)
				elseif descendant:IsA("UnionOperation") or descendant:IsA("Part") then
					descendant.Material = Enum.Material.Plastic
					descendant.Color = Color3.fromRGB(127, 127, 127)
					descendant.Reflectance = 0
				end
			end
		end

		v:Toggle({
			Title = "โหมดคลีนสุด",
			Desc = "ลบพื้นผิว อนุภาค เงา ภูมิประเทศ และเครื่องประดับ เพื่อเพิ่ม FPS (ปิดแล้วไม่คืนค่า ต้องเข้าเซิร์ฟเวอร์ใหม่)",
			Default = false,
			Callback = function(state)
				if not state then
					return
				end
				pcall(function()
					fn11(workspace)
				end)
				pcall(function()
					local lighting = game:GetService("Lighting")
					lighting.GlobalShadows = false
					lighting.FogEnd = 9e9
				end)
				pcall(function()
					workspace.Terrain.Decoration = false
				end)
			end,
		})

		v:Toggle({
			Title = "สว่างเต็มที่",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				local lighting = game:GetService("Lighting")
				local genv3 = getgenv()
				_G.FullBright = state
				if state then
					genv3.__FN99LightingBackup = genv3.__FN99LightingBackup or {
						Brightness = lighting.Brightness,
						GlobalShadows = lighting.GlobalShadows,
						Ambient = lighting.Ambient,
						OutdoorAmbient = lighting.OutdoorAmbient,
					}
					task.spawn(function()
						while _G.FullBright do
							lighting.Brightness = 2
							lighting.GlobalShadows = false
							lighting.Ambient = Color3.fromRGB(178, 178, 178)
							lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
							task.wait(0.5)
						end
					end)
				else
					local b = genv3.__FN99LightingBackup
					if b then
						for k, v in pairs(b) do
							pcall(function()
								lighting[k] = v
							end)
						end
						genv3.__FN99LightingBackup = nil
					end
				end
			end,
		})

		v:Toggle({
			Title = "ไม่มีหมอก",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				_G.NoFog = state
				local g = getgenv()
				g.__FN99FogRun = (g.__FN99FogRun or 0) + 1
				local run = g.__FN99FogRun
				g.__FN99FogHidden = g.__FN99FogHidden or {}

				if state then
					task.spawn(function()
						while _G.NoFog and getgenv().__FN99FogRun == run do
							local map = workspace:FindFirstChild("Map")
							local boundaries = map and map:FindFirstChild("Boundaries")
							if boundaries then
								for _, part in ipairs(boundaries:GetChildren()) do
									if not part:IsA("Model") then
										table.insert(g.__FN99FogHidden, { Part = part, Parent = boundaries })
										part.Parent = nil
									end
								end
							end
							task.wait(1)
						end
					end)
				else
					-- ปิดแล้วคืนชิ้นส่วนกลับที่เดิม
					for _, entry in ipairs(g.__FN99FogHidden) do
						pcall(function()
							if entry.Part and entry.Parent and entry.Parent.Parent then
								entry.Part.Parent = entry.Parent
							end
						end)
					end
					g.__FN99FogHidden = {}
				end
			end,
		})

		_G.AntiVoid = false
		_G.AntiVoidY = -150
		local connection = nil

		local function fn12()
			if connection then
				connection:Disconnect()
				connection = nil
			end
		end

		local function fn13()
			fn12()

			local lastSafe = nil
			connection = RunService.Heartbeat:Connect(function()
				local char = localPlayer.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if not root then
					return
				end
				if root.Position.Y > (_G.AntiVoidY or -150) then
					lastSafe = root.CFrame
				elseif lastSafe then
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = lastSafe + Vector3.new(0, 5, 0)
				end
			end)
		end

		v:Toggle({
			Title = "กันตกโลก",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				_G.AntiVoid = state
				if state then
					fn13()
				else
					fn12()
				end
			end,
		})

		v:Toggle({
			Title = "กดโต้ตอบทันที",
			Type = "Toggle",
			Default = false,
			Callback = function(state)
				local genv3 = getgenv()
				_G.InstantPrompt = state
				if genv3.__FN99PromptConn then
					genv3.__FN99PromptConn:Disconnect()
					genv3.__FN99PromptConn = nil
				end
				local function apply(p)
					if p:IsA("ProximityPrompt") then
						if p:GetAttribute("__FN99Hold") == nil then
							p:SetAttribute("__FN99Hold", p.HoldDuration)
						end
						p.HoldDuration = 0
					end
				end
				if state then
					for _, d in ipairs(workspace:GetDescendants()) do
						apply(d)
					end
					genv3.__FN99PromptConn = workspace.DescendantAdded:Connect(apply)
				else
					for _, d in ipairs(workspace:GetDescendants()) do
						if d:IsA("ProximityPrompt") then
							local h = d:GetAttribute("__FN99Hold")
							if h ~= nil then
								d.HoldDuration = h
								d:SetAttribute("__FN99Hold", nil)
							end
						end
					end
				end
			end,
		})

		_G.UnlockFullMap = false
		local genv = getgenv()
		genv.__FN99MapStreamRunId = genv.__FN99MapStreamRunId or 0

		local function fn14(arg, arg2)
			local ok, result = pcall(function()
				return gethiddenproperty(workspace, arg)
			end)

			return ok and tonumber(result) or arg2
		end

		if genv.__FN99OriginalStreamingTargetRadius == nil then
			local StreamingTargetRadius = fn14("StreamingTargetRadius", 1024)
			genv.__FN99OriginalStreamingTargetRadius = StreamingTargetRadius >= 4096 and 1024 or StreamingTargetRadius
		end

		if genv.__FN99OriginalStreamingMinRadius == nil then
			local StreamingMinRadius = fn14("StreamingMinRadius", 64)
			genv.__FN99OriginalStreamingMinRadius = StreamingMinRadius >= 4096 and 64 or StreamingMinRadius
		end

		if genv.__FN99OriginalStreamingEnabled == nil then
			genv.__FN99OriginalStreamingEnabled = true
		end

		if genv.__FN99OriginalStreamOutBehavior == nil then
			genv.__FN99OriginalStreamOutBehavior = Enum.StreamOutBehavior.Opportunistic
		end

		if genv.__FN99OriginalStreamingIntegrityMode == nil then
			genv.__FN99OriginalStreamingIntegrityMode = Enum.StreamingIntegrityMode.PauseOutsideLoadedArea
		end

		local function fn15(arg, arg2)
			if type(sethiddenproperty) ~= "function" then
				return false
			end

			local ok = pcall(function()
				sethiddenproperty(workspace, "StreamingTargetRadius", arg)
			end)

			local ok2 = pcall(function()
				sethiddenproperty(workspace, "StreamingMinRadius", arg2)
			end)

			return ok and ok2
		end

		local function fn16(arg)
			if type(sethiddenproperty) ~= "function" then
				return false
			end

			return pcall(function()
				sethiddenproperty(workspace, "StreamingEnabled", arg)
			end)
		end

		local function fn17(arg, arg2)
			local ok = pcall(function()
				sethiddenproperty(workspace, "StreamOutBehavior", arg)
			end)

			local ok2 = pcall(function()
				sethiddenproperty(workspace, "StreamingIntegrityMode", arg2)
			end)

			return ok and ok2
		end

		local function fn18()
			local items2 = workspace:FindFirstChild("Items")
			if not items2 then
				return 0
			end
			local n = 0

			for _, child in ipairs(items2:GetChildren()) do
				local isModel = child:IsA("Model")
				local primaryPart

				if isModel then
					primaryPart = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart", true)
				else
					primaryPart = isModel
				end

				primaryPart = primaryPart or child:IsA("BasePart") and child

				if primaryPart then
					n += 1
				end
			end

			return n
		end

		local function fn19()
			local v19 = ipairs
			local fN99MapPinConnections = genv.__FN99MapPinConnections or {}

			for _, fN99MapPinConnection in v19(fN99MapPinConnections) do
				pcall(function()
					fN99MapPinConnection:Disconnect()
				end)
			end

			genv.__FN99MapPinConnections = {}
		end

		local function fn20()
			fn19()
			local fN99MapPinConnections = {}
			genv.__FN99MapPinConnections = fN99MapPinConnections

			local function fn21(descendant)
				if descendant:IsA("Model") then
					pcall(function()
						descendant.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
					end)
				end
			end

			local v19 = ipairs
			local tbl3 = {}
			local map = workspace:FindFirstChild("Map")
			local structures = workspace:FindFirstChild("Structures")
			local v20 = workspace
			local findFirstChild = v20.FindFirstChild
			tbl3[1] = map
			tbl3[2] = structures

			do
				local values = table.pack(findFirstChild(v20, "Items"))
				table.move(values, 1, values.n, 3, tbl3)
			end

			for _, v21 in v19(tbl3) do
				if v21 then
					fN99MapPinConnections[#fN99MapPinConnections + 1] = v21.DescendantAdded:Connect(fn21)
					local n = 0

					for _, descendant in ipairs(v21:GetDescendants()) do
						fn21(descendant)
						n += 1

						if n % 1000 == 0 then
							task.wait()
						end
					end
				end
			end
		end

		local function fn21()
			if type(getgc) ~= "function" or not debug or type(debug.getupvalues) ~= "function" then
				return false
			end
			local v19 = nil
			local v20 = nil

			for _, v21 in ipairs(getgc(true)) do
				if type(v21) == "function" then
					local ok, result = pcall(debug.info, v21, "n")

					if ok and (result == "UncoverTilesAroundPlayer" or result == "UpdateRow") then
						local ok2, result2 = pcall(debug.info, v21, "s")

						if ok2 and string.find(tostring(result2), "MapDrawClient", 1, true) then
							if result ~= "UncoverTilesAroundPlayer" then
								v20 = v21
							else
								v19 = v21
							end
						end
					end
				end

				if not (v19 and v20) then
					continue
				end
				break
			end

			if not v19 or not v20 then
				return false
			end
			local v21 = debug.getupvalues(v19)
			local v22 = v21 and v21[4]
			v21 = v21 and v21[5]
			if type(v22) ~= "table" then
				return false
			end
			local tbl3 = {}

			for k, v23 in pairs(v22) do
				if type(v23) == "table" then
					for k2, v24 in pairs(v23) do
						if v24 == "Fog" then
							v23[k2] = "Discovered"
							tbl3[k] = true
							local flag4 = type(v21) == "table" and v21[k] and v21[k][k2]

							if type(flag4) == "table" then
								for _, v25 in pairs(flag4) do
									if typeof(v25) == "Instance" and v25:IsA("GuiObject") then
										v25.Visible = true
									end
								end
							end
						end
					end
				end
			end

			local n = 0

			for k in pairs(tbl3) do
				pcall(v20, k)
				n += 1

				if n % 8 == 0 then
					task.wait()
				end
			end

			return true
		end

		v:Toggle({
			Title = "ขยายแผนที่",
			Default = false,
			Callback = function(state)
				_G.UnlockFullMap = state
				local genv3 = getgenv()
				if state then
					if not fn15(8192, 4096) then
						fn3("ขยายแผนที่", "ตัวรันสคริปต์ไม่รองรับฟังก์ชันนี้", "triangle-alert", 3)
					end
				else
					fn15(genv3.__FN99OriginalStreamingTargetRadius or 1024, genv3.__FN99OriginalStreamingMinRadius or 64)
				end
			end,
		})
		local Players2 = game:GetService("Players")
		local VirtualUser = game:GetService("VirtualUser")
		local localPlayer3 = Players2.LocalPlayer
		_G.AntiAFK = false

		v:Toggle({
			Title = "กันหลุดเมื่อ AFK",
			Default = false,
			Callback = function(k)_G.AntiAFK=k;if getgenv().AntiAFKConnection then getgenv().AntiAFKConnection:Disconnect();getgenv().AntiAFKConnection=nil;end;if k then local k=getconnections or get_signal_cons;if k then for a,a in pairs(k( localPlayer3 .Idled))do if a.Disable then a:Disable();elseif a.Disconnect then a:Disconnect();end;end;end;getgenv().AntiAFKConnection= localPlayer3 .Idled:Connect(function()if not _G.AntiAFK then return;end; VirtualUser :CaptureController(); VirtualUser :ClickButton2(Vector2.new());end);end;end,
		})

		_G.LastPlantPos = nil
		_G.LastPlantIdx = 0

		-- ===== SEI Hub extras (วางก่อน fn23) =====
		do
			-- ---------------------- ตัวกันพัง (แก้ error index nil with 'Section') ----------------------
			-- ถ้าชื่อแท็บในไฟล์ RVX ไม่ใช่ v6/v9/v10 ให้แก้ 3 บรรทัดนี้ให้ตรงกับชื่อตัวแปรแท็บของไฟล์ RVX
			local tabMain   = v6   -- แท็บ "หลัก"
			local tabPlayer = v9   -- แท็บ "ผู้เล่น"
			local tabMisc   = v10  -- แท็บ "อื่นๆ"

			-- ถ้าแท็บไหนหาไม่เจอ ให้ย้ายไปใช้แท็บที่มีอยู่แทน (ปุ่มจะไปรวมอยู่แท็บเดียวกัน แต่ไม่พัง)
			tabMain = tabMain or tabPlayer or tabMisc
			tabPlayer = tabPlayer or tabMain
			tabMisc = tabMisc or tabMain

			if not tabMain then
				warn("[RVX Hub] 99night.lua: ไม่พบแท็บ v6/v9/v10 -- วางบล็อกนี้หลังบรรทัดที่สร้างแท็บ หรือแก้ชื่อ tabMain/tabPlayer/tabMisc ด้านบน")
				return
			end

			local Players = game:GetService("Players")
			local UserInputService = game:GetService("UserInputService")
			local TeleportService = game:GetService("TeleportService")
			local genv = getgenv and getgenv() or _G

			-- ตัวแปรที่ยืมจากไฟล์ RVX ถ้าไม่มีให้สร้างเอง
			local Workspace = Workspace or game:GetService("Workspace")
			local ReplicatedStorage = ReplicatedStorage or game:GetService("ReplicatedStorage")
			local RunService = RunService or game:GetService("RunService")
			local localPlayer = localPlayer or Players.LocalPlayer
			local fn3 = fn3 or function(title, text)
				print("[RVX Hub]", title, text)
			end

			-- ---------------------------- ตัวช่วย ----------------------------
			local function getHRP()
				local c = localPlayer.Character
				return c and c:FindFirstChild("HumanoidRootPart")
			end

			local function getHum()
				local c = localPlayer.Character
				return c and c:FindFirstChildOfClass("Humanoid")
			end

			local function notify(title, text, icon, dur)
				fn3(title, text, icon or "info", dur or 3)
			end

			local function newRun(key)
				genv[key] = (genv[key] or 0) + 1
				return genv[key]
			end

			local function isRun(key, id)
				return genv[key] == id
			end

			local function turnOff(ref)
				if not ref then return end
				pcall(function()
					if ref.Set then
						ref:Set(false)
					elseif ref.SetValue then
						ref:SetValue(false)
					end
				end)
			end

			local function walk(root, path)
				local node = root
				for _, name in ipairs(path) do
					node = node and node:FindFirstChild(name)
				end
				return node
			end

			local function getCF(obj)
				if not obj then return nil end
				if obj:IsA("Model") then return obj:GetPivot() end
				if obj:IsA("BasePart") then return obj.CFrame end
				local p = obj:FindFirstChildWhichIsA("BasePart", true)
				return p and p.CFrame
			end

			local function getFireCF()
				local fire = walk(Workspace, { "Map", "Campground", "MainFire" })
				return fire and getCF(fire) or CFrame.new(0, 9, 0)
			end

			-- หาไอเท็มในกระเป๋า / แถบถือ / มือ ตามชื่อ
			local function hasToolNamed(keyword)
				local places = {
					localPlayer:FindFirstChild("Inventory"),
					localPlayer:FindFirstChild("Backpack"),
					localPlayer.Character,
				}
				for i = 1, 3 do
					local place = places[i]
					if place then
						for _, t in ipairs(place:GetChildren()) do
							if string.find(t.Name, keyword) then
								return true
							end
						end
					end
				end
				return false
			end

			-- ดึงไอเท็มไปวางที่ตำแหน่งที่ต้องการ (ใช้รีโมตเดียวกับระบบนำของ)
			local function pullItemToCF(item, cf)
				if not (item and item.Parent) then return end
				local remotes = ReplicatedStorage:FindFirstChild("RemoteEvents")
				local startDrag = remotes and remotes:FindFirstChild("RequestStartDraggingItem")
				local stopDrag = remotes and remotes:FindFirstChild("StopDraggingItem")
				if not (startDrag and stopDrag) then return end
				pcall(function() startDrag:FireServer(item) end)
				task.wait(0.05)
				pcall(function() item:PivotTo(cf * CFrame.new(0, 30, 0)) end)
				task.wait(0.05)
				pcall(function() stopDrag:FireServer(item) end)
			end

			-- ======================= แท็บ หลัก : ต่อสู้เสริม =======================
			local combat = tabMain:Section({
				Title = "ตัดไม้และเอาตัวรอด (เสริม)",
				Icon = "shield",
				Box = true,
				BoxBorder = true,
				Opened = true,
			})

			local chopTpRef
			chopTpRef = combat:Toggle({
				Title = "วาร์ปตัดไม้อัตโนมัติ",
				Desc = "วาร์ปไปตัดต้นไม้เล็กทีละต้น แล้วกลับจุดเดิมเมื่อปิด (ต้องถือขวานไว้ในมือ)",
				Flag = "SEI_ChopTP",
				Default = false,
				Callback = function(state)
					_G.SEIChopTP = state
					local id = newRun("__SEI_ChopTPRun")
					if not state then return end

					task.spawn(function()
						local function alive()
							return _G.SEIChopTP and isRun("__SEI_ChopTPRun", id)
						end

						local startHrp = getHRP()
						local startCF = startHrp and startHrp.CFrame
						local stop = false

						while alive() and not stop do
							local hrp = getHRP()
							local foliage = walk(Workspace, { "Map", "Foliage" })
							if not (hrp and foliage) then
								task.wait(0.5)
								continue
							end

							for _, tree in ipairs(foliage:GetChildren()) do
								if not alive() then break end
								local trunk = tree:FindFirstChild("Trunk")
								local hp = tree:GetAttribute("Health")
								if tree.Name == "Small Tree" and trunk and hp and hp > 0 then
									hrp = getHRP()
									if not hrp then break end
									hrp.CFrame = trunk.CFrame * CFrame.new(0, 0, -3)
									task.wait(0.1)

									local lastHp, same = hp, 0
									while alive() do
										local cur = tree:GetAttribute("Health")
										if not cur or cur <= 0 then break end
										if cur == lastHp then
											same = same + 1
										else
											same = 0
											lastHp = cur
										end
										if same >= 5 then break end

										if type(_G.__FN99MeleeHit) ~= "function" then
											notify("ตัดไม้อัตโนมัติ", "ไม่พบระบบตีของเกม", "triangle-alert", 4)
											stop = true
											break
										end
										local _, reason = _G.__FN99MeleeHit(tree)
										if reason == "noremote" or reason == "notool" then
											notify("วาร์ปตัดไม้", "ถือขวานไว้ในมือก่อน", "triangle-alert", 3)
											stop = true
											break
										end
										task.wait(0.2)
									end
									if stop then break end
								end
							end
							task.wait(0.1)
						end

						if stop and isRun("__SEI_ChopTPRun", id) then
							_G.SEIChopTP = false
							turnOff(chopTpRef)
						end
						local h = getHRP()
						if h and startCF then
							h.CFrame = startCF
						end
					end)
				end,
			})

			_G.SEISafeHP = 50

			combat:Slider({
				Title = "เลือดต่ำกว่าเท่าไหร่ให้วาร์ปหนี",
				Flag = "SEI_SafeHP_Value",
				Step = 1,
				Value = { Min = 10, Max = 100, Default = 50 },
				Callback = function(v)
					_G.SEISafeHP = tonumber(v) or 50
				end,
			})

			combat:Toggle({
				Title = "เซฟชีวิตเมื่อเลือดต่ำ",
				Desc = "เลือดต่ำกว่าค่าที่ตั้ง วาร์ปกลับกองไฟทันที",
				Flag = "SEI_SafeHP",
				Default = false,
				Callback = function(state)
					_G.SEIAutoSafe = state
					local id = newRun("__SEI_SafeRun")
					if not state then return end

					task.spawn(function()
						while _G.SEIAutoSafe and isRun("__SEI_SafeRun", id) do
							local hum, hrp = getHum(), getHRP()
							if hum and hrp and hum.Health > 0 and hum.Health < (_G.SEISafeHP or 50) then
								hrp.CFrame = getFireCF() * CFrame.new(0, 5, 0)
								task.wait(1)
							end
							task.wait(0.2)
						end
					end)
				end,
			})

			-- ======================= แท็บ ผู้เล่น : เสริม =======================
			local playerExtra = tabPlayer:Section({
				Title = "ตัวละคร (เสริม)",
				Icon = "user",
				Box = true,
				BoxBorder = true,
				Opened = true,
			})

			playerExtra:Toggle({
				Title = "กระโดดไม่จำกัด",
				Desc = "กระโดดซ้ำกลางอากาศได้เรื่อย ๆ",
				Flag = "SEI_InfJump",
				Default = false,
				Callback = function(state)
					if genv.__SEI_InfJumpConn then
						genv.__SEI_InfJumpConn:Disconnect()
						genv.__SEI_InfJumpConn = nil
					end
					if state then
						genv.__SEI_InfJumpConn = UserInputService.JumpRequest:Connect(function()
							local h = getHum()
							if h then
								h:ChangeState(Enum.HumanoidStateType.Jumping)
							end
						end)
					end
				end,
			})

			local originalTrans = {}
			local invisRef

			local function setInvisible(state)
				if genv.__SEI_InvisConn then
					genv.__SEI_InvisConn:Disconnect()
					genv.__SEI_InvisConn = nil
				end

				if state then
					originalTrans = {}
					local char = localPlayer.Character
					if char then
						for _, part in ipairs(char:GetDescendants()) do
							if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
								originalTrans[part] = part.Transparency
								part.Transparency = 0.5
							end
						end
					end

					genv.__SEI_InvisConn = RunService.Heartbeat:Connect(function()
						local hrp, hum = getHRP(), getHum()
						if hrp and hum then
							local originalCF = hrp.CFrame
							local originalOffset = hum.CameraOffset
							local targetCF = originalCF * CFrame.new(0, -200, 0)
							local localOffset = targetCF:ToObjectSpace(CFrame.new(originalCF.Position)).Position

							hrp.CFrame = targetCF
							hum.CameraOffset = localOffset
							RunService.RenderStepped:Wait()
							if hrp.Parent and hum.Parent then
								hrp.CFrame = originalCF
								hum.CameraOffset = originalOffset
							end
						end
					end)
				else
					for part, value in pairs(originalTrans) do
						if part.Parent then
							part.Transparency = value
						end
					end
					originalTrans = {}
				end
			end

			invisRef = playerExtra:Toggle({
				Title = "ล่องหน",
				Desc = "ตัวโปร่งแสงและซ่อนตำแหน่งจากผู้เล่นอื่น (ตายแล้วจะปิดเอง)",
				Flag = "SEI_Invis",
				Default = false,
				Callback = function(state)
					setInvisible(state)
				end,
			})

			if genv.__SEI_InvisCharConn then
				genv.__SEI_InvisCharConn:Disconnect()
			end
			genv.__SEI_InvisCharConn = localPlayer.CharacterAdded:Connect(function()
				setInvisible(false)
				turnOff(invisRef)
			end)

			-- ======================= แท็บ อื่นๆ : มองทะลุ (ESP) =======================
			local espSection = tabMisc:Section({
				Title = "มองทะลุ (ESP)",
				Icon = "eye",
				Box = true,
				BoxBorder = true,
				Opened = true,
			})

			local guiRoot = (gethui and gethui()) or game:GetService("CoreGui")
			local espFolders = {}

			local function getFolder(name)
				if espFolders[name] and espFolders[name].Parent then
					return espFolders[name]
				end
				local f = Instance.new("Folder")
				f.Name = name
				f.Parent = guiRoot
				espFolders[name] = f
				return f
			end

			local function runESP(flag, folderName, getTargets, color, zIndex, sizeOf)
				local runKey = "__SEI_Run_" .. flag
				local id = newRun(runKey)
				local folder = getFolder(folderName)

				task.spawn(function()
					local boxes = {}
					while _G[flag] and isRun(runKey, id) do
						local ok, targets = pcall(getTargets)
						if not ok or type(targets) ~= "table" then
							targets = {}
						end

						for inst, part in pairs(targets) do
							local box = boxes[inst]
							if not box or not box.Parent then
								box = Instance.new("BoxHandleAdornment")
								box.AlwaysOnTop = true
								box.ZIndex = zIndex
								box.Transparency = 0.5
								box.Color3 = color
								box.Size = sizeOf(part)
								box.Parent = folder
								boxes[inst] = box
							end
							box.Adornee = part
						end

						for inst, box in pairs(boxes) do
							if not targets[inst] then
								box:Destroy()
								boxes[inst] = nil
							end
						end

						task.wait(0.5)
					end

					for _, box in pairs(boxes) do
						box:Destroy()
					end
				end)
			end

			espSection:Toggle({
				Title = "มองเห็นผู้เล่นอื่น",
				Desc = "แสดงกรอบบนตัวผู้เล่นคนอื่น",
				Flag = "SEI_ESPPlayer",
				Default = false,
				Callback = function(state)
					_G.SEIESPPlayer = state
					if not state then return end
					runESP("SEIESPPlayer", "SEI_ESP_Players", function()
						local t = {}
						for _, p in ipairs(Players:GetPlayers()) do
							if p ~= localPlayer and p.Character then
								local r = p.Character:FindFirstChild("HumanoidRootPart")
								if r then
									t[p] = r
								end
							end
						end
						return t
					end, Color3.fromRGB(168, 85, 247), 10, function()
						return Vector3.new(2, 5, 1)
					end)
				end,
			})

			espSection:Toggle({
				Title = "มองเห็นมอนสเตอร์",
				Desc = "แสดงกรอบสีแดงบนมอนสเตอร์ทั้งหมด",
				Flag = "SEI_ESPMonster",
				Default = false,
				Callback = function(state)
					_G.SEIESPMonster = state
					if not state then return end
					runESP("SEIESPMonster", "SEI_ESP_Monsters", function()
						local t = {}
						local chars = Workspace:FindFirstChild("Characters")
						if chars then
							for _, m in ipairs(chars:GetChildren()) do
								if m:IsA("Model")
									and m ~= localPlayer.Character
									and not Players:GetPlayerFromCharacter(m)
									and (m:HasTag("NPC") or m:FindFirstChildOfClass("Humanoid"))
									and not m:GetAttribute("Dead") then
									local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
									if r then
										t[m] = r
									end
								end
							end
						end
						return t
					end, Color3.fromRGB(255, 0, 0), 10, function()
						return Vector3.new(3, 5, 3)
					end)
				end,
			})

			espSection:Toggle({
				Title = "มองเห็นต้นไม้เล็ก",
				Desc = "แสดงกรอบสีเขียวบนต้นไม้เล็กที่ตัดได้",
				Flag = "SEI_ESPTree",
				Default = false,
				Callback = function(state)
					_G.SEIESPTree = state
					if not state then return end
					runESP("SEIESPTree", "SEI_ESP_Trees", function()
						local t = {}
						local foliage = walk(Workspace, { "Map", "Foliage" })
						if foliage then
							for _, tree in ipairs(foliage:GetChildren()) do
								if tree.Name == "Small Tree" then
									local trunk = tree:FindFirstChild("Trunk")
									local hp = tree:GetAttribute("Health")
									if trunk and hp and hp > 0 then
										t[tree] = trunk
									end
								end
							end
						end
						return t
					end, Color3.fromRGB(0, 255, 0), 9, function(part)
						return part.Size * 1.2
					end)
				end,
			})

			-- ======================= แท็บ อื่นๆ : ฮาโลวีน 2026 =======================
			local halloween = tabMisc:Section({
				Title = "ฮาโลวีน 2026",
				Icon = "ghost",
				Box = true,
				BoxBorder = true,
				Opened = true,
			})

			local scytheRef
			scytheRef = halloween:Toggle({
				Title = "รับเคียวฮาโลวีนอัตโนมัติ",
				Desc = "วาร์ปไปที่เคียวของ Happy แล้วกดรับให้เอง เสร็จแล้วกลับจุดเดิม",
				Flag = "SEI_Scythe",
				Default = false,
				Callback = function(state)
					_G.SEIAutoScythe = state
					local id = newRun("__SEI_ScytheRun")
					if not state then return end

					task.spawn(function()
						if hasToolNamed("Scythe") then
							notify("ฮาโลวีน 2026", "มีเคียวอยู่ในตัวแล้ว", "check", 4)
							_G.SEIAutoScythe = false
							turnOff(scytheRef)
							return
						end

						local startHrp = getHRP()
						local startCF = startHrp and startHrp.CFrame

						while _G.SEIAutoScythe and isRun("__SEI_ScytheRun", id) do
							local hrp = getHRP()
							local quest = walk(Workspace, { "Map", "Landmarks", "Help Happy Halloween", "Functional", "StartQuest", "Happy's Scythe" })
							local prompt = quest and walk(quest, { "ScytheHandle", "ProximityAttachment", "ProximityInteraction" })

							if hrp and quest and prompt then
								prompt.HoldDuration = 0
								local handle = quest:FindFirstChild("ScytheHandle")
								local targetPos
								if handle and handle:IsA("BasePart") then
									targetPos = handle.Position
								else
									local cf = getCF(quest)
									targetPos = cf and cf.Position
								end

								if targetPos then
									hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
									task.wait(0.3)
									if fireproximityprompt then
										fireproximityprompt(prompt)
									else
										prompt:InputHoldBegin()
										task.wait(0.1)
										prompt:InputHoldEnd()
									end
									task.wait(0.5)

									if hasToolNamed("Scythe") then
										_G.SEIAutoScythe = false
										notify("ฮาโลวีน 2026", "ได้รับเคียวแล้ว!", "check", 5)
										turnOff(scytheRef)
									end
								else
									task.wait(1)
								end
							else
								task.wait(1)
							end
						end

						local h = getHRP()
						if h and startCF then
							h.CFrame = startCF
						end
					end)
				end,
			})

			-- จำชิ้นส่วนของ Happy ที่หาเจอแล้ว ไม่ต้องบินหาใหม่
			genv.__SEI_HappyParts = genv.__SEI_HappyParts or {}

			local happyRef
			happyRef = halloween:Toggle({
				Title = "ช่วย Happy ฮาโลวีนอัตโนมัติ",
				Desc = "ทำเควสทุกขั้นตอน: เริ่มเควส หาชิ้นส่วนร่าง ประกอบ วาง Torso และ Pumpkin ที่ Cart (ต้องมีเคียวก่อน)",
				Flag = "SEI_HelpHappy",
				Default = false,
				Callback = function(state)
					_G.SEIAutoHappy = state
					local id = newRun("__SEI_HappyRun")
					if not state then return end

					local function alive()
						return _G.SEIAutoHappy and isRun("__SEI_HappyRun", id)
					end

					local partNames = { ["Happy's Left Arm"] = true, ["Happy's Left Leg"] = true, ["Happy's Right Leg"] = true }

					local function scanParts()
						local found = {}
						local itemsF = Workspace:FindFirstChild("Items")
						if itemsF then
							for _, item in ipairs(itemsF:GetChildren()) do
								if partNames[item.Name] then
									table.insert(found, item)
								end
							end
						end
						return found
					end

					local function runHappy()
						local hrp = getHRP()
						if not hrp then return end

						-- 1) ต้องมีเคียวก่อน
						if not hasToolNamed("Scythe") then
							notify("ช่วย Happy", "ยังไม่มีเคียว! เปิด 'รับเคียวฮาโลวีนอัตโนมัติ' ก่อน", "triangle-alert", 5)
							return
						end

						-- 2) เริ่มเควส (ถ้า StartQuest ยังอยู่ = ยังไม่เคยรับ)
						local startQuest = walk(Workspace, { "Map", "Landmarks", "Help Happy Halloween", "Functional", "StartQuest" })
						if startQuest then
							local cf = getCF(startQuest)
							if cf then
								hrp.CFrame = cf * CFrame.new(0, 3, 0)
								task.wait(0.5)
							end
							pcall(function()
								ReplicatedStorage:WaitForChild("RemoteEvents", 5):WaitForChild("RequestStartHelpHappyQuest", 5):FireServer()
							end)
							task.wait(0.5)
							notify("ช่วย Happy", "เริ่มเควสแล้ว กำลังหาชิ้นส่วน...", "info", 3)
						else
							notify("ช่วย Happy", "เควสเริ่มไปแล้ว ทำต่อ...", "info", 3)
						end

						-- 3) หาชิ้นส่วน 3 ชิ้น (ใช้ที่จำไว้ก่อน)
						local cache = genv.__SEI_HappyParts
						local parts = {}
						if #cache >= 3 then
							local valid = true
							for _, p in ipairs(cache) do
								if not (p and p.Parent) then
									valid = false
									break
								end
							end
							if valid then
								parts = cache
							else
								genv.__SEI_HappyParts = {}
							end
						end
						if #parts < 3 then
							parts = scanParts()
						end

						if #parts < 3 then
							notify("ช่วย Happy", "ยังหาชิ้นส่วนไม่ครบ กำลังบินหา...", "info", 3)
							local origin = hrp.Position
							local searching = true
							while searching and alive() do
								for radius = 40, 1500, 40 do
									if not searching or not alive() then break end
									for angle = 0, 360, 20 do
										if not alive() then searching = false break end
										local a = math.rad(angle)
										hrp = getHRP()
										if not hrp then return end
										hrp.CFrame = CFrame.new(
											origin.X + math.cos(a) * radius,
											origin.Y + 60,
											origin.Z + math.sin(a) * radius
										)
										task.wait(0.05)
										parts = scanParts()
										if #parts >= 3 then
											searching = false
											break
										end
									end
								end
								if searching and alive() then
									origin = hrp.Position
								end
							end
						end

						if #parts < 3 or not alive() then return end
						genv.__SEI_HappyParts = parts
						notify("ช่วย Happy", "เจอครบ 3 ชิ้น! วาร์ปไปประกอบ...", "check", 3)

						-- 4) ประกอบที่ RebuildHalloweenGuy
						local rebuild = walk(Workspace, { "Map", "Landmarks", "Help Happy Halloween", "Functional", "RebuildHalloweenGuy" })
						local rebuildCF = getCF(rebuild)
						if rebuildCF then
							hrp = getHRP()
							if not hrp then return end
							hrp.CFrame = rebuildCF * CFrame.new(0, 5, 0)
							task.wait(0.5)
							for _, part in ipairs(parts) do
								if not alive() then return end
								pullItemToCF(part, rebuildCF)
								task.wait(0.3)
							end
						end
						task.wait(1)

						-- 5) รอ Happy's Torso แล้วนำไปวางที่ Cart
						local torso
						local waited = 0
						while not torso and waited < 20 and alive() do
							local itemsF = Workspace:FindFirstChild("Items")
							torso = itemsF and itemsF:FindFirstChild("Happy's Torso")
							if not torso then
								task.wait(1)
								waited = waited + 1
							end
						end

						if not torso then
							notify("ช่วย Happy", "ไม่พบ Happy's Torso ภายใน 20 วินาที", "triangle-alert", 5)
							return
						end

						local cart = walk(Workspace, { "Map", "Landmarks", "HappyHalloweenPlot5", "Functional", "Cart" })
						local cartCF = getCF(cart)
						if not cartCF then
							notify("ช่วย Happy", "ไม่พบ Cart", "triangle-alert", 5)
							return
						end

						hrp = getHRP()
						if not hrp then return end
						hrp.CFrame = cartCF * CFrame.new(0, 5, 0)
						task.wait(0.5)
						pullItemToCF(torso, cartCF)
						task.wait(0.5)

						-- 6) นำ Pumpkin ทั้งหมดไปวางที่ Cart
						local itemsF = Workspace:FindFirstChild("Items")
						if itemsF then
							for _, item in ipairs(itemsF:GetChildren()) do
								if not alive() then return end
								if string.find(item.Name, "Pumpkin") then
									local itemCF = getCF(item)
									if itemCF then
										hrp = getHRP()
										if hrp then
											hrp.CFrame = itemCF * CFrame.new(0, 3, 0)
										end
										task.wait(0.15)
									end
									pullItemToCF(item, cartCF)
									task.wait(0.3)
								end
							end
						end

						hrp = getHRP()
						if hrp then
							hrp.CFrame = cartCF * CFrame.new(0, 5, 0)
						end
						notify("ช่วย Happy", "เสร็จแล้ว! วางของครบที่ Cart", "check", 5)
					end

					task.spawn(function()
						local ok, err = pcall(runHappy)
						if not ok then
							warn("[99Nights] HelpHappy:", err)
						end
						if isRun("__SEI_HappyRun", id) then
							_G.SEIAutoHappy = false
							turnOff(happyRef)
						end
					end)
				end,
			})

			-- ======================= แท็บ อื่นๆ : ระบบเสริม =======================
			local misc = tabMisc:Section({
				Title = "ระบบเสริมอื่น ๆ",
				Icon = "wrench",
				Box = true,
				BoxBorder = true,
				Opened = true,
			})

			_G.SEIPlantDelay = 0.6

			misc:Slider({
				Title = "หน่วงเวลาปลูกต้นกล้า (วินาที)",
				Flag = "SEI_PlantDelay",
				Step = 0.05,
				Value = { Min = 0.1, Max = 2, Default = 0.6 },
				Callback = function(v)
					_G.SEIPlantDelay = tonumber(v) or 0.6
				end,
			})

			misc:Toggle({
				Title = "ปลูกต้นกล้าอัตโนมัติ",
				Desc = "ปลูกต้นกล้าที่อยู่ในแมพลงใต้เท้าไปเรื่อย ๆ",
				Flag = "SEI_AutoPlant",
				Default = false,
				Callback = function(state)
					_G.SEIAutoPlant = state
					local id = newRun("__SEI_PlantRun")
					if not state then return end

					task.spawn(function()
						while _G.SEIAutoPlant and isRun("__SEI_PlantRun", id) do
							local hrp = getHRP()
							local itemsF = Workspace:FindFirstChild("Items")
							local plantRemote = walk(ReplicatedStorage, { "RemoteEvents", "RequestPlantItem" })

							if hrp and itemsF and plantRemote then
								local sapling
								for _, item in ipairs(itemsF:GetChildren()) do
									if item:IsA("Model") and string.find(item.Name, "Sapling") then
										sapling = item
										break
									end
								end
								if sapling then
									local pos = hrp.Position
									pcall(function()
										plantRemote:InvokeServer(sapling, Vector3.new(pos.X, pos.Y - 3, pos.Z))
									end)
								end
							end
							task.wait(_G.SEIPlantDelay or 0.6)
						end
					end)
				end,
			})

			misc:Button({
				Title = "เข้าเซิร์ฟเวอร์เดิมใหม่ (Rejoin)",
				Desc = "ออกแล้วกลับเข้าห้องเดิมทันที",
				Callback = function()
					local ok = pcall(function()
						TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, localPlayer)
					end)
					if not ok then
						pcall(function()
							TeleportService:Teleport(game.PlaceId, localPlayer)
						end)
					end
				end,
			})

			misc:Button({
				Title = "รีเซ็ตตัวละคร (ตาย)",
				Desc = "ลดเลือดเหลือ 0 เพื่อเกิดใหม่ทันที",
				Callback = function()
					local h = getHum()
					if h then
						h.Health = 0
					end
				end,
			})
		end

		local function fn23()
			tostring(json.name or "")
			local v19 = nil

			local function fn24(arg)
				local match = tostring(arg or ""):match("^%s*(.-)%s*$")
				if match == "" or match == "-- no configs --" or match == str then
					return nil
				end

				if match:find("[\\/:*?\"<>|]") then
					return nil
				end
				return match
			end

			local function fn25()
				if not configManager then
					return {}
				end

				local ok, result = pcall(function()
					return configManager:AllConfigs()
				end)

				if not ok or type(result) ~= "table" then
					return {}
				end
				local tbl3 = {}

				for _, v20 in ipairs(result) do
					if v20 ~= str then
						table.insert(tbl3, v20)
					end
				end

				table.sort(tbl3)
				return tbl3
			end

			local function fn26()
				if not v19 then
					return
				end
				local tbl3 = fn25()

				if #tbl3 == 0 then
					tbl3 = { "-- no configs --" }
				end

				v19:Refresh(tbl3)
			end

			local v20 = v12:Section({ Title = "คอนฟิก", Icon = "database", Box = true, BoxBorder = true, Opened = true })

			if not configManager then
				v20:Paragraph({
					Title = "ใช้คอนฟิกไม่ได้",
					Desc = "WindUI เวอร์ชันนี้ไม่รองรับ ConfigManager",
					Image = "triangle-alert",
					ImageSize = 34,
				})
			else
				local cfgName = ""
				local cfgSelected = nil

				local function getConfig(name)
					local ok, cfg = pcall(function()
						return configManager:CreateConfig(name)
					end)
					return ok and cfg or nil
				end

				v20:Input({ Title = "ชื่อคอนฟิก", Placeholder = "พิมพ์ชื่อคอนฟิก...", Callback = function(text)
					cfgName = tostring(text or "")
				end })
				v20:Button({ Title = "สร้างคอนฟิก", Icon = "file-plus-2", Callback = function()
					local name = fn24(cfgName)
					if not name then
						fn3("คอนฟิก", "ชื่อคอนฟิกไม่ถูกต้อง", "triangle-alert", 3)
						return
					end
					local cfg = getConfig(name)
					if cfg and pcall(function() cfg:Save() end) then
						cfgSelected = name
						local list = fn25()
						v19:Refresh(#list > 0 and list or { "-- no configs --" })
						pcall(function() v19:Select(name) end)
						fn3("คอนฟิก", "สร้างคอนฟิก " .. name .. " แล้ว", "check", 3)
					else
						fn3("คอนฟิก", "สร้างคอนฟิกไม่สำเร็จ", "triangle-alert", 3)
					end
				end })
				local tbl3 = fn25()

				if #tbl3 == 0 then
					tbl3 = { "-- no configs --" }
				end

				v19 = v20:Dropdown({ Title = "เลือกคอนฟิก", Values = tbl3, Value = tbl3[1], Callback = function(v)
					cfgSelected = fn24(v)
				end })
				cfgSelected = fn24(tbl3[1])

				v20:Button({ Title = "โหลดคอนฟิก", Icon = "download", Callback = function()
					if not cfgSelected then
						fn3("คอนฟิก", "ยังไม่ได้เลือกคอนฟิก", "triangle-alert", 3)
						return
					end
					local cfg = getConfig(cfgSelected)
					if cfg and pcall(function() cfg:Load() end) then
						fn3("คอนฟิก", "โหลด " .. cfgSelected .. " แล้ว", "check", 3)
					else
						fn3("คอนฟิก", "โหลดคอนฟิกไม่สำเร็จ", "triangle-alert", 3)
					end
				end })
				v20:Button({ Title = "เขียนทับคอนฟิก", Icon = "save", Callback = function()
					if not cfgSelected then
						fn3("คอนฟิก", "ยังไม่ได้เลือกคอนฟิก", "triangle-alert", 3)
						return
					end
					local cfg = getConfig(cfgSelected)
					if cfg and pcall(function() cfg:Save() end) then
						fn3("คอนฟิก", "บันทึกทับ " .. cfgSelected .. " แล้ว", "check", 3)
					else
						fn3("คอนฟิก", "บันทึกคอนฟิกไม่สำเร็จ", "triangle-alert", 3)
					end
				end })
				v20:Button({ Title = "ลบคอนฟิก", Icon = "trash-2", Callback = function()
					if not cfgSelected then
						fn3("คอนฟิก", "ยังไม่ได้เลือกคอนฟิก", "triangle-alert", 3)
						return
					end
					local ok = pcall(function()
						if configManager.DeleteConfig then
							configManager:DeleteConfig(cfgSelected)
						else
							getConfig(cfgSelected):Delete()
						end
					end)
					if ok then
						fn3("คอนฟิก", "ลบ " .. cfgSelected .. " แล้ว", "check", 3)
						cfgSelected = nil
						local list = fn25()
						v19:Refresh(#list > 0 and list or { "-- no configs --" })
					else
						fn3("คอนฟิก", "ลบคอนฟิกไม่สำเร็จ", "triangle-alert", 3)
					end
				end })
				v20:Button({ Title = "รีเฟรชรายการคอนฟิก", Icon = "refresh-cw", Callback = function()
					local list = fn25()
					v19:Refresh(#list > 0 and list or { "-- no configs --" })
				end })
			end

			v12:Space()
			local settingsInterface = fn9(v12:Section({ Title = "หน้าต่างเมนู", Icon = "panel-top", Box = true, BoxBorder = true, Opened = true }), "Settings_Interface")

			settingsInterface:Keybind({
				Title = "ปุ่มเปิด/ปิดเมนู",
				Flag = "Settings_UIToggleKey",
				Value = "RightShift",
				Callback = function(key)
					local code = key
					if type(key) == "string" then
						code = Enum.KeyCode[key]
					end
					if code then
						pcall(function()
							v2:SetToggleKey(code)
						end)
					end
				end,
			})

			settingsInterface:Slider({
				Title = "ขนาดเมนู",
				Desc = "ค่าเริ่มต้น: 0.9",
				Flag = "Settings_UIScale09",
				Value = { Min = 0.65, Max = 1.15, Default = n3 },
				Step = 0.05,
				Callback = function(value)
					pcall(function()
						v2:SetUIScale(tonumber(value) or n3)
					end)
				end,
			})

			settingsInterface:Toggle({
				Title = "การแจ้งเตือน",
				Flag = "Settings_Notifications",
				Value = true,
				Callback = function(state)
					getgenv().__FN99Notifications = state == true
				end,
			})

			settingsInterface:Button({ Title = "จัดหน้าต่างกลางจอ", Icon = "scan", Callback = function()
				pcall(function()
					if v2.Center then
						v2:Center()
					elseif v2.UIElements and v2.UIElements.Main then
						v2.UIElements.Main.AnchorPoint = Vector2.new(0.5, 0.5)
						v2.UIElements.Main.Position = UDim2.new(0.5, 0, 0.5, 0)
					end
				end)
			end })
			v12:Space()
			local settingsAppearance = fn9(v12:Section({ Title = "รูปลักษณ์", Icon = "palette", Box = true, BoxBorder = true, Opened = true }), "Settings_Appearance")
			local tbl3 = {}

			for k in pairs(lib:GetThemes()) do
				table.insert(tbl3, k)
			end

			table.sort(tbl3)

			settingsAppearance:Dropdown({
				Title = "เลือกธีม",
				Flag = "Settings_SelectedTheme",
				Values = tbl3,
				Value = theme,
				Callback = function(value)
					theme = value
				end,
			})

			settingsAppearance:Button({ Title = "ใช้ธีม", Callback = function()
				pcall(function()
					lib:SetTheme(theme)
				end)
			end })

			settingsAppearance:Input({
				Title = "ID / ลิงก์พื้นหลัง",
				Flag = "Settings_BackgroundImage",
				Value = str3,
				Placeholder = "ID ไฟล์ หรือลิงก์รูป https://",
				Callback = function(text)
					str3 = tostring(text or "")
					local image = str3
					if image:match("^%d+$") then
						image = "rbxassetid://" .. image
					end
					pcall(function()
						v2:SetBackgroundImage(image)
					end)
				end,
			})

			settingsAppearance:Slider({
				Title = "ความโปร่งใสพื้นหลัง",
				Desc = "0 คือทึบ และ 1 คือโปร่งใสทั้งหมด",
				Flag = "Settings_BackgroundTransparency",
				Value = { Min = 0, Max = 1, Default = n2 },
				Step = 0.1,
				Callback = function(value)
					n2 = tonumber(value) or n2
					pcall(function()
						v2:SetBackgroundImageTransparency(n2)
					end)
				end,
			})

			settingsAppearance:Button({ Title = "คืนค่าพื้นหลังเริ่มต้น", Icon = "rotate-ccw", Callback = function()
				str3 = ""
				pcall(function()
					v2:SetBackgroundImage("")
				end)
			end })
			v12:Space()

			v12:Section({ Title = "เกี่ยวกับ", Icon = "circle-help", Box = true, Opened = true }):Paragraph({
				Title = "99 Nights in the Forest",
				Desc = [[เวอร์ชันปรับปรุงใหม่
คอนฟิก: WindUI/99NightsInTheForest/config
การตั้งค่า: Foxname_99Nights/WindowPrefs.json]],
				Image = "info",
				ImageSize = 34,
			})
		end

		fn23()
		fn7()

		if type(fn10) == "function" then
			fn10(true)
		end

		local function fn24()
			if type(fn12) == "function" then
				fn12()
			end

			local genv2 = getgenv and getgenv() or _G
			genv2.Fn_Running = false
			genv2.fn_running = false
		end

	end
		print("[99Nights] สร้างเมนูครบทั้งหมดแล้ว")
	end, function(e)
		return debug.traceback(tostring(e), 2)
	end)

	if not okBody then
		warn("[99Nights] ERROR: " .. tostring(errBody))
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", {
				Title = "99 Nights ผิดพลาด",
				Text = tostring(errBody):sub(1, 200),
				Duration = 30,
			})
		end)
	end
	end)
end

return NineNight
end)()
return RVXPort.run(__RVX_MODULE, "99 Nights")
