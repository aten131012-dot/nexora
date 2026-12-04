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
--[[
    Fisch - game module for RVX Hub (core.lua)
    main.lua เรียก: local M = dofile/loadstring(...)();  M.Init(Window, WindUI)
    ตอนปิดสคริปต์: M.Unload()
    ไม่รวม: UI หลัก, ธีม, ปุ่มลอย, Anti-AFK (core มีอยู่แล้ว)
]]

local M = {}
local WindUI = nil

local HttpService      = game:GetService("HttpService")
local RunService       = game:GetService("RunService")
local Players          = game:GetService("Players")
local Workspace        = game:GetService("Workspace")
local Lighting         = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local RS               = game:GetService("ReplicatedStorage")
local VIM              = game:GetService("VirtualInputManager")

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")
local EventsFolder = RS:WaitForChild("events")

local SellEverythingFunc = EventsFolder:WaitForChild("selleverything")
local SellSingleFunc     = EventsFolder:FindFirstChild("Sell")

local fishLib = nil
pcall(function()
    fishLib = require(RS.shared.modules.library.fish)
end)

-- ── STATE ──────────────────────────────────────────────────────────────────────
local State = {
    AutoFish       = false,
    AutoCast       = false,
    AutoShake      = false,
    AutoReel       = false,
    AutoEquipRod   = false,
    CastPower      = 100,

    AutoSell       = false,
    SellInterval   = 30,
    SellAllBypass  = false,
    SelectedRarities = { Trash = true, Common = true, Uncommon = true, Unusual = true },

    WalkSpeed      = 16,
    JumpPower      = 50,
    InfJump        = false,
    Noclip         = false,
    WalkOnWater    = false,
    Fullbright     = false,

    SelectedIsland = "Moosewood (ท่าตกปลา Pier)",

    CastDebounce   = false,
    SellDebounce   = false,
}

local conns = {}
local runToken = nil
local waterPlatform = nil

-- ── TELEPORT DATA ──────────────────────────────────────────────────────────────
local IslandData = {
    ["Moosewood (ท่าตกปลา Pier)"]        = { pos = Vector3.new(357.46, 133.68, 238.47), look = Vector3.new(-0.959, 0, -0.281) },
    ["Moosewood (หมู่บ้านเริ่มต้น)"]       = { pos = Vector3.new(495, 150, 230) },
    ["Roslit Bay (อ่าวรอสลิต)"]            = { pos = Vector3.new(-1480, 133, 715) },
    ["Sunstone Island (เกาะซันสโตน)"]      = { pos = Vector3.new(-935, 132, -1125) },
    ["Terrapin Island (เกาะเต่า)"]         = { pos = Vector3.new(-170, 145, 1930) },
    ["Snowcap Island (เกาะหิมะ)"]          = { pos = Vector3.new(2620, 145, 2370) },
    ["Mushgrove Swamp (บึงเห็ด)"]          = { pos = Vector3.new(2430, 135, -680) },
    ["Forsaken Shores (ชายหาดร้าง)"]       = { pos = Vector3.new(-2485, 135, 1560) },
    ["Ancient Isle (เกาะโบราณ)"]           = { pos = Vector3.new(5880, 155, 340) },
    ["Statue of Sovereignty (รูปปั้น)"]    = { pos = Vector3.new(28, 135, -840) },
    ["The Depths (ใต้บาดาล)"]              = { pos = Vector3.new(954, -710, 1218) },
    ["Vertigo (เกาะเวอร์ติโก)"]            = { pos = Vector3.new(-118, -488, 1019) },
    ["Desolate Deep (ห้วงลึก)"]            = { pos = Vector3.new(-1655, -235, -2845) },
    ["Fish Merchant (คนรับซื้อปลา)"]       = { pos = Vector3.new(465, 151, 235) },
    ["Enchant Room (ห้องมนตรา)"]           = { pos = Vector3.new(1316, -401, -44) },
}

