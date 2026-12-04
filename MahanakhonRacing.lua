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
    RVX Hub | Mahanakhon Racing (ออโต้ช่างซ่อมรถ / ก่อสร้าง / ส่งของ / เควส)  -- RVX UI v5
    - สคริปต์ฟาร์มเดิมไม่ถูกแก้ ใช้ตัวแปลงด้านล่าง (Library/Window) ต่อเข้ากับ RVX UI แทน UI เดิมที่โหลดจากภายนอก
    - ต้องมี games/MahanakhonRacing.lua = "new" ใน uiconfig.lua และ PlaceId ใน maps.lua (มีอยู่แล้ว)
    - ไม่ต้องอยู่ใน STANDALONE_MODULES ของ hub.lua
    GameId: 10771935715 (PlaceId: 104549080643413)
]]
local Module = {}

function Module.Init(RVXWindow, WindUI)
if not game:IsLoaded() then
    game.Loaded:Wait()
end
if game.GameId ~= 10771935715 then
    warn("[RVX Hub] this script is for MAHANAKHON RACING only")
    return
end
do
    local ok, env = pcall(getgenv)
    if ok and type(env) == "table" and type(env.MahanakhonRacingUnload) == "function" then
        pcall(env.MahanakhonRacingUnload)
    end
end
-- ═══════════════════════════════════════
-- BANNER & INITIALIZATION
-- ═══════════════════════════════════════
local RVXBanner = {
    Print = print,
    Started = os.clock(),
    Last = os.clock(),
    Done = 0,
    Total = 4,
}
do
    local ok, renv = pcall(getrenv)
    if ok and type(renv) == "table" and type(renv.print) == "function" then
        RVXBanner.Print = renv.print
    end
end
function RVXBanner.Show()
    local ok, executor = pcall(identifyexecutor)
    if not ok or type(executor) ~= "string" then executor = "Unknown" end
    local rule = string.rep("=", 54)
    RVXBanner.Print(table.concat({
        "",
        [[
.@+.                                                   +.   ..
  @@@@+.                                             +@@@..+.
   .@@@@@@@+.                                       .@@++@+
     +@@@@@@@@@+.                                .@@+++@@.
       +@@@@@@@@@@@++.                         .+@+++@@@
          .+@@@@@@@@@@@@+.            .+     ++ ++.@@@.
         .     .+@@@@@@@@@@@+.     .@@@+   ++@@..@@@@
         +@@+.     .+@@@@@@@@@@@+  @@@+  ..@. .@@@@.
          .@@@@+.      .+@@@@@@@. @@@@ +@@..+@@@@@
            @@@@@@@     +@@@@@+  +@@@ +@++.+@@@@+
             +@@@@@@@@@@@@@@@+  .@@@.  ..+@@@@@
              .@@@@@@@@@@@@@.   @@@+  .+@@@@@+
                @@+.@+@@@@@+   @@@@ .@@@@@@@.
                 +@.@@@@++@@+ +@@@.@@@@@@@@
                +@++ @@@@..@@@@@@. @@@@@@@@@.
               +@@@+  @@@@+.@@@@+  .@@@@@@@@@+
              +@@@@+  .@@@@+.@@@  .@@@@@@@@@@@+
             +@@@@. .@@+@@@@+ @  .@@@@@@@@@+@@@+
            +@@@@..@@@@@+@@@@+  +@@@@@@@@@.  @@@@
           +@@@@+@@@@@@@+ @@@@++@@@@@+@@@@+.  +@@@
          +@@@@@@@@@@+.    @@@@@@@@+   .@@@@@+ .@@@.
         @@@@@@@@@@.        @@@@@@+       +@@@@@+@@@.
        @@@@@@@@+            @@@@+           +@@@@@@@+
       @@@@@@+               .@@+              .+@@@@@+
      @@@@+.                  .+                  .+@@@@
     @@+.                                            .+@@.
    ++                                                  ++
]],
        [[ ____  __     __ __  __   _   _ _   _ ____
|  _ \ \ \   / / \ \/ /  | | | | | | | __ )
| |_) | \ \ / /   \  /   | |_| | | | |  _ \
|  _ <   \ V /    /  \   |  _  | |_| | |_) |
|_| \_\   \_/    /_/\_\  |_| |_|\___/|____/]],
        rule,
        "   MAHANAKHON RACING  //  FULL AUTO EDITION",
        "   executor: " .. executor .. "   //   player: " .. game:GetService("Players").LocalPlayer.Name,
        rule,
    }, "\n"))
end
---@param label string what just finished loading
function RVXBanner.Step(label)
    local now = os.clock()
    RVXBanner.Done = math.min(RVXBanner.Done + 1, RVXBanner.Total)
    local filled = math.floor(RVXBanner.Done / RVXBanner.Total * 20 + 0.5)
    RVXBanner.Print(string.format("[RVX Hub] [%s] %3d%%  %-24s +%dms",
        string.rep("#", filled) .. string.rep(".", 20 - filled),
        math.floor(RVXBanner.Done / RVXBanner.Total * 100), label, math.floor((now - RVXBanner.Last) * 1000)))
    RVXBanner.Last = now
end
function RVXBanner.Ready()
    local rule = string.rep("=", 54)
    RVXBanner.Print(table.concat({
        rule,
        string.format("   >> READY in %dms", math.floor((os.clock() - RVXBanner.Started) * 1000)),
        rule,
    }, "\n"))
end
pcall(RVXBanner.Show)
pcall(RVXBanner.Step, "Core")
-- ═══════════════════════════════════════
-- SERVICES & NETSEAL PROTOCOL
-- ═══════════════════════════════════════
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local LocalPlayer = Players.LocalPlayer
local Conns = {} -- เก็บ connection ทั้งหมด เพื่อตัดทิ้งตอน Unload (กันสคริปต์เก่าค้างทำงานซ้อน)
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
Conns[#Conns + 1] = LocalPlayer.CharacterAdded:Connect(function(char)
    Character = char
end)
-- Require NetSeal & Game Shared Modules
-- [MOBILE FIX] มือถือโหลดเกมช้ากว่า: รอนานขึ้น + ถ้าหาไม่เจอจะบอกชื่อที่ขาด (เดิม require(nil) ขึ้น error ไม่บอกอะไร)
local LOAD_TIMEOUT = UserInputService.TouchEnabled and 45 or 10
local function Need(parent, name)
    if not parent then return nil end
    local obj = parent:WaitForChild(name, LOAD_TIMEOUT)
    if not obj then
        warn("[RVX Hub] Mahanakhon Racing: ไม่พบ '" .. tostring(name) .. "' ใน " .. tostring(parent:GetFullName()) .. " (เกมยังโหลดไม่ครบ)")
    end
    return obj
end
local function NeedRequire(parent, name)
    local m = Need(parent, name)
    if not m then return {} end
    local ok, res = pcall(require, m)
    if not ok then
        warn("[RVX Hub] Mahanakhon Racing: require '" .. tostring(name) .. "' ไม่สำเร็จ -> " .. tostring(res))
        return {}
    end
    return res
end
local NetSeal = NeedRequire(ReplicatedStorage, "NetSeal")
local GameShared = NeedRequire(ReplicatedStorage, "GameShared")
local JobShared = NeedRequire(ReplicatedStorage, "JobShared")
local DeliveryShared = NeedRequire(ReplicatedStorage, "DeliveryShared")
local QuestShared = NeedRequire(ReplicatedStorage, "QuestShared")
local CareShared = NeedRequire(ReplicatedStorage, "CareShared")
local MapConfig = NeedRequire(ReplicatedStorage, "MapConfig")
local JobPlaces = Need(ReplicatedStorage, "JobPlaces")
if type(NetSeal.invoke) ~= "function" then
    warn("[RVX Hub] Mahanakhon Racing: โหลด NetSeal ไม่สำเร็จ หยุดสคริปต์ (ลองรอให้เกมโหลดเสร็จแล้วรันใหม่)")
    return
end
-- Remotes folder
local RemotesFolder = Need(ReplicatedStorage, "GameRemotes")
local WorkRemote = Need(RemotesFolder, "Work")
local JobRemote = Need(RemotesFolder, "Job")
local DeliveryRemote = Need(RemotesFolder, "Delivery")
local CareRemote = Need(RemotesFolder, "Care")
local QuestRemote = Need(RemotesFolder, "Quest")
local GroupRewardRemote = Need(RemotesFolder, "GroupReward")
local GarageRemote = Need(RemotesFolder, "Garage")
local StoreRemote = Need(RemotesFolder, "Store")
local FarmCheckRemote = Need(RemotesFolder, "FarmCheck")
local FarmCheckAnswerRemote = Need(RemotesFolder, "FarmCheckAnswer")
local EcuRemote = Need(RemotesFolder, "Ecu")
local TuneShopRemote = Need(RemotesFolder, "TuneShop")
local TuneUpgradeRemote = Need(RemotesFolder, "TuneUpgrade")
local EcuShared = NeedRequire(ReplicatedStorage, "EcuShared")
-- ═══════════════════════════════════════
-- CONFIG & STATE
-- ═══════════════════════════════════════
local xDTaraZ = {}
xDTaraZ.Config = {
    Discord = "https://discord.gg/FHVfmeSceA",
    UpdateLog = {
        { "2026-11-03", "MAHANAKHON RACING Full Auto Edition!\nAuto Mechanic, Auto Builder, Auto Delivery, Auto Quests, Auto Repair, Smart FarmCheck Solver & Teleports" },
        { "2026-11-17", "Map update: new Mechanic/Delivery/Courier locations\nFix: turning farm toggles off now stops immediately (Kaitun sync + cancel token) + Stop All button" },
    },
    SaveFolder = "Mahanakhon Racing",
}
xDTaraZ.State = {
    Alive = true,
    Status = "Idle",
    -- 1. KAITUN (ALL-IN-ONE)
    Kaitun = false,
    FarmJobType = "Mechanic", -- "Mechanic", "Builder", "Delivery"
    -- 2. MECHANIC FARM
    AutoMechanic = false,
    MechanicMoveMode = "SimWalk", -- "SimWalk" or "InstantTP"
    MechanicWalkSpeed = 26,
    MechanicDelay = 3.2,          -- Minimum task minigame duration
    DrawWalkPath = true,          -- 3D neon line navigation path
    RadarAvoidance = true,        -- Radar obstacle scanner & auto-avoid
    -- 3. BUILDER FARM
    AutoBuilder = false,
    BuilderMoveMode = "SimWalk",
    BuilderWalkSpeed = 26,
    BuilderRideSpeed = 65,
    -- 4. DELIVERY FARM (RIDER)
    AutoDelivery = false,
    DeliveryMode = "food",        -- "food", "parcel", "ride"
    DeliveryMoveMode = "SimRide", -- "SimRide", "SimWalk", "InstantTP"
    DeliveryRideSpeed = 70,
    DeliveryWalkSpeed = 28,
    AutoAcceptOffer = true,
    -- 5. REWARDS & UPGRADES
    AutoQuests = false,
    AutoGroupReward = false,
    AutoRepair = true,
    AutoFarmCheck = true,
    CameraAim = true,
    PCHook = false,        -- [MOBILE] เปิด = ดัก hookmetamethod หลอกเกมว่าเป็นคอม (ปิดไว้: บนคอมไม่มี hook และ NetSeal อาจตรวจเจอแล้ว refused)
    PCInputSpoof = true,   -- [MOBILE] จำลองเมาส์/ปุ่มแบบคอมตอนทำงานช่าง/ก่อสร้าง
    TouchGuard = true,     -- [MOBILE] กันนิ้วโดนจอระหว่างทำงาน (ดึงกลับเป็นโหมดคอมทันที)
    FarmCheckUseRemote = false, -- false = ตอบด้วยการกดปุ่มบนหน้าจอเท่านั้น (ไม่ตอบทาง Remote)
    ForceMaxEcu = false,      -- Force 2.00x Maximum ECU Gain
    -- 6. MISC & MOVEMENT
    WalkSpeedOn = false,
    WalkSpeed = 32,
    InfJump = false,
    Noclip = false,
    AntiAfk = true,
    AutoReconnect = true,
    -- 7. FAKE NAME / STREAMER MODE
    FakeNameEnabled = true,
    FakeName = "RVX",
}
local State = xDTaraZ.State
local Config = xDTaraZ.Config
pcall(RVXBanner.Step, "NetSeal & Remotes")
-- ═══════════════════════════════════════
-- HELPER FUNCTIONS & TELEPORTS
-- ═══════════════════════════════════════
local function SafeRoot()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart")
end
local function SafeTeleport(targetCFrame)
    local hrp = SafeRoot()
    if not hrp then return false end
    hrp.CFrame = typeof(targetCFrame) == "CFrame" and targetCFrame or CFrame.new(targetCFrame)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    return true
end

-- ═══════════════════════════════════════
-- FARM CANCEL TOKEN & JOB PLACES (map update 2026-11-17)
-- ═══════════════════════════════════════
-- ทุกครั้งที่ปิดฟาร์ม FarmGen จะเพิ่มขึ้น 1 -> SimWalk / SimRide / ขั้นตอนฟาร์มที่กำลังทำอยู่จะหยุดทันที
State.FarmGen = 0
local function StopFarmNow()
    State.FarmGen = State.FarmGen + 1
end

-- จุดสำรอง (จากการดั้มแมพใหม่) ใช้เมื่อเกมไม่มีค่า หรือเกมให้ค่าที่ไกลผิดปกติ
local PLACE_FALLBACK = {
    Mechanic_Board = Vector3.new(811.6, 3.4, 77.0),
    Mechanic_Bay1  = Vector3.new(856.9, 3.4, 66.3),
    Mechanic_Bay2  = Vector3.new(834.5, 3.4, 72.5),
    Mechanic_Bay3  = Vector3.new(824.5, 3.4, 66.3),
    Builder_Board  = Vector3.new(98.0, 2.6, 374.0),
    Builder_Mixer  = Vector3.new(136.0, 2.6, 390.5),
    Builder_Pile   = Vector3.new(116.0, 2.6, 390.0),
    Builder_Bricks = Vector3.new(134.0, 2.6, 414.5),
    Builder_Paint  = Vector3.new(109.0, 2.6, 435.5),
}
local function PlacePos(name)
    local v = JobPlaces and JobPlaces:GetAttribute(name)
    local fb = PLACE_FALLBACK[name]
    if typeof(v) == "Vector3" then
        -- ค่าจากเกมอยู่ไกลจากลานทำงานจริงเกิน 150 studs -> ใช้จุดสำรองแทน
        if fb and (v - fb).Magnitude > 150 then return fb end
        return v
    end
    return fb
end

local LOCKER_FALLBACK = {
    Mechanic = Vector3.new(811.0, 4.3, 87.9),
    Builder  = Vector3.new(103.6, 3.9, 375.2),
    Delivery = Vector3.new(115.0, 4.4, -77.1),
    Courier  = Vector3.new(-284.5, 3.8, -809.1),
}
-- ตำแหน่งหน้าตู้ล็อกเกอร์ อ่านจากแมพจริง ถ้าไม่เจอใช้จุดสำรอง
local function LockerSpot(job)
    local map = Workspace:FindFirstChild("Map")
    local lf = map and map:FindFirstChild("JobLockers")
    local locker = lf and lf:FindFirstChild("Locker_" .. job)
    local cab = locker and locker:FindFirstChild("Cabinet")
    if cab and cab:IsA("BasePart") then
        return (cab.CFrame * CFrame.new(0, 0, 2.5)).Position + Vector3.new(0, 0.5, 0)
    end
    return (LOCKER_FALLBACK[job] or Vector3.new(0, 5, 0)) + Vector3.new(0, 0.5, 0)
end

