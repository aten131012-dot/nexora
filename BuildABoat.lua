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
-- RVX Hub | Build A Boat For Treasure module
-- Ported from the supplied PBR HUB BABFT script.
-- UI is adapted to the RVX Hub Window/WindUI interface.

local Module = {}

function Module.Init(Window, WindUI)
    if not Window or type(Window.Tab) ~= "function" then
        warn("[RVX Hub] BABFT: RVX Window/Tab API unavailable")
        return false
    end

    local Players = game:GetService("Players")
    local TeleportService = game:GetService("TeleportService")
    local CoreGui = game:GetService("CoreGui")
    local Workspace = game:GetService("Workspace")
    local RunService = game:GetService("RunService")

    local LP = Players.LocalPlayer
    if not LP then
        return false
    end

    local Config = getgenv().BABFT_Config or {
        AutoFarm = false,
        BypassWater = false,
        AutoGodMode = false,
        AutoClaim = true,
    }
    getgenv().BABFT_Config = Config

    local alive = true
    local connections = {}

    local function notify(title, content, duration)
        pcall(function()
            WindUI:Notify({
                Title = tostring(title or "BABFT"),
                Content = tostring(content or ""),
                Duration = duration or 2,
            })
        end)
    end

    -- Invisible support platform used by the original farm logic.
    local Platform = Instance.new("Part")
    Platform.Name = "RVX_BABFT_FarmPlatform"
    Platform.Size = Vector3.new(10, 1, 10)
    Platform.Anchored = true
    Platform.CanCollide = true
    Platform.Transparency = 1
    Platform.Parent = Workspace

    local function GetRoot()
        local char = LP.Character or LP.CharacterAdded:Wait()
        return char and char:FindFirstChild("HumanoidRootPart")
    end

    local function GetHumanoid()
        local char = LP.Character or LP.CharacterAdded:Wait()
        return char and char:FindFirstChildOfClass("Humanoid")
    end

    local function MovePlatformTo(targetCFrame)
        if Platform and Platform.Parent then
            Platform.CFrame = targetCFrame - Vector3.new(0, 3, 0)
        end
    end

    -- Farm statistics state
    local StatsGui
    local StatsFrame
    local StatsRuntime
    local StatsRate
    local StatsStatus
    local StatsClose
    local StatsStartTime = 0
    local StatsStartGold = nil
    local StatsLastGold = nil
    local StatsGoldPerHour = 0

    local function cleanup()
        if not alive then return end
        alive = false
        Config.AutoFarm = false
        Config.AutoClaim = false

        for _, connection in ipairs(connections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(connections)

        if Platform then
            pcall(function() Platform:Destroy() end)
        end
        if StatsGui then
            pcall(function() StatsGui:Destroy() end)
            StatsGui = nil
        end
    end

    -- Floating iPhone-style farm statistics panel.
    -- It is shown only while Auto Farm is enabled and does not replace the RVX UI.
    local GOLD_NAMES = {
        gold = true,
        coins = true,
        coin = true,
        money = true,
        cash = true,
        treasure = true,
    }

    local function findGoldValue()
        -- BABFT normally exposes currency in player-side values/leaderstats.
        -- Search the whole LocalPlayer tree so nested value folders are also detected.
        local preferred = {
            LP:FindFirstChild("leaderstats"),
            LP:FindFirstChild("Data"),
            LP:FindFirstChild("Stats"),
            LP:FindFirstChild("PlayerData"),
        }

        for _, container in ipairs(preferred) do
            if container then
                local direct = container:FindFirstChild("Gold")
                if direct and (direct:IsA("IntValue") or direct:IsA("NumberValue")) then
                    return direct
                end
                for _, obj in ipairs(container:GetDescendants()) do
                    if (obj:IsA("IntValue") or obj:IsA("NumberValue")) and GOLD_NAMES[string.lower(obj.Name)] then
                        return obj
                    end
                end
            end
        end

        for _, obj in ipairs(LP:GetDescendants()) do
            if (obj:IsA("IntValue") or obj:IsA("NumberValue")) and GOLD_NAMES[string.lower(obj.Name)] then
                return obj
            end
        end

        return nil
    end

    local function formatNumber(n)
        n = tonumber(n) or 0
        local sign = n < 0 and "-" or ""
        n = math.abs(n)
        if n >= 1e9 then return sign .. string.format("%.2fB", n / 1e9) end
        if n >= 1e6 then return sign .. string.format("%.2fM", n / 1e6) end
        if n >= 1e3 then return sign .. string.format("%.1fK", n / 1e3) end
        return sign .. tostring(math.floor(n + 0.5))
    end

    local function formatTime(seconds)
        seconds = math.max(0, math.floor(seconds or 0))
        local h = math.floor(seconds / 3600)
        local m = math.floor((seconds % 3600) / 60)
        local sec = seconds % 60
        return string.format("%02d:%02d:%02d", h, m, sec)
    end

    local function createStatsWindow()
        if StatsGui and StatsGui.Parent then return end

        StatsGui = Instance.new("ScreenGui")
        StatsGui.Name = "RVX_BABFT_FarmStats"
        StatsGui.ResetOnSpawn = false
        StatsGui.IgnoreGuiInset = true
        StatsGui.DisplayOrder = 999
        local parentGui
        pcall(function()
            if typeof(gethui) == "function" then
                parentGui = gethui()
            end
        end)
        parentGui = parentGui or CoreGui
        pcall(function() StatsGui.Parent = parentGui end)
        if not StatsGui.Parent then
            StatsGui.Parent = LP:WaitForChild("PlayerGui")
        end

        StatsFrame = Instance.new("Frame")
        StatsFrame.Name = "StatsCard"
        StatsFrame.Size = UDim2.fromOffset(255, 132)
        StatsFrame.Position = UDim2.new(1, -275, 0, 82)
        StatsFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
        StatsFrame.BackgroundTransparency = 0.08
        StatsFrame.BorderSizePixel = 0
        StatsFrame.Parent = StatsGui
        Instance.new("UICorner", StatsFrame).CornerRadius = UDim.new(0, 18)

        local stroke = Instance.new("UIStroke", StatsFrame)
        stroke.Color = Color3.fromRGB(255, 255, 255)
        stroke.Transparency = 0.82
        stroke.Thickness = 1

        local title = Instance.new("TextLabel")
        title.BackgroundTransparency = 1
        title.Position = UDim2.fromOffset(14, 9)
        title.Size = UDim2.new(1, -54, 0, 22)
        title.Font = Enum.Font.GothamSemibold
        title.Text = "Farm Statistics"
        title.TextColor3 = Color3.fromRGB(245, 245, 245)
        title.TextSize = 13
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Parent = StatsFrame

        local dot = Instance.new("Frame")
        dot.Size = UDim2.fromOffset(7, 7)
        dot.Position = UDim2.new(1, -30, 0, 17)
        dot.BackgroundColor3 = Color3.fromRGB(95, 220, 135)
        dot.BorderSizePixel = 0
        dot.Parent = StatsFrame
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        StatsClose = Instance.new("TextButton")
        StatsClose.BackgroundTransparency = 1
        StatsClose.Size = UDim2.fromOffset(28, 28)
        StatsClose.Position = UDim2.new(1, -33, 0, 4)
        StatsClose.Text = "×"
        StatsClose.Font = Enum.Font.GothamMedium
        StatsClose.TextColor3 = Color3.fromRGB(170, 170, 175)
        StatsClose.TextSize = 20
        StatsClose.Parent = StatsFrame
        StatsClose.Activated:Connect(function()
            if StatsGui then StatsGui.Enabled = false end
        end)

        local function makeLabel(y, default)
            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Position = UDim2.fromOffset(14, y)
            label.Size = UDim2.new(1, -28, 0, 22)
            label.Font = Enum.Font.GothamMedium
            label.Text = default
            label.TextColor3 = Color3.fromRGB(205, 205, 212)
            label.TextSize = 12
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.Parent = StatsFrame
            return label
        end

        StatsRate = makeLabel(39, "Gold / Hour     --")
        StatsRuntime = makeLabel(66, "Runtime             00:00:00")
        StatsStatus = makeLabel(93, "Status               Waiting...")
        StatsStatus.TextColor3 = Color3.fromRGB(155, 155, 165)
    end

    local function resetStats()
        local value = findGoldValue()
        StatsStartTime = os.clock()
        StatsStartGold = value and tonumber(value.Value) or nil
        StatsLastGold = StatsStartGold
        StatsGoldPerHour = 0

        if StatsRate then
            StatsRate.Text = StatsStartGold and "Gold / Hour     0" or "Gold / Hour     detecting..."
        end
        if StatsRuntime then
            StatsRuntime.Text = "Runtime             00:00:00"
        end
        if StatsStatus then
            StatsStatus.Text = StatsStartGold and "Status               Farming..." or "Status               Finding Gold..."
        end
    end

    local function showStats()
        createStatsWindow()
        resetStats()
        if StatsGui then StatsGui.Enabled = true end
    end

    local function hideStats()
        if StatsGui then StatsGui.Enabled = false end
    end

    task.spawn(function()
        while alive do
            task.wait(1)
            if not alive or not StatsGui or not StatsFrame or not Config.AutoFarm then
                continue
            end

            pcall(function()
                local now = os.clock()
                local elapsed = math.max(1, now - StatsStartTime)
                local value = findGoldValue()
                local currentGold = value and tonumber(value.Value) or nil

                -- If Gold was not available when the farm started, keep trying until it appears.
                if not StatsStartGold and currentGold then
                    StatsStartGold = currentGold
                    StatsLastGold = currentGold
                    StatsStartTime = now
                    elapsed = 1
                end

                if currentGold and StatsStartGold then
                    local gained = math.max(0, currentGold - StatsStartGold)
                    StatsGoldPerHour = gained * 3600 / elapsed
                    StatsLastGold = currentGold
                    StatsRate.Text = "Gold / Hour     " .. formatNumber(StatsGoldPerHour)
                    StatsStatus.Text = "Status               Farming..."
                else
                    StatsRate.Text = "Gold / Hour     detecting..."
                    StatsStatus.Text = "Status               Gold not found"
                end

                StatsRuntime.Text = "Runtime             " .. formatTime(elapsed)
            end)
        end
    end)

    -- Layout: ใช้แท็บเดียวของแมพ ส่วน Settings ใช้ของ RVX Hub เพียงอันเดียว
    local GameSection = Window.RVXGameSection or Window
    local BuildTab = GameSection:Tab({ Title = "Build A Boat", Icon = "ship" })

    BuildTab:Section({ Title = "Farm" })

    BuildTab:Toggle({
        Title = "Auto Farm Gold",
        Icon = "coins",
        Desc = "ฟาร์มทองผ่าน CaveStage 1-10 อัตโนมัติ",
        Value = Config.AutoFarm == true,
        Callback = function(value)
            Config.AutoFarm = value == true
            if Config.AutoFarm then
                showStats()
                notify("Auto Farm Gold", "เปิดใช้งานแล้ว")
            else
                hideStats()
                notify("Auto Farm Gold", "ปิดใช้งานแล้ว")
            end
        end,
    })

    BuildTab:Toggle({
        Title = "Auto Claim",
        Icon = "hand-coins",
        Desc = "กด Claim อัตโนมัติเมื่อปุ่มปรากฏ",
        Value = Config.AutoClaim ~= false,
        Callback = function(value)
            Config.AutoClaim = value == true
            notify("Auto Claim", Config.AutoClaim and "เปิดใช้งานแล้ว" or "ปิดใช้งานแล้ว")
        end,
    })

    BuildTab:Section({ Title = "Tools" })

    BuildTab:Button({
        Title = "Rejoin Server",
        Icon = "refresh-cw",
        Desc = "เข้าเซิร์ฟเวอร์ใหม่",
        Callback = function()
            pcall(function()
                TeleportService:Teleport(game.PlaceId, LP)
            end)
        end,
    })

    BuildTab:Button({
        Title = "Reset Farm Platform",
        Icon = "rotate-ccw",
        Desc = "รีเซ็ตแท่นช่วยฟาร์ม",
        Callback = function()
            if Platform and Platform.Parent then
                Platform.Position = Vector3.new(0, 0, 0)
                notify("Farm Platform", "รีเซ็ตตำแหน่งแล้ว")
            end
        end,
    })

    -- Auto Claim Button
    task.spawn(function()
        while alive do
            task.wait(0.3)
            if Config.AutoClaim or Config.AutoFarm then
                pcall(function()
                    local playerGui = LP:FindFirstChild("PlayerGui")
                    if not playerGui then return end

                    for _, v in ipairs(playerGui:GetDescendants()) do
                        if not (v:IsA("TextButton") or v:IsA("ImageButton")) then
                            continue
                        end

                        local text = ""
                        pcall(function() text = tostring(v.Text or "") end)
                        local lower = string.lower(text)

                        if string.find(text, "เรียกร้อง") or string.find(lower, "claim") then
                            if typeof(getconnections) == "function" then
                                pcall(function()
                                    for _, connection in ipairs(getconnections(v.MouseButton1Click)) do
                                        pcall(function() connection:Fire() end)
                                    end
                                end)
                                pcall(function()
                                    for _, connection in ipairs(getconnections(v.MouseButton1Down)) do
                                        pcall(function() connection:Fire() end)
                                    end
                                end)
                                pcall(function()
                                    for _, connection in ipairs(getconnections(v.Activated)) do
                                        pcall(function() connection:Fire() end)
                                    end
                                end)
                            else
                                pcall(function() v:Activate() end)
                            end
                        end
                    end
                end)
            end
        end
    end)

    -- Prevent character body parts from interfering with the farm route.
    table.insert(connections, RunService.Stepped:Connect(function()
        if not alive or not Config.AutoFarm then return end

        pcall(function()
            local char = LP.Character
            if not char then return end

            for _, part in ipairs(char:GetChildren()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                    part.CanCollide = false
                end
            end
        end)
    end))

    -- Main gold farm loop.
    task.spawn(function()
        while alive do
            task.wait(0.5)
            if not Config.AutoFarm then
                continue
            end

            pcall(function()
                local hrp = GetRoot()
                local hum = GetHumanoid()
                if not hrp or not hum or hum.Health <= 0 then
                    return
                end

                local boatStages = Workspace:FindFirstChild("BoatStages")
                local stages = boatStages and boatStages:FindFirstChild("NormalStages")
                if not stages then
                    return
                end

                -- Stage 1-10 in order.
                for i = 1, 10 do
                    if not alive or not Config.AutoFarm then
                        break
                    end

                    local stageFolder = stages:FindFirstChild("CaveStage" .. i)
                    if stageFolder then
                        local darkPart = stageFolder:FindFirstChild("DarknessPart")
                        if darkPart then
                            local targetCFrame = darkPart.CFrame + Vector3.new(0, 3, 0)

                            hrp.Velocity = Vector3.zero
                            hrp.RotVelocity = Vector3.zero

                            MovePlatformTo(targetCFrame)
                            hrp.CFrame = targetCFrame

                            task.wait(2.3)
                        end
                    end
                end

                -- Final treasure position from the supplied script.
                if alive and Config.AutoFarm then
                    local treasureCFrame = CFrame.new(254, -9, 1370)

                    hrp.Velocity = Vector3.zero
                    hrp.RotVelocity = Vector3.zero

                    MovePlatformTo(treasureCFrame)
                    hrp.CFrame = treasureCFrame

                    task.wait(2)

                    if Platform and Platform.Parent then
                        Platform.Position = Vector3.new(0, -1000, 0)
                    end
                    hrp.CFrame = CFrame.new(hrp.Position.X, -500, hrp.Position.Z)

                    -- Wait for respawn, but don't block cleanup forever.
                    local character = LP.Character
                    local respawned = false
                    local conn
                    conn = LP.CharacterAdded:Connect(function()
                        respawned = true
                        pcall(function() conn:Disconnect() end)
                    end)
                    table.insert(connections, conn)

                    local timeout = 0
                    while alive and Config.AutoFarm and not respawned and timeout < 15 do
                        task.wait(0.25)
                        timeout += 0.25
                    end

                    task.wait(1.5)
                end
            end)
        end
    end)

    -- Cleanup if the player's character is removed permanently or the module is unloaded.
    task.spawn(function()
        while alive do
            task.wait(2)
            if not LP.Parent then
                cleanup()
                break
            end
        end
    end)

    notify("RVX Hub", "Build A Boat For Treasure พร้อมใช้งาน", 3)
    return true
end

return Module
end)()
return RVXPort.run(__RVX_MODULE, "Build A Boat")