local IslandNames = {}
for _, name in ipairs({
    "Moosewood (ท่าตกปลา Pier)", "Moosewood (หมู่บ้านเริ่มต้น)", "Roslit Bay (อ่าวรอสลิต)",
    "Sunstone Island (เกาะซันสโตน)", "Terrapin Island (เกาะเต่า)", "Snowcap Island (เกาะหิมะ)",
    "Mushgrove Swamp (บึงเห็ด)", "Forsaken Shores (ชายหาดร้าง)", "Ancient Isle (เกาะโบราณ)",
    "Statue of Sovereignty (รูปปั้น)", "The Depths (ใต้บาดาล)", "Vertigo (เกาะเวอร์ติโก)",
    "Desolate Deep (ห้วงลึก)",
}) do
    table.insert(IslandNames, name)
end

local RarityList = { "Trash", "Common", "Uncommon", "Unusual", "Rare", "Legendary", "Mythical", "Exotic", "Secret" }

local function teleportTo(entry)
    pcall(function()
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if not hrp or not entry then return end
        if entry.look then
            hrp.CFrame = CFrame.new(entry.pos + Vector3.new(0, 1.5, 0), entry.pos + entry.look)
        else
            hrp.CFrame = CFrame.new(entry.pos + Vector3.new(0, 1.5, 0))
        end
    end)
end

-- ── ROD / FISH HELPERS ─────────────────────────────────────────────────────────
local function isRodTool(tool)
    if not tool or not tool:IsA("Tool") then return false end
    if tool:FindFirstChild("values") and tool.values:FindFirstChild("casted") then return true end
    return string.find(string.lower(tool.Name), "rod") ~= nil
end

local function getRod()
    if LP.Character then
        for _, v in ipairs(LP.Character:GetChildren()) do
            if isRodTool(v) then return v end
        end
    end
    for _, v in ipairs(LP.Backpack:GetChildren()) do
        if isRodTool(v) then return v end
    end
    return nil
end

local function getFishRarity(tool)
    if fishLib and fishLib[tool.Name] and fishLib[tool.Name].Rarity then
        return fishLib[tool.Name].Rarity
    end
    local attr = tool:GetAttribute("Rarity")
    if attr then return tostring(attr) end
    local val = tool:FindFirstChild("Rarity")
    if val and val:IsA("StringValue") then return val.Value end
    return nil
end

local function isRarityAllowed(rarity)
    if not rarity then return false end
    if State.SellAllBypass then return true end
    local sel = State.SelectedRarities
    if type(sel) ~= "table" then return false end
    if sel[rarity] == true then return true end
    for _, v in pairs(sel) do
        if v == rarity then return true end
    end
    return false
end

-- ── SELL ───────────────────────────────────────────────────────────────────────
local function executeSell()
    if State.SellDebounce then return end
    State.SellDebounce = true

    pcall(function()
        if State.SellAllBypass then
            pcall(function() SellEverythingFunc:InvokeServer() end)
            return
        end

        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end

        local held = char:FindFirstChildOfClass("Tool")
        local items = {}

        local function collect(container)
            if not container then return end
            for _, t in ipairs(container:GetChildren()) do
                if t:IsA("Tool") and not isRodTool(t) and isRarityAllowed(getFishRarity(t)) then
                    table.insert(items, t)
                end
            end
        end
        collect(LP.Backpack)
        collect(char)

        if #items == 0 then return end

        for _, fish in ipairs(items) do
            if fish.Parent then
                pcall(function()
                    hum:EquipTool(fish)
                    task.wait(0.12)
                    if SellSingleFunc then SellSingleFunc:InvokeServer() end
                    task.wait(0.08)
                end)
            end
        end

        if State.AutoEquipRod then
            local target = (held and held.Parent) and held or getRod()
            if target then pcall(function() hum:EquipTool(target) end) end
        end
    end)

    State.SellDebounce = false
end

-- ── REEL CONTROLLER HOOK (ล็อกแถบอัตโนมัติ) ─────────────────────────────────────
pcall(function()
    local rc = require(RS.client.legacyControllers:FindFirstChild("ReelController"))
    if rc and not rc._HookedRVX then
        rc._HookedRVX = true

        local oldIsInBar = rc.IsInBar
        rc.IsInBar = function(self, ...)
            if State.AutoReel then return true end
            return oldIsInBar(self, ...)
        end

        local oldUpdate = rc.Update
        rc.Update = function(self, dt)
            if State.AutoReel then self.barPosition = self.fishPosition end
            local res = oldUpdate(self, dt)
            if State.AutoReel then self.barPosition = self.fishPosition end
            return res
        end
    end
end)