-- ═══════════════════════════════════════
-- PC INPUT SPOOF (มือถือ: ทำให้เกมคิดว่าต่อเมาส์ -> ใช้ปุ่ม/มินิเกมแบบคอม + กันนิ้วโดนจอ)
-- ═══════════════════════════════════════
-- Roblox ถ้ามือถือต่อเมาส์ จะสลับไปใช้ปุ่มแบบคอม (E) เองจาก LastInputType
-- ที่นี่ขยับเมาส์ปลอมเล็กน้อย (ไม่คลิก) ให้ LastInputType = MouseMovement
-- และถ้านิ้วไปโดนจอ (LastInputType กลายเป็น Touch) จะดึงกลับทันที
local PCInput = { LastNudge = 0, SpoofOn = false, IsTouch = UserInputService.TouchEnabled }
do
    local okV, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
    PCInput.VIM = okV and VIM or nil

    function PCInput.Active()
        return State.Alive and State.PCInputSpoof and PCInput.IsTouch
            and (State.Kaitun or State.AutoMechanic or State.AutoBuilder) and true or false
    end

    PCInput.Window = 0 -- >0 = กำลังกดค้าง/ทำงานอยู่ (ช่วงนี้ถึงจะกันนิ้ว)
    local okK, keyPause = pcall(function() return Enum.KeyCode.Pause end)
    PCInput.Key = okK and keyPause or Enum.KeyCode.Unknown

    -- ส่ง "คีย์บอร์ดจริง" 1 ปุ่มที่ไม่มีเกมไหนใช้ (Pause) + ขยับเมาส์ไปขอบบนจอ (ไม่ทับ UI)
    -- คีย์บอร์ดทำให้ LastInputType = Keyboard ในระดับเอนจิน -> ปุ่มเปลี่ยนเป็นแบบคอม (E)
    -- minGap = เว้นอย่างน้อยกี่วินาทีจากครั้งก่อน; force = ไม่เช็คว่าฟาร์มเปิดอยู่
    function PCInput.Nudge(minGap, force)
        local vim = PCInput.VIM
        if not vim then return false end
        if not force and not PCInput.Active() then return false end
        -- ช่วงมินิเกม (step = doing) ห้ามส่งอินพุตปลอมเด็ดขาด: เกมอาจนับเป็นการกด Stop แล้วขึ้น Missed (บนคอมสคริปต์ไม่ส่งอะไรเลยช่วงนี้)
        local rawTask = LocalPlayer:GetAttribute("WorkTask")
        if type(rawTask) == "string" and rawTask:find('"doing"', 1, true) then return false end
        local now = os.clock()
        if now - PCInput.LastNudge < (minGap or 0.5) then return false end
        PCInput.LastNudge = now
        local cam = Workspace.CurrentCamera
        local vs = cam and cam.ViewportSize or Vector2.new(800, 400)
        local bx = vs.X * 0.5 + math.random(-10, 10)
        pcall(function()
            vim:SendKeyEvent(true, PCInput.Key, false, game)
            vim:SendKeyEvent(false, PCInput.Key, false, game)
        end)
        pcall(function()
            vim:SendMouseMoveEvent(bx, 2, game)
            vim:SendMouseMoveEvent(bx + math.random(2, 5), 3, game)
        end)
        return true
    end

    -- ตอนมินิเกม/งานเปิด (WorkTask เปลี่ยน) -> ขยับเมาส์ทันที
    Conns[#Conns + 1] = LocalPlayer:GetAttributeChangedSignal("WorkTask"):Connect(function()
        PCInput.Nudge(0.05)
    end)
    -- ตอนปุ่ม E ของ ProximityPrompt ขึ้น
    pcall(function()
        local PPS = game:GetService("ProximityPromptService")
        Conns[#Conns + 1] = PPS.PromptShown:Connect(function() PCInput.Nudge(0.05) end)
    end)
    -- กันนิ้วโดนจอ: ถ้า input ล่าสุดกลายเป็น Touch ระหว่างทำงาน ดึงกลับเป็นเมาส์ทันที
    Conns[#Conns + 1] = UserInputService.LastInputTypeChanged:Connect(function(t)
        if t == Enum.UserInputType.Touch and State.TouchGuard and PCInput.Window > 0 then
            task.defer(PCInput.Nudge, 0.1)
        end
    end)
    -- [MOBILE FIX] คืนโหมดมือถือ: ส่งนิ้วแตะจริง 1 ครั้ง (ขอบบนจอ ไม่ทับ UI) ให้ LastInputType = Touch
    -- ปุ่มจอยเดิน/ปุ่มมือถือของเกมกับ ControlModule จะสลับกลับเองทันที (เดิมค้างโหมดคอมเพราะ LastInputType เป็น Keyboard/Mouse)
    function PCInput.Restore()
        PCInput.Window = 0
        PCInput.SpoofOn = false
        local vim = PCInput.VIM
        if not (vim and PCInput.IsTouch) then return end
        local rawTask = LocalPlayer:GetAttribute("WorkTask")
        if type(rawTask) == "string" and rawTask:find('"doing"', 1, true) then return end -- มินิเกมเปิดอยู่ อย่าแตะจอ
        local cam = Workspace.CurrentCamera
        local vs = cam and cam.ViewportSize or Vector2.new(800, 400)
        for i = 1, 2 do
            pcall(function()
                local x = vs.X * 0.5 + math.random(-6, 6)
                vim:SendTouchEvent(61, 0, x, 3)
                task.wait(0.05)
                vim:SendTouchEvent(61, 2, x, 3)
            end)
            task.wait(0.15)
        end
    end
    -- อัปเดตสถานะสปูฟ + คืนปุ่มมือถือเมื่อปิดออโต้ฟาร์ม หรือเมื่อผู้เล่นเริ่มเดินแต่ input ยังค้างเป็นคอม
    task.spawn(function()
        local was, lastFix = false, 0
        while State.Alive do
            local nowOn = PCInput.Active()
            PCInput.SpoofOn = nowOn
            if was and not nowOn then
                task.spawn(PCInput.Restore)
                lastFix = os.clock()
            elseif not nowOn and PCInput.IsTouch and os.clock() - lastFix > 1.5 then
                local hum = Character and Character:FindFirstChildOfClass("Humanoid")
                if hum and hum.MoveDirection.Magnitude > 0.1
                    and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch then
                    lastFix = os.clock()
                    task.spawn(PCInput.Restore)
                end
            end
            was = nowOn
            task.wait(0.25)
        end
        PCInput.SpoofOn = false
        if was then pcall(PCInput.Restore) end
    end)
    -- ทำให้ "สคริปต์เกม" เห็นเครื่องเป็นคอมจริงๆ ระหว่างฟาร์ม (สคริปต์เราเองยังเห็นค่าจริง)
    -- เปิดเฉพาะตอนฟาร์ม พอปิดฟาร์มค่าจะกลับเป็นของมือถือตามเดิม
    if State.PCHook and PCInput.IsTouch and type(hookmetamethod) == "function" and type(checkcaller) == "function"
        and type(newcclosure) == "function" and type(getnamecallmethod) == "function" then
        pcall(function()
            local oldIdx
            oldIdx = hookmetamethod(game, "__index", newcclosure(function(self, key)
                if PCInput.SpoofOn and self == UserInputService and not checkcaller() then
                    if key == "TouchEnabled" then return false end
                    if key == "KeyboardEnabled" or key == "MouseEnabled" then return true end
                end
                return oldIdx(self, key)
            end))
        end)
        pcall(function()
            local oldNC
            oldNC = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                if PCInput.SpoofOn and self == UserInputService and not checkcaller() then
                    if getnamecallmethod() == "GetLastInputType" then
                        return Enum.UserInputType.MouseMovement
                    end
                end
                return oldNC(self, ...)
            end))
        end)
    end
end

-- ช่วยดูว่าค้างที่ GUI อะไร (เตือนไม่เกิน 1 ครั้ง/15 วิ)
local LastGuiDump = 0
local function DumpGui(tag)
    if os.clock() - LastGuiDump < 15 then return end
    LastGuiDump = os.clock()
    pcall(function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return end
        local names = {}
        for _, g in ipairs(pg:GetChildren()) do
            if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "RVX" then
                local btns = {}
                for _, d in ipairs(g:GetDescendants()) do
                    if d:IsA("GuiButton") and d.Visible and d.AbsoluteSize.X > 0 and #btns < 4 then
                        btns[#btns + 1] = d.Name
                    end
                end
                names[#names + 1] = g.Name .. (#btns > 0 and ("[" .. table.concat(btns, ",") .. "]") or "")
            end
        end
        warn("[RVX Hub] " .. tostring(tag) .. " ค้างที่ step 'doing' | WorkTask=" .. tostring(LocalPlayer:GetAttribute("WorkTask")) .. " | GUI: " .. table.concat(names, " ; "))
    end)
end

-- รอแบบมีการย้ำโหมดคอมระหว่างรอ (ใช้แทน task.wait ตอนกด/ทำงาน)
local function HoldWait(total, stale)
    PCInput.Window = PCInput.Window + 1
    PCInput.Nudge(0.05)
    local t0 = os.clock()
    local okAll = true
    while os.clock() - t0 < total do
        if stale and stale() then okAll = false break end
        PCInput.Nudge(0.6)
        task.wait(0.1)
    end
    PCInput.Window = math.max(0, PCInput.Window - 1)
    return okAll
end

-- กดค้าง ProximityPrompt จริงตาม HoldDuration
-- ถ้านิ้วไปโดนจอแล้วการกดค้างหลุดก่อนสำเร็จ จะกดค้างต่อทันที (เฉพาะมือถือที่เปิดกันนิ้ว)
-- คืน true ถ้าใช้ InputHoldBegin ได้ (พฤติกรรมบนคอมเหมือนเดิม)
-- หันกล้องไปทางปุ่ม E ก่อนกด (มือถือกล้องมักหันไปทางอื่นจนไม่เห็นปุ่ม) คืนค่าฟังก์ชันคืนกล้องเดิม
local function AimCameraAtPrompt(pr)
    if not State.CameraAim then return function() end end
    local cam = Workspace.CurrentCamera
    local par = pr and pr.Parent
    local target
    if par and par:IsA("BasePart") then target = par.Position
    elseif par and par:IsA("Attachment") then target = par.WorldPosition end
    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not (cam and target and hrp) then return function() end end
    local prevType = cam.CameraType
    local flat = Vector3.new(hrp.Position.X - target.X, 0, hrp.Position.Z - target.Z)
    flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, 1)
    local camPos = hrp.Position + flat * 7 + Vector3.new(0, 3.5, 0)
    pcall(function()
        cam.CameraType = Enum.CameraType.Scriptable
        cam.CFrame = CFrame.lookAt(camPos, target)
    end)
    return function()
        pcall(function()
            cam.CameraType = (prevType == Enum.CameraType.Scriptable) and Enum.CameraType.Custom or prevType
        end)
    end
end

local function HoldPromptReal(pr, stale)
    local hold = tonumber(pr.HoldDuration) or 0
    local base = hold + 0.25
    local guard = State.TouchGuard and UserInputService.TouchEnabled
    local maxT = base + (guard and 2.5 or 0)
    local fired, holding, began = false, false, false
    local conns = {}
    pcall(function()
        conns[#conns + 1] = pr.Triggered:Connect(function(plr)
            if plr == LocalPlayer then fired = true end
        end)
        conns[#conns + 1] = pr.PromptButtonHoldEnded:Connect(function(plr)
            if plr == LocalPlayer then holding = false end
        end)
    end)
    PCInput.Window = PCInput.Window + 1
    local restoreCam = AimCameraAtPrompt(pr)
    local t0 = os.clock()
    while true do
        local el = os.clock() - t0
        if stale and stale() then break end
        if el >= maxT then break end
        if el >= base and (holding or fired or not guard) then break end
        PCInput.Nudge(0.6)
        if not holding and not fired and (not began or guard) then
            local ok = pcall(function() pr:InputHoldBegin() end)
            if not ok then break end
            began, holding = true, true
        end
        task.wait(0.05)
    end
    PCInput.Window = math.max(0, PCInput.Window - 1)
    restoreCam()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    if began then pcall(function() pr:InputHoldEnd() end) end
    return began
end

-- ═══════════════════════════════════════
-- WORK PROMPT PRESSER (กด E "รับงานสุ่ม" / "ทำงาน" จริง ไม่ใช่ยิง Remote อย่างเดียว)
-- ═══════════════════════════════════════
local WorkPromptCache = nil
local function GetWorkPrompts(refresh)
    if WorkPromptCache and not refresh then return WorkPromptCache end
    local list = {}
    for _, d in ipairs(Workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local at = tostring(d.ActionText or ""):lower()
            local ot = tostring(d.ObjectText or ""):lower()
            -- [FIX] ปุ่มตู้ล็อกเกอร์ "ถอดชุด (เลิกงาน)" มีคำว่า "งาน" -> เดิมถูกจับเป็นปุ่มทำงาน แล้วสคริปต์เดินมากด/ยืนที่ตู้ทุกรอบ
            local isLocker = d.Name == "LockerPrompt"
                or at:find("ถอดชุด", 1, true) or at:find("เลิกงาน", 1, true) or at:find("สวมชุด", 1, true)
                or at:find("uniform", 1, true) or at:find("locker", 1, true)
                or ot:find("ตู้", 1, true) or ot:find("locker", 1, true)
            if not isLocker then
                local par = d.Parent
                while par and par ~= Workspace do
                    if par.Name == "JobLockers" or par.Name:find("^Locker_") then isLocker = true break end
                    par = par.Parent
                end
            end
            if not isLocker and (d.Name == "WorkPrompt" or at:find("งาน") or at:find("work") or at:find("job")) then
                table.insert(list, d)
            end
        end
    end
    WorkPromptCache = list
    return list
end

local function PromptWorldPos(pr)
    local par = pr.Parent
    if par and par:IsA("BasePart") then return par.Position end
    if par and par:IsA("Attachment") then return par.WorldPosition end
    return nil
end

local function FindWorkPrompt(pos, maxDist)
    local best, bestD = nil, maxDist
    for _, pr in ipairs(GetWorkPrompts()) do
        if pr.Parent and pr.Enabled and pr:IsDescendantOf(Workspace) then
            local pp = PromptWorldPos(pr)
            if pp then
                local d = (pp - pos).Magnitude
                if d <= bestD then best, bestD = pr, d end
            end
        end
    end
    return best
end

-- กด WorkPrompt ที่อยู่ใกล้ตำแหน่ง pos (<= 8 studs) โดย "กดค้างจริง" ตามเวลา HoldDuration ของปุ่ม
-- (ห้ามแก้ HoldDuration เป็น 0 เพราะเกมจะฟ้อง "กดค้าง E ให้ครบก่อน")
local function PressWorkPrompt(pos, maxDist)
    if typeof(pos) ~= "Vector3" then return false end
    maxDist = maxDist or 8
    local pr = FindWorkPrompt(pos, maxDist)
    if not pr then
        WorkPromptCache = nil -- แมพอาจเพิ่งสตรีมเข้ามา สแกนใหม่หนึ่งรอบ
        pr = FindWorkPrompt(pos, maxDist)
    end
    if not pr then return false end

    local hold = tonumber(pr.HoldDuration) or 0

    -- 1) กดค้างผ่าน InputHoldBegin / InputHoldEnd (เหมือนผู้เล่นกด E ค้าง) + โหมดคอม/กันนิ้วโดนจอ
    PCInput.Nudge(0.05)
    if HoldPromptReal(pr) then
        return true
    end

    -- 2) สำรอง: fireproximityprompt ของ executor (ไม่แตะ HoldDuration)
    if type(fireproximityprompt) == "function" then
        local restoreCam = AimCameraAtPrompt(pr)
        local ok = pcall(fireproximityprompt, pr)
        if ok then task.wait(hold + 0.1) end
        restoreCam()
        return ok
    end
    return false
end

-- [FIX] กด ProximityPrompt ที่รู้ตัวแล้ว (เช่น LockerPrompt) แบบกดค้างตาม HoldDuration
-- เดิมใช้ fireproximityprompt(prompt, 0) ซึ่งหลาย executor ตีความว่า "ยิง 0 ครั้ง" = ไม่เกิดอะไรขึ้น
local function PressPromptObj(pr)
    if not pr then return false end
    local hold = tonumber(pr.HoldDuration) or 0
    PCInput.Nudge(0.05)
    if HoldPromptReal(pr) then
        return true
    end
    if type(fireproximityprompt) == "function" then
        local restoreCam = AimCameraAtPrompt(pr)
        local ok = pcall(fireproximityprompt, pr)
        if ok then task.wait(hold + 0.1) end
        restoreCam()
        return ok
    end
    return false
end

-- step ของงานปัจจุบัน ("go" / "doing" / "carry" ...) หรือ nil ถ้ายังไม่มีงาน
local function GetTaskStep()
    local raw = LocalPlayer:GetAttribute("WorkTask")
    if type(raw) ~= "string" or raw == "" then return nil end
    local ok, obj = pcall(function() return HttpService:JSONDecode(raw) end)
    if ok and type(obj) == "table" then return obj.step or "?" end
    return nil
end

-- กดปุ่มก่อน ถ้าเซิร์ฟเวอร์ไม่ขยับภายใน 1 วินาที (หรือหาปุ่มไม่เจอ) ค่อยยิง Remote สำรอง
local function WorkAction(kind, arg, pos, progressed)
    if PressWorkPrompt(pos, 16) then
        local t0 = os.clock()
        while os.clock() - t0 < 1.0 do
            if progressed() then return true end
            PCInput.Nudge(0.6)
            task.wait(0.1)
        end
    end
    pcall(NetSeal.invoke, WorkRemote, kind, arg)
    return false
end

--- ═══════════════════════════════════════
--- RADAR & 3D PATH VISUALIZER SYSTEM
--- ═══════════════════════════════════════

local function CleanPathVisuals()
    local old = Workspace:FindFirstChild("RVXSimWalkVisuals")
    if old then pcall(old.Destroy, old) end
end