-- ── SHAKE / REEL / CAST ────────────────────────────────────────────────────────
local function handleShake()
    local shakeUI = PlayerGui:FindFirstChild("shakeui")
    local safezone = shakeUI and shakeUI:FindFirstChild("safezone")
    if not safezone then return end

    for _, btn in ipairs(safezone:GetChildren()) do
        if (btn:IsA("ImageButton") or btn:IsA("TextButton")) and btn.Visible then
            pcall(function()
                if firesignal then
                    firesignal(btn.Activated)
                    firesignal(btn.MouseButton1Click)
                end
            end)
        end
    end
end

local function handleReel()
    local reelUI = PlayerGui:FindFirstChild("reel")
    if not reelUI then return end

    pcall(function()
        local rc = require(RS.client.legacyControllers:FindFirstChild("ReelController"))
        if rc and rc.ActiveReel and rc.ActiveReel.fishPosition then
            rc.ActiveReel.barPosition = rc.ActiveReel.fishPosition
        end
    end)

    local bar = reelUI:FindFirstChild("bar")
    local fish = bar and bar:FindFirstChild("fish")
    local playerbar = bar and bar:FindFirstChild("playerbar")
    if fish and playerbar then
        playerbar.Position = UDim2.fromScale(fish.Position.X.Scale, playerbar.Position.Y.Scale)
    end
end

local function handleCast()
    if State.CastDebounce then return end
    if PlayerGui:FindFirstChild("shakeui") or PlayerGui:FindFirstChild("reel") then return end

    local rod = getRod()
    if not rod then return end

    if rod.Parent == LP.Backpack and State.AutoEquipRod and LP.Character then
        local hum = LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum:EquipTool(rod) end
        task.wait(0.5)
    end

    if rod.Parent ~= LP.Character then return end
    if rod:FindFirstChild("bobber") then return end
    if rod:FindFirstChild("values") and rod.values:FindFirstChild("casted") and rod.values.casted.Value == true then return end

    State.CastDebounce = true
    task.spawn(function()
        local done = false
        pcall(function()
            local gui = PlayerGui:FindFirstChild("FishButtonMobile")
            local btn = gui and gui:FindFirstChild("Frame") and gui.Frame:FindFirstChild("button")
            if btn and getconnections then
                local began = getconnections(btn.InputBegan)
                local ended = getconnections(btn.InputEnded)
                local mock = { UserInputType = Enum.UserInputType.MouseButton1, KeyCode = Enum.KeyCode.Unknown }
                if began[1] and began[1].Function then
                    task.spawn(began[1].Function, mock)
                    task.wait(math.clamp((State.CastPower / 100) * 0.55, 0.25, 0.6))
                    if ended[1] and ended[1].Function then
                        task.spawn(ended[1].Function, mock)
                    end
                    done = true
                end
            end
        end)

        if not done then
            pcall(function()
                if mouse1press and mouse1release then
                    mouse1press()
                    task.wait(0.4)
                    mouse1release()
                elseif VIM then
                    VIM:SendMouseButtonEvent(150, 500, 0, true, game, 0)
                    task.wait(0.4)
                    VIM:SendMouseButtonEvent(150, 500, 0, false, game, 0)
                end
            end)
        end

        task.wait(2.2)
        State.CastDebounce = false
    end)
end

-- ── MOVEMENT / WATER / VISUALS ─────────────────────────────────────────────────
local function applyBoostFPS()
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
                v.Enabled = false
            end
        end
    end)
end

local function destroyWaterPlatform()
    if waterPlatform then
        pcall(function() waterPlatform:Destroy() end)
        waterPlatform = nil
    end
end

-- ── LOOPS ──────────────────────────────────────────────────────────────────────
local function startLoops(token)
    local function alive() return runToken == token end

    table.insert(conns, RunService.Stepped:Connect(function()
        if not alive() then return end
        local char = LP.Character
        if not char then return end

        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            if State.WalkSpeed ~= 16 then hum.WalkSpeed = State.WalkSpeed end
            if State.JumpPower ~= 50 then hum.JumpPower = State.JumpPower end
        end

        if State.Noclip then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
        end

        if State.WalkOnWater then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                if not waterPlatform then
                    waterPlatform = Instance.new("Part")
                    waterPlatform.Name = "RVX_WaterWalk"
                    waterPlatform.Size = Vector3.new(24, 1.2, 24)
                    waterPlatform.Anchored = true
                    waterPlatform.CanCollide = true
                    waterPlatform.Transparency = 1
                    waterPlatform.Parent = Workspace
                end
                local p = hrp.Position
                if p.Y > 120 then
                    waterPlatform.CFrame = CFrame.new(p.X, 127.2 - 0.6, p.Z)
                else
                    waterPlatform.CFrame = CFrame.new(p.X, -9999, p.Z)
                end
            end
        else
            destroyWaterPlatform()
        end
    end))

    table.insert(conns, UserInputService.JumpRequest:Connect(function()
        if not alive() or not State.InfJump or not LP.Character then return end
        local hum = LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end))

    table.insert(conns, RunService.RenderStepped:Connect(function()
        if not alive() or not State.Fullbright then return end
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.FogEnd = 100000
        Lighting.GlobalShadows = false
        Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
    end))

    task.spawn(function()
        while alive() do
            if State.AutoFish or State.AutoShake then handleShake() end
            if State.AutoFish or State.AutoReel then handleReel() end
            if State.AutoFish or State.AutoCast then handleCast() end
            task.wait(0.06)
        end
    end)

    task.spawn(function()
        while alive() do
            if State.AutoSell then executeSell() end
            task.wait(State.SellInterval)
        end
    end)
end

-- ── SAVED SPOTS (บันทึกตำแหน่งที่ยืน) ─────────────────────────────────────────
local SPOT_FILE = "RVXHUB_FISCH_SPOTS.json"
local spots = {}
local selectedSpot = nil
local spotDropdown = nil
local spotNameValue = ""

local function notify(text)
    pcall(function()
        if WindUI then
            WindUI:Notify({ Title = "Fisch", Content = tostring(text), Duration = 3 })
        end
    end)
end

local function loadSpots()
    pcall(function()
        if isfile and readfile and isfile(SPOT_FILE) then
            local data = HttpService:JSONDecode(readfile(SPOT_FILE))
            if type(data) == "table" then spots = data end
        end
    end)
end

local function saveSpots()
    pcall(function()
        if writefile then
            writefile(SPOT_FILE, HttpService:JSONEncode(spots))
        end
    end)
end

local function spotNames()
    local names = {}
    for _, s in ipairs(spots) do table.insert(names, s.name) end
    return names
end

local function findSpot(name)
    for i, s in ipairs(spots) do
        if s.name == name then return s, i end
    end
    return nil, nil
end

local function refreshSpotDropdown(selectName)
    if not spotDropdown then return end
    pcall(function() spotDropdown:Refresh(spotNames()) end)
    if selectName then
        pcall(function() spotDropdown:Select(selectName) end)
    end
end