local function RenderPathVisuals(waypoints, color)
    CleanPathVisuals()
    if not State.DrawWalkPath then return nil end
    if not waypoints or #waypoints < 2 then return nil end

    local folder = Instance.new("Folder")
    folder.Name = "RVXSimWalkVisuals"
    folder.Parent = Workspace

    for i = 1, #waypoints - 1 do
        local p1 = waypoints[i].Position + Vector3.new(0, 0.35, 0)
        local p2 = waypoints[i+1].Position + Vector3.new(0, 0.35, 0)
        local dist = (p2 - p1).Magnitude
        if dist > 0.1 then
            local part = Instance.new("Part")
            part.Anchored = true
            part.CanCollide = false
            part.CanTouch = false
            part.CanQuery = false
            part.Material = Enum.Material.Neon
            part.Color = color or Color3.fromRGB(0, 255, 180)
            part.Transparency = 0.3
            part.Size = Vector3.new(0.4, 0.08, dist)
            part.CFrame = CFrame.new((p1 + p2) / 2, p2)
            part.Parent = folder
        end
    end

    -- Destination ring marker
    local lastP = waypoints[#waypoints].Position
    local pin = Instance.new("Part")
    pin.Shape = Enum.PartType.Cylinder
    pin.Anchored = true
    pin.CanCollide = false
    pin.CanQuery = false
    pin.CanTouch = false
    pin.Material = Enum.Material.Neon
    pin.Color = Color3.fromRGB(255, 220, 0)
    pin.Size = Vector3.new(0.15, 3.5, 3.5)
    pin.CFrame = CFrame.new(lastP + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
    pin.Parent = folder

    return folder
end

-- Shared raycast params: ignores own character, own vehicle, path visuals and non-solid parts
local function MakeRayParams(extraExclude)
    local list = {}
    if LocalPlayer.Character then table.insert(list, LocalPlayer.Character) end
    local vis = Workspace:FindFirstChild("RVXSimWalkVisuals")
    if vis then table.insert(list, vis) end
    if extraExclude then table.insert(list, extraExclude) end
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = list
    p.IgnoreWater = true
    p.RespectCanCollide = true
    return p
end

local function FlatDist(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function FeetOf(hrp, hum)
    return hrp.Position - Vector3.new(0, (hum and hum.HipHeight or 2) + hrp.Size.Y / 2, 0)
end

local function GroundPoint(pos, params)
    local hit = Workspace:Raycast(pos + Vector3.new(0, 2.5, 0), Vector3.new(0, -14, 0), params)
    if hit then
        return Vector3.new(pos.X, hit.Position.Y, pos.Z), true
    end
    return Vector3.new(pos.X, pos.Y - 3, pos.Z), false
end

-- True when a body-sized block can walk straight from a to b (no wall / fence / cliff / tall step)
local function IsSegmentClear(a, b, params, radius, strict)
    radius = radius or 1.6
    local stepLimit = strict and 0.7 or 2.6 -- strict: a curb counts as a wall (for vehicles)
    local lift = strict and 0.45 or 1.3
    local a0, aOk = GroundPoint(a, params)
    local b0, bOk = GroundPoint(b, params)
    if not (aOk and bOk) then return false end

    local dir = b0 - a0
    local flat = Vector3.new(dir.X, 0, dir.Z)
    local len = flat.Magnitude
    if len < 1 then return true end

    -- 1. ground continuity (no gaps, cliffs or tall steps)
    local steps = math.clamp(math.ceil(len / (strict and 3 or 4)), 1, 100)
    local prev = a0
    for s = 1, steps - 1 do
        local sample = a0 + dir * (s / steps)
        local g, ok = GroundPoint(Vector3.new(sample.X, math.max(sample.Y, prev.Y), sample.Z), params)
        if not ok or math.abs(g.Y - prev.Y) > stepLimit then return false end
        prev = g
    end
    if math.abs(b0.Y - prev.Y) > stepLimit then return false end

    -- 2. sweep a block (knee height to above head) along the segment
    local blockH = 4.7 - lift
    local from = a0 + Vector3.new(0, lift + blockH / 2, 0)
    local cf = CFrame.lookAt(from, from + flat)
    local size = Vector3.new(radius * 2, blockH, radius * 2)
    local ok, hit = pcall(function()
        return Workspace:Blockcast(cf, size, dir, params)
    end)
    if ok then return hit == nil end

    -- fallback: ray fan if Blockcast is unavailable
    local right = Vector3.new(-flat.Z, 0, flat.X).Unit
    for _, h in ipairs({ 1.3, 3.0, 4.6 }) do
        for _, side in ipairs({ -radius, 0, radius }) do
            local o = a0 + Vector3.new(0, h, 0) + right * side
            if Workspace:Raycast(o, dir, params) then return false end
        end
    end
    return true
end

local function PathLength(wps)
    local total = 0
    for i = 1, #wps - 1 do
        total = total + (wps[i + 1].Position - wps[i].Position).Magnitude
    end
    return total
end

-- Roblox PathfindingService route (walls / fences / scaffolding aware)
-- [FIX] ลองหลายขนาดตัว (ประตูร้านแคบ รัศมี 2.0 อาจผ่านไม่ได้) และปฏิเสธเส้นทางที่จบไม่ถึงเป้าหมาย
-- (เดิมเส้นทางไปจบที่กำแพงอีกฝั่งของร้าน ตัวละครเลยไปติดด้านหลังร้าน)
local function ComputeAgentPath(startPos, endPos, radius, maxEndGap)
    maxEndGap = maxEndGap or 6
    local tried = {}
    for _, r in ipairs({ radius or 2.0, 1.5, 1.1 }) do
        r = math.max(math.floor(r * 10 + 0.5) / 10, 0.8)
        if not tried[r] then
            tried[r] = true
            local path = PathfindingService:CreatePath({
                AgentRadius = r,
                AgentHeight = 5.0,
                AgentCanJump = true,
                WaypointSpacing = 4,
            })
            local ok = pcall(function() path:ComputeAsync(startPos, endPos) end)
            if ok and path.Status == Enum.PathStatus.Success then
                local wps = path:GetWaypoints()
                if #wps >= 2 and FlatDist(wps[#wps].Position, endPos) <= maxEndGap then
                    return wps
                end
            end
        end
    end
    return nil
end

-- [FIX] จุดทางเข้าร้านแบบกำหนดเอง (ใส่พิกัดหน้าประตู/ในประตูได้ ถ้าระบบหาประตูอัตโนมัติไม่เจอ)
-- ตัวอย่าง: { near = Vector3.new(811, 4, 88), range = 45, outside = Vector3.new(x, y, z), inside = Vector3.new(x, y, z) }
local ENTRANCE_HINTS = {
}

local EntranceCache = {}
local function FindEntrances(endPos)
    local key = math.floor(endPos.X / 10) .. "_" .. math.floor(endPos.Z / 10)
    if EntranceCache[key] then return EntranceCache[key] end
    local list = {}
    for _, h in ipairs(ENTRANCE_HINTS) do
        if FlatDist(h.near, endPos) <= (h.range or 45) then
            table.insert(list, { outside = h.outside, inside = h.inside })
        end
    end
    local map = Workspace:FindFirstChild("Map") or Workspace
    for _, d in ipairs(map:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if (n:find("door") or n:find("entrance") or n:find("entry") or n:find("gate"))
                and FlatDist(d.Position, endPos) <= 45 and math.abs(d.Position.Y - endPos.Y) < 10 then
                -- แกนที่บางที่สุดของประตู = แนวตั้งฉาก (ด้านนอก/ด้านใน)
                local sz, cf = d.Size, d.CFrame
                local normal = cf.RightVector
                if sz.Y <= sz.X and sz.Y <= sz.Z then normal = cf.UpVector
                elseif sz.Z <= sz.X then normal = cf.LookVector end
                normal = Vector3.new(normal.X, 0, normal.Z)
                if normal.Magnitude > 0.1 then
                    normal = normal.Unit
                    local a = d.Position + normal * 4
                    local b = d.Position - normal * 4
                    local inside, outside = a, b
                    if FlatDist(b, endPos) < FlatDist(a, endPos) then inside, outside = b, a end
                    table.insert(list, { outside = outside, inside = inside })
                end
            end
        end
    end
    EntranceCache[key] = list
    return list
end

-- เดินไป "หน้าประตูด้านนอก" -> ผ่านประตู -> ไปเป้าหมายด้านใน
local function ComputeViaEntrancePath(startPos, endPos, params)
    local list = FindEntrances(endPos)
    table.sort(list, function(x, y)
        return FlatDist(startPos, x.outside) + FlatDist(x.inside, endPos)
             < FlatDist(startPos, y.outside) + FlatDist(y.inside, endPos)
    end)
    for i = 1, math.min(#list, 5) do
        local e = list[i]
        local o, _ = GroundPoint(e.outside, params)
        local n, _ = GroundPoint(e.inside, params)
        local leg1 = ComputeAgentPath(startPos, o, 1.6, 8)
        if leg1 then
            local leg2 = ComputeAgentPath(n, endPos, 1.6, 8) or {
                { Position = n, Action = Enum.PathWaypointAction.Walk },
                { Position = endPos, Action = Enum.PathWaypointAction.Walk },
            }
            local out = {}
            for _, w in ipairs(leg1) do table.insert(out, w) end
            table.insert(out, { Position = n, Action = Enum.PathWaypointAction.Walk })
            for k = 2, #leg2 do table.insert(out, leg2[k]) end
            return out
        end
    end
    return nil
end

-- City road route (only used as fallback for walking, preferred for long vehicle trips)
local function ComputeRoadPath(startPos, endPos)
    local rs = ReplicatedStorage:FindFirstChild("RoadGraph")
    if not rs then return nil end
    local ok, RoadGraph = pcall(require, rs)
    if not (ok and RoadGraph and RoadGraph.route) then return nil end
    local ok2, wps2d = pcall(RoadGraph.route, startPos, endPos)
    if not ok2 or type(wps2d) ~= "table" or #wps2d == 0 then return nil end

    local gp = RaycastParams.new()
    gp.FilterType = Enum.RaycastFilterType.Include
    gp.FilterDescendantsInstances = { Workspace:FindFirstChild("Map") or Workspace }

    local wps = { { Position = startPos, Action = Enum.PathWaypointAction.Walk } }
    local lastY = startPos.Y
    for _, n in ipairs(wps2d) do
        local hit = Workspace:Raycast(Vector3.new(n.X, math.clamp(lastY + 6, 8, 25), n.Y), Vector3.new(0, -35, 0), gp)
        local y = hit and hit.Position.Y or lastY
        lastY = y
        table.insert(wps, { Position = Vector3.new(n.X, y, n.Y), Action = Enum.PathWaypointAction.Walk })
    end
    table.insert(wps, { Position = endPos, Action = Enum.PathWaypointAction.Walk })
    return wps
end

-- Fix road segments that cross fences / walls by re-routing just that segment
local function RepairPath(wps, params, radius)
    local out = { wps[1] }
    local repairs = 0
    for i = 2, #wps do
        local prev, cur = out[#out], wps[i]
        local blocked = repairs < 6
            and FlatDist(prev.Position, cur.Position) < 160
            and not IsSegmentClear(prev.Position, cur.Position, params, radius)
        if blocked then
            repairs = repairs + 1
            local sub = ComputeAgentPath(prev.Position, cur.Position, radius + 0.4)
            if sub then
                for k = 2, #sub do table.insert(out, sub[k]) end
            else
                table.insert(out, cur)
            end
        else
            table.insert(out, cur)
        end
    end
    return out
end

-- Remove useless zig-zags: jump straight to the farthest waypoint that is still clear
local function SmoothPath(wps, params, radius)
    if #wps <= 2 then return wps end
    local out = { wps[1] }
    local i = 1
    while i < #wps do
        local limit = math.min(#wps, i + 14)
        for k = i + 1, limit do
            if wps[k].Action == Enum.PathWaypointAction.Jump then limit = k break end
        end
        local pick = i + 1
        for j = limit, i + 2, -1 do
            if IsSegmentClear(out[#out].Position, wps[j].Position, params, radius) then
                pick = j
                break
            end
        end
        table.insert(out, wps[pick])
        i = pick
    end
    return out
end

-- Order: direct line (if clear) -> PathfindingService -> roads (validated) -> straight line
local function ComputeNavigationPath(startPos, endPos, opts)
    opts = opts or {}
    local radius = opts.radius or 1.6
    local params = MakeRayParams(opts.exclude)
    local straight = (endPos - startPos).Magnitude
    local direct = {
        { Position = startPos, Action = Enum.PathWaypointAction.Walk },
        { Position = endPos, Action = Enum.PathWaypointAction.Walk },
    }

    -- Vehicles stay on the road network: no straight shortcuts over curbs, medians or sidewalks
    if opts.vehicle then
        local road = ComputeRoadPath(startPos, endPos)
        if road and PathLength(road) <= straight * 3 + 80 then
            return RepairPath(road, params, radius)
        end
        local nav = ComputeAgentPath(startPos, endPos, radius + 0.4)
        if nav then return nav end
        if road then return RepairPath(road, params, radius) end
        return direct
    end

    -- 1. Target visible and open: just go straight, no detour
    if not opts.noShortcut and IsSegmentClear(startPos, endPos, params, radius) then
        return direct
    end

    -- 3. PathfindingService (shortest walkable route around walls / fences)
    local nav = ComputeAgentPath(startPos, endPos, radius + 0.4)
    if nav then
        if opts.noShortcut then return nav end
        return SmoothPath(nav, params, radius)
    end

    -- 3b. [FIX] เป้าหมายอยู่ในอาคาร: เดินไปหน้าประตูก่อน แล้วค่อยเข้าไป
    local via = ComputeViaEntrancePath(startPos, endPos, params)
    if via then return via end

    -- 4. Road fallback (very long distances where pathfinding gives up), segments repaired
    local road = ComputeRoadPath(startPos, endPos)
    if road then
        return SmoothPath(RepairPath(road, params, radius), params, radius)
    end

    return direct
end

-- Draw only the part of the path that is still ahead
local function DrawRemaining(waypoints, idx, fromPos)
    if not State.DrawWalkPath then return end
    local list = { { Position = fromPos } }
    for i = idx, #waypoints do table.insert(list, waypoints[i]) end
    if #list >= 2 then RenderPathVisuals(list) end
end

-- Radar used by vehicles: forward whiskers (ignores own vehicle and non-solid parts)
local function ScanRadarObstacles(root, moveDir, exclude)
    if not State.RadarAvoidance then
        return false, false, Vector3.zero
    end
    local flat = Vector3.new(moveDir.X, 0, moveDir.Z)
    if flat.Magnitude < 0.05 then
        return false, false, Vector3.zero
    end
    local forward = flat.Unit
    local rayParams = MakeRayParams(exclude)

    local origin = root.Position + Vector3.new(0, -0.5, 0)
    local centerHit = Workspace:Raycast(origin, forward * 5.0, rayParams)

    local leftDir = (CFrame.Angles(0, math.rad(25), 0) * forward).Unit
    local leftHit = Workspace:Raycast(origin, leftDir * 4.2, rayParams)

    local rightDir = (CFrame.Angles(0, math.rad(-25), 0) * forward).Unit
    local rightHit = Workspace:Raycast(origin, rightDir * 4.2, rayParams)

    if not centerHit and not leftHit and not rightHit then
        return false, false, Vector3.zero
    end

    if centerHit then
        local highHit = Workspace:Raycast(root.Position + Vector3.new(0, 1.8, 0), forward * 5.0, rayParams)
        if not highHit then
            return true, true, Vector3.zero
        end
    end

    local rightVector = Vector3.new(-forward.Z, 0, forward.X).Unit
    local steer = Vector3.zero
    if leftHit and not rightHit then
        steer = rightVector * 2.5
    elseif rightHit and not leftHit then
        steer = -rightVector * 2.5
    elseif centerHit then
        steer = rightVector * 2.5
    end

    return true, false, steer
end

-- On foot: hop over low props (curbs, pipes) only. No steering, so it never drifts off the path.
local function ShouldHop(feet, dir, params)
    if not State.RadarAvoidance then return false end
    local f = Vector3.new(dir.X, 0, dir.Z)
    if f.Magnitude < 0.1 then return false end
    f = f.Unit * 3.5
    local low = Workspace:Raycast(feet + Vector3.new(0, 1.0, 0), f, params)
    if not low then return false end
    local high = Workspace:Raycast(feet + Vector3.new(0, 4.2, 0), f, params)
    return high == nil
end

--- Realistic humanoid walking simulation (no Noclip, no Tween)
local WALK_ARRIVE = 3.5
local function SimWalk(targetPos, speed, maxTimeout)
    local gen = State.FarmGen
    local char = LocalPlayer.Character
    if not char then return false end
    local hum = char:FindFirstChildWhichIsA("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return false end

    if hum.Sit then
        hum.Sit = false
        task.wait(0.2)
    end

    local walkSpeed = speed or State.MechanicWalkSpeed or 26
    local prevSpeed = hum.WalkSpeed
    hum.WalkSpeed = walkSpeed

    local targetV3 = typeof(targetPos) == "CFrame" and targetPos.Position or targetPos

    local function arrived()
        local p = hrp.Position
        return FlatDist(p, targetV3) <= WALK_ARRIVE and math.abs(p.Y - targetV3.Y) <= 14
    end
    local function finish()
        -- cancel any pending MoveTo so the character never keeps walking after we are done
        pcall(function() hum:MoveTo(hrp.Position) end)
        CleanPathVisuals()
        if not State.WalkSpeedOn then hum.WalkSpeed = prevSpeed end
        return FlatDist(hrp.Position, targetV3) <= 5.0
    end

    if arrived() then return finish() end

    local params = MakeRayParams()
    local planAttempt = 0
    local function plan()
        -- [FIX] หลังติดแล้ว ห้ามตัดตรง/ลัดมุม ใช้เส้นทาง Pathfinding เต็ม ๆ
        return ComputeNavigationPath(FeetOf(hrp, hum), targetV3, { radius = 1.6, noShortcut = planAttempt > 0 })
    end

    local waypoints = plan()
    local idx = 2 -- waypoint 1 is where we already stand
    local timeout = maxTimeout or (PathLength(waypoints) / math.max(walkSpeed, 8) * 1.8 + 10)
    local startTime = os.clock()
    local repaths = 0
    local stuckPos, stuckT = hrp.Position, os.clock()
    local lastSkipCheck = 0

    DrawRemaining(waypoints, idx, FeetOf(hrp, hum))

    while State.Alive and gen == State.FarmGen and os.clock() - startTime < timeout do
        if arrived() then break end
        local wp = waypoints[idx]
        if not wp then break end

        local p = hrp.Position
        local wpPos = wp.Position

        if FlatDist(p, wpPos) <= 2.5 then
            idx = idx + 1
            DrawRemaining(waypoints, idx, FeetOf(hrp, hum))
        else
            -- already passed this waypoint? skip to the next one if the way is open
            local nextWp = waypoints[idx + 1]
            if nextWp and wp.Action ~= Enum.PathWaypointAction.Jump and os.clock() - lastSkipCheck > 0.3 then
                lastSkipCheck = os.clock()
                if (nextWp.Position - p).Magnitude < (nextWp.Position - wpPos).Magnitude
                    and IsSegmentClear(FeetOf(hrp, hum), nextWp.Position, params, 1.6) then
                    idx = idx + 1
                    DrawRemaining(waypoints, idx, FeetOf(hrp, hum))
                    continue
                end
            end

            if wp.Action == Enum.PathWaypointAction.Jump and FlatDist(p, wpPos) < 5 then
                hum.Jump = true
            end
            if ShouldHop(FeetOf(hrp, hum), wpPos - p, params) then
                hum.Jump = true
            end
            hum:MoveTo(wpPos)
            task.wait(0.05)
        end

        -- stuck detection: jump, then re-plan from the current position
        if os.clock() - stuckT > 1.2 then
            if (hrp.Position - stuckPos).Magnitude < 1.2 and not arrived() then
                if repaths >= 4 then break end
                repaths = repaths + 1
                planAttempt = repaths
                hum.Jump = true
                waypoints = plan()
                idx = 2
                timeout = timeout + 6
                DrawRemaining(waypoints, idx, FeetOf(hrp, hum))
            end
            stuckPos, stuckT = hrp.Position, os.clock()
        end
    end

    -- last few studs straight to the target
    if State.Alive and gen == State.FarmGen and not arrived() and FlatDist(hrp.Position, targetV3) < 12 then
        hum:MoveTo(targetV3)
        local t0 = os.clock()
        while os.clock() - t0 < 1.5 and not arrived() do task.wait(0.05) end
    end

    return finish()
end

-- [FIX] เดินไปยืนในระยะที่ปุ่ม E "ขึ้นจริง" (ไม่ใช่แค่ไปที่พิกัดสำรอง)
-- เดิมไปยืนที่จุดพิกัดตายตัว ถ้าจุดนั้นไกล/ถูกบังจากปุ่มจริง ปุ่ม E จะไม่ขึ้นบนจอ ทั้งที่ปิดออโต้แล้วเดินไปเองปุ่มขึ้นปกติ
-- คืนค่าตำแหน่งของปุ่มจริง (หรือจุดเดิมถ้าหาปุ่มไม่เจอ) เพื่อใช้กดต่อ
local function WalkToWorkPrompt(pos, speed)
    local pr = FindWorkPrompt(pos, 60)
    if not pr then
        WorkPromptCache = nil
        pr = FindWorkPrompt(pos, 60)
    end
    local pp = pr and PromptWorldPos(pr)
    if not pp then
        SimWalk(pos, speed)
        return pos
    end
    local reach = tonumber(pr.MaxActivationDistance) or 10
    -- จุดยืนเดิมอยู่ในระยะปุ่มอยู่แล้ว -> ใช้จุดเดิม  ไม่งั้นยืนห่างปุ่มประมาณครึ่งหนึ่งของระยะกด
    local stand = pos
    if (pp - pos).Magnitude > math.min(reach, 10) * 0.8 then
        local hrp0 = SafeRoot()
        local from = hrp0 and hrp0.Position or pos
        local dir = Vector3.new(from.X - pp.X, 0, from.Z - pp.Z)
        dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1)
        local g = GroundPoint(pp + dir * math.clamp(reach * 0.45, 3, 6), MakeRayParams())
        stand = g + Vector3.new(0, 0.5, 0)
    end
    SimWalk(stand, speed)
    -- ยังไม่ถึงระยะกด -> ขยับเข้าใกล้ปุ่มอีกนิด
    local hrp = SafeRoot()
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildWhichIsA("Humanoid")
    if hrp and hum and (hrp.Position - pp).Magnitude > reach - 0.5 then
        hum:MoveTo(pp)
        local t0 = os.clock()
        while os.clock() - t0 < 1.5 and (hrp.Position - pp).Magnitude > reach - 1.5 do task.wait(0.05) end
    end
    return pp
end

-- Ensure player is mounted on a MOTORCYCLE for SimRide
local function EnsureMotorcycle()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hum = char:FindFirstChildWhichIsA("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return nil end

    local function isMotorcycle(model)
        if not model then return false end
        local n = model.Name:upper()
        local tag = tostring(model:GetAttribute("VehicleTag") or ""):upper()
        return n:find("PCX") or n:find("WAVE") or n:find("VESPA") or n:find("XMAX") or n:find("LEAD") or n:find("GIORNO") or n:find("SPORT") or n:find("DREAM") or tag:find("PCX") or tag:find("BIKE") or tag:find("WAVE")
    end

    -- 1. Check if already sitting on a motorcycle
    if hum.Sit and hum.SeatPart then
        local currentVeh = hum.SeatPart:FindFirstAncestorOfClass("Model")
        if isMotorcycle(currentVeh) then
            return currentVeh
        end
    end

    -- 2. Check if player has a spawned motorcycle in SpawnedVehicles
    local sv = Workspace:FindFirstChild("SpawnedVehicles")
    local myBike = nil
    if sv then
        for _, v in ipairs(sv:GetChildren()) do
            if v:GetAttribute("OwnerUserId") == LocalPlayer.UserId and isMotorcycle(v) then
                myBike = v
                break
            end
        end
    end

    -- 3. If no motorcycle is spawned, spawn PCX160
    if not myBike then
        pcall(NetSeal.invoke, GarageRemote, "Spawn", "PCX160")
        task.wait(1.2)
        if sv then
            for _, v in ipairs(sv:GetChildren()) do
                if v:GetAttribute("OwnerUserId") == LocalPlayer.UserId and isMotorcycle(v) then
                    myBike = v
                    break
                end
            end
        end
    end

    -- 4. Mount the motorcycle
    if myBike and hum then
        -- crash recovery: stand the bike up, repair it, get the character back on its feet
        pcall(function()
            local root = myBike.PrimaryPart or myBike:FindFirstChildWhichIsA("BasePart", true)
            if root and root.CFrame.UpVector.Y < 0.85 then
                local look = root.CFrame.LookVector
                local yaw = math.atan2(-look.X, -look.Z)
                myBike:PivotTo(CFrame.new(root.Position + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, yaw, 0))
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
            if CareShared.health(myBike) < 97 then
                NetSeal.invoke(CareRemote, "Repair", myBike)
            end
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
        local seat = myBike:FindFirstChildWhichIsA("VehicleSeat", true) or myBike:FindFirstChildWhichIsA("Seat", true)
        if seat then
            hrp.CFrame = seat.CFrame + Vector3.new(0, 1.5, 0)
            task.wait(0.15)
            seat:Sit(hum)
            task.wait(0.4)
            -- Start bike engine and raise stand
            pcall(function()
                local remoteName = myBike:GetAttribute("VehicleTag") and (myBike:GetAttribute("VehicleTag") .. "Remote") or "PCX160Remote"
                local remote = ReplicatedStorage:FindFirstChild(remoteName) or ReplicatedStorage:FindFirstChild("PCX160Remote")
                if remote then
                    NetSeal.fire(remote, "Stand", false)
                    NetSeal.fire(remote, "Engine", true)
                end
            end)
        end
    end

    return myBike
end

-- SimRide: motorcycle driving along roads (Delivery only).
-- Smooth steering, slows down for corners / the destination, slides along curbs instead of hitting them,
-- and recovers automatically after a crash.
local function SimRide(targetPos, speed, maxTimeout)
    local gen = State.FarmGen
    local char = LocalPlayer.Character
    if not char then return false end
    local hum = char:FindFirstChildWhichIsA("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return false end

    local targetV3 = typeof(targetPos) == "CFrame" and targetPos.Position or targetPos

    local bike = EnsureMotorcycle()
    if not bike or not hum.Sit then
        return SimWalk(targetV3, speed or State.DeliveryWalkSpeed or 28, maxTimeout)
    end

    local chassis = bike.PrimaryPart or bike:FindFirstChild("Chassis") or bike:FindFirstChild("RootPart") or hum.SeatPart
    if not chassis then
        return SimWalk(targetV3, speed or State.DeliveryWalkSpeed or 28, maxTimeout)
    end

    local seat = hum.SeatPart
    local rideSpeed = speed or State.DeliveryRideSpeed or 65
    local ARRIVE = 10.0

    -- make sure the engine is on and the stand is up (a crash switches the engine off)
    pcall(function()
        local tag = bike:GetAttribute("VehicleTag")
        local remote = ReplicatedStorage:FindFirstChild(tag and (tag .. "Remote") or "PCX160Remote")
            or ReplicatedStorage:FindFirstChild("PCX160Remote")
        if remote then
            NetSeal.fire(remote, "Stand", false)
            NetSeal.fire(remote, "Engine", true)
        end
    end)

    local function stopBike()
        chassis.AssemblyLinearVelocity = Vector3.zero
        chassis.AssemblyAngularVelocity = Vector3.zero
        if seat and seat:IsA("VehicleSeat") then
            seat.ThrottleFloat = 0
            seat.SteerFloat = 0
        end
        CleanPathVisuals()
    end

    if FlatDist(chassis.Position, targetV3) <= ARRIVE then
        stopBike()
        return true
    end

    local params = MakeRayParams(bike)
    local function plan()
        return ComputeNavigationPath(chassis.Position, targetV3, { vehicle = true, radius = 2.4, exclude = bike })
    end

    local waypoints = plan()
    local idx = 2
    local timeout = maxTimeout or (PathLength(waypoints) / math.max(rideSpeed * 0.6, 15) + 20)
    local startTime = os.clock()
    local repaths = 0
    local stuckPos, stuckT = chassis.Position, os.clock()
    local lastSkipCheck = 0

    local look = chassis.CFrame.LookVector
    local heading = Vector3.new(look.X, 0, look.Z)
    heading = heading.Magnitude > 0.1 and heading.Unit or Vector3.new(1, 0, 0)
    local curSpeed = Vector3.new(chassis.AssemblyLinearVelocity.X, 0, chassis.AssemblyLinearVelocity.Z).Magnitude

    DrawRemaining(waypoints, idx, chassis.Position)

    while State.Alive and gen == State.FarmGen and hum.Sit and os.clock() - startTime < timeout do
        local cp = chassis.Position
        local distFinal = FlatDist(cp, targetV3)
        if distFinal <= ARRIVE then break end
        local wp = waypoints[idx]
        if not wp then break end
        local wpPos = wp.Position

        local isLast = (idx == #waypoints)
        if FlatDist(cp, wpPos) <= (isLast and ARRIVE or 7.0) then
            idx = idx + 1
            DrawRemaining(waypoints, idx, chassis.Position)
        else
            local nextWp = waypoints[idx + 1]

            -- passed this waypoint already? skip it (strict check so we never cut across a curb)
            if nextWp and os.clock() - lastSkipCheck > 0.4 then
                lastSkipCheck = os.clock()
                if (nextWp.Position - cp).Magnitude < (nextWp.Position - wpPos).Magnitude
                    and FlatDist(cp, wpPos) < 14
                    and IsSegmentClear(cp, nextWp.Position, params, 2.4, true) then
                    idx = idx + 1
                    DrawRemaining(waypoints, idx, chassis.Position)
                    continue
                end
            end

            local flatDir = Vector3.new(wpPos.X - cp.X, 0, wpPos.Z - cp.Z)
            if flatDir.Magnitude < 0.2 then
                idx = idx + 1
            else
                local desired = flatDir.Unit

                -- target speed: slow down before corners and near the destination
                local dWp = flatDir.Magnitude
                local spd = rideSpeed
                if nextWp then
                    local nd = Vector3.new(nextWp.Position.X - wpPos.X, 0, nextWp.Position.Z - wpPos.Z)
                    if nd.Magnitude > 0.5 and dWp < 38 then
                        local ang = math.deg(math.acos(math.clamp(desired:Dot(nd.Unit), -1, 1)))
                        local cornerSpeed = rideSpeed * (1 - 0.7 * math.clamp(ang / 90, 0, 1))
                        local k = math.clamp((dWp - 8) / 30, 0, 1)
                        spd = math.min(spd, cornerSpeed + (rideSpeed - cornerSpeed) * k)
                    end
                end
                spd = math.min(spd, 25 + distFinal * 0.6)

                -- obstacle radar (cars, poles) + curb whisker: slide along the curb instead of hitting it
                local steerOffset = Vector3.zero
                if State.RadarAvoidance then
                    local hasObs, _, steer = ScanRadarObstacles(chassis, desired * 10.0, bike)
                    if hasObs then steerOffset = steer end
                end
                local finalDir = (desired + steerOffset * 0.4).Unit

                local ground = GroundPoint(cp, params)
                local curb = Workspace:Raycast(ground + Vector3.new(0, 0.6, 0), finalDir * 9, params)
                if curb and math.abs(curb.Normal.Y) < 0.5 then
                    local n = Vector3.new(curb.Normal.X, 0, curb.Normal.Z)
                    if n.Magnitude > 0.1 then
                        finalDir = (finalDir + n.Unit * 0.9).Unit
                    end
                    spd = math.min(spd, 28)
                end

                -- smooth heading + smooth speed (no sudden direction changes that make the bike crash)
                local newHeading = heading:Lerp(finalDir, 0.22)
                heading = newHeading.Magnitude > 0.05 and newHeading.Unit or finalDir
                curSpeed = curSpeed + (spd - curSpeed) * 0.3

                chassis.CFrame = CFrame.lookAt(cp, cp + heading)
                chassis.AssemblyLinearVelocity = Vector3.new(heading.X * curSpeed, chassis.AssemblyLinearVelocity.Y, heading.Z * curSpeed)
                chassis.AssemblyAngularVelocity = Vector3.zero
                if seat and seat:IsA("VehicleSeat") then
                    seat.ThrottleFloat = curSpeed > 6 and 1.0 or 0
                end
                task.wait(0.04)
            end
        end

        -- stuck detection: re-plan from the current position
        if os.clock() - stuckT > 1.5 then
            if (chassis.Position - stuckPos).Magnitude < 3 then
                if repaths >= 3 then break end
                repaths = repaths + 1
                waypoints = plan()
                idx = 2
                timeout = timeout + 8
                DrawRemaining(waypoints, idx, chassis.Position)
            end
            stuckPos, stuckT = chassis.Position, os.clock()
        end
    end

    local crashed = State.Alive and gen == State.FarmGen and not hum.Sit
    stopBike()
    if crashed then
        -- thrown off the bike: let the ragdoll settle, the next step re-mounts / repairs / restarts the engine
        task.wait(0.8)
    end
    return FlatDist(chassis.Position, targetV3) <= 18.0
end

local function GetSeatedVeh()
    local char = LocalPlayer.Character
    if not char then return nil, "No character found" end
    local humanoid = char:FindFirstChildWhichIsA("Humanoid")
    if humanoid and humanoid.SeatPart then
        local veh = humanoid.SeatPart:FindFirstAncestorOfClass("Model")
        if veh then return veh end
    end
    local sv = Workspace:FindFirstChild("SpawnedVehicles")
    if sv then
        for _, v in ipairs(sv:GetChildren()) do
            if v:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                return v
            end
        end
    end
    return nil, "Please sit in your vehicle first!"
end

local function EnsureBay(veh)
    if veh and veh.PrimaryPart then
        veh.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
        veh.PrimaryPart.AssemblyAngularVelocity = Vector3.zero
    end
end

-- ═══════════════════════════════════════
-- ECU 2.00X MAX POWER ENFORCEMENT
-- ═══════════════════════════════════════
pcall(function()
    if hookfunction and EcuShared and EcuShared.gain then
        hookfunction(EcuShared.gain, function(veh)
            if State.ForceMaxEcu then
                return 2.0
            end
            local Attribute = veh and veh:GetAttribute("EcuGain")
            return typeof(Attribute) ~= "number" and 1 or math.clamp(Attribute, EcuShared.GAIN_MIN, EcuShared.GAIN_MAX)
        end)
    end
end)
task.spawn(function()
    while State.Alive do
        task.wait(1)
        if State.ForceMaxEcu then
            pcall(function()
                local spawned = Workspace:FindFirstChild("SpawnedVehicles")
                if spawned then
                    for _, veh in ipairs(spawned:GetChildren()) do
                        if veh:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                            if veh:GetAttribute("EcuGain") ~= 2.0 then
                                veh:SetAttribute("EcuGain", 2.0)
                                veh:SetAttribute("EcuFeedback", HttpService:JSONEncode({
                                    Afr = 1.0, Ign = 1.0, Air = 1.0, Tps = 1.0, Oil = 1.0, Fuel = 1.0
                                }))
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- ═══════════════════════════════════════
-- FAKE NAME & STREAMER MODE ANONYMIZER
-- ═══════════════════════════════════════
local RealName = LocalPlayer.Name
local RealDisplayName = LocalPlayer.DisplayName

local function ApplyFakeName()
    if not State.FakeNameEnabled then return end
    local targetName = State.FakeName or "RVX"

    -- 1. Character Nametag & Humanoid
    local char = LocalPlayer.Character
    if char then
        local tag = char:FindFirstChild("Nametag", true)
        local pn = tag and tag:FindFirstChild("PlayerName")
        if pn and pn.Text ~= targetName then
            pn.Text = targetName
        end
        local hum = char:FindFirstChildWhichIsA("Humanoid")
        if hum and hum.DisplayName ~= targetName then
            hum.DisplayName = targetName
        end
    end

    -- 2. PlayerGui TextLabels
    local pgui = LocalPlayer:FindFirstChild("PlayerGui")
    if pgui then
        for _, v in ipairs(pgui:GetDescendants()) do
            if v:IsA("TextLabel") and (v.Text:find(RealName) or v.Text:find(RealDisplayName)) then
                v.Text = v.Text:gsub(RealName, targetName):gsub(RealDisplayName, targetName)
            end
        end
    end

    -- 3. Vehicle OwnerName Attributes & Labels
    local sv = Workspace:FindFirstChild("SpawnedVehicles")
    if sv then
        for _, veh in ipairs(sv:GetChildren()) do
            if veh:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                if veh:GetAttribute("OwnerName") ~= targetName then
                    pcall(veh.SetAttribute, veh, "OwnerName", targetName)
                end
            end
        end
    end
end

-- Hook CharacterAdded & Nametag change
local function HookCharacterNametag(char)
    if not char then return end
    task.spawn(function()
        local tag = char:WaitForChild("Nametag", 10)
        local pn = tag and tag:WaitForChild("PlayerName", 10)
        if pn then
            if State.FakeNameEnabled then
                pn.Text = State.FakeName or "RVX"
            end
            Conns[#Conns + 1] = pn:GetPropertyChangedSignal("Text"):Connect(function()
                if State.FakeNameEnabled and pn.Text ~= State.FakeName then
                    pn.Text = State.FakeName
                end
            end)
        end
        local hum = char:WaitForChild("Humanoid", 10)
        if hum and State.FakeNameEnabled then
            hum.DisplayName = State.FakeName
        end
    end)
end

if LocalPlayer.Character then
    HookCharacterNametag(LocalPlayer.Character)
end
Conns[#Conns + 1] = LocalPlayer.CharacterAdded:Connect(HookCharacterNametag)

-- Continuous background sync
task.spawn(function()
    while State.Alive do
        if State.FakeNameEnabled then
            pcall(ApplyFakeName)
        end
        task.wait(UserInputService.TouchEnabled and 4 or 1.5)
    end
end)

-- Metatable Index Hook for complete local spoofing
pcall(function()
    if type(hookmetamethod) == "function" and type(checkcaller) == "function" and type(newcclosure) == "function" and not UserInputService.TouchEnabled then
        local oldIndex
        oldIndex = hookmetamethod(game, "__index", newcclosure(function(self, key)
            if not checkcaller() and State.FakeNameEnabled then
                if self == LocalPlayer then
                    if key == "DisplayName" or key == "Name" then
                        return State.FakeName or "RVX"
                    end
                end
            end
            return oldIndex(self, key)
        end))
    end
end)
-- Fast job uniform switch via Lockers (Anti-Cheat Safe: Navigates via SimWalk / SimRide, Zero TP)
local function SwitchJob(targetJob)
    local gen = State.FarmGen
    local currentJob = LocalPlayer:GetAttribute("Job")
    local currentUniform = LocalPlayer:GetAttribute("Uniform")
    if currentJob == targetJob and currentUniform == targetJob then
        return true
    end

    local function getLockerFolder()
        local m = Workspace:FindFirstChild("Map")
        return m and m:FindFirstChild("JobLockers")
    end
    local lockerFolder = getLockerFolder()
    if not lockerFolder then
        -- [FIX] แมพยังไม่สตรีมเข้ามา (อยู่ไกลตู้) -> เดินไปจุดตู้สำรองก่อนเพื่อให้โหลด แล้วลองใหม่
        local spot = LockerSpot(targetJob)
        if (targetJob == "Delivery") then
            SimRide(spot, 65)
        else
            SimWalk(spot, 28)
        end
        if not State.Alive or gen ~= State.FarmGen then return false end
        for _ = 1, 20 do
            lockerFolder = getLockerFolder()
            if lockerFolder and lockerFolder:FindFirstChild("Locker_" .. targetJob) then break end
            task.wait(0.25)
        end
        if not lockerFolder then return false end
    end

    -- Only Delivery uses the motorcycle; Mechanic / Builder always walk
    local allowRide = (targetJob == "Delivery")
    -- Safe helper to travel to locker cabinet and equip uniform
    local function TravelAndEquip(lockerObj)
        if not lockerObj then return false end
        if not State.Alive or gen ~= State.FarmGen then return false end
        local cab = lockerObj:FindFirstChild("Cabinet")
        local prompt = cab and cab:FindFirstChild("LockerPrompt")
        if not (cab and prompt) then return false end

        local targetPos = (cab.CFrame * CFrame.new(0, 0, 2.5)).Position
        do -- [FIX] เลือกด้านหน้าตู้ที่ไม่ติดกำแพง
            local rp = MakeRayParams()
            for _, off in ipairs({ Vector3.new(0, 0, 2.5), Vector3.new(0, 0, -2.5), Vector3.new(2.5, 0, 0), Vector3.new(-2.5, 0, 0) }) do
                local c = (cab.CFrame * CFrame.new(off)).Position
                local g, gok = GroundPoint(c, rp)
                if gok then
                    local o = g + Vector3.new(0, 2.5, 0)
                    local hit = Workspace:Raycast(o, Vector3.new(cab.Position.X, o.Y, cab.Position.Z) - o, rp)
                    if not hit or hit.Instance:IsDescendantOf(lockerObj) then
                        targetPos = g + Vector3.new(0, 0.5, 0)
                        break
                    end
                end
            end
        end
        local hrp = SafeRoot()
        if not hrp then return false end

        local dist = (Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z) - hrp.Position).Magnitude

        -- If far (> 75 studs), ride motorcycle near entrance first, then walk in
        if allowRide and dist > 75 then
            local parkPos = (cab.CFrame * CFrame.new(0, 0, 15)).Position
            SimRide(parkPos, 65)
            task.wait(0.3)
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildWhichIsA("Humanoid")
            if hum and hum.Sit then
                hum.Sit = false
                task.wait(0.3)
            end
        end

        -- Walk directly to the locker cabinet
        SimWalk(targetPos, 28)
        task.wait(0.2)

        if not State.Alive or gen ~= State.FarmGen then return false end
        -- Activate locker prompt within legitimate proximity
        hrp = SafeRoot()
        if hrp and (hrp.Position - cab.Position).Magnitude <= 12 then
            PressPromptObj(prompt)
            task.wait(0.8)
            return true
        end
        return false
    end

    -- 1. If currently wearing another uniform, strip it off first
    if currentJob and currentJob ~= "Citizen" and currentUniform and currentUniform ~= targetJob then
        local currentLocker = lockerFolder:FindFirstChild("Locker_" .. currentJob)
        if currentLocker then
            TravelAndEquip(currentLocker)
        end
    end

    -- 2. Travel to the target job locker and wear the uniform
    local targetLocker = lockerFolder:FindFirstChild("Locker_" .. targetJob)
    if targetLocker then
        TravelAndEquip(targetLocker)
    end

    return LocalPlayer:GetAttribute("Job") == targetJob
end
-- [FIX] กันเดินไปตู้ล็อกเกอร์ทุกครั้งหลังทำงานเสร็จ
-- เดิม: เห็น Job ไม่ตรงแค่เสี้ยววินาที (เช่นตอนเกมรีเซ็ตแอตทริบิวต์หลังจบงาน/ตอนมินิเกม FarmCheck) ก็เดินไปตู้ทันที
-- ใหม่: ต้องไม่ตรงต่อเนื่องอย่างน้อย 4 วิ + ไม่มีงาน/มินิเกมค้างอยู่ ถึงจะไปเปลี่ยนชุด
local JobMismatch = { job = nil, since = 0 }
local function FarmCheckOpen()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local g = pg and pg:FindFirstChild("FarmCheck")
    if not (g and g.Enabled) then return false end
    -- GUI อาจเปิดค้างไว้แต่ซ่อนเฟรมข้างใน: นับว่า "เปิด" ก็ต่อเมื่อมีปุ่มที่มองเห็นจริง
    for _, d in ipairs(g:GetDescendants()) do
        if d:IsA("GuiButton") and d.AbsoluteSize.X > 0 and d.AbsoluteSize.Y > 0 then
            local cur, shown = d, true
            while cur and cur ~= g do
                if cur:IsA("GuiObject") and not cur.Visible then shown = false break end
                cur = cur.Parent
            end
            if shown then return true end
        end
    end
    return false
end
local function NeedSwitchJob(target)
    local cur = LocalPlayer:GetAttribute("Job")
    if cur == target then
        JobMismatch.job = nil
        return false
    end
    -- มีงาน/มินิเกมค้างอยู่ ห้ามออกไปเปลี่ยนชุด
    local key = tostring(cur)
    if JobMismatch.job ~= key then
        JobMismatch.job, JobMismatch.since = key, os.clock()
        return false
    end
    local waited = os.clock() - JobMismatch.since
    if FarmCheckOpen() and waited < 30 then return false end
    local wt = LocalPlayer:GetAttribute("WorkTask")
    -- งานค้างแต่ Job ไม่ตรง: รอ 10 วิแล้วไปเปลี่ยนชุดอยู่ดี (กันนิ่งค้าง)
    if type(wt) == "string" and wt ~= "" and waited < 10 then return false end
    return waited >= 4
end
-- log ทุกครั้งที่ Job เปลี่ยน เพื่อดูว่าเกมรีเซ็ตงานตอนไหน
pcall(function()
    local last = LocalPlayer:GetAttribute("Job")
    Conns[#Conns + 1] = LocalPlayer:GetAttributeChangedSignal("Job"):Connect(function()
        local nowJob = LocalPlayer:GetAttribute("Job")
        warn("[RVX Hub] Job changed: " .. tostring(last) .. " -> " .. tostring(nowJob)
            .. " | FarmCheckOpen=" .. tostring(FarmCheckOpen()))
        last = nowJob
    end)
end)
-- ═══════════════════════════════════════
-- AUTO FARM LOOPS
-- ═══════════════════════════════════════
-- Mechanic Auto Farm
local function RunMechanicStep()
    local gen = State.FarmGen
    local function stale()
        return not State.Alive or gen ~= State.FarmGen or not (State.Kaitun or State.AutoMechanic)
    end
    local currentJob = LocalPlayer:GetAttribute("Job")
    if currentJob ~= "Mechanic" then
        if NeedSwitchJob("Mechanic") then SwitchJob("Mechanic") end
        return
    end
    local taskRaw = LocalPlayer:GetAttribute("WorkTask")
    local taskObj = nil
    if type(taskRaw) == "string" and taskRaw ~= "" then
        pcall(function() taskObj = HttpService:JSONDecode(taskRaw) end)
    end
    -- No task: check cooldown and Take task from Board
    if not taskObj then
        local nextAt = LocalPlayer:GetAttribute("WorkNextAt") or 0
        local waitLeft = nextAt - Workspace:GetServerTimeNow()
        if waitLeft <= 0 then
            local boardPos = PlacePos("Mechanic_Board")
            if State.MechanicMoveMode == "SimWalk" then
                boardPos = WalkToWorkPrompt(boardPos, State.MechanicWalkSpeed)
            else
                SafeTeleport(boardPos + Vector3.new(0, 1.0, 0))
            end
            if stale() then return end
            task.wait(0.2)
            if stale() then return end
            WorkAction("Take", nil, boardPos, function() return GetTaskStep() ~= nil end)
            task.wait(0.4)
        end
        return
    end
    -- Step: "go" -> Walk to station and invoke "Do"
    if taskObj.step == "go" then
        local station = taskObj.station
        local stationPos = PlacePos("Mechanic_" .. tostring(station))
        if typeof(stationPos) == "Vector3" then
            if State.MechanicMoveMode == "SimWalk" then
                stationPos = WalkToWorkPrompt(stationPos, State.MechanicWalkSpeed)
            else
                SafeTeleport(stationPos + Vector3.new(0, 1.5, 0))
            end
            if stale() then return end
            task.wait(0.2)
            if stale() then return end
            WorkAction("Do", station, stationPos, function()
                local st = GetTaskStep()
                return st ~= nil and st ~= "go"
            end)
            task.wait(0.4)
        end
        return
    end
    -- Step: "doing" -> Wait MIN_TIME (3.2s) and invoke "Done"
    if taskObj.step == "doing" then
        PCInput.Nudge(0.05)
        HoldWait(State.MechanicDelay, stale)
        if stale() then return end
        pcall(NetSeal.invoke, WorkRemote, "Done", 1)
        task.wait(0.5)
        if GetTaskStep() == "doing" then DumpGui("Work") end
        return
    end
end
-- Builder Auto Farm (ใช้ขั้นตอนเดียวกับงานช่าง: เดินไปป้าย -> กด E รับงานสุ่ม -> เดินไปจุดงาน -> กด E เริ่มงาน)
local function RunBuilderStep()
    local gen = State.FarmGen
    local function stale()
        return not State.Alive or gen ~= State.FarmGen or not State.AutoBuilder
    end
    local currentJob = LocalPlayer:GetAttribute("Job")
    if currentJob ~= "Builder" then
        if NeedSwitchJob("Builder") then SwitchJob("Builder") end
        return
    end
    local taskRaw = LocalPlayer:GetAttribute("WorkTask")
    local taskObj = nil
    if type(taskRaw) == "string" and taskRaw ~= "" then
        pcall(function() taskObj = HttpService:JSONDecode(taskRaw) end)
    end
    local function DoBuilderMove(pos)
        -- เดินเหมือนงานช่างเสมอ (ไม่วาร์ป ไม่ขี่รถ) และยืนในระยะที่ปุ่ม E ขึ้นจริง
        return WalkToWorkPrompt(pos, State.BuilderWalkSpeed)
    end

    -- ยังไม่มีงาน: เดินไปป้ายแล้วกด E รับงานสุ่ม
    if not taskObj then
        local nextAt = LocalPlayer:GetAttribute("WorkNextAt") or 0
        local waitLeft = nextAt - Workspace:GetServerTimeNow()
        if waitLeft <= 0 then
            local boardPos = PlacePos("Builder_Board")
            boardPos = DoBuilderMove(boardPos)
            if stale() then return end
            task.wait(0.2)
            if stale() then return end
            WorkAction("Take", nil, boardPos, function() return GetTaskStep() ~= nil end)
            task.wait(0.4)
        end
        return
    end
    -- carry: ยกปูนจากกองปูนไปโม่ (กด E ที่กองปูนก่อนถ้ามีปุ่ม แล้วไปกด E ที่โม่)
    if taskObj.step == "carry" then
        local pilePos = PlacePos("Builder_Pile")
        if typeof(pilePos) == "Vector3" and FindWorkPrompt(pilePos, 16) then
            pilePos = DoBuilderMove(pilePos)
            if stale() then return end
            task.wait(0.2)
            if stale() then return end
            if PressWorkPrompt(pilePos, 16) then task.wait(0.5) end
            if stale() or GetTaskStep() ~= "carry" then return end
        end
        local mixerPos = PlacePos("Builder_Mixer")
        mixerPos = DoBuilderMove(mixerPos)
        if stale() then return end
        task.wait(0.2)
        if stale() then return end
        WorkAction("Done", 1, mixerPos, function() return GetTaskStep() ~= "carry" end)
        task.wait(0.5)
        return
    end
    -- go: เดินไปจุดงาน (ก่ออิฐ/ทาสี) แล้วกด E เริ่มงาน
    if taskObj.step == "go" then
        local station = taskObj.station
        local stationPos = PlacePos("Builder_" .. tostring(station))
        if typeof(stationPos) == "Vector3" then
            stationPos = DoBuilderMove(stationPos)
            if stale() then return end
            task.wait(0.2)
            if stale() then return end
            WorkAction("Do", station, stationPos, function()
                local st = GetTaskStep()
                return st ~= nil and st ~= "go"
            end)
            task.wait(0.4)
        end
        return
    end
    -- doing: รอเวลางานแล้วส่งงาน
    if taskObj.step == "doing" then
        PCInput.Nudge(0.05)
        HoldWait(State.MechanicDelay, stale)
        if stale() then return end
        pcall(NetSeal.invoke, WorkRemote, "Done", 1)
        task.wait(0.5)
        if GetTaskStep() == "doing" then DumpGui("Work") end
        return
    end
end
-- Delivery Auto Farm (Rider Delivery)
local function RunDeliveryStep()
    local gen = State.FarmGen
    local function stale()
        return not State.Alive or gen ~= State.FarmGen or not State.AutoDelivery
    end
    local currentJob = LocalPlayer:GetAttribute("Job")
    if currentJob ~= "Delivery" then
        if NeedSwitchJob("Delivery") then SwitchJob("Delivery") end
        return
    end
    local delState = LocalPlayer:GetAttribute("DeliveryState") or "Off"
    if delState == "Off" then
        pcall(NetSeal.invoke, DeliveryRemote, "Start", State.DeliveryMode)
        task.wait(1)
        return
    end
    if delState == "Offer" and State.AutoAcceptOffer then
        pcall(NetSeal.invoke, DeliveryRemote, "Accept", nil)
        task.wait(0.5)
        return
    end
    local jobRaw = LocalPlayer:GetAttribute("DeliveryJob")
    local jobObj = nil
    if type(jobRaw) == "string" and jobRaw ~= "" then
        pcall(function() jobObj = HttpService:JSONDecode(jobRaw) end)
    end
    if not jobObj then return end

    local function DoDeliveryMove(target)
        if State.DeliveryMoveMode == "SimRide" then
            SimRide(target, State.DeliveryRideSpeed)
        elseif State.DeliveryMoveMode == "SimWalk" then
            SimWalk(target, State.DeliveryWalkSpeed)
        else
            SafeTeleport(target + Vector3.new(0, 1.5, 0))
        end
    end

    local function ConfirmWhenArrived()
        for _ = 1, 6 do
            if stale() then return end
            if LocalPlayer:GetAttribute("DeliveryArrived") == true then
                pcall(NetSeal.invoke, DeliveryRemote, "Confirm", nil)
                task.wait(0.5)
                break
            end
            task.wait(0.3)
        end
    end

    if delState == "ToShop" and jobObj.shop then
        local target = Vector3.new(jobObj.shop.x, (jobObj.shop.y or 1) + 2, jobObj.shop.z)
        DoDeliveryMove(target)
        if stale() then return end
        task.wait(0.4)
        ConfirmWhenArrived()
        return
    end
    if delState == "ToHome" and jobObj.home then
        local target = Vector3.new(jobObj.home.x, (jobObj.home.y or 1) + 2, jobObj.home.z)
        DoDeliveryMove(target)
        if stale() then return end
        task.wait(0.4)
        ConfirmWhenArrived()
        return
    end
end
-- Master Farm Worker Thread
-- [MOBILE FIX] เดิม pcall กลืน error ทิ้งเงียบๆ ทำให้บนมือถือ "นิ่งเงียบ" โดยไม่รู้สาเหตุ -> ตอนนี้แจ้ง error จริง + เตือนเมื่อค้างนาน
local function FarmReport(msg, kind)
    warn("[RVX Hub] " .. tostring(msg))
    pcall(function()
        if State.Notify then State.Notify("Auto Farm", tostring(msg):sub(1, 160), 6, kind or "Warning") end
    end)
end
local function FarmErr(e)
    return tostring(e) .. " | " .. tostring(debug.traceback()):sub(1, 200)
end
task.spawn(function()
    local lastErr, lastErrAt = nil, 0
    local lastSig, lastSigAt, lastStallAt = nil, os.clock(), 0
    local fcSince = nil
    while State.Alive do
        local runner
        if State.Kaitun or State.AutoMechanic then runner = RunMechanicStep
        elseif State.AutoBuilder then runner = RunBuilderStep
        elseif State.AutoDelivery then runner = RunDeliveryStep end
        if runner and FarmCheckOpen() then
            -- [FIX] มินิเกมกันบอทเปิดอยู่: รอให้ตอบเสร็จก่อน (สูงสุด 90 วิ) ห้ามเดินหนี
            fcSince = fcSince or os.clock()
            if os.clock() - fcSince < 90 then runner = nil end
        else
            fcSince = nil
        end
        if runner then
            local ok, err = xpcall(runner, FarmErr)
            if not ok and (err ~= lastErr or os.clock() - lastErrAt > 10) then
                lastErr, lastErrAt = err, os.clock()
                FarmReport("Farm error: " .. tostring(err), "Error")
            end
            -- ค้างที่สถานะเดิมเกิน 25 วิ -> บอกว่าค้างที่ขั้นไหน
            local sig = tostring(LocalPlayer:GetAttribute("Job")) .. "|" .. tostring(LocalPlayer:GetAttribute("WorkTask"))
            if sig ~= lastSig then
                lastSig, lastSigAt = sig, os.clock()
            elseif os.clock() - lastSigAt > 25 and os.clock() - lastStallAt > 25 then
                lastStallAt = os.clock()
                local step = GetTaskStep()
                FarmReport("Farm stuck at step '" .. tostring(step) .. "' (Job=" .. tostring(LocalPlayer:GetAttribute("Job")) .. ")", "Warning")
            end
        else
            lastSig, lastSigAt = nil, os.clock()
        end
        task.wait(0.5)
    end
end)
-- Auto Quests Claimer
local function CheckAndClaimQuests()
    local qRaw = LocalPlayer:GetAttribute("Quests")
    if type(qRaw) ~= "string" or qRaw == "" then return end
    local qData = nil
    pcall(function() qData = HttpService:JSONDecode(qRaw) end)
    if not qData then return end
    for _, period in ipairs({ "daily", "weekly" }) do
        local pInfo = qData[period]
        local questsList = QuestShared[period:upper()] or {}
        if pInfo and pInfo.p and type(pInfo.c) == "table" then
            local claimedMap = {}
            for _, id in ipairs(pInfo.c) do claimedMap[id] = true end
            for _, q in ipairs(questsList) do
                if not claimedMap[q.id] then
                    local currentVal = pInfo.p[q.stat] or 0
                    if currentVal >= q.goal then
                        pcall(NetSeal.invoke, QuestRemote, "Claim", period, q.id)
                        task.wait(0.3)
                    end
                end
            end
        end
    end
end
task.spawn(function()
    while State.Alive do
        if State.AutoQuests then
            pcall(CheckAndClaimQuests)
        end
        task.wait(10)
    end
end)
-- Auto Vehicle Repair
task.spawn(function()
    while State.Alive do
        if State.AutoRepair then
            pcall(function()
                local spawned = Workspace:FindFirstChild("SpawnedVehicles")
                if spawned then
                    for _, veh in ipairs(spawned:GetChildren()) do
                        if veh:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                            local health = CareShared.health(veh)
                            if health < 95 then
                                pcall(NetSeal.invoke, CareRemote, "Repair", veh)
                            end
                        end
                    end
                end
            end)
        end
        task.wait(3)
    end
end)
-- ═══════════════════════════════════════
-- SMART FARMCHECK ANTI-BOT SOLVER
-- ═══════════════════════════════════════
local EMOJI_CATEGORIES = {
    -- โจทย์แนว "สิ่งที่บินได้ / ว่ายน้ำได้ / มีล้อ"
    flying = {
        "🐦", "🐦‍⬛", "🦅", "🦆", "🦉", "🦇", "🕊️", "🦜", "🦢", "🦩", "🦚", "🐝", "🦋", "🐞", "🦟", "🪰", "🪲",
        "✈️", "🛩️", "🛫", "🛬", "🚁", "🚀", "🛸", "🪂", "🎈", "🪁"
    },
    swimming = {
        "🐟", "🐠", "🐡", "🦈", "🐬", "🐳", "🐋", "🐙", "🦑", "🦐", "🦞", "🦀", "🐊", "🐢", "🦆", "🦢", "🐸", "🦭",
        "🚤", "🛥️", "🚢", "⛵", "🛳️", "🛶", "🚣", "🏊"
    },
    wheeled = {
        "🚗", "🚙", "🚘", "🚕", "🚓", "🚑", "🚒", "🚐", "🚚", "🚛", "🚜", "🚌", "🚎", "🏎️", "🏎", "🛵", "🏍️", "🏍",
        "🚲", "🛴", "🛹", "🛼", "🚂", "🚆", "🚄", "🚅", "🛺", "🛞"
    },
    vehicle = {
        "🚗", "🏎️", "🏎", "🛵", "🏍️", "🏍", "🚲", "🚌", "✈️", "🚀", "🚢", "🚜", "🚙", "🚘",
        "🚛", "🚑", "🚒", "🚓", "🚕", "🛺", "🚆", "🚄", "🚅", "🚂", "🚤", "⛵", "🚁", "🛸",
        "🛩️", "🚐", "🚚", "🛴", "🛹", "🛞", "🛳️", "🛥️", "🚎"
    },
    animal = {
        "🐶", "🐱", "🐭", "🐰", "🐯", "🐮", "🐸", "🐹", "🦊", "🐻", "🐼", "🐨", "🦁", "🐷",
        "🐵", "🐔", "🐧", "🐦", "🦆", "🦅", "🦉", "🦇", "🐺", "🐗", "🐴", "🦄", "🐝", "🐛",
        "🦋", "🐌", "🐞", "🐜", "🦟", "🦗", "🕷️", "🦂", "🐢", "🐍", "🦎", "🦖", "🦕", "🐙",
        "🦑", "🦐", "🦞", "🦀", "🐡", "🐠", "🐟", "🐬", "🐳", "🐋", "🦈", "🐊", "🐅", "🐆",
        "🦓", "🦍", "🦧", "🦣", "🐘", "🦛", "🦏", "🐪", "🐫", "🦒", "🦘", "🦬", "🐃", "🐂",
        "🐄", "🐎", "🐖", "🐏", "🐑", "🐐", "🦌", "🐕", "🐩", "🦮", "🐕‍🦺", "🐈", "🐈‍⬛", "🐓",
        "🦃", "🦚", "🦜", "🦢", "🦩", "🕊️", "🐇", "🦝", "🦨", "🦡", "🦫", "🦦", "🦥", "🐁",
        "🐀", "🐿️", "🦔"
    },
    -- แยกตามกลุ่มอีโมจิมาตรฐาน: ผลไม้ / ผัก / ของหวาน / เครื่องดื่ม / อาหารปรุงแล้ว
    fruit = {
        "🍇", "🍈", "🍉", "🍊", "🍋", "🍌", "🍍", "🥭", "🍎", "🍏", "🍐", "🍑", "🍒", "🍓", "🫐", "🥝", "🍅", "🥥"
    },
    vegetable = {
        "🥑", "🍆", "🥔", "🥕", "🌽", "🌶️", "🫑", "🥒", "🥬", "🥦", "🧄", "🧅", "🍄", "🥜", "🌰", "🍠"
    },
    dessert = {
        "🍦", "🍧", "🍨", "🍩", "🍪", "🎂", "🍰", "🧁", "🥧", "🍫", "🍬", "🍭", "🍮", "🍯", "🥮", "🍡"
    },
    drink = {
        "🍼", "🥛", "☕", "🫖", "🍵", "🍶", "🍾", "🍷", "🍸", "🍹", "🍺", "🍻", "🥂", "🥃", "🥤", "🧋", "🧃", "🧉", "🧊"
    },
    food = {
        "🍞", "🥐", "🥖", "🥨", "🥯", "🥞", "🧇", "🧀", "🍖", "🍗", "🥩", "🥓", "🍔", "🍟", "🍕", "🌭", "🥪", "🌮",
        "🌯", "🥙", "🧆", "🥚", "🍳", "🥘", "🍲", "🥣", "🥗", "🍿", "🥫", "🍱", "🍘", "🍙", "🍚", "🍛", "🍜", "🍝",
        "🍢", "🍣", "🍤", "🍥", "🥟", "🥠", "🥡", "🦀", "🦞", "🦐", "🦑"
    },
    tool = {
        "🔨", "🔧", "🪛", "⛏️", "⚙️", "🪓", "🔩", "🗜️", "✂️", "🗡️", "⚔️", "🛡️", "🗝️", "🔑",
        "🪚", "🧰", "🪜", "🪝", "📏", "📐", "🧲", "🔦", "💡", "🪞", "🧭"
    },
    instrument = {
        "🎻", "🎸", "🎹", "🥁", "🎺", "🎷", "🪕", "🪗", "🪘", "🪈", "🪇", "🎼", "🎤", "🎧"
    },
    clothing = {
        "👕", "👖", "👗", "👔", "👚", "🧥", "🧦", "🧣", "🧤", "🧢", "🎩", "👒", "👟", "👞",
        "👠", "👡", "👢", "🥾", "🩳", "🩱", "👙", "👘", "🥻", "🦺", "🩴", "👜", "👛", "🎽"
    },
    sport = {
        "⚽", "🏀", "🏈", "⚾", "🥎", "🎾", "🏐", "🏉", "🎱", "🏓", "🏸", "🥊", "🥋", "⛳",
        "🏒", "🏑", "🏏", "🏹", "🎳", "🥍", "🏆", "🥇", "🎯"
    },
    plant = {
        "🌱", "🌲", "🌳", "🌴", "🌵", "🌾", "🌿", "☘️", "🍀", "🌷", "🌹", "🌺", "🌸", "🌼",
        "🌻", "💐", "🪴", "🍁", "🍂", "🍃", "🪻", "🪷"
    },
    electronics = {
        "📱", "💻", "🖥️", "⌨️", "🖨️", "🖱️", "📷", "📺", "📻", "🔌", "🔋", "📡", "⌚", "🎮",
        "🕹️", "☎️", "📞", "💾", "📀", "🔊"
    },
    weather = {
        "☀️", "🌤️", "⛅", "☁️", "🌧️", "⛈️", "🌩️", "❄️", "☃️", "⛄", "🌪️", "🌈", "💨", "🌙", "⚡", "🌊", "🔥", "💧"
    },
}
local KEYWORD_MAP = {
    { category = "flying", words = { "บินได้", "ที่บิน", "สิ่งที่บิน", "มีปีก", "บินไป", "flying", "can fly", "fly", "wings" } },
    { category = "swimming", words = { "ว่ายน้ำ", "อยู่ในน้ำ", "ในน้ำ", "ทะเล", "แล่นในน้ำ", "swim", "swimming", "underwater", "sea creature" } },
    { category = "wheeled", words = { "มีล้อ", "ล้อ", "wheel", "wheels", "wheeled" } },
    { category = "instrument", words = { "เครื่องดนตรี", "ดนตรี", "กีตาร์", "ไวโอลิน", "เปียโน", "กลอง", "instrument", "musical", "music", "guitar", "violin", "piano", "drum" } },
    { category = "clothing", words = { "เครื่องแต่งกาย", "เสื้อผ้า", "สวมใส่", "แต่งตัว", "เครื่องประดับ", "เสื้อ", "กางเกง", "รองเท้า", "ชุด", "wearable", "clothes", "clothing", "shirt", "wear", "fashion", "shoe" } },
    { category = "sport", words = { "กีฬา", "ลูกบอล", "ลูกบอลกีฬา", "sport", "sports", "ball" } },
    { category = "plant", words = { "ต้นไม้", "พืช", "ดอกไม้", "ใบไม้", "plant", "flower", "tree", "leaf" } },
    { category = "electronics", words = { "อิเล็กทรอนิกส์", "อุปกรณ์ไฟฟ้า", "โทรศัพท์", "คอมพิวเตอร์", "แกดเจ็ต", "electronic", "electronics", "device", "gadget", "phone", "computer" } },
    { category = "weather", words = { "สภาพอากาศ", "อากาศ", "ท้องฟ้า", "weather", "sky" } },
    { category = "vehicle", words = { "ยานพาหนะ", "ยาน", "รถ", "รถยนต์", "มอไซค์", "มอเตอร์ไซค์", "จักรยาน", "เครื่องบิน", "เรือ", "รถไฟ", "vehicle", "car", "bike", "motorcycle", "plane", "boat", "train" } },
    { category = "animal", words = { "สัตว์", "สัตว์เลี้ยง", "สิ่งมีชีวิต", "หมา", "สุนัข", "แมว", "นก", "ปลา", "animal", "pet", "dog", "cat", "bird", "fish", "creature" } },
    { category = "fruit", words = { "ผลไม้", "fruit" } },
    { category = "vegetable", words = { "ผัก", "vegetable", "veggie" } },
    { category = "dessert", words = { "ของหวาน", "ขนมหวาน", "ขนม", "ไอศกรีม", "dessert", "sweet", "candy" } },
    { category = "drink", words = { "เครื่องดื่ม", "drink", "beverage" } },
    { category = "food", fallback = { "dessert", "vegetable", "fruit", "drink" }, words = { "อาหาร", "ของกิน", "กินได้", "ที่กิน", "เมนู", "food", "meal", "snack", "edible" } },
    { category = "tool", words = { "เครื่องมือ", "อุปกรณ์", "ช่าง", "ซ่อม", "เครื่องจักร", "อาวุธ", "tool", "tools", "equipment", "hardware", "fix", "repair", "weapon" } },
}
-- ตัดตัวเลือกรูปแบบอีโมจิ (U+FE0F) ออก เพื่อให้ 🏍 กับ 🏍️ ถือเป็นตัวเดียวกัน
local function NormEmoji(e)
    return (tostring(e or ""):gsub("\239\184\143", ""))
end
-- Fast lookup set for categories
local CATEGORY_SETS = {}
for cat, emojis in pairs(EMOJI_CATEGORIES) do
    CATEGORY_SETS[cat] = {}
    for _, em in ipairs(emojis) do
        CATEGORY_SETS[cat][NormEmoji(em)] = true
    end
end
-- เลือกคำตอบจากโจทย์ คืน (item, emoji, kind)
-- ใช้ทุกหมวดที่โจทย์พูดถึง (เช่น "ต้นไม้หรือดอกไม้") และมีหมวดสำรองสำหรับโจทย์กว้างอย่าง "อาหาร"
local function PickByPrompt(prompt, items, getEmoji)
    prompt = tostring(prompt or "")
    -- 1. อีโมจิอยู่ในโจทย์ตรงๆ
    for _, it in ipairs(items) do
        local e = getEmoji(it)
        if e and e ~= "" and prompt:find(e, 1, true) then
            return it, e, "exact"
        end
    end
    -- 2. หมวดที่เจอคำสำคัญในโจทย์
    local cats = {}
    for _, km in ipairs(KEYWORD_MAP) do
        for _, word in ipairs(km.words) do
            if prompt:find(word, 1, true) then
                table.insert(cats, km)
                break
            end
        end
    end
    local function tryCat(name)
        local set = CATEGORY_SETS[name]
        if not set then return nil end
        for _, it in ipairs(items) do
            local e = getEmoji(it)
            if e and set[NormEmoji(e)] then return it, e end
        end
        return nil
    end
    for _, km in ipairs(cats) do
        local it, e = tryCat(km.category)
        if it then return it, e, km.category end
    end
    for _, km in ipairs(cats) do
        for _, fb in ipairs(km.fallback or {}) do
            local it, e = tryCat(fb)
            if it then return it, e, km.category .. "~" .. fb end
        end
    end
    return nil, nil, "unknown"
end
-- ตัวเลือกที่เกมติดแฟล็ก h = true คือตัวหลอกที่ซ่อนไว้ (ผู้เล่นจริงมองไม่เห็น/กดไม่ได้) ห้ามตอบเด็ดขาด
local function VisibleFarmCheckOptions(options)
    local list, hidden = {}, 0
    for _, o in ipairs(options or {}) do
        if type(o) == "table" and o.h ~= true then
            table.insert(list, o)
        else
            hidden = hidden + 1
        end
    end
    return list, hidden
end
local function SolveFarmCheck(data)
    local visible, hidden = VisibleFarmCheckOptions(data.options)
    if hidden > 0 then
        warn("[RVX Hub] FarmCheck: ignored " .. hidden .. " hidden decoy option(s)")
    end
    local opt, emoji, kind = PickByPrompt(data.prompt, visible, function(o) return o.emoji end)
    if opt then return opt.id, emoji, kind end
    return nil, nil, "unknown"
end
local function SolveFarmCheckGui(promptText, candidateButtons)
    local cand, emoji, kind = PickByPrompt(promptText, candidateButtons, function(c) return c.emoji end)
    if cand then return cand.button, emoji, kind end
    return nil, nil, "unknown"
end
local function FarmCheckPing()
    pcall(function()
        local ping = Instance.new("Sound")
        ping.SoundId = "rbxasset://sounds/electronicpingshort.wav"
        ping.Volume = 1
        ping.Parent = Workspace
        ping:Play()
    end)
end
-- Layer 1: Server Remote Event Interceptor
if FarmCheckRemote then
    Conns[#Conns + 1] = FarmCheckRemote.OnClientEvent:Connect(function(action, data)
        if action == "Show" and type(data) == "table" and State.Alive and State.AutoFarmCheck then
            State.LastFarmCheck = data
            task.spawn(function()
                warn("[RVX Hub] FarmCheck anti-bot challenge received: " .. tostring(data.prompt))
                task.wait(1.5) -- Human-like delay
                if not (State.Alive and State.AutoFarmCheck) then return end
                -- โหมดจำลองเมาส์: ไม่ตอบทาง Remote ปล่อยให้ GUI Watcher (Layer 2) กดปุ่มที่มองเห็นจริง
                if not State.FarmCheckUseRemote then return end
                local bestId, bestEmoji, matchKind = SolveFarmCheck(data)
                if bestId then
                    State.FcHandled = { prompt = tostring(data.prompt), at = os.clock() }
                    pcall(NetSeal.invoke, FarmCheckAnswerRemote, bestId)
                    warn(string.format("[RVX Hub] FarmCheck automatically solved with: %s (matched via %s)", tostring(bestEmoji), tostring(matchKind)))
                else
                    local opts = {}
                    for _, o in ipairs(data.options or {}) do
                        if o.h ~= true then table.insert(opts, tostring(o.emoji)) end
                    end
                    warn("[RVX Hub] FarmCheck requires player response: " .. tostring(data.prompt) .. "  options: " .. table.concat(opts, " "))
                    FarmCheckPing()
                end
            end)
        end
    end)
end
-- ═══════════════════════════════════════
-- [FIX] กดปุ่มมินิเกม FarmCheck แบบรู้ตำแหน่งจริง (ใช้ได้ทั้งคอม/มือถือ)
--  1) รอให้ป็อปอัปหยุดขยับ/ขยายก่อน (มือถือมักกดตอนปุ่มยังเลื่อนอยู่ -> กดพลาด)
--  2) อ่านตำแหน่ง+ขนาดปุ่มจริง แล้วเลือกจุดกดในปุ่มที่ "ไม่มีอะไรทับ" (เช็กด้วย GetGuiObjectsAtPosition)
--  3) ไล่วิธีกดตามจำนวนครั้งที่พลาด: เมาส์ -> สัมผัส (มือถือ) -> เมาส์ไม่บวก inset -> firesignal
-- ═══════════════════════════════════════
local function ClickFarmCheckButton(btn, fcGui, attempts)
    local VIM = game:GetService("VirtualInputManager")
    local GuiService = game:GetService("GuiService")
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local isTouch = UserInputService.TouchEnabled

    -- 1) รอตำแหน่งนิ่ง (เหมือนกัน 3 ครั้งติด ครั้งละ 0.1 วิ สูงสุด 2 วิ)
    local lastP, lastS, same = nil, nil, 0
    for _ = 1, 20 do
        if not (btn.Parent and fcGui.Parent and fcGui.Enabled) then return true end
        local p, sz = btn.AbsolutePosition, btn.AbsoluteSize
        if lastP and (p - lastP).Magnitude < 0.5 and (sz - lastS).Magnitude < 0.5 then
            same = same + 1
            if same >= 3 then break end
        else
            same = 0
        end
        lastP, lastS = p, sz
        task.wait(0.1)
    end
    task.wait(0.4 + math.random() * 0.4)
    if not (btn.Parent and fcGui.Parent and fcGui.Enabled) then return true end

    -- 2) เลือกจุดกด
    local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
    if size.X < 4 or size.Y < 4 then return false end
    local inset = Vector2.zero
    pcall(function() inset = GuiService:GetGuiInset() end)
    local addY = 0
    if fcGui:IsA("ScreenGui") and not fcGui.IgnoreGuiInset then addY = inset.Y end

    local fracs = { {0.5, 0.5}, {0.5, 0.35}, {0.5, 0.65}, {0.35, 0.5}, {0.65, 0.5}, {0.4, 0.4}, {0.6, 0.6} }
    local function topIsTarget(x, y)
        if not pg then return true end
        local ok, list = pcall(function() return pg:GetGuiObjectsAtPosition(x, y) end)
        if not ok or type(list) ~= "table" then return true end
        for _, o in ipairs(list) do
            if o:IsA("GuiObject") and o.Visible then
                -- วัตถุบนสุดที่มองเห็น ต้องเป็นปุ่มเอง หรือลูกของปุ่ม
                local solid = o:IsA("GuiButton") or o:IsA("TextLabel") or o:IsA("ImageLabel") or o.BackgroundTransparency < 0.95
                if solid then return o == btn or o:IsDescendantOf(btn) end
            end
        end
        return false
    end
    local cx, cy
    for _, f in ipairs(fracs) do
        local x = pos.X + size.X * f[1]
        local y = pos.Y + size.Y * f[2]
        if topIsTarget(x, y) then cx, cy = x, y break end
    end
    if not cx then
        cx, cy = pos.X + size.X * 0.5, pos.Y + size.Y * 0.5
    end
    -- สุ่มขยับนิดเดียว (ไม่เกิน 8% ของปุ่ม) ไม่ให้หลุดขอบ
    cx = cx + (math.random() - 0.5) * size.X * 0.08
    cy = cy + (math.random() - 0.5) * size.Y * 0.08

    local cam = Workspace.CurrentCamera
    local vs = cam and cam.ViewportSize or Vector2.new(800, 400)
    local function clampPt(x, y)
        return math.clamp(x, 2, vs.X - 2), math.clamp(y, 2, vs.Y - 2)
    end

    local function mouseClick(x, y)
        x, y = clampPt(x, y)
        pcall(function()
            VIM:SendMouseMoveEvent(x - 30, y - 20, game)
            task.wait(0.08)
            VIM:SendMouseMoveEvent(x, y, game)
            task.wait(0.12 + math.random() * 0.1)
            VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.06 + math.random() * 0.05)
            VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
    end
    local function touchTap(x, y)
        x, y = clampPt(x, y)
        pcall(function()
            VIM:SendTouchEvent(62, 0, x, y)
            task.wait(0.07 + math.random() * 0.05)
            VIM:SendTouchEvent(62, 2, x, y)
        end)
    end
    local function fireSignals()
        local fired = false
        for _, sigName in ipairs({ "MouseButton1Down", "MouseButton1Up", "MouseButton1Click", "Activated" }) do
            if type(firesignal) == "function" then
                pcall(function() firesignal(btn[sigName], sigName == "Activated" and Vector2.new(cx, cy) or nil) fired = true end)
            elseif type(getconnections) == "function" then
                pcall(function()
                    for _, c in ipairs(getconnections(btn[sigName])) do pcall(function() c:Fire() end) fired = true end
                end)
            end
        end
        return fired
    end

    -- 3) ไล่วิธีตามจำนวนครั้งที่พลาด
    local mode = ((attempts - 1) % 4) + 1
    if not isTouch then
        -- คอม: เมาส์ปกติ -> เมาส์ไม่บวก inset -> firesignal
        if mode == 1 or mode == 2 then mouseClick(cx, cy + addY)
        elseif mode == 3 then mouseClick(cx, cy)
        else if not fireSignals() then mouseClick(cx, cy + addY) end end
    else
        -- มือถือ: นิ้วแตะจริงก่อน (ตรงกับที่เกมคาดหวัง) -> เมาส์ -> ไม่บวก inset -> firesignal
        if mode == 1 then touchTap(cx, cy + addY)
        elseif mode == 2 then mouseClick(cx, cy + addY)
        elseif mode == 3 then touchTap(cx, cy)
        else if not fireSignals() then touchTap(cx, cy + addY) end end
    end
    return true
end
-- Layer 2: PlayerGui GUI Watcher & Auto Clicker (สำรอง: ใช้เมื่อโจทย์โผล่มาก่อนสคริปต์โหลด / Layer 1 ไม่ได้ตอบ)
-- ไม่ผูกกับโครงสร้าง GUI ตายตัว: สแกนข้อความและปุ่มที่ "มองเห็นจริง" (เช็กทุก Frame แม่) ใน ScreenGui "FarmCheck"
task.spawn(function()
    local VirtualInputManager = game:GetService("VirtualInputManager")
    local GuiService = game:GetService("GuiService")
    local lastUnknown, lastKey, attempts = nil, nil, 0
    local function reallyShown(g, root)
        local cur = g
        while cur and cur ~= root do
            if cur:IsA("GuiObject") and not cur.Visible then return false end
            cur = cur.Parent
        end
        return g.AbsoluteSize.X > 0 and g.AbsoluteSize.Y > 0
    end
    while State.Alive do
        if State.AutoFarmCheck then
            pcall(function()
                local pg = LocalPlayer:FindFirstChild("PlayerGui")
                local fcGui = pg and pg:FindFirstChild("FarmCheck")
                if not (fcGui and fcGui.Enabled) then
                    lastUnknown, lastKey, attempts = nil, nil, 0
                    return
                end

                local labels, buttons = {}, {}
                for _, d in ipairs(fcGui:GetDescendants()) do
                    if d:IsA("GuiObject") and reallyShown(d, fcGui) then
                        if d:IsA("GuiButton") then
                            local emoji
                            if d:IsA("TextButton") and d.Text ~= "" then emoji = d.Text end
                            if not emoji then
                                local lbl = d:FindFirstChildWhichIsA("TextLabel", true)
                                emoji = lbl and lbl.Text
                            end
                            if emoji and emoji ~= "" and #emoji <= 24 then
                                table.insert(buttons, { button = d, emoji = emoji })
                            end
                        elseif d:IsA("TextLabel") and d.Text ~= "" and not d:FindFirstAncestorWhichIsA("GuiButton") then
                            table.insert(labels, d.Text)
                        end
                    end
                end
                if #buttons == 0 or #labels == 0 then
                    lastKey, attempts = nil, 0
                    return
                end

                -- ลองข้อความที่ดูเป็นโจทย์ก่อน (แตะ / เลือก / รูป) แล้วค่อยลองข้อความอื่น
                local targetBtn, targetEmoji, matchKind, usedText
                for pass = 1, 2 do
                    for _, text in ipairs(labels) do
                        local isPrompt = text:find("แตะ", 1, true) or text:find("เลือก", 1, true) or text:find("รูป", 1, true)
                        if (pass == 1) == (isPrompt ~= nil) then
                            local b, e, k = SolveFarmCheckGui(text, buttons)
                            if b then
                                targetBtn, targetEmoji, matchKind, usedText = b, e, k, text
                                break
                            end
                        end
                    end
                    if targetBtn then break end
                end

                if not targetBtn then
                    local key = table.concat(labels, "|")
                    if lastUnknown ~= key then
                        lastUnknown = key
                        local opts = {}
                        for _, c in ipairs(buttons) do table.insert(opts, c.emoji) end
                        warn("[RVX Hub] FarmCheck: unknown challenge -> " .. key .. "  options: " .. table.concat(opts, " "))
                        FarmCheckPing()
                    end
                    return
                end

                -- Layer 1 เพิ่งตอบโจทย์นี้ทาง Remote ไปแล้ว: รอดูผลก่อน อย่าคลิกซ้ำ
                local h = State.FcHandled
                if h and os.clock() - h.at < 6 and usedText:find(h.prompt, 1, true) then return end

                local emojis = {}
                for _, c in ipairs(buttons) do table.insert(emojis, c.emoji) end
                local key = usedText .. "|" .. table.concat(emojis, "")
                if key == lastKey then
                    attempts = attempts + 1
                else
                    lastKey, attempts = key, 1
                end
                -- คลิกไม่ติด: ลองซ้ำไปเรื่อยๆ จนกว่า GUI จะปิด (ยิ่งพลาดหลายครั้งยิ่งเว้นช่วงนานขึ้น กันคลิกถี่เกินไป)
                if attempts > 3 then
                    if attempts == 4 or attempts % 10 == 0 then
                        warn("[RVX Hub] FarmCheck GUI: click not accepted yet, retrying (try " .. attempts .. ")")
                    end
                    task.wait(math.min(0.5 * (attempts - 3), 4))
                end

                -- ครั้งที่ 2 ขึ้นไป: คลิกไม่ติด -> ตอบผ่าน Remote ด้วย id ของตัวเลือกเดียวกัน (ถ้าเคยรับโจทย์ทาง Remote ไว้)
                if State.FarmCheckUseRemote and attempts >= 2 then
                    local lc = State.LastFarmCheck
                    if lc and type(lc.options) == "table" and usedText:find(tostring(lc.prompt), 1, true) then
                        for _, o in ipairs(lc.options) do
                            if o.h ~= true and o.emoji and NormEmoji(o.emoji) == NormEmoji(targetEmoji) then
                                State.FcHandled = { prompt = tostring(lc.prompt), at = os.clock() }
                                pcall(NetSeal.invoke, FarmCheckAnswerRemote, o.id)
                                warn("[RVX Hub] FarmCheck GUI: click not accepted, answered via remote id " .. tostring(o.id))
                                return
                            end
                        end
                    end
                end

                warn(string.format("[RVX Hub] FarmCheck GUI Watcher: Solved %s via %s. Clicking... (try %d)", tostring(targetEmoji), tostring(matchKind), attempts))
                task.wait(1.2)
                if not (fcGui.Parent and fcGui.Enabled) then return end
                if not ClickFarmCheckButton(targetBtn, fcGui, attempts) then
                    warn("[RVX Hub] FarmCheck GUI: button not clickable yet, will retry")
                end
                task.wait(2)
            end)
        end
        task.wait(1.5)
    end
end)
-- ═══════════════════════════════════════
-- MOVEMENT & ANTI-AFK
-- ═══════════════════════════════════════
Conns[#Conns + 1] = RunService.Heartbeat:Connect(function()
    if State.WalkSpeedOn and Character then
        local hum = Character:FindFirstChildOfClass("Humanoid")
        if hum and hum.WalkSpeed ~= State.WalkSpeed then
            hum.WalkSpeed = State.WalkSpeed
        end
    end
end)

Conns[#Conns + 1] = LocalPlayer.Idled:Connect(function()
    if State.AntiAfk then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end)
-- Auto Reconnect
pcall(function()
    local CoreGui = game:GetService("CoreGui")
    local promptOverlay = CoreGui:WaitForChild("RobloxPromptGui", 5) and CoreGui.RobloxPromptGui:WaitForChild("promptOverlay", 5)
    if promptOverlay then
        Conns[#Conns + 1] = promptOverlay.ChildAdded:Connect(function(child)
            if State.AutoReconnect and child.Name == "ErrorPrompt" then
                task.wait(2)
                TeleportService:Teleport(game.PlaceId, LocalPlayer)
            end
        end)
    end
end)
-- ═══════════════════════════════════════
-- UI INTERFACE (MARIO HUB ENGINE)
-- ═══════════════════════════════════════
pcall(RVXBanner.Step, "Script Core")

-- ═══════════════════════════════════════
-- FPS BOOST: ซ่อนโมเดลทั้งแมพเฉพาะฝั่งเรา (เหลือพื้นสีเทาเรียบแบบดินน้ำมัน) / กดปิดแล้วกลับเหมือนเดิม
-- ใช้ LocalTransparencyModifier => การชน/เรย์แคสต์/Pathfinding ไม่เปลี่ยน สคริปต์เดินอ้อมกำแพงเหมือนเดิม
-- สแกนครั้งแรกตอนเปิดเท่านั้น (ไม่มี DescendantAdded / ไม่ลูปลบตลอด จะได้ไม่แลค)
--   * มีสแกนซ้ำอีก 1 รอบหลังเปิด 4 วิ เพื่อเก็บของที่สตรีมเข้ามาช้า (นับเป็นการสแกนตอนเปิดครั้งแรก)
--   * ของที่โหลดทีหลังจริงๆ ให้กดปุ่ม "สแกนใหม่" เอง
-- ═══════════════════════════════════════
local FpsBoost = { On = false, Rec = {}, Seen = setmetatable({}, { __mode = "k" }), Gen = 0, Busy = false }
do
    local Lighting = game:GetService("Lighting")
    local GRAY = Color3.fromRGB(128, 128, 128)
    local groundY = nil -- ระดับพื้นดินจริง (ประเมินจากพื้นที่แบนที่มีพื้นที่รวมมากสุดรอบตัว) ใช้แยก "พื้น" ออกจาก "หลังคา"
    local ROOF_WORDS = { "roof", "ceiling", "canopy", "awning", "หลังคา" }

    local function rec(inst, prop, old) FpsBoost.Rec[#FpsBoost.Rec + 1] = { inst, prop, old } end

    local function skip(inst)
        local a = inst.Parent
        local vis = Workspace:FindFirstChild("RVXSimWalkVisuals")
        local sv = Workspace:FindFirstChild("SpawnedVehicles")
        while a and a ~= Workspace do
            if a:IsA("Model") and Players:GetPlayerFromCharacter(a) then return true end
            if a == vis or a == sv then return true end
            a = a.Parent
        end
        return false
    end

    -- ชื่อชิ้นนี้หรือโมเดลแม่ (ไม่เกิน 6 ชั้น) มีคำว่าหลังคา/roof/ceiling ฯลฯ -> ซ่อนแน่นอน
    local function nameIsRoof(inst)
        local a, depth = inst, 0
        while a and a ~= Workspace and depth < 6 do
            local n = string.lower(a.Name)
            for _, w in ipairs(ROOF_WORDS) do
                if string.find(n, w, 1, true) then return true end
            end
            a = a.Parent
            depth = depth + 1
        end
        return false
    end

    -- คืนค่า: ความสูงจริงแนวตั้ง, ขนาดกว้างสุดแนวนอน, พื้นที่ (X*Z), ระดับผิวบน
    local function flatInfo(p)
        local sz, cf = p.Size, p.CFrame
        local ext = (math.abs(cf.YVector.Y) * sz.Y + math.abs(cf.XVector.Y) * sz.X + math.abs(cf.ZVector.Y) * sz.Z)
        local ex = (math.abs(cf.XVector.X) * sz.X + math.abs(cf.YVector.X) * sz.Y + math.abs(cf.ZVector.X) * sz.Z)
        local ez = (math.abs(cf.XVector.Z) * sz.X + math.abs(cf.YVector.Z) * sz.Y + math.abs(cf.ZVector.Z) * sz.Z)
        return ext, math.max(ex, ez), ex * ez, p.Position.Y + ext / 2
    end

    local function hidePart(p)
        rec(p, "LocalTransparencyModifier", 0)
        p.LocalTransparencyModifier = 1
    end

    -- ผิวแบบดินน้ำมัน: เรียบด้าน สีเทา ไม่มีลาย
    local function clayPart(p)
        rec(p, "Material", p.Material); rec(p, "Color", p.Color)
        p.Material = Enum.Material.SmoothPlastic
        p.Color = GRAY
        if p:IsA("MeshPart") then
            local ok, tex = pcall(function() return p.TextureID end)
            if ok and tex ~= "" then
                rec(p, "TextureID", tex)
                pcall(function() p.TextureID = "" end)
            end
        end
    end

    -- เก็บชิ้นแบนไว้ตัดสินทีหลัง (ต้องรู้ระดับพื้นดินก่อนถึงจะแยกพื้นกับหลังคาได้)
    local function classify(d, flats)
        if d:IsA("Terrain") then return end
        if skip(d) then return end
        if d:IsA("BasePart") then
            local ext, wide, area, top = flatInfo(d)
            if ext <= 6 and wide >= 6 then
                flats[#flats + 1] = { p = d, top = top, area = area, x = d.Position.X, z = d.Position.Z }
            else
                hidePart(d)
            end
        elseif d:IsA("Decal") or d:IsA("Texture") then
            rec(d, "Transparency", d.Transparency); d.Transparency = 1
        elseif d:IsA("SurfaceAppearance") then
            rec(d, "Parent", d.Parent); d.Parent = nil
        elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Smoke")
            or d:IsA("Sparkles") or d:IsA("Light") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
            rec(d, "Enabled", d.Enabled); d.Enabled = false
        end
    end

    -- ระดับพื้นดิน = ระดับผิวบนที่มีพื้นที่แบนรวมมากสุดในรัศมี 300 studs รอบตัว
    local function estimateGround(flats, px, pz)
        local buckets, bestKey, bestVal = {}, nil, -1
        for _, f in ipairs(flats) do
            local near = true
            if px then near = (f.x - px) ^ 2 + (f.z - pz) ^ 2 <= 300 * 300 end
            if near then
                local k = math.floor(f.top + 0.5)
                buckets[k] = (buckets[k] or 0) + math.min(f.area, 20000)
            end
        end
        for k, v in pairs(buckets) do
            local s = (buckets[k - 1] or 0) + v + (buckets[k + 1] or 0)
            if s > bestVal then bestKey, bestVal = k, s end
        end
        return bestKey
    end

    local function applyFlat(f)
        local p = f.p
        if not p.Parent then return end
        local isRoof = nameIsRoof(p)
        if not isRoof and groundY then
            -- อยู่สูงกว่าพื้นเกิน 2.5 หรือต่ำกว่า 8 = หลังคา / ชั้นบน / ใต้ดิน
            if f.top > groundY + 2.5 or f.top < groundY - 8 then isRoof = true end
        end
        if isRoof then hidePart(p) else clayPart(p) end
    end

    function FpsBoost.Pass()
        if FpsBoost.Busy then return end
        FpsBoost.Busy = true
        local gen = FpsBoost.Gen
        task.spawn(function()
            local flats, n = {}, 0
            local px, pz
            pcall(function()
                local hrp = SafeRoot()
                if hrp then px, pz = hrp.Position.X, hrp.Position.Z end
            end)
            for _, d in ipairs(Workspace:GetDescendants()) do
                if not FpsBoost.On or gen ~= FpsBoost.Gen then
                    if gen == FpsBoost.Gen then FpsBoost.Busy = false end
                    return
                end
                if not FpsBoost.Seen[d] then
                    FpsBoost.Seen[d] = true
                    pcall(classify, d, flats)
                end
                n = n + 1
                if n % 300 == 0 then task.wait() end
            end
            if not groundY then groundY = estimateGround(flats, px, pz) end
            for i, f in ipairs(flats) do
                if not FpsBoost.On or gen ~= FpsBoost.Gen then break end
                pcall(applyFlat, f)
                if i % 300 == 0 then task.wait() end
            end
            if gen == FpsBoost.Gen then FpsBoost.Busy = false end
        end)
    end

    function FpsBoost.Enable()
        if FpsBoost.On then return end
        FpsBoost.On = true
        FpsBoost.Gen = FpsBoost.Gen + 1
        FpsBoost.Seen = setmetatable({}, { __mode = "k" })
        groundY = nil
        -- แสงเงา + ของตกแต่งภูมิประเทศ + สีภูมิประเทศ/น้ำเป็นสีเทา
        pcall(function() rec(Lighting, "GlobalShadows", Lighting.GlobalShadows); Lighting.GlobalShadows = false end)
        pcall(function()
            local t = Workspace.Terrain
            rec(t, "Decoration", t.Decoration); t.Decoration = false
            rec(t, "WaterColor", t.WaterColor); t.WaterColor = GRAY
            for _, m in ipairs(Enum.Material:GetEnumItems()) do
                local ok, old = pcall(function() return t:GetMaterialColor(m) end)
                if ok and old then
                    FpsBoost.Rec[#FpsBoost.Rec + 1] = { t, "TerrainColor", { m, old } }
                    pcall(function() t:SetMaterialColor(m, GRAY) end)
                end
            end
        end)
        FpsBoost.Busy = false
        FpsBoost.Pass()
        -- สแกนซ้ำ 1 รอบหลัง 4 วิ เก็บของที่สตรีมเข้ามาช้า (ไม่วนซ้ำตลอด)
        local gen = FpsBoost.Gen
        task.delay(4, function()
            local waited = 0
            while FpsBoost.Busy and waited < 30 do task.wait(0.5); waited = waited + 0.5 end
            if FpsBoost.On and gen == FpsBoost.Gen then FpsBoost.Pass() end
        end)
    end

    function FpsBoost.Disable()
        FpsBoost.On = false
        FpsBoost.Gen = FpsBoost.Gen + 1
        FpsBoost.Busy = false
        groundY = nil
        local list = FpsBoost.Rec
        FpsBoost.Rec = {}
        FpsBoost.Seen = setmetatable({}, { __mode = "k" })
        task.spawn(function()
            for i = #list, 1, -1 do
                local r = list[i]
                pcall(function()
                    if r[2] == "TerrainColor" then r[1]:SetMaterialColor(r[3][1], r[3][2])
                    else r[1][r[2]] = r[3] end
                end)
                if i % 300 == 0 then task.wait() end
            end
        end)
    end
end

local function BuildInterface()
    -- ===================== ตัวแปลง UI เดิม -> RVX UI v5 =====================
    local ui = RVXWindow.UI
    local RVXTabs = RVXWindow.RVXGameSection or RVXWindow
    local TAB_ICON = {} -- ส่งชื่อไอคอนจาก ICON_INDEX ตรง ๆ (ไม่แปลง จะได้ไม่ซ้ำ)
    local SEC_ICON = {}
    local LANG_MT = {
        __tostring = function(v) return v.en end,
        __concat = function(a, b) return tostring(a) .. tostring(b) end,
    }
    local function txt(v)
        if type(v) == "table" then
            if ui and ui.T then
                local ok, r = pcall(ui.T, ui, { en = v.en, th = v.th })
                if ok and type(r) == "string" then return r end
            end
            return tostring(v.en or v.th or "")
        end
        return tostring(v)
    end

    local Library = {}
    function Library:T(en, th)
        return setmetatable({ en = en, th = (th and th ~= "") and th or en }, LANG_MT)
    end
    function Library:Notify(title, msg, dur, kind)
        kind = string.lower(tostring(kind or "info"))
        if kind ~= "success" and kind ~= "error" then kind = "info" end
        pcall(function()
            ui:Notify({ Type = kind, Title = txt(title), Text = txt(msg), Duration = tonumber(dur) or 3 })
        end)
    end

    local function newGroup(rawTab, side, title, icon)
        local sec = rawTab:Section(title, side, SEC_ICON[icon] or icon or "box")
        local G = {}
        function G:AddToggle(_, o)
            local raw = sec:Toggle({ Name = o.Text, Desc = o.Description, Default = o.Default and true or false, Callback = o.Callback })
            local obj = { Set = function(_, v, silent) raw:Set(v and true or false, silent) end, Get = function() return raw:Get() end }
            function obj:AddKeyPicker() return obj end -- RVX UI ไม่มีตัวตั้งปุ่มลัด
            return obj
        end
        function G:AddDropdown(_, o)
            return sec:Dropdown({ Name = o.Text, Options = o.Values, Default = o.Default, Callback = o.Callback })
        end
        function G:AddSlider(_, o)
            local step = 10 ^ -(o.Rounding or 0)
            return sec:Slider({ Name = o.Text, Min = o.Min, Max = o.Max, Step = step, Default = o.Default, Callback = o.Callback })
        end
        function G:AddInput(_, o)
            return sec:Input({ Name = o.Text, Placeholder = o.Placeholder or "", Default = o.Default or "", Callback = function(t) if o.Callback then o.Callback(t) end end })
        end
        function G:AddButton(o)
            return sec:Button({ Name = o.Text, Callback = o.Func, Primary = o.Style == "Primary" })
        end
        function G:AddLabel(text)
            local h = sec:Label(text)
            return { SetText = function(_, t) pcall(function() h:Set(t) end) end }
        end
        return G
    end

    local Window = {}
    function Window:AddTabSection() end
    function Window:AddSettingsTab() end -- หน้า Settings มีอยู่แล้วใน RVX UI
    function Window:AddTab(name, icon)
        local tab = RVXTabs:Tab({ Title = name, Icon = TAB_ICON[icon] or icon })
        local raw = tab.raw or tab
        local T = {}
        function T:AddLeftGroupbox(title, ic) return newGroup(raw, "left", title, ic) end
        function T:AddRightGroupbox(title, ic) return newGroup(raw, "right", title, ic) end
        return T
    end
    pcall(RVXBanner.Step, "UI Library")
    local T = function(en, th) return Library:T(en, th) end
    State.Notify = function(t, m, d, k) Library:Notify(t, m, d, k) end
    task.defer(function() Library:Notify("RVX Hub", "MAHANAKHON RACING Script Ready!", 4, "Success") end)
    -- [MOBILE FIX] สร้างแต่ละแท็บแยกกัน: แท็บไหนพัง จะบอก error จริง และแท็บอื่นยังโหลดต่อ (เดิมพังแท็บเดียวทำให้แท็บหลังๆ ไม่ขึ้น)
    local function SafeTab(name, fn)
        local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
        if not ok then
            warn("[RVX Hub] Mahanakhon Racing: โหลดแท็บ '" .. tostring(name) .. "' ไม่สำเร็จ -> " .. tostring(err))
            task.defer(function()
                Library:Notify("RVX Hub", "โหลดแท็บ " .. tostring(name) .. " ไม่สำเร็จ: " .. tostring(err):sub(1, 140), 8, "Error")
            end)
        end
    end
    -- ── TAB 1: KAITUN (ALL-IN-ONE) ──────────────────────────
    local KaitunToggle, MechanicToggle, BuilderToggle, DeliveryToggle
    local UiSyncing = false
    local function SyncToggle(toggle, value)
        if not toggle then return end
        UiSyncing = true
        pcall(function() toggle:Set(value, true) end)
        UiSyncing = false
    end
    SafeTab("Jobs", function()
    -- ── TAB 2: JOBS & FARMING ──────────────────────────────
    Window:AddTabSection(T("Farming", "ฟาร์มงานและอาชีพ"))
    local FarmTab = Window:AddTab(T("Jobs", "งาน"), "briefcase", T("Auto Jobs", "ฟาร์มงานช่างและก่อสร้าง"))
    local JobBox = FarmTab:AddLeftGroupbox(T("Auto Jobs", "ออโต้ฟาร์มงาน"), "hammer")
    JobBox:AddToggle("CameraAim", {
        Text = T("Aim camera at E button", "หันกล้องไปหาปุ่ม E ก่อนกด"),
        Description = T("Turns the camera toward the prompt before holding it", "หันกล้องไปทางปุ่มก่อนกดค้าง กันกล้องหันไปทางอื่น"),
        Default = true,
        Callback = function(v) State.CameraAim = v and true or false end
    })
    -- เปิดสวิตช์เดียวทำงานได้เลย: สคริปต์เดินไปใส่ชุด/รับงาน/ทำงานเองทั้งหมด (ค่าตั้งต่าง ๆ ใช้ค่ามาตรฐาน)
    MechanicToggle = JobBox:AddToggle("AutoMechanic", {
        Text = T("Auto Mechanic", "ออโต้ช่างซ่อมรถ"),
        Description = T("One switch: clocks in, repairs cars in the bays and collects pay", "เปิดปุ่มเดียว เดินไปใส่ชุด ซ่อมรถในช่อง และรับเงินให้อัตโนมัติ"),
        Default = State.AutoMechanic,
        Callback = function(v)
            State.AutoMechanic = v
            if UiSyncing then return end
            if v then
                -- ลูปหลักรันได้ทีละงาน เปิดอันนี้ต้องปิดอันอื่นตาม
                State.AutoBuilder = false
                StopFarmNow()
                SyncToggle(BuilderToggle, false)
            else
                StopFarmNow()
            end
        end
    })
    BuilderToggle = JobBox:AddToggle("AutoBuilder", {
        Text = T("Auto Builder", "ออโต้ช่างก่อสร้าง"),
        Description = T("One switch: clocks in, carries cement, lays bricks and paints", "เปิดปุ่มเดียว เดินไปใส่ชุด ยกปูน ก่ออิฐ และทาสีให้อัตโนมัติ"),
        Default = State.AutoBuilder,
        Callback = function(v)
            State.AutoBuilder = v
            if UiSyncing then return end
            if v then
                State.AutoMechanic = false
                StopFarmNow()
                SyncToggle(MechanicToggle, false)
            else
                StopFarmNow()
            end
        end
    })
    end)
    SafeTab("Vehicles", function()
    -- ── TAB 4: VEHICLE & CARE ──────────────────────────────
    Window:AddTabSection(T("Vehicles", "ยานพาหนะและการดูแล"))
    local VehTab = Window:AddTab(T("Vehicles", "รถ"), "car", T("Garage, Spawner & Maintenance", "โรงรถ เรียกรถ และซ่อมรถ"))
    local CareBox = VehTab:AddLeftGroupbox(T("Maintenance", "การบำรุงรักษารถ"), "wrench")
    CareBox:AddToggle("AutoRepair", {
        Text = T("Auto Repair Vehicle", "ซ่อมเครื่องยนต์อัตโนมัติ"),
        Description = T("Repairs vehicle when engine health drops below 85%", "ซ่อมเครื่องยนต์ทันทีเมื่อความสมบูรณ์ต่ำกว่า 85%"),
        Default = State.AutoRepair,
        Callback = function(v) State.AutoRepair = v end
    })
    CareBox:AddButton({
        Text = T("Repair Current Vehicle Now", "ซ่อมรถคันที่ขับอยู่ทันที"),
        Func = function()
            local repaired = false
            local spawned = Workspace:FindFirstChild("SpawnedVehicles")
            if spawned then
                for _, veh in ipairs(spawned:GetChildren()) do
                    if veh:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                        pcall(NetSeal.invoke, CareRemote, "Repair", veh)
                        repaired = true
                    end
                end
            end
            if repaired then
                Library:Notify("Repair", "Vehicle repaired!", 3, "Success")
            else
                Library:Notify("Repair", "No owned vehicle spawned!", 3, "Warning")
            end
        end
    })
    local TuneBox = VehTab:AddLeftGroupbox(T("Performance & Max Tuning", "การจูนและอัปเกรดความเร็วสูงสุด"), "gauge")
    local function GetSeatedVeh()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local seat = hum and hum.SeatPart
        if not (seat and seat:IsA("BasePart")) then
            return nil, T("Please sit in your vehicle first!", "กรุณานั่งขับรถของตัวเองก่อนใช้งาน!")
        end
        local spawned = Workspace:FindFirstChild("SpawnedVehicles")
        if spawned then
            for _, veh in ipairs(spawned:GetChildren()) do
                if seat:IsDescendantOf(veh) then
                    if veh:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
                        return veh, nil
                    else
                        return nil, T("This is not your vehicle!", "รถคันนี้ไม่ใช่รถของคุณ!")
                    end
                end
            end
        end
        return nil, T("Please sit in your own vehicle first!", "กรุณานั่งขับรถของตัวเองก่อนใช้งาน!")
    end
    local function EnsureBay(veh)
        if not veh then return false, "No vehicle found" end
        if GameShared.inTuneBay(veh) then return true end
        local bays = GameShared.tuneBays()
        if #bays == 0 then return false, "No tune bays found" end
        local bayCf = bays[1][1]
        veh:PivotTo(bayCf * CFrame.new(0, 2, 0))
        task.wait(0.5)
        return GameShared.inTuneBay(veh)
    end
    TuneBox:AddButton({
        Text = T("Auto Max Upgrade (Stage 3)", "อัปเกรดเครื่องและเบรกขั้นสูงสุด (Stage 3)"),
        Func = function()
            local veh, err = GetSeatedVeh()
            if not veh then
                Library:Notify("Tune", err or "Please sit in your vehicle first!", 3, "Warning")
                return
            end
            EnsureBay(veh)
            task.wait(0.3)
            local ok1, r1, m1 = pcall(NetSeal.invoke, TuneUpgradeRemote, "Engine", veh, 3)
            task.wait(0.4)
            local ok2, r2, m2 = pcall(NetSeal.invoke, TuneUpgradeRemote, "Brake", veh, 3)
            task.wait(0.4)
            local ok3, r3, m3 = pcall(NetSeal.invoke, TuneShopRemote, "Confirm", veh)
            if ok3 and r3 then
                Library:Notify("Tune", "Vehicle upgraded to Stage 3 MAX!", 4, "Success")
            else
                Library:Notify("Tune", m1 or m2 or m3 or "Upgrade failed (check money)", 4, "Warning")
            end
        end
    })
    local shareCodeInput = ""
    TuneBox:AddInput("RedeemEcuCode", {
        Text = T("ECU Share Code", "โค้ดแชร์ ECU"),
        Default = "",
        Placeholder = "ABCD-EFGH",
        Callback = function(v) shareCodeInput = v end
    })
    TuneBox:AddButton({
        Text = T("Redeem ECU Code", "ใช้งานโค้ดแชร์ ECU"),
        Func = function()
            local veh, err = GetSeatedVeh()
            if not veh then
                Library:Notify("ECU", err or "Please sit in your vehicle first!", 3, "Warning")
                return
            end
            EnsureBay(veh)
            task.wait(0.3)
            local ok, s1, s2 = pcall(NetSeal.invoke, EcuRemote, "Redeem", veh, shareCodeInput)
            if ok and s1 then
                Library:Notify("ECU", "Code redeemed! EcuGain: ×" .. tostring(veh:GetAttribute("EcuGain")), 4, "Success")
            else
                Library:Notify("ECU", s2 or "Invalid code", 4, "Error")
            end
        end
    })
    TuneBox:AddButton({
        Text = T("Share Current ECU Tune (฿2,000)", "แชร์โค้ด ECU คันนี้ (฿2,000)"),
        Func = function()
            local veh, err = GetSeatedVeh()
            if not veh then
                Library:Notify("ECU", err or "Please sit in your vehicle first!", 3, "Warning")
                return
            end
            EnsureBay(veh)
            task.wait(0.3)
            local ok, s1, s2, code = pcall(NetSeal.invoke, EcuRemote, "Share", veh)
            if ok and s1 and code then
                pcall(setclipboard, tostring(code))
                Library:Notify("ECU", "Share Code: " .. tostring(code) .. " (Copied to clipboard!)", 6, "Success")
            else
                Library:Notify("ECU", s2 or "Failed to share tune", 4, "Warning")
            end
        end
    })
    TuneBox:AddButton({
        Text = T("Teleport Vehicle to Dyno Room", "วาร์ปรถไปห้อง Dyno จูนรถ"),
        Func = function()
            local veh, err = GetSeatedVeh()
            if not veh then
                Library:Notify("Teleport", err or "Please sit in your vehicle first!", 3, "Warning")
                return
            end
            EnsureBay(veh)
            Library:Notify("Teleport", "Vehicle brought to AUTOWORKS Dyno!", 3, "Success")
        end
    })
    local GarageBox = VehTab:AddRightGroupbox(T("Garage & Spawner", "โรงรถและเรียกรถ"), "key-round")
    local vehicleNames = { "PCX160", "TYPER23", "VESPA_S", "FK8", "FK8T" }
    local selectedVehicle = "PCX160"
    local VehDropdown = GarageBox:AddDropdown("SelectedVeh", {
        Text = T("Select Vehicle", "เลือกรถในโรงรถ"),
        Values = vehicleNames,
        Default = vehicleNames[1] or "PCX160",
        Callback = function(v) selectedVehicle = v end
    })
    -- [MOBILE FIX] ดึงรายการรถจากโรงรถแบบไม่บล็อก (เดิมรอ Remote ตรงนี้ ถ้าเน็ต/มือถือช้าแท็บถัดไปจะไม่ถูกสร้าง)
    task.spawn(function()
        local done, ok, res = false, false, nil
        task.spawn(function()
            ok, res = pcall(NetSeal.invoke, GarageRemote, "List")
            done = true
        end)
        local t0 = os.clock()
        while not done and os.clock() - t0 < 8 do task.wait(0.2) end
        if done and ok and type(res) == "table" and res.vehicles then
            local list = {}
            for _, v in ipairs(res.vehicles) do
                if v.id then table.insert(list, v.id) end
            end
            if #list > 0 and VehDropdown then
                vehicleNames = list
                selectedVehicle = list[1]
                for _, m in ipairs({ "Refresh", "SetOptions", "SetValues", "UpdateOptions" }) do
                    if type(VehDropdown[m]) == "function" then
                        if pcall(VehDropdown[m], VehDropdown, list) then break end
                    end
                end
            end
        end
    end)
    GarageBox:AddButton({
        Text = T("Spawn Selected Vehicle", "เรียกรถที่เลือก"),
        Func = function()
            pcall(NetSeal.invoke, GarageRemote, "Spawn", selectedVehicle)
            Library:Notify("Garage", "Spawned: " .. selectedVehicle, 3, "Success")
        end
    })
    GarageBox:AddButton({
        Text = T("Despawn Vehicle", "เก็บรถเข้าโรงรถ"),
        Func = function()
            pcall(NetSeal.invoke, GarageRemote, "Despawn")
            Library:Notify("Garage", "Vehicle despawned!", 3, "Info")
        end
    })
    end)
    SafeTab("FPS", function()
    Window:AddTabSection(T("Performance", "ประสิทธิภาพ"))
    local FpsTab = Window:AddTab(T("FPS", "FPS"), "activity", T("Hide map to boost FPS", "ซ่อนแมพเพิ่ม FPS"))
    local FpsBox = FpsTab:AddLeftGroupbox(T("FPS Boost", "เพิ่ม FPS"), "rocket")
    FpsBox:AddToggle("FpsBoost", {
        Text = T("Hide map models", "ซ่อนโมเดลในแมพ (เหลือแค่พื้น)"),
        Description = T("One-time scan: hides models, roofs, decals and effects only for you; ground becomes flat gray plasticine (no color/texture). Walls still block so pathing is unchanged. Turn off to restore everything.", "สแกนครั้งเดียวตอนเปิด ซ่อนโมเดล หลังคา ลาย และเอฟเฟกต์เฉพาะที่เราเห็น พื้นกับภูมิประเทศเป็นสีเทาเรียบแบบดินน้ำมัน ไม่มีสีไม่มีลาย กำแพงยังชนเหมือนเดิม สคริปต์เดินอ้อมเหมือนเดิม ปิดแล้วกลับปกติทั้งหมด"),
        Default = false,
        Callback = function(v)
            if v then
                FpsBoost.Enable()
                Library:Notify("FPS Boost", "Hiding map...", 3, "Success")
            else
                FpsBoost.Disable()
                Library:Notify("FPS Boost", "Map restored", 3, "Info")
            end
        end
    })
    FpsBox:AddButton({
        Text = T("Rescan (hide newly loaded parts)", "สแกนใหม่ (ซ่อนของที่โหลดเพิ่ม)"),
        Func = function()
            if FpsBoost.On then
                FpsBoost.Pass()
                Library:Notify("FPS Boost", "Rescanning...", 2, "Info")
            else
                Library:Notify("FPS Boost", "Turn on FPS Boost first", 2, "Info")
            end
        end
    })
    end)
    SafeTab("Misc", function()
    -- ── TAB 6: MISC & PLAYER ───────────────────────────────
    Window:AddTabSection(T("Settings", "การตั้งค่าและตัวละคร"))
    local MiscTab = Window:AddTab(T("Misc", "อื่นๆ"), "sliders", T("Movement & Hub Settings", "การเคลื่อนที่และการตั้งค่า"))
    local MoveBox = MiscTab:AddLeftGroupbox(T("Movement", "การเคลื่อนที่"), "footprints")
    MoveBox:AddToggle("WalkSpeedOn", {
        Text = T("Enable WalkSpeed", "เปิดความเร็วการเดิน"),
        Default = State.WalkSpeedOn,
        Callback = function(v) State.WalkSpeedOn = v end
    })
    MoveBox:AddSlider("WalkSpeed", {
        Text = T("Walk Speed", "ความเร็ว"),
        Min = 16,
        Max = 150,
        Default = State.WalkSpeed,
        Rounding = 0,
        Callback = function(v) State.WalkSpeed = v end
    })
    local SysBox = MiscTab:AddRightGroupbox(T("System & Hub", "ระบบและฮับ"), "shield")
    SysBox:AddToggle("AntiAfk", {
        Text = T("Anti-AFK", "ป้องกันหลุดจากการอยู่เฉยๆ"),
        Default = State.AntiAfk,
        Callback = function(v) State.AntiAfk = v end
    })
    SysBox:AddToggle("AutoReconnect", {
        Text = T("Auto Reconnect", "เชื่อมต่อเซิร์ฟเวอร์ใหม่อัตโนมัติ"),
        Default = State.AutoReconnect,
        Callback = function(v) State.AutoReconnect = v end
    })
    SysBox:AddButton({
        Text = T("Rejoin Server", "เข้าเซิร์ฟเวอร์เดิมใหม่"),
        Func = function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end
    })
    local AnonymizerBox = MiscTab:AddLeftGroupbox(T("Fake Name / Streamer Mode", "การพรางชื่อ / สตรีมเมอร์"), "eye-off")
    AnonymizerBox:AddToggle("FakeNameEnabled", {
        Text = T("Enable Fake Name", "เปิดใช้งานชื่อปลอม"),
        Description = T("Hides your real username and displays RVX on nametags and HUDs", "ซ่อนชื่อจริงและแสดงชื่อ RVX บนหัวตัวละครและหน้าจอ"),
        Default = State.FakeNameEnabled,
        Callback = function(v)
            State.FakeNameEnabled = v
            if v then
                ApplyFakeName()
                Library:Notify("Fake Name", "Fake Name active: " .. State.FakeName, 3, "Success")
            else
                local char = LocalPlayer.Character
                local tag = char and char:FindFirstChild("Nametag", true)
                local pn = tag and tag:FindFirstChild("PlayerName")
                if pn then pn.Text = RealName end
                Library:Notify("Fake Name", "Restored real name", 3, "Info")
            end
        end
    })
    AnonymizerBox:AddInput("FakeNameInput", {
        Text = T("Custom Fake Name", "ชื่อปลอมที่ต้องการแสดง"),
        Default = State.FakeName,
        Placeholder = "RVX",
        Callback = function(v)
            if v and v ~= "" then
                State.FakeName = v
                ApplyFakeName()
            end
        end
    })
    AnonymizerBox:AddButton({
        Text = T("Apply Fake Name Now", "อัปเดตชื่อปลอมทันที"),
        Func = function()
            ApplyFakeName()
            Library:Notify("Fake Name", "Applied: " .. State.FakeName, 3, "Success")
        end
    })
    end)
    pcall(Window.AddSettingsTab, Window)
    pcall(RVXBanner.Ready)
end
-- Cleanup on unload
local MahanakhonUnload
MahanakhonUnload = function()
    State.Alive = false
    State.Kaitun = false
    State.AutoMechanic = false
    State.AutoBuilder = false
    State.AutoDelivery = false
    State.WalkSpeedOn = false
    State.Noclip = false
    State.InfJump = false
    State.AutoFarmCheck = false
    State.AutoQuests = false
    State.AutoRepair = false
    State.FakeNameEnabled = false
    State.ForceMaxEcu = false
    StopFarmNow()
    pcall(CleanPathVisuals)
    pcall(FpsBoost.Disable)
    pcall(function() PCInput.SpoofOn = false; task.spawn(PCInput.Restore) end)
    for _, c in ipairs(Conns) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(Conns)
end
pcall(function() getgenv().MahanakhonRacingUnload = MahanakhonUnload end)
do
    local okB, errB = xpcall(BuildInterface, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
    if not okB then
        warn("[RVX Hub] Mahanakhon Racing: สร้าง UI ไม่สำเร็จ -> " .. tostring(errB))
    end
end
pcall(function() if RVXWindow.OnDestroy then RVXWindow:OnDestroy(MahanakhonUnload) end end)
end

return Module
end)()
return RVXPort.run(__RVX_MODULE, "Mahanakhon Racing")