-- ชื่อซ้ำ = อัปเดตตำแหน่งของจุดเดิม
local function saveCurrentSpot()
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return false, "ยังไม่มีตัวละคร"
    end

    local name = spotNameValue
    if name == "" then
        name = "จุดที่ " .. (#spots + 1)
    end

    local p = hrp.Position
    local entry = { name = name, x = p.X, y = p.Y, z = p.Z }
    local _, idx = findSpot(name)
    if idx then
        spots[idx] = entry
    else
        table.insert(spots, entry)
    end

    selectedSpot = name
    saveSpots()
    refreshSpotDropdown(name)
    return true, name
end

local function teleportToSpot(name)
    local s = findSpot(name)
    if not s then return false, "ไม่พบจุดนี้" end
    teleportTo({ pos = Vector3.new(s.x, s.y, s.z) })
    return true, name
end

local function deleteSpot(name)
    local _, idx = findSpot(name)
    if not idx then return false, "ไม่พบจุดนี้" end
    table.remove(spots, idx)
    if selectedSpot == name then selectedSpot = nil end
    saveSpots()
    refreshSpotDropdown(nil)
    return true, name
end

-- ── UI ─────────────────────────────────────────────────────────────────────────
local function buildUI(Window)
    local parent = Window.RVXGameSection or Window
    loadSpots()

    -- ฟาร์มหลัก
    local FarmTab = parent:Tab({ Title = "ฟาร์มหลัก", Icon = "zap" })
    FarmTab:Section({ Title = "ตกปลาอัตโนมัติ", TextSize = 18 })

    FarmTab:Toggle({
        Title = "ตกปลาอัตโนมัติ (Auto Fish)",
        Desc = "หยิบคันเบ็ด เหวี่ยง เขย่า และดึงปลาอัตโนมัติ",
        Value = false,
        Flag = "FISCH_AUTO_FISH",
        Callback = function(v)
            State.AutoFish = v
            State.AutoEquipRod = v
            State.AutoCast = v
            State.AutoShake = v
            State.AutoReel = v
        end,
    })

    FarmTab:Slider({
        Title = "พลังการเหวี่ยงเบ็ด (%)",
        Desc = "ค่ามาตรฐาน 100%",
        Step = 1,
        Value = { Min = 20, Max = 100, Default = 100 },
        Flag = "FISCH_CAST_POWER",
        Callback = function(v)
            State.CastPower = tonumber(v) or 100
        end,
    })

    FarmTab:Section({ Title = "ขายปลาอัตโนมัติ", TextSize = 18 })

    FarmTab:Toggle({
        Title = "ขายปลาอัตโนมัติตามเวลา (Auto Sell)",
        Desc = "ขายปลาตามระดับที่เลือกทุกช่วงเวลาที่ตั้งไว้",
        Value = false,
        Flag = "FISCH_AUTO_SELL",
        Callback = function(v) State.AutoSell = v end,
    })

    FarmTab:Toggle({
        Title = "ขายปลาทั้งหมดไม่สนระดับ",
        Value = false,
        Flag = "FISCH_SELL_ALL",
        Callback = function(v) State.SellAllBypass = v end,
    })

    FarmTab:Dropdown({
        Title = "ระดับปลาที่ต้องการขาย",
        Values = RarityList,
        Multi = true,
        Value = { "Trash", "Common", "Uncommon", "Unusual" },
        Flag = "FISCH_RARITIES",
        Callback = function(v)
            local set = {}
            if type(v) == "table" then
                for _, name in ipairs(v) do set[name] = true end
            end
            State.SelectedRarities = set
        end,
    })

    FarmTab:Slider({
        Title = "ความถี่ในการขาย (วินาที)",
        Step = 1,
        Value = { Min = 10, Max = 300, Default = 30 },
        Flag = "FISCH_SELL_INTERVAL",
        Callback = function(v)
            State.SellInterval = tonumber(v) or 30
        end,
    })

    FarmTab:Button({
        Title = "ขายปลาตามเงื่อนไขทันที",
        Callback = function() executeSell() end,
    })

    -- เทเลพอร์ต
    local TpTab = parent:Tab({ Title = "เทเลพอร์ตเกาะ", Icon = "map-pin" })
    TpTab:Section({ Title = "เกาะต่างๆ", TextSize = 18 })

    TpTab:Dropdown({
        Title = "เลือกเกาะปลายทาง",
        Values = IslandNames,
        Value = State.SelectedIsland,
        Flag = "FISCH_ISLAND",
        Callback = function(v)
            if type(v) == "string" then State.SelectedIsland = v end
        end,
    })

    TpTab:Button({
        Title = "วาร์ปไปยังเกาะที่เลือก",
        Callback = function()
            teleportTo(IslandData[State.SelectedIsland])
        end,
    })

    TpTab:Section({ Title = "จุดสำคัญ", TextSize = 18 })

    TpTab:Button({
        Title = "วาร์ปไปหาคนรับซื้อปลา",
        Callback = function() teleportTo(IslandData["Fish Merchant (คนรับซื้อปลา)"]) end,
    })

    TpTab:Button({
        Title = "วาร์ปไปห้องมนตรา",
        Callback = function() teleportTo(IslandData["Enchant Room (ห้องมนตรา)"]) end,
    })

    TpTab:Section({ Title = "จุดที่บันทึกไว้ (Saved Spots)", TextSize = 18 })

    TpTab:Input({
        Title = "ชื่อจุดที่จะบันทึก",
        Desc = "เว้นว่างได้ ระบบจะตั้งชื่อให้เอง",
        Placeholder = "เช่น ท่าตกประจำ",
        Value = "",
        Callback = function(v) spotNameValue = tostring(v or "") end,
    })

    TpTab:Button({
        Title = "บันทึกตำแหน่งปัจจุบัน",
        Callback = function()
            local ok, result = saveCurrentSpot()
            notify(ok and ("บันทึกแล้ว: " .. result) or result)
        end,
    })

    spotDropdown = TpTab:Dropdown({
        Title = "เลือกจุดที่บันทึก",
        Values = spotNames(),
        Callback = function(v)
            if type(v) == "string" then selectedSpot = v end
        end,
    })

    TpTab:Button({
        Title = "วาร์ปไปจุดที่เลือก",
        Callback = function()
            if not selectedSpot then return notify("ยังไม่ได้เลือกจุด") end
            local ok, result = teleportToSpot(selectedSpot)
            if not ok then notify(result) end
        end,
    })

    TpTab:Button({
        Title = "ลบจุดที่เลือก",
        Callback = function()
            if not selectedSpot then return notify("ยังไม่ได้เลือกจุด") end
            local ok, result = deleteSpot(selectedSpot)
            notify(ok and ("ลบแล้ว: " .. result) or result)
        end,
    })

    -- ผู้เล่น
    local PlayerTab = parent:Tab({ Title = "ผู้เล่น & ความเร็ว", Icon = "user" })
    PlayerTab:Section({ Title = "การเคลื่อนที่", TextSize = 18 })

    PlayerTab:Slider({
        Title = "ความเร็วเดิน (WalkSpeed)",
        Step = 1,
        Value = { Min = 16, Max = 120, Default = 16 },
        Flag = "FISCH_WALKSPEED",
        Callback = function(v) State.WalkSpeed = tonumber(v) or 16 end,
    })

    PlayerTab:Slider({
        Title = "พลังการกระโดด (JumpPower)",
        Step = 1,
        Value = { Min = 50, Max = 200, Default = 50 },
        Flag = "FISCH_JUMPPOWER",
        Callback = function(v) State.JumpPower = tonumber(v) or 50 end,
    })

    PlayerTab:Toggle({
        Title = "กระโดดไม่จำกัด (Infinite Jump)",
        Value = false,
        Flag = "FISCH_INFJUMP",
        Callback = function(v) State.InfJump = v end,
    })

    PlayerTab:Toggle({
        Title = "เดินทะลุกำแพง (Noclip)",
        Value = false,
        Flag = "FISCH_NOCLIP",
        Callback = function(v) State.Noclip = v end,
    })

    PlayerTab:Toggle({
        Title = "เดินบนผิวน้ำ (Walk on Water)",
        Desc = "สร้างแท่นล่องหนบนผิวน้ำ",
        Value = false,
        Flag = "FISCH_WATERWALK",
        Callback = function(v) State.WalkOnWater = v end,
    })

    PlayerTab:Section({ Title = "การแสดงผล", TextSize = 18 })

    PlayerTab:Toggle({
        Title = "สว่างชัดทั้งแมพ (Fullbright)",
        Value = false,
        Flag = "FISCH_FULLBRIGHT",
        Callback = function(v) State.Fullbright = v end,
    })

    PlayerTab:Button({
        Title = "ลดเงาและเอฟเฟกต์ (Boost FPS)",
        Desc = "ปิดเงา อนุภาค และหมอก เพื่อเพิ่มเฟรมเรต",
        Callback = function() applyBoostFPS() end,
    })
end

-- ── PUBLIC API ─────────────────────────────────────────────────────────────────
function M.Init(Window, UI)
    M.Unload()
    WindUI = UI
    runToken = HttpService:GenerateGUID(false)
    buildUI(Window)
    startLoops(runToken)
end

function M.Unload()
    runToken = nil
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(conns)
    destroyWaterPlatform()
    State.AutoFish, State.AutoCast, State.AutoShake = false, false, false
    State.AutoReel, State.AutoEquipRod, State.AutoSell = false, false, false
    State.InfJump, State.Noclip, State.WalkOnWater, State.Fullbright = false, false, false, false
end

return M
end)()
return RVXPort.run(__RVX_MODULE, "Fisch")
