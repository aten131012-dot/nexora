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
    UrbanReload - โมดูลเกมสำหรับ RVX Hub
    ไฟล์: games/UrbanReload.lua (ชื่อไฟล์ต้องตรงกับที่ระบุใน maps.lua)
    เรียกใช้: M.Init(Window, UI) เมื่อเริ่ม / M.Unload() เมื่อปิดสคริปต์

    1) ออโต้ฟาม  : ยืนอยู่กับที่ ล็อกหัวเป้าหมายทีละตัว ยิงตัวละ 1 นัด แล้วเก็บของจากศพเอง
    2) ล็อกศีรษะ : ล็อกกล้องที่หัวเป้าหมายใกล้กลางจอภายในวง FOV
    3) มองทะลุ   : กรอบ / แถบเลือด / เส้นนำทาง / ป้ายข้อมูล
    4) หมุนตัว   : ตัวละครหมุนเร็วในสายตาคนอื่น แต่ฝั่งเราเห็นปกติ (กล้อง/การเดินไม่เพี้ยน)

    การควบคุมเกม: จำลองเมาส์และคีย์บอร์ดเหมือนต่ออุปกรณ์จริง (คอมและมือถือใช้วิธีเดียวกัน)
      คลิกซ้าย = ยิง | คลิกขวา = เล็ง | R = รีโหลด | E = เก็บของ
    บนมือถือ เกมจะสลับเป็นโหมดคอมเองเมื่อรับอินพุตเมาส์ จึงไม่ต้องกดปุ่มบนจอ
]]

local M = {}
local UILib = nil

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local VIM        = game:GetService("VirtualInputManager")
local Workspace  = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LP = Players.LocalPlayer

-- ClientState ของเกม (ReplicatedStorage.Weapons.ClientState) ใช้อ่านค่าเท่านั้น เช่น CursorFree, Frozen, Reloading, Aiming
local CS = nil
task.spawn(function()
    local ok, m = pcall(function()
        local w = ReplicatedStorage:WaitForChild("Weapons", 15)
        return w and require(w:WaitForChild("ClientState", 15))
    end)
    if ok and type(m) == "table" then CS = m end
end)

-- ── STATE ──────────────────────────────────────────────────────────────────────
local State = {
    -- ออโต้ฟาม
    AutoFarm    = false,
    FarmMode    = "NPC",     -- NPC | Player | Both
    FarmRange   = 150,       -- ระยะยิงสูงสุด (studs) ตัวละครไม่เคลื่อนที่เอง
    GunName     = "",        -- ว่าง = ใช้ปืนแรกที่เจอ

    -- การเล็ง
    CamLock     = false,
    Priority    = "Near",    -- ลำดับเลือกเป้า: Near ใกล้ที่สุด | Far ไกลที่สุด (ใช้ตอนเลือกเป้าใหม่ ทั้งโหมดล็อกกล้องและล็อกเมื่อเล็ง)
    DangerFirst = false,     -- เปิด = เลือกคนอันตรายที่สุดก่อน (ทับตัวเลือกใกล้/ไกล) / ปิด = ใช้ตัวเลือกใกล้/ไกลตามปกติ
    AimLock     = false,     -- ล็อกเมื่อเล็ง (ADS): กดเล็งแล้วล็อกคนที่เล็งอยู่ ไม่หลุดจนกว่าจะตายหรือเลิกเล็ง (คอม/มือถือ)
    AimMode     = "Both",
    FOV         = 220,       -- รัศมีวงเล็งจากกลางหน้าจอ (พิกเซล) ล็อกเฉพาะเป้าหมายภายในวงนี้
    Smooth      = 100,       -- 100 = ล็อกทันที ค่าต่ำกว่านี้กล้องจะหมุนตามอย่างนุ่มนวล
    BreakAway   = true,      -- ปล่อยการล็อกเมื่อผู้เล่นหมุนกล้องออกจากเป้าหมาย แล้วเลือกเป้าหมายใหม่ตามทิศทางที่หัน
    BreakPx     = 70,        -- ระยะการเคลื่อนไหว (พิกเซล) ที่ถือว่าตั้งใจหมุนกล้องออก (ขยับเล็กน้อยไม่ปล่อย)
    WallCheck   = false,
    SkipSafe    = true,      -- ข้ามผู้เล่นที่อยู่ในเขตปลอดภัย
    ShowFOV     = true,

    -- การมองทะลุ (ESP)
    ESP         = false,
    ESPTargets  = "Player",  -- Player | NPC | Both
    ESPTeam     = false,     -- true = ไม่แสดงเพื่อนร่วมทีม
    ESPMaxDist  = 1500,
    ESPBox      = "Corner",  -- Corner | Box | Off
    ESPBar      = true,      -- แถบเลือดข้างกรอบ
    ESPHighlight = true,
    ESPOnTop    = true,      -- ไฮไลต์ทะลุกำแพง
    ESPFillT    = 0.6,
    ESPOutlineT = 0,
    ESPTracer   = false,
    ESPTracerFrom = "Bottom", -- Bottom | Center | Top
    ESPColorMode = "Team",   -- Team | Health | Distance | Single
    ESPColor    = Color3.fromRGB(255, 70, 70),
    ESPVisCheck = false,     -- เปลี่ยนสีเมื่อไม่มีสิ่งกีดขวาง
    ESPName     = true,
    ESPHealth   = true,
    ESPDist     = true,
    ESPWeapon   = false,
    ESPDeclutter = "Shift",  -- Shift | Hide | Off  (วิธีจัดการป้ายที่ทับกัน)
    ESPTextSize = 13,
    ESPScaleByDist = true,
    ESPLabelBG  = true,
    ESPLabelDist = 700,
    ESPMaxLabels = 25,

    -- หมุนตัว (Spin)
    Spin        = false,
    SpinSpeed   = 1200,      -- องศาต่อวินาที (ในสายตาคนอื่น)
    SpinDir     = "Right",   -- Right | Left | Random (สลับทิศเป็นช่วง ๆ)
}

local function opt(th, en) return { id = th, th = th, en = en } end
local PRIO_LABEL = { opt("ใกล้ที่สุด", "Nearest"), opt("ไกลที่สุด", "Farthest") }
local function prioOf(label)
    if label == PRIO_LABEL[2].id then return "Far" end
    return "Near"
end
local MODE_LABEL = { opt("NPC (ซอมบี้/บอส)", "NPC (zombies/boss)"), opt("ผู้เล่น", "Players"), opt("ทั้งหมด", "All") }
local function modeOf(label)
    if label == MODE_LABEL[1].id then return "NPC" end
    if label == MODE_LABEL[2].id then return "Player" end
    return "Both"
end

local conns, runToken, alive = {}, nil, false
local Aim  = { Part = nil }         -- ศีรษะของเป้าหมายที่กล้องกำลังล็อกอยู่
local function weak() return setmetatable({}, { __mode = "k" }) end
-- Shot = เป้าหมายที่ยิงแล้ว 1 นัด / Hit = เป้าหมายที่โดนยิงจนเลือดลดหรือล้ม (ไม่เลือกซ้ำ) / Pend = นัดที่รอตรวจผล
local Farm = { Target = nil, LastPos = nil, PickT = 0, Skip = weak(), Shot = weak(), Hit = weak(), Pend = {},
               Firing = false, FireT = 0, FireModel = nil, AmmoBefore = nil, AimModel = nil, AimT = 0 }
local Cam  = { Rot = nil, Final = nil, T = 0 }    -- มุมกล้องที่สคริปต์กำหนด (ใช้กับออโต้ฟาม)
local npcCache = {}
local fovCircle = nil
local mouseDown = false
local adsDown, adsT, lastTargetT = false, 0, 0
local IS_MOBILE = UIS.TouchEnabled and not (UIS.KeyboardEnabled and UIS.MouseEnabled)

local function camera() return Workspace.CurrentCamera end

local function isMobile() return IS_MOBILE end

-- ── TARGET HELPERS ─────────────────────────────────────────────────────────────
-- สถานะ "ล้ม": เลือดยังไม่หมดแต่ไม่ควรยิงซ้ำ (ไม่ทราบชื่อ flag ของเกม จึงตรวจจาก attribute หลายรูปแบบ)
-- หากตรวจไม่พบ สามารถเพิ่มชื่อ attribute ที่เกมใช้ในรายการ DOWN_WORDS ด้านล่าง
local DOWN_WORDS = { "downed", "knocked", "ragdoll", "incapac", "unconscious", "isdown", "fallen" }
local function flagged(inst)
    if not inst then return false end
    for k, v in pairs(inst:GetAttributes()) do
        local name = string.lower(k)
        local hit = (name == "down")
        if not hit then
            for _, w in ipairs(DOWN_WORDS) do
                if string.find(name, w, 1, true) then hit = true break end
            end
        end
        if hit and (v == true or (type(v) == "number" and v ~= 0)) then return true end
    end
    return false
end

local downCache = setmetatable({}, { __mode = "k" })
local function isDowned(model, hum)
    local c = downCache[model]
    local now = os.clock()
    if c and now - c.t < 0.1 then return c.v end
    local v = false
    if flagged(model) or flagged(hum) or flagged(model:FindFirstChild("HumanoidRootPart")) then
        v = true
    else
    end
    downCache[model] = { t = now, v = v }
    return v
end

local function parts(model)
    if not model or not model.Parent then return end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end
    if not Players:GetPlayerFromCharacter(model) and isDowned(model, hum) then return end
    local head = model:FindFirstChild("Head")
    local root = model:FindFirstChild("HumanoidRootPart")
    if not (head and root) then return end
    return hum, head, root
end

local function inSafeZone(model)
    local hl = model:FindFirstChild("SafeZoneOutline")       -- Highlight ที่พบในข้อมูลของเกม (ถือว่าเปิดอยู่ = อยู่ในเขตปลอดภัย)
    if hl and hl:IsA("Highlight") and hl.Enabled then return true end
    if model:FindFirstChildOfClass("ForceField") then return true end
    return false
end

local function sameTeam(plr)
    return LP.Team ~= nil and plr.Team == LP.Team
end

local function scanNPCs()
    local list = {}
    local function check(m)
        if m:IsA("Model") and m ~= LP.Character and m:FindFirstChildOfClass("Humanoid")
            and not Players:GetPlayerFromCharacter(m) then
            list[#list + 1] = m
        end
    end
    for _, c in ipairs(Workspace:GetChildren()) do
        if c:IsA("Folder") then
            for _, d in ipairs(c:GetChildren()) do check(d) end
        else
            check(c)
        end
    end
    npcCache = list
end

local function listTargets(mode)
    local out = {}
    if mode ~= "NPC" then
        for _, p in ipairs(Players:GetPlayers()) do
            local ch = p.Character
            if p ~= LP and ch and not sameTeam(p) and not (State.SkipSafe and inSafeZone(ch)) then
                out[#out + 1] = ch
            end
        end
    end
    if mode ~= "Player" then
        for _, m in ipairs(npcCache) do
            if m.Parent and not (State.SkipSafe and inSafeZone(m)) then out[#out + 1] = m end
        end
    end
    return out
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- ยานพาหนะที่ผู้เล่นนั่งอยู่: ไม่นับว่าเป็นสิ่งกีดขวาง ไม่งั้นคนขับ/คนนั่งรถจะถูกตัดสินว่า "หลังกำแพง" เพราะตัวรถบัง
-- จากไฟล์ดั้มของเกม: ที่นั่งอยู่ที่ Workspace.Cars.<รุ่นรถ>.VehicleSeats.Driver และ VehicleSeats เป็น "โฟลเดอร์" ไม่ใช่โมเดล
-- โค้ดเดิมหยุดที่โฟลเดอร์ จึงข้ามได้แค่ตัวที่นั่ง (ที่ CanQuery=false อยู่แล้ว) ส่วนตัวถังรถยังบังเส้นเล็ง = ล็อกคนขับไม่ติด
-- แก้: ไต่ขึ้นข้ามโฟลเดอร์ได้ แล้วเลือกโมเดลรถ (Workspace.Cars.<รุ่นรถ>) / หยุดที่โฟลเดอร์ที่เก็บรถหลายคัน (Cars/Vehicles) หรือ Workspace
-- (จำกัดไม่เกิน 3000 ชิ้นส่วนต่อโมเดล กันไปตัดทั้งแมพ / แคช 3 วินาที)
local vehCache = setmetatable({}, { __mode = "k" })
local CAR_CONTAINERS = { Cars = true, Vehicles = true, CarsFolder = true, VehicleFolder = true, Car = true }
local function vehicleOf(hum)
    local seat = hum and hum.SeatPart
    if not seat then return nil end
    local now = os.clock()
    local c = vehCache[seat]
    if c and now - c.t < 3 then return c.m end
    local res = seat
    local cur = seat.Parent
    local steps = 0
    while cur and cur ~= Workspace and steps < 6 do
        steps = steps + 1
        if cur:IsA("Model") then
            if #cur:GetDescendants() <= 3000 then res = cur else break end
        elseif cur:IsA("Folder") then
            if CAR_CONTAINERS[cur.Name] then break end -- ที่เก็บรถทุกคัน: ห้ามขึ้นไปอีก
        else
            break
        end
        cur = cur.Parent
    end
    vehCache[seat] = { t = now, m = res }
    return res
end

local function visible(model, part)
    local cam = camera()
    local ign = { cam, model }
    local me = LP.Character
    if me then
        ign[#ign + 1] = me
        local v = vehicleOf(me:FindFirstChildOfClass("Humanoid"))   -- รถที่เรานั่งอยู่
        if v then ign[#ign + 1] = v end
    end
    local v2 = vehicleOf(model:FindFirstChildOfClass("Humanoid"))   -- รถที่เป้าหมายนั่งอยู่
    if v2 then ign[#ign + 1] = v2 end
    rayParams.FilterDescendantsInstances = ign
    local o = cam.CFrame.Position
    return Workspace:Raycast(o, part.Position - o, rayParams) == nil
end

-- เลือกเป้าหมายล็อกศีรษะ
--   1) ล็อกเหนียว: เป้าเดิมยังมีชีวิต/ยังอยู่ในวงขยาย/ไม่ถูกบัง = ล็อกต่อ ไม่สลับเองระหว่างล็อก
--   2) เป้าใหม่ = คนที่ "ใกล้ตัวที่สุด" ในวง FOV
--   3) คนที่เพิ่งปล่อยล็อก (หมุนกล้องหนี) จะถูกข้าม 1 วินาที ถ้ายังมีคนอื่นให้เลือก -> หันไปหาอีกฝั่งแล้วล็อกคนใหม่ได้ทันที
local Lock = { RelModel = nil, RelT = 0 }

-- ── ความอันตรายของเป้าหมาย ──────────────────────────────────────────────────────
-- คะแนนรวม (สูง = อันตรายกว่า): ใกล้ตัวเรา (สูงสุด 30) + หันหน้าหาเรา (สูงสุด 30) + ถือปืนอยู่ (25)
--   + เพิ่งยิงโดนเรา ภายใน 10 วินาที (50) + KillStreak (สูงสุด 30) + K/D (สูงสุด 20) + กำลังต่อสู้อยู่ (10) / NPC เลือดเยอะแบบบอส (20)
-- ใช้ค่าที่เกมเก็บไว้เป็น Attribute (KillStreak, Stat_Kills, Stat_Deaths, CombatUntil ที่ผู้เล่น / LastAttacker, LastAttackTime ที่ Humanoid / Weapon ที่ปืน)
local HitMe = { id = nil, t = 0, last = nil }
local function noteAttacker()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local at = hum:GetAttribute("LastAttackTime")
    if at ~= nil and at ~= HitMe.last then
        HitMe.last = at
        HitMe.id = tonumber(hum:GetAttribute("LastAttacker"))
        HitMe.t = os.clock()
    end
end
local function dangerScore(model, root)
    local ch = LP.Character
    local myRoot = ch and ch:FindFirstChild("HumanoidRootPart")
    if not (myRoot and root) then return 0 end
    local score = 0
    local d = (root.Position - myRoot.Position).Magnitude
    score = score + math.clamp(1 - d / 200, 0, 1) * 30
    local toMe = myRoot.Position - root.Position
    local flat = Vector3.new(toMe.X, 0, toMe.Z)
    local lv = root.CFrame.LookVector
    local look = Vector3.new(lv.X, 0, lv.Z)
    if flat.Magnitude > 1 and look.Magnitude > 0.1 then
        local dot = flat.Unit:Dot(look.Unit)
        if dot > 0 then score = score + dot * 30 end
    end
    local tool = model:FindFirstChildOfClass("Tool")
    if tool and tool:GetAttribute("Weapon") ~= nil then score = score + 25 end
    local plr = Players:GetPlayerFromCharacter(model)
    if plr then
        if HitMe.id and HitMe.id == plr.UserId and os.clock() - HitMe.t < 10 then score = score + 50 end
        score = score + math.min(tonumber(plr:GetAttribute("KillStreak")) or 0, 10) * 3
        local k, dth = tonumber(plr:GetAttribute("Stat_Kills")) or 0, tonumber(plr:GetAttribute("Stat_Deaths")) or 0
        score = score + math.min(k / (dth + 1), 5) * 4
        local cu = tonumber(plr:GetAttribute("CombatUntil"))
        if cu and cu > workspace:GetServerTimeNow() then score = score + 10 end
    else
        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum and hum.MaxHealth >= 300 then score = score + 20 end
    end
    return score
end
local function betterCand(a, b) -- a ควรถูกเลือกก่อน b หรือไม่ ตามลำดับเลือกเป้า
    if State.DangerFirst then return a.score > b.score end
    if State.Priority == "Far" then return a.dist > b.dist end
    return a.dist < b.dist
end

local function pickAimPart()
    local cam = camera()
    if not cam then return nil end
    local center = cam.ViewportSize / 2
    local now = os.clock()
    local list = listTargets(State.AimMode)

    local cur = Aim.Part
    if cur and cur.Parent then
        local inList = false
        for _, m in ipairs(list) do
            if m == cur.Parent then inList = true break end
        end
        if inList then
            local hum, head = parts(cur.Parent)
            if hum and head == cur then
                local v, on = cam:WorldToViewportPoint(head.Position)
                if on and (Vector2.new(v.X, v.Y) - center).Magnitude <= State.FOV * 1.6
                    and (not State.WallCheck or visible(cur.Parent, head)) then
                    return head
                end
            end
        end
    end

    local camPos = cam.CFrame.Position
    local cands = {}
    for _, model in ipairs(list) do
        local hum, head, root = parts(model)
        if hum then
            local v, on = cam:WorldToViewportPoint(head.Position)
            if on and (Vector2.new(v.X, v.Y) - center).Magnitude <= State.FOV
                and (not State.WallCheck or visible(model, head)) then
                local c = { head = head, model = model, dist = (head.Position - camPos).Magnitude, score = 0 }
                if State.DangerFirst then c.score = dangerScore(model, root) end
                cands[#cands + 1] = c
            end
        end
    end
    if #cands == 0 then return nil end

    local rel = (now - Lock.RelT < 1.0) and Lock.RelModel or nil
    local best, any = nil, nil
    for _, c in ipairs(cands) do
        if not any or betterCand(c, any) then any = c end
        if c.model ~= rel and (not best or betterCand(c, best)) then best = c end
    end
    return (best or any).head
end

-- ── ล็อกเมื่อเล็ง (ADS) ────────────────────────────────────────────────────────
-- กดเล็ง -> เลือกเป้าหมายในวง FOV (ใกล้ที่สุด) แล้วล็อกคนนั้นเหนียว: ไม่สนวง FOV / กำแพง / การหมุนกล้องของผู้เล่น
-- ปล่อยการล็อกเมื่อ: เป้าหมายตาย/ล้ม/หายไป หรือผู้เล่นเลิกเล็ง (ตายแล้วต้องเลิกเล็งแล้วกดเล็งใหม่เพื่อล็อกคนต่อไป)
-- ตรวจการเล็งจาก ClientState.Aiming ของเกม (ใช้ได้ทั้งปุ่มเมาส์ขวา และปุ่มเล็งบนมือถือ ทั้งแบบกดค้างและแบบกดสลับ) ถ้าอ่านไม่ได้ใช้เมาส์ขวา
local AL = { Model = nil, Dead = false }
local function isAiming()
    if CS and CS.Aiming ~= nil then return CS.Aiming == true or CS.Scoped == true end
    return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
end
local function aimLockPart()
    if not State.AimLock or not isAiming() or (CS and CS.CursorFree) then
        AL.Model, AL.Dead = nil, false
        return nil
    end
    if AL.Model then
        local hum, head = parts(AL.Model)
        if hum and head then return head end
        AL.Model, AL.Dead = nil, true      -- เป้าหมายตายแล้ว: ปล่อย
    end
    if AL.Dead then return nil end         -- ยังเล็งอยู่หลังฆ่า: ไม่ล็อกคนใหม่เอง (ต้องเลิกเล็งแล้วเล็งใหม่)
    local part = pickAimPart()             -- ยังไม่มีเป้า: หาคนในวง FOV (หาทุกเฟรมที่เล็งอยู่ เล็งผ่านใครก็ล็อกคนนั้น)
    if part then AL.Model = part.Parent return part end
    return nil
end

-- ── TOOL / SHOOT ───────────────────────────────────────────────────────────────
-- อาวุธปืนของเกมคือ Tool ที่มี Attribute "Weapon" (ไอเท็มอื่น เช่น เกราะ ชุดปฐมพยาบาล เครื่องดื่ม ยานพาหนะ ไม่ใช่ปืน)
local function isGun(t)
    if not (t and t:IsA("Tool")) then return false end
    if t:GetAttribute("Weapon") == nil or t:GetAttribute("Vehicle") then return false end
    local dur = t:GetAttribute("Durability")
    if type(dur) == "number" and dur <= 0 then return false end    -- อาวุธชำรุด เกมไม่อนุญาตให้ถือ
    return true
end

local function toolNames()
    local names, seen = {}, {}
    local function scan(c)
        if not c then return end
        for _, t in ipairs(c:GetChildren()) do
            if isGun(t) and not seen[t.Name] then
                seen[t.Name] = true
                names[#names + 1] = t.Name
            end
        end
    end
    scan(LP:FindFirstChildOfClass("Backpack"))
    scan(LP.Character)
    return names
end

local function currentTool()
    local ch = LP.Character
    if not ch then return nil end
    local bp = LP:FindFirstChildOfClass("Backpack")
    if State.GunName ~= "" then
        local t = ch:FindFirstChild(State.GunName) or (bp and bp:FindFirstChild(State.GunName))
        return isGun(t) and t or nil
    end
    for _, t in ipairs(ch:GetChildren()) do         -- อาวุธที่ถืออยู่ในมือก่อน
        if isGun(t) then return t end
    end
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if isGun(t) then return t end
        end
    end
    return nil
end

-- หยิบอาวุธอัตโนมัติ: เฉพาะอาวุธปืน ไม่ทำถี่เกินไป และไม่ทำขณะนั่งยานพาหนะ
local lastEquip = 0
local function ensureEquipped()
    if os.clock() - lastEquip < 1.5 then return end
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 or hum.SeatPart or hum.Sit then return end
    local tool = currentTool()
    if tool and tool.Parent ~= ch then
        lastEquip = os.clock()
        pcall(function() hum:EquipTool(tool) end)
    end
end

-- ── จำลองเมาส์ / คีย์บอร์ด ─────────────────────────────────────────────────────
-- ส่งอินพุตผ่าน VirtualInputManager เหมือนต่อเมาส์และคีย์บอร์ดจริง ไม่มีวิธีสำรอง
local function screenCenter()
    local cam = camera()
    return cam and cam.ViewportSize / 2
end

local function click(btn, down)                 -- btn: 0 = ซ้าย (ยิง), 1 = ขวา (เล็ง)
    local c = screenCenter()
    if c then pcall(function() VIM:SendMouseButtonEvent(c.X, c.Y, btn, down, game, 0) end) end
end

local function tapKey(key, hold)
    task.spawn(function()
        pcall(function()
            VIM:SendKeyEvent(true, key, false, game)
            task.wait(hold)
            VIM:SendKeyEvent(false, key, false, game)
        end)
    end)
end

-- ขยับเมาส์ 1 ครั้ง: ให้เกมรู้ว่ามีเมาส์ (มือถือจะสลับเป็นโหมดคอมทันที)
local function wakeMouse()
    local c = screenCenter()
    if c then pcall(function() VIM:SendMouseMoveEvent(c.X, c.Y, game) end) end
end

local function setMouse(down)
    if down == mouseDown then return end
    mouseDown = down
    click(0, down)
end

local function setAds(down)
    if down == adsDown then return end
    adsDown = down
    if down then adsT = os.clock() end
    click(1, down)
end

local function wantAds(want)
    if not want then setAds(false) return end
    if not adsDown then setAds(true) return end
    -- ท่าเล็งหลุด (เช่น หลังรีโหลด): เล็งใหม่
    if CS and CS.Aiming == false and not CS.Reloading and os.clock() - adsT > 0.8 then
        setAds(false)
        setAds(true)
    end
end

local function adsReady()
    if CS and CS.Aiming ~= nil then
        return CS.Aiming == true or os.clock() - adsT > 0.6
    end
    return os.clock() - adsT > 0.35
end

-- สาเหตุที่เกมไม่ให้ยิง: เคอร์เซอร์ถูกปลดล็อก (เปิดเมนู) หรืออยู่ในเขตปลอดภัย
local lastWarn = 0
local function fireBlockedReason()
    if not isMobile() and CS and CS.CursorFree then return "cursor" end
    local ch = LP.Character
    if ch and ch:GetAttribute("InSafeZone") then return "safe" end
    return nil
end
local function warnOnce(msg)
    if os.clock() - lastWarn < 6 then return end
    lastWarn = os.clock()
    if UILib and UILib.Notify then
        pcall(function() UILib:Notify({ Title = { th = "ออโต้ฟาม", en = "Auto Farm" }, Content = msg, Duration = 5 }) end)
    end
end

local function heldGun()
    local ch = LP.Character
    if not ch then return nil end
    for _, t in ipairs(ch:GetChildren()) do
        if isGun(t) then return t end
    end
    return nil
end

-- ── วง FOV แบบ UI (ใช้เมื่อไม่มี Drawing เช่น มือถือ) ─────────────────────────────
local Fov = { gui = nil, frame = nil, stroke = nil }

function Fov.draw(show, cam)
    if not show or not cam then
        if Fov.frame then Fov.frame.Visible = false end
        return
    end
    if not (Fov.gui and Fov.gui.Parent and Fov.frame) then
        local ok, host = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
        if not (ok and host) then host = LP:FindFirstChildOfClass("PlayerGui") end
        if not host then return end
        local g = Instance.new("ScreenGui")
        g.Name = "RVX_FOV"
        g.IgnoreGuiInset = true
        g.ResetOnSpawn = false
        g.DisplayOrder = 9
        g.Parent = host
        local f = Instance.new("Frame")
        f.BackgroundTransparency = 1
        f.BorderSizePixel = 0
        f.AnchorPoint = Vector2.new(0.5, 0.5)
        f.Parent = g
        local cr = Instance.new("UICorner")
        cr.CornerRadius = UDim.new(0.5, 0)
        cr.Parent = f
        local st = Instance.new("UIStroke")
        st.Thickness = 1.5
        st.Parent = f
        Fov.gui, Fov.frame, Fov.stroke = g, f, st
    end
    local vp = cam.ViewportSize
    Fov.frame.Position = UDim2.fromOffset(vp.X / 2, vp.Y / 2)
    Fov.frame.Size = UDim2.fromOffset(State.FOV * 2, State.FOV * 2)
    Fov.stroke.Color = Aim.Part and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 80, 80)
    Fov.frame.Visible = true
end

-- ── LOOPS ──────────────────────────────────────────────────────────────────────
local function drawFOV()
    local show = State.ShowFOV and (State.CamLock or State.AimLock) and not State.AutoFarm
    local cam = camera()
    if fovCircle == nil then
        local ok, c = false, nil
        if not isMobile() and Drawing then
            ok, c = pcall(function() return Drawing.new("Circle") end)
        end
        fovCircle = ok and c or false
        if fovCircle then
            fovCircle.Thickness = 1
            fovCircle.NumSides = 64
            fovCircle.Filled = false
            fovCircle.Color = Color3.fromRGB(255, 80, 80)
            fovCircle.Transparency = 1
        end
    end
    if fovCircle then
        fovCircle.Visible = show
        if show and cam then
            fovCircle.Position = cam.ViewportSize / 2
            fovCircle.Radius = State.FOV
            fovCircle.Color = Aim.Part and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 80, 80) -- สีเขียว = กำลังล็อกเป้าหมาย
        end
    else
        Fov.draw(show, cam)      -- ไม่มี Drawing / มือถือ: ใช้วง UI แทน
    end
end

-- ── เก็บของจากศพ ───────────────────────────────────────────────────────────────
-- เกมนี้แสดงป้าย "Press [E] to loot" ใน PlayerGui.LootGui เมื่อป้ายขึ้นให้กด E (ทำพร้อมการยิงได้)
local function lootLabelShown()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local gui = pg and pg:FindFirstChild("LootGui")
    if not gui then return false end
    local cam = camera()
    local vp = cam and cam.ViewportSize
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextLabel") and string.find(string.lower(d.Text), "loot", 1, true) then
            local ok = d.Visible and d.TextTransparency < 0.9 and d.AbsoluteSize.X > 0
            local a = d.Parent
            while ok and a and a ~= pg do
                if a:IsA("GuiObject") and not a.Visible then ok = false end
                if a:IsA("ScreenGui") and not a.Enabled then ok = false end
                a = a.Parent
            end
            if ok and vp then
                local pos = d.AbsolutePosition
                ok = pos.X >= 0 and pos.Y >= 0 and pos.X <= vp.X and pos.Y <= vp.Y
            end
            if ok then return true end
        end
    end
    return false
end

local lootNext = 0
local function lootStep()
    local now = os.clock()
    if now < lootNext then return end
    lootNext = now + 0.2
    if UIS:GetFocusedTextBox() then return end            -- กำลังพิมพ์: ไม่กด E
    if lootLabelShown() then tapKey(Enum.KeyCode.E, 0.04) end
end

-- ── รีโหลด ─────────────────────────────────────────────────────────────────────
local lastReload = 0
local function ammoOf(tool)
    local a = tool and tool:GetAttribute("Ammo")
    return type(a) == "number" and a or nil
end
local function autoReload()
    local ammo = ammoOf(heldGun())
    if ammo and ammo <= 0 and os.clock() - lastReload > 2.5 and not (CS and CS.Reloading) then
        lastReload = os.clock()
        tapKey(Enum.KeyCode.R, 0.06)
    end
end

-- ── การเลือกเป้าหมายฟาม ───────────────────────────────────────────────────────
local function farmOk(model, hrp, allowRetry)
    if Farm.Hit[model] then return false end                -- โดนยิงหรือล้มแล้ว: ไม่เลือกซ้ำ
    local hum, head, root = parts(model)
    if not hum then return false end
    local now = os.clock()
    local sk = Farm.Skip[model]
    if sk and sk > now then return false end
    local st = Farm.Shot[model]                             -- ยิงไปแล้ว 1 นัด: ข้ามไปเป้าหมายอื่น (หากไม่เหลือเป้าหมายอื่นจึงลองซ้ำหลังผ่านไป 1.5 วินาที)
    if st and (not allowRetry or now - st < 1.5) then return false end
    local dist = (root.Position - hrp.Position).Magnitude
    if dist > State.FarmRange then return false end
    if not visible(model, head) then return false end       -- ยิงเฉพาะเป้าที่ไม่มีสิ่งบังศีรษะ
    local score = dist
    local cam = camera()
    if cam then
        local dir = root.Position - cam.CFrame.Position
        if dir.Magnitude > 0.01 then
            local ang = math.deg(math.acos(math.clamp(dir.Unit:Dot(cam.CFrame.LookVector), -1, 1)))
            score += ang * 0.4
        end
    end
    return true, score
end

local function pickFarmTarget(hrp)
    local list = listTargets(State.FarmMode)
    local function best(allowRetry)
        local b, bd
        for _, m in ipairs(list) do
            local ok, d = farmOk(m, hrp, allowRetry)
            if ok and (not bd or d < bd) then b, bd = m, d end
        end
        return b, bd
    end
    local b, bd = best(false)
    local retry = false
    if not b then b, bd = best(true) retry = true end
    local cur = Farm.Target
    if cur and cur ~= b then
        local ok, d = farmOk(cur, hrp, retry)
        if ok and (os.clock() - Farm.PickT < 0.6 or (bd and d <= bd * 1.6 + 6)) then return cur end
    end
    if b ~= cur then Farm.PickT = os.clock() end
    return b
end

-- ตรวจว่ากล้องที่สคริปต์กำหนดชี้ไปที่ศีรษะเป้าหมายแล้วหรือไม่ (ต้องชี้ตรงก่อนยิง)
local function aimedAt(part)
    local cam = camera()
    if not (cam and Cam.Final) or os.clock() - Cam.T > 0.15 then return false end
    local dir = part.Position - cam.CFrame.Position
    if dir.Magnitude < 0.1 then return true end
    return math.deg(math.acos(math.clamp(dir.Unit:Dot(Cam.Final.LookVector), -1, 1))) < 2.5
end

-- ยิงครบ 1 นัด: บันทึกสถานะ แล้วเปลี่ยนไปเป้าหมายถัดไปทันที (ตรวจผลการยิงภายหลังใน processPend)
local function finishShot(model, pos)
    local th = model:FindFirstChildOfClass("Humanoid")
    Farm.Pend[#Farm.Pend + 1] = { model = model, hp = th and th.Health or 0, t = os.clock(), pos = pos }
    Farm.Shot[model] = os.clock()
    Farm.Firing, Farm.FireModel, Farm.AmmoBefore = false, nil, nil
    Farm.Target, Farm.AimModel = nil, nil
    Aim.Part = nil
end

local function processPend(now)
    for i = #Farm.Pend, 1, -1 do
        local e = Farm.Pend[i]
        local m = e.model
        local th = m.Parent and m:FindFirstChildOfClass("Humanoid")
        local root = m.Parent and m:FindFirstChild("HumanoidRootPart")
        if root then e.pos = root.Position end
        local done = false
        if not th or th.Health <= 0 then
            done = true                                  -- ตายแล้ว
        elseif th.Health < e.hp - 0.01 or isDowned(m, th) then
            Farm.Hit[m] = true                           -- โดนยิงหรือล้ม: ไม่เลือกซ้ำ
            done = true
        elseif now - e.t > 1.5 then
            done = true                                  -- ยิงพลาด: คงสถานะ Shot ไว้ และลองซ้ำได้ภายหลังหากไม่มีเป้าหมายอื่น
        end
        if done then table.remove(Farm.Pend, i) end
    end
end

local function farmStep(dt)
    local now = os.clock()
    local ch = LP.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum and hum.Health > 0) or hum.SeatPart or hum.Sit then
        Farm.Target, Farm.AimModel, Farm.Firing = nil, nil, false
        Aim.Part = nil
        setMouse(false)
        wantAds(false)
        return
    end

    autoReload()
    lootStep()              -- เก็บของไปพร้อมการยิง ไม่ต้องหยุดยิง
    processPend(now)

    -- เป้าหมายที่กำลังเล็งหรือยิงอยู่ ตาย ล้ม หรือหายไประหว่างทาง
    local cur = Farm.Target
    if cur and not parts(cur) then
        if Farm.Firing and Farm.FireModel == cur then
            setMouse(false)
            finishShot(cur, Farm.LastPos)
        end
        Farm.Target, Farm.LastPos, Farm.AimModel = nil, nil, nil
        Aim.Part = nil
        setMouse(false)
        Farm.Firing = false
    end

    local target = (Farm.Firing and Farm.FireModel) or pickFarmTarget(hrp)
    Farm.Target = target
    if not target then
        Aim.Part = nil
        Farm.LastPos = nil
        Farm.AimModel = nil
        setMouse(false)
        if now - lastTargetT > 0.8 then wantAds(false) end
        return
    end
    lastTargetT = now

    local _, head, troot = parts(target)
    if not head then return end
    Farm.LastPos = troot.Position
    Aim.Part = head

    ensureEquipped()
    local why = fireBlockedReason()
    if why then
        setMouse(false)
        Farm.Firing = false
        wantAds(false)
        if why == "cursor" then
            warnOnce({ th = "ไม่สามารถยิงได้ขณะเคอร์เซอร์ถูกปลดล็อก (เปิดเมนูหรือกดปุ่ม Alt ค้างไว้) กรุณาปิดเมนูแล้วคลิกในเกมอีกครั้ง", en = "Can't shoot while the cursor is unlocked (menu open or Alt held). Close the menu and click in the game again." })
        else
            warnOnce({ th = "ตัวละครอยู่ในเขตปลอดภัย ไม่สามารถยิงได้ กรุณาออกจากเขตปลอดภัยก่อน", en = "Your character is in a safe zone and can't shoot. Leave the safe zone first." })
        end
        return
    end

    local ammo = ammoOf(heldGun())
    if (ammo and ammo <= 0) or (CS and CS.Reloading) then
        setMouse(false)
        Farm.Firing = false
        return
    end

    wantAds(true)

    -- กำลังยิง 1 นัด: เมื่อกระสุนลดลง (หรือครบเวลา) ให้ปล่อยปุ่มแล้วเปลี่ยนเป้าหมาย
    if Farm.Firing then
        local a = ammoOf(heldGun())
        if (a and Farm.AmmoBefore and a < Farm.AmmoBefore) or now - Farm.FireT > 0.25 then
            setMouse(false)
            finishShot(target, troot.Position)
        end
        return
    end

    -- ขั้นเล็ง: ยิงเมื่อกล้องชี้ที่ศีรษะและท่าเล็งพร้อมแล้วเท่านั้น
    if Farm.AimModel ~= target then Farm.AimModel, Farm.AimT = target, now end
    if now - Farm.AimT > 3 then                         -- เล็งนานเกินไปแต่ยังยิงไม่ได้: ข้ามไปเป้าหมายอื่น
        Farm.Skip[target] = now + 5
        Farm.AimModel = nil
        return
    end
    if heldGun() and adsReady() and now - Farm.AimT >= 0.15 and aimedAt(head) then
        Farm.Firing, Farm.FireT, Farm.FireModel = true, now, target
        Farm.AmmoBefore = ammoOf(heldGun())
        setMouse(true)
    end
end

-- ── เส้นกระสุน (ยิงแล้วมีเส้นแดงจากปลายปืนไปจุดที่เล็ง) ────────────────────────
-- ตรวจจากกระสุนในปืน (Attribute Ammo) ที่ลดลง จึงใช้ได้ทั้งตอนยิงเองและตอนออโต้ฟาม ไม่มีปุ่มตั้งค่า (ทำงานตลอด)
-- เส้นแสดงทิศที่เล็ง (กลางจอ) ไปถึงสิ่งแรกที่ชน ไม่ใช่วิถีจริงของกระสุนในเกม (กระสุนอาจกระจายเล็กน้อย)
local Shot = { gui = nil, list = {}, lastAmmo = nil, lastTool = nil }
local SHOT_LIFE = 0.45
local SHOT_COL = Color3.fromRGB(255, 40, 40)

local function shotGui()
    if Shot.gui and Shot.gui.Parent then return Shot.gui end
    local ok, host = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
    if not (ok and host) then host = LP:FindFirstChildOfClass("PlayerGui") end
    if not host then return nil end
    local g = Instance.new("ScreenGui")
    g.Name = "RVX_Shot"
    g.IgnoreGuiInset = true
    g.ResetOnSpawn = false
    g.DisplayOrder = 11
    g.Parent = host
    Shot.gui = g
    return g
end

-- ปลายปืน: Muzzle / FirePoint ถ้ามี ไม่มีใช้ Handle ของปืน ไม่มีอีกใช้ตัวเรา
local function muzzlePos(tool)
    local m = tool and (tool:FindFirstChild("Muzzle", true) or tool:FindFirstChild("FirePoint", true) or tool:FindFirstChild("Handle"))
    if m then
        if m:IsA("Attachment") then return m.WorldPosition end
        if m:IsA("BasePart") then return m.Position end
    end
    local ch = LP.Character
    local r = ch and ch:FindFirstChild("HumanoidRootPart")
    return r and r.Position
end

local function spawnShot(tool)
    local cam = camera()
    local g = shotGui()
    if not (cam and g) then return end
    local a = muzzlePos(tool)
    if not a then return end
    local vp = cam.ViewportSize
    local ray = cam:ViewportPointToRay(vp.X / 2, vp.Y / 2)
    local ign = { cam }
    if LP.Character then ign[2] = LP.Character end
    rayParams.FilterDescendantsInstances = ign
    local res = Workspace:Raycast(ray.Origin, ray.Direction * 600, rayParams)
    local b = res and res.Position or (ray.Origin + ray.Direction * 600)
    local f = Instance.new("Frame")
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.BorderSizePixel = 0
    f.BackgroundColor3 = SHOT_COL
    f.Visible = false
    f.Parent = g
    if #Shot.list >= 12 then
        local old = table.remove(Shot.list, 1)
        pcall(function() old.f:Destroy() end)
    end
    Shot.list[#Shot.list + 1] = { f = f, a = a, b = b, t0 = os.clock() }
end

local function shotClear()
    for _, s in ipairs(Shot.list) do pcall(function() s.f:Destroy() end) end
    table.clear(Shot.list)
    pcall(function() if Shot.gui then Shot.gui:Destroy() end end)
    Shot.gui, Shot.lastTool, Shot.lastAmmo = nil, nil, nil
end

local function shotStep(now)
    local tool = heldGun()
    local ammo = tool and ammoOf(tool) or nil
    if tool and ammo and Shot.lastTool == tool and Shot.lastAmmo and ammo < Shot.lastAmmo then
        spawnShot(tool)
    end
    Shot.lastTool, Shot.lastAmmo = tool, ammo

    local cam = camera()
    for i = #Shot.list, 1, -1 do
        local s = Shot.list[i]
        local age = now - s.t0
        if age >= SHOT_LIFE or not cam then
            pcall(function() s.f:Destroy() end)
            table.remove(Shot.list, i)
        else
            local va = cam:WorldToViewportPoint(s.a)
            local vb = cam:WorldToViewportPoint(s.b)
            if va.Z > 0 and vb.Z > 0 then
                local pa, pb = Vector2.new(va.X, va.Y), Vector2.new(vb.X, vb.Y)
                local d = pb - pa
                local f = s.f
                f.Position = UDim2.fromOffset((pa.X + pb.X) / 2, (pa.Y + pb.Y) / 2)
                f.Size = UDim2.fromOffset(math.max(1, d.Magnitude), 2)
                f.Rotation = math.deg(math.atan2(d.Y, d.X))
                f.BackgroundTransparency = age / SHOT_LIFE
                f.Visible = true
            else
                s.f.Visible = false
            end
        end
    end
end

-- ── การมองทะลุ (ESP) ──────────────────────────────────────────────────────────
-- วาดด้วย ScreenGui + Frame (ไม่ใช้ Drawing จึงรองรับมือถือ) คำนวณตำแหน่งใหม่ทุกเฟรม
--   • กรอบ (เต็ม / มุม) แถบเลือด เส้นนำทาง และ Highlight (ทะลุกำแพง) เลือกเปิดแยกกันได้
--   • ป้ายข้อความ: วัดความกว้างจริง ขยับหลบป้ายที่ทับกัน (หรือซ่อนป้ายของเป้าหมายที่ไกลกว่า) และย่อขนาดตามระยะ
-- หมายเหตุ: Roblox แสดง Highlight พร้อมกันได้ประมาณ 31 รายการ ระบบจึงเปิดให้เฉพาะ 30 ตัวที่ใกล้ที่สุด
local TextService = game:GetService("TextService")

local espObjs = {}            -- Model -> item
local espHolder = nil         -- ScreenGui
local espHLFolder = nil       -- Folder เก็บ Highlight
local espList, espListNext, espVisNext = {}, 0, 0

local ESP_FONT    = Enum.Font.GothamBold
local COL_VISIBLE = Color3.fromRGB(255, 235, 60)    -- สีเมื่อมองเห็นเป้าหมายตรง ๆ (เปิด "เปลี่ยนสีเมื่อไม่มีสิ่งกีดขวาง")
local COL_TEAM    = Color3.fromRGB(80, 255, 120)
local COL_ENEMY   = Color3.fromRGB(255, 70, 70)
local COL_NPC     = Color3.fromRGB(255, 170, 40)
local COL_NEAR    = Color3.fromRGB(255, 60, 60)
local COL_FAR     = Color3.fromRGB(90, 200, 255)
-- สถานะการมองเห็น (0 = หลังกำแพง, 1 = โผล่บางส่วน, 2 = เห็นเต็ม)
local STATE_COL = {
    [0] = Color3.fromRGB(150, 150, 160),
    [1] = Color3.fromRGB(255, 205, 60),
    [2] = Color3.fromRGB(255, 60, 60),
}
local STATE_TXT = { [0] = "หลังกำแพง", [1] = "โผล่บางส่วน", [2] = "เห็นเต็ม" }
local ESP_LOS_DIST   = 600   -- ไกลกว่านี้ไม่ตรวจการมองเห็น (ถือว่าหลังกำแพง)
local ESP_NEAR       = 60    -- ใกล้กว่านี้แสดงป้ายเต็มแม้อยู่หลังกำแพง
local ESP_FULL_DIST  = 500   -- ป้ายเต็มแสดงไม่เกินระยะนี้
local ESP_MAX_FULL   = 8     -- ป้ายเต็มสูงสุด (ชื่อ + ระยะ + สถานะ + เลือด)
local ESP_MAX_COMPACT = 20   -- ป้ายย่อสูงสุด (ระยะอย่างเดียว)
local ESP_FADE_DIST  = 120   -- ไกลกว่านี้และอยู่หลังกำแพง = จางลง

local function espParent()
    if espHolder and espHolder.Parent and espHLFolder and espHLFolder.Parent then return espHolder end
    pcall(function() if espHolder then espHolder:Destroy() end end)
    pcall(function() if espHLFolder then espHLFolder:Destroy() end end)
    espHolder, espHLFolder = nil, nil
    for m in pairs(espObjs) do espObjs[m] = nil end
    local ok, host = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
    if not (ok and host) then host = LP:FindFirstChildOfClass("PlayerGui") end
    if not host then return nil end
    local g = Instance.new("ScreenGui")
    g.Name = "RVX_ESP"
    g.IgnoreGuiInset = true
    g.ResetOnSpawn = false
    g.DisplayOrder = 10
    g.ZIndexBehavior = Enum.ZIndexBehavior.Global
    g.Parent = host
    local f = Instance.new("Folder")
    f.Name = "RVX_ESP_HL"
    f.Parent = host
    espHolder, espHLFolder = g, f
    return g
end

local function espRemove(model)
    local it = espObjs[model]
    if not it then return end
    pcall(function() it.hl:Destroy() end)
    pcall(function() it.root:Destroy() end)
    espObjs[model] = nil
end

local function espClearAll()
    for m in pairs(espObjs) do espRemove(m) end
    pcall(function() if espHolder then espHolder:Destroy() end end)
    pcall(function() if espHLFolder then espHLFolder:Destroy() end end)
    espHolder, espHLFolder = nil, nil
    espList, espListNext = {}, 0
end

local function mkFrame(parent, z)
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    f.BackgroundColor3 = Color3.new(1, 1, 1)
    f.ZIndex = z or 1
    f.Visible = false
    f.Parent = parent
    return f
end

local function espCreate(model, isPlayer)
    local g = espParent()
    if not g then return nil end
    local root = Instance.new("Folder")
    root.Name = "E"
    root.Parent = g
    local it = { model = model, player = isPlayer, root = root, corners = {}, shown = false, rich = "", mKey = nil }

    -- กรอบเต็ม
    local box = Instance.new("Frame")
    box.BackgroundTransparency = 1
    box.BorderSizePixel = 0
    box.ZIndex = 2
    box.Visible = false
    box.Parent = root
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 1.5
    stroke.Parent = box
    it.box, it.stroke = box, stroke

    -- กรอบมุม (8 ชิ้น)
    for i = 1, 8 do it.corners[i] = mkFrame(root, 2) end

    -- แถบเลือด
    it.barBack = mkFrame(root, 2)
    it.barBack.BackgroundColor3 = Color3.new(0, 0, 0)
    it.barBack.BackgroundTransparency = 0.35
    it.barFill = mkFrame(root, 3)

    -- เส้นนำทาง
    it.tracer = mkFrame(root, 1)
    it.tracer.AnchorPoint = Vector2.new(0.5, 0.5)
    it.tracer.BackgroundTransparency = 0.2

    -- ป้ายข้อความ
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.Font = ESP_FONT
    label.RichText = true
    label.TextWrapped = false
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.TextColor3 = Color3.new(1, 1, 1)
    label.ZIndex = 5
    label.Visible = false
    label.Parent = root
    it.label = label

    -- Highlight (ทะลุกำแพง)
    local hl = Instance.new("Highlight")
    hl.Name = "H"
    hl.Adornee = model
    hl.Enabled = false
    hl.Parent = espHLFolder
    it.hl = hl

    espObjs[model] = it
    return it
end

local function espHide(it)
    if not it.shown then return end
    it.shown = false
    it.box.Visible = false
    for _, f in ipairs(it.corners) do f.Visible = false end
    it.barBack.Visible = false
    it.barFill.Visible = false
    it.tracer.Visible = false
    it.label.Visible = false
end

local function espRect(f, x, y, w, h)
    f.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
    f.Size = UDim2.fromOffset(math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5)))
    f.Visible = true
end

local function esc(s)
    return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function hpColor(frac)
    return Color3.fromHSV(math.clamp(frac, 0, 1) * 0.33, 0.85, 1)
end

local function espColor(c)
    local m = State.ESPColorMode
    if m == "Health" then
        return hpColor(c.hum.Health / math.max(c.hum.MaxHealth, 1))
    elseif m == "Distance" then
        return COL_NEAR:Lerp(COL_FAR, math.clamp(c.dist / math.max(State.ESPMaxDist, 1), 0, 1))
    elseif m == "Single" then
        return State.ESPColor
    end
    if c.plr then return c.team and COL_TEAM or COL_ENEMY end
    return COL_NPC
end

-- สร้างข้อความป้าย: คืนค่า (ข้อความ RichText, ข้อความล้วนสำหรับวัดขนาด, จำนวนบรรทัด)
--   ป้ายเต็ม: บรรทัด 1 = ชื่อ + ระยะ (สีตามช่วงระยะ) / บรรทัด 2 = สถานะการมองเห็น + เลือด
--   ป้ายย่อ : ระยะอย่างเดียว
local function buildText(c, col, full)
    local d = math.floor(c.dist)
    local dc = (c.dist <= 40 and "FF7A3C") or (c.dist <= 120 and "FFE66E") or "8CC8FF"   -- ใกล้ / กลาง / ไกล
    if not full then
        local s = d .. " m"
        return '<font color="#' .. dc .. '">' .. s .. "</font>", s, 1
    end
    local nm = c.plr and (c.plr.DisplayName ~= "" and c.plr.DisplayName or c.plr.Name) or c.model.Name
    local len = utf8.len(nm)
    if len and len > 14 then nm = string.sub(nm, 1, utf8.offset(nm, 14) - 1) .. "…" end
    local hp = math.max(0, math.floor(c.hum.Health))
    local hc = hpColor(c.hum.Health / math.max(c.hum.MaxHealth, 1)):ToHex()
    local st = c.team and "ทีมเดียวกัน" or STATE_TXT[c.vis or 0]
    local rich = '<font color="#FFFFFF">' .. esc(nm) .. '</font>  <font color="#' .. dc .. '">' .. d .. " m</font>\n"
        .. '<font color="#' .. col:ToHex() .. '">' .. st .. '</font>  <font color="#' .. hc .. '">♥ ' .. hp .. "</font>"
    local plain = nm .. "  " .. d .. " m\n" .. st .. "  ♥ " .. hp
    return rich, plain, 2
end

local function overlaps(placed, x, y, w, h)
    for _, r in ipairs(placed) do
        if x < r[1] + r[3] and x + w > r[1] and y < r[2] + r[4] and y + h > r[2] then return true end
    end
    return false
end

local function losState(model, head, root)
    local h = visible(model, head)
    local r = visible(model, root)
    if h and r then return 2 end
    if h or r then return 1 end
    return 0
end

local function espStep()
    local now = os.clock()
    local cam = camera()
    if not cam then return end
    if not espParent() then return end
    local camPos = cam.CFrame.Position
    local vp = cam.ViewportSize

    -- รีเฟรชรายชื่อเป้าหมาย 4 ครั้งต่อวินาที
    if now >= espListNext then
        espListNext = now + 0.25
        local list = {}
        local mode = State.ESPTargets
        if mode ~= "NPC" then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP and p.Character then list[#list + 1] = { m = p.Character, p = p } end
            end
        end
        if mode ~= "Player" then
            for _, m in ipairs(npcCache) do
                if m.Parent then list[#list + 1] = { m = m } end
            end
        end
        espList = list
    end

    local cands = {}
    for _, e in ipairs(espList) do
        local model = e.m
        local hum = model.Parent and model:FindFirstChildOfClass("Humanoid")
        local head = model:FindFirstChild("Head")
        local root = model:FindFirstChild("HumanoidRootPart")
        if hum and head and root and hum.Health > 0 then
            local dist = (root.Position - camPos).Magnitude
            local team = e.p ~= nil and sameTeam(e.p)
            if dist <= State.ESPMaxDist and not (State.ESPTeam and team) then
                cands[#cands + 1] = { model = model, plr = e.p, hum = hum, head = head, root = root, dist = dist, team = team }
            end
        end
    end
    table.sort(cands, function(a, b) return a.dist < b.dist end)
    for i = #cands, 61, -1 do cands[i] = nil end          -- จำกัดไม่เกิน 60 เป้าหมาย (ใกล้สุดก่อน)

    local seen = {}
    for _, c in ipairs(cands) do seen[c.model] = true end
    for model in pairs(espObjs) do
        if not seen[model] then espRemove(model) end
    end

    -- [LOS] สถานะการมองเห็น: ตรวจหัวและลำตัวแยกกัน ทุก ~0.25 วินาทีต่อเป้าหมาย (สูงสุด 4 ตัวต่อเฟรม ใกล้สุดก่อน)
    -- เปลี่ยนจาก "หลังกำแพง" เป็นเห็น = กระพริบสั้น ๆ ให้รู้ว่าเพิ่งโผล่
    local budget = 4
    for _, c in ipairs(cands) do
        local it = espObjs[c.model] or espCreate(c.model, c.plr ~= nil)
        c.it = it
        c.vis = 0
        if it then
            if c.dist > ESP_LOS_DIST then
                it.vis, it.visAt = 0, now
            elseif it.vis == nil or (now - (it.visAt or 0) >= 0.25 and budget > 0) then
                if it.vis ~= nil then budget -= 1 end
                local nv = losState(c.model, c.head, c.root)
                if it.vis == 0 and nv > 0 then it.flashUntil = now + 0.7 end
                it.vis, it.visAt = nv, now
            end
            c.vis = it.vis or 0
        end
    end

    -- ลำดับป้ายเต็ม: คนที่เห็นแล้วก่อน แล้วคนที่อยู่ใกล้ (ไม่เกิน ESP_MAX_FULL)
    local order = {}
    for _, c in ipairs(cands) do
        if c.it and c.dist <= ESP_FULL_DIST and (c.vis > 0 or c.dist <= ESP_NEAR) then
            order[#order + 1] = c
        end
    end
    table.sort(order, function(a, b)
        local av, bv = a.vis > 0, b.vis > 0
        if av ~= bv then return av end
        return a.dist < b.dist
    end)
    for i = 1, math.min(#order, ESP_MAX_FULL) do order[i].full = true end

    local placed, compactCount, hlCount = {}, 0, 0

    for _, c in ipairs(cands) do
        local it = c.it
        if it then
            local faded = c.vis == 0 and c.dist > ESP_FADE_DIST and not c.team
            local col = c.team and COL_TEAM or STATE_COL[c.vis]
            local flashing = now < (it.flashUntil or 0)
            local blink = flashing and (math.floor(now * 10) % 2 == 0)
            if blink then col = Color3.new(1, 1, 1) end

            -- Highlight
            if State.ESPHighlight and hlCount < 30 then
                hlCount += 1
                local hl = it.hl
                hl.Enabled = true
                hl.FillColor, hl.OutlineColor = col, col
                hl.FillTransparency = faded and 0.85 or State.ESPFillT
                hl.OutlineTransparency = faded and 0.5 or State.ESPOutlineT
                hl.DepthMode = State.ESPOnTop and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
            else
                it.hl.Enabled = false
            end

            -- ตำแหน่งบนหน้าจอ (จากศีรษะถึงเท้า)
            local tv = cam:WorldToViewportPoint(c.head.Position + Vector3.new(0, 0.9, 0))
            local bv = cam:WorldToViewportPoint(c.root.Position - Vector3.new(0, 3.1, 0))
            local h = math.abs(bv.Y - tv.Y)
            local cx = (tv.X + bv.X) / 2
            local topY = math.min(tv.Y, bv.Y)
            local onScreen = tv.Z > 0 and bv.Z > 0
                and cx > -150 and cx < vp.X + 150 and topY + h > -150 and topY < vp.Y + 150

            if not onScreen then
                espHide(it)
            else
                it.shown = true
                h = math.max(h, 6)
                local w = h * 0.55
                local l, r, b = cx - w / 2, cx + w / 2, topY + h
                local style = State.ESPBox
                local boxT = faded and 0.5 or 0

                -- กรอบ
                it.stroke.Color = col
                it.stroke.Transparency = boxT
                if style == "Box" then
                    espRect(it.box, l, topY, w, h)
                else
                    it.box.Visible = false
                end
                if style == "Corner" then
                    local len = math.max(3, math.min(w, h) * 0.3)
                    local th = 2
                    local cs = it.corners
                    espRect(cs[1], l, topY, len, th)
                    espRect(cs[2], l, topY, th, len)
                    espRect(cs[3], r - len, topY, len, th)
                    espRect(cs[4], r - th, topY, th, len)
                    espRect(cs[5], l, b - th, len, th)
                    espRect(cs[6], l, b - len, th, len)
                    espRect(cs[7], r - len, b - th, len, th)
                    espRect(cs[8], r - th, b - len, th, len)
                    for i = 1, 8 do
                        cs[i].BackgroundColor3 = col
                        cs[i].BackgroundTransparency = boxT
                    end
                else
                    for i = 1, 8 do it.corners[i].Visible = false end
                end

                -- แถบเลือด
                if State.ESPBar then
                    local frac = math.clamp(c.hum.Health / math.max(c.hum.MaxHealth, 1), 0, 1)
                    local fh = math.max(1, h * frac)
                    espRect(it.barBack, l - 6, topY - 1, 4, h + 2)
                    espRect(it.barFill, l - 5, topY + h - fh, 2, fh)
                    it.barFill.BackgroundColor3 = hpColor(frac)
                else
                    it.barBack.Visible = false
                    it.barFill.Visible = false
                end

                -- เส้นนำทาง (ไม่มีปุ่มตั้งค่าแล้ว ปิดอยู่เสมอ ยกเว้นไฟล์ตั้งค่าเดิมเปิดไว้)
                if State.ESPTracer then
                    local from
                    if State.ESPTracerFrom == "Top" then
                        from = Vector2.new(vp.X / 2, 0)
                    elseif State.ESPTracerFrom == "Center" then
                        from = vp / 2
                    else
                        from = Vector2.new(vp.X / 2, vp.Y)
                    end
                    local to = Vector2.new(cx, b)
                    local d = to - from
                    local t = it.tracer
                    t.Size = UDim2.fromOffset(math.max(1, d.Magnitude), 1.5)
                    t.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
                    t.Rotation = math.deg(math.atan2(d.Y, d.X))
                    t.BackgroundColor3 = col
                    t.Visible = true
                else
                    it.tracer.Visible = false
                end

                -- ป้ายข้อความ (ไม่มีกรอบพื้นหลัง ใช้ขอบตัวอักษรบาง ๆ แทน)
                local showLabel = false
                local isFull = c.full == true
                if isFull or compactCount < ESP_MAX_COMPACT then
                    local rich, plain, nLines = buildText(c, col, isFull)
                    local ts = isFull and State.ESPTextSize or 11
                    if isFull then
                        local t = math.clamp(c.dist / ESP_FULL_DIST, 0, 1)
                        ts = ts * (1.1 - 0.3 * t)
                    end
                    ts = math.max(9, math.floor(ts + 0.5))

                    -- วัดขนาดข้อความจริง (เก็บแคชไว้ คำนวณใหม่เมื่อข้อความหรือขนาดเปลี่ยน)
                    local key = plain .. "|" .. ts
                    if it.mKey ~= key then
                        it.mKey = key
                        local okm, sz = pcall(function()
                            return TextService:GetTextSize(plain, ts, ESP_FONT, Vector2.new(1000, 1000))
                        end)
                        it.mSize = okm and sz or Vector2.new(ts * 8, nLines * (ts + 2))
                    end
                    local lw = it.mSize.X + 8
                    local lh = it.mSize.Y + 2
                    local lx = math.clamp(cx - lw / 2, 2, math.max(2, vp.X - lw - 2))
                    local ly = topY - lh - 4
                    if ly < 2 then ly = b + 4 end

                    -- ป้ายทับกัน: ขยับหลบ
                    local ok = true
                    if overlaps(placed, lx, ly, lw, lh) then
                        ok = false
                        local dir = (ly < topY) and -1 or 1
                        for i = 1, 6 do
                            local ny = ly + dir * i * (lh + 2)
                            if ny < 0 or ny + lh > vp.Y then break end
                            if not overlaps(placed, lx, ny, lw, lh) then
                                ly = ny
                                ok = true
                                break
                            end
                        end
                    end

                    if ok then
                        placed[#placed + 1] = { lx, ly, lw, lh }
                        if not isFull then compactCount += 1 end
                        local lb = it.label
                        lb.Position = UDim2.fromOffset(math.floor(lx), math.floor(ly))
                        lb.Size = UDim2.fromOffset(math.ceil(lw), math.ceil(lh))
                        lb.TextSize = ts
                        if it.rich ~= rich then
                            it.rich = rich
                            lb.Text = rich
                        end
                        lb.BackgroundTransparency = 1
                        lb.TextStrokeColor3 = Color3.new(0, 0, 0)
                        lb.TextStrokeTransparency = isFull and 0.3 or 0.45
                        lb.TextTransparency = blink and 0.75 or (faded and 0.45 or 0)
                        lb.Visible = true
                        showLabel = true
                    end
                end
                if not showLabel then it.label.Visible = false end
            end
        end
    end
end

-- ── หมุนตัว (Spin) ───────────────────────────────────────────────────────────
-- หลักการ: ท้ายเฟรม (RenderStepped ลำดับท้ายสุด หลังเกมและกล้องทำงานเสร็จ) หมุนทั้งตัวละครรอบ HumanoidRootPart
--   ฝั่งเราเห็นตัวเองหมุน คนอื่นเห็นหมุน (ตำแหน่งส่งขึ้นเซิร์ฟเวอร์หลังจากนั้น) กล้องไม่หมุนตาม
-- ต้นเฟรมถัดไป (RenderStepped ลำดับแรกสุด) คืนมุมจริงก่อน เกมจึงคำนวณการหันตัว/กล้อง/ยิงจากมุมจริงเสมอ
-- คืนเฉพาะมุม (คงตำแหน่งปัจจุบันไว้) การเดินจึงไม่เพี้ยน / ไม่หมุนขณะนั่งรถหรือตาย
local SPIN_BIND = "RVX_UrbanReload_SpinFix"
local Spin = { saved = nil, hrp = nil, ch = nil, angle = 0, dir = 1, flipT = 0 }

-- ตัวละครเกมนี้ใช้ AnimationConstraint (HumanoidRootPart -> LowerTorso) ไม่ใช่ Motor6D จึงเป็นคนละ assembly:
-- การตั้ง CFrame ให้ HRP ตัวเดียวไม่พาชิ้นส่วนที่มองเห็นไปด้วย คนอื่นจึงไม่เห็นหมุน
-- ต้องหมุน "ทั้งตัว" (PivotTo) โดยให้ HRP ไปอยู่ที่ CFrame ที่ต้องการ แล้วคืนทั้งตัวแบบเดียวกัน
local function setRootCF(ch, hrp, newCF)
    local k = hrp.CFrame:ToObjectSpace(ch:GetPivot())
    ch:PivotTo(newCF * k)
end

local function spinRestore()
    local ch, hrp, rot = Spin.ch, Spin.hrp, Spin.saved
    Spin.saved = nil
    if rot and ch and hrp and hrp.Parent and hrp:IsDescendantOf(ch) then
        setRootCF(ch, hrp, CFrame.new(hrp.Position) * rot)
    end
end

local function spinApply(dt)
    Spin.saved = nil
    if not State.Spin then return end
    local ch = LP.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum) or hum.Health <= 0 or hum.SeatPart or hum.Sit then return end

    local now = os.clock()
    local sign = 1
    if State.SpinDir == "Left" then
        sign = -1
    elseif State.SpinDir == "Random" then
        if now >= Spin.flipT then
            Spin.dir = -Spin.dir
            Spin.flipT = now + 0.15 + math.random() * 0.35
        end
        sign = Spin.dir
    end
    Spin.angle = (Spin.angle + sign * State.SpinSpeed * dt) % 360

    local base = hrp.CFrame.Rotation
    Spin.ch, Spin.hrp, Spin.saved = ch, hrp, base
    setRootCF(ch, hrp, CFrame.new(hrp.Position) * base * CFrame.Angles(0, math.rad(Spin.angle), 0))
end

local AIM_BIND = "RVX_UrbanReload_Aim"

-- ตั้งกล้องไปที่ศีรษะเป้าหมาย: เกมกำหนดกล้องเองทุกเฟรม (CameraType = Scriptable) จึงต้องตั้งซ้ำทุกเฟรม
local function applyFarmCam(cam, step)
    local part = Aim.Part
    if not (part and part.Parent) then
        Cam.Rot, Cam.Final = nil, nil
        return
    end
    local pos = cam.CFrame.Position
    if step then
        local d = part.Position - pos
        if d.Magnitude > 0.5 then
            local flatV = Vector3.new(d.X, 0, d.Z)
            local pitch = math.deg(math.atan2(d.Y, flatV.Magnitude))
            local aimDir = d
            if math.abs(pitch) > 70 then
                local pr = math.rad(70 * (pitch > 0 and 1 or -1))
                local fl = flatV.Magnitude > 0.001 and flatV.Unit or cam.CFrame.LookVector
                aimDir = fl * math.cos(pr) + Vector3.new(0, math.sin(pr), 0)
            end
            local goal = CFrame.lookAt(Vector3.zero, aimDir)
            Cam.Rot, Cam.Final, Cam.T = goal, goal, os.clock()
        end
    end
    if Cam.Final then cam.CFrame = CFrame.new(pos) * Cam.Final end
end

-- ตรวจจับการหมุนกล้องของผู้เล่น: สะสมระยะการเคลื่อนไหว (ลดลงภายใน ~0.1 วินาที) หากเกินค่าที่ตั้งไว้ = กำลังหมุนกล้องออก
local steerAcc, steerT, lastSteer = 0, 0, 0
local function noteSteer(mag)
    if mag < 2 then return end                 -- ขยับเล็กน้อย/มือสั่น ไม่นับเป็นการหมุนกล้อง
    local now = os.clock()
    steerAcc = math.max(0, steerAcc * (1 - math.min(1, (now - steerT) * 6))) + mag
    steerT = now
    if steerAcc >= State.BreakPx then lastSteer = now end
end

local function startLoops(token)
    -- หมุนตัว: ต้นเฟรมคืนมุมจริงก่อน (เกมจะได้คำนวณทิศ/กล้อง/การยิงจากมุมจริง) แล้วท้ายเฟรมหมุนทับ
    pcall(function() RunService:UnbindFromRenderStep(SPIN_BIND) end)
    RunService:BindToRenderStep(SPIN_BIND, Enum.RenderPriority.First.Value, function()
        if runToken ~= token then return end
        pcall(spinRestore)
    end)
    -- หมุนทับท้ายเฟรม (หลังเกม/กล้องคำนวณเสร็จ ก่อนแสดงผล) ฝั่งเราจึงเห็นตัวเองหมุน กล้องไม่ขยับ
    pcall(function() RunService:UnbindFromRenderStep(SPIN_BIND .. "_Apply") end)
    RunService:BindToRenderStep(SPIN_BIND .. "_Apply", Enum.RenderPriority.Last.Value + 10, function(dt)
        if runToken ~= token then return end
        local ok, err = pcall(spinApply, math.min(dt, 0.1))
        if not ok then warn("[RVX] spin: " .. tostring(err)) end
    end)

    -- สแกน NPC ทุก 1 วินาที
    task.spawn(function()
        while runToken == token do
            pcall(scanNPCs)
            task.wait(1)
        end
    end)

    local last = os.clock()
    conns[#conns + 1] = RunService.RenderStepped:Connect(function()
        if runToken ~= token then return end
        local now = os.clock()
        local dt = math.min(now - last, 0.1)
        last = now

        pcall(drawFOV)
        pcall(noteAttacker)
        pcall(shotStep, now)
        if State.ESP then
            pcall(espStep)
        elseif next(espObjs) ~= nil or espHolder then
            espClearAll()
        end

        if State.AutoFarm then
            local ok, err = pcall(farmStep, dt)
            if not ok then warn("[RVX] farmStep: " .. tostring(err)) end
        else
            Farm.Target, Farm.AimModel, Farm.Firing = nil, nil, false
            Cam.Rot, Cam.Final = nil, nil
            if mouseDown then setMouse(false) end
            if adsDown then setAds(false) end
            if not State.CamLock then Aim.Part = nil end
        end
    end)

    -- ตรวจว่าผู้เล่นกำลังหมุนกล้องเอง (เมาส์ / นิ้ว / จอยสติ๊กขวา) เพื่อปล่อยการล็อก
    conns[#conns + 1] = UIS.InputChanged:Connect(function(input, gp)
        if runToken ~= token or not State.CamLock or State.AutoFarm then return end
        local ty = input.UserInputType
        if ty == Enum.UserInputType.MouseMovement then
            noteSteer(input.Delta.Magnitude)
        elseif ty == Enum.UserInputType.Touch then
            if not gp then noteSteer(input.Delta.Magnitude) end
        elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
            if input.Position.Magnitude > 0.25 then lastSteer = os.clock() end
        end
    end)

    -- ล็อกกล้องที่ศีรษะ (ใช้ทั้งออโต้ฟามและโหมดล็อกกล้อง)
    -- ผูกลำดับหลัง GTACamera (Camera) และ Movement (Camera+1) ของเกม จึงใช้ Camera+2 เพื่อไม่ให้ลำดับชนกัน
    -- โหมดล็อกกล้อง: เลือกเป้าหมายในฟังก์ชันนี้ (หลังเกมตั้งกล้องแล้ว) เพื่อให้ได้ทิศทางที่ผู้เล่นหันจริง
    pcall(function() RunService:UnbindFromRenderStep(AIM_BIND .. "_Last") end)
    RunService:BindToRenderStep(AIM_BIND .. "_Last", Enum.RenderPriority.Last.Value, function()
        -- ย้ำมุมกล้องอีกครั้งท้ายเฟรม เพื่อป้องกันสคริปต์กล้องของเกมตั้งทับ
        if runToken ~= token or not State.AutoFarm then return end
        local cam = camera()
        if cam then applyFarmCam(cam, false) end
    end)
    pcall(function() RunService:UnbindFromRenderStep(AIM_BIND) end)
    RunService:BindToRenderStep(AIM_BIND, Enum.RenderPriority.Camera.Value + 2, function()
        if runToken ~= token then return end
        local cam = camera()
        if not cam then return end

        if State.AutoFarm then
            applyFarmCam(cam, true)
            return
        end

        if State.AimLock then
            local lp = aimLockPart()
            if lp then
                Aim.Part = lp
                local goal = CFrame.new(cam.CFrame.Position, lp.Position)
                local a = math.clamp(State.Smooth / 100, 0.05, 1)
                cam.CFrame = cam.CFrame:Lerp(goal, a)
                return
            end
        end

        if not State.CamLock then
            Aim.Part = nil
            return
        end

        -- ผู้เล่นกำลังหมุนกล้องเองหรือเคอร์เซอร์ถูกปลดล็อก (เปิดเมนู): ไม่ปรับกล้อง และเลือกเป้าหมายใหม่ตามทิศทางที่หัน
        local steering = State.BreakAway and (os.clock() - lastSteer) < 0.15
        if steering or (CS and CS.CursorFree) then
            if steering then
                -- จำคนที่เพิ่งปล่อยล็อก: เลือกเป้าใหม่จะข้ามคนนี้ 1 วินาที (ถ้ายังมีคนอื่น)
                if Aim.Part and Aim.Part.Parent then Lock.RelModel = Aim.Part.Parent end
                if Lock.RelModel then Lock.RelT = os.clock() end
            end
            Aim.Part = nil
            return
        end

        local part = pickAimPart()
        Aim.Part = part
        if part then
            local goal = CFrame.new(cam.CFrame.Position, part.Position)
            local a = math.clamp(State.Smooth / 100, 0.05, 1)
            cam.CFrame = cam.CFrame:Lerp(goal, a)
        end
    end)
end

-- ── ออโต้เปิดกล่อง ────────────────────────────────────────────────────────────
-- เกมเรียก ReplicatedStorage.Remotes.OpenCase:InvokeServer("<รหัสกล่อง>") เซิร์ฟเวอร์เป็นคนสุ่มและหักเงินเอง
-- เซิร์ฟเวอร์ตอบ {ok, refund, already, kind, weapon, ...} ถ้าเปิดซ้อนจะตอบ "busy" (ระหว่างกล่องก่อนหน้ายังสุ่มอยู่)
local CASES = {
    { id = "Basic",     cost = 5000,  label = opt("กล่องพื้นฐาน Basic (5,000)",  "Basic Case (5,000)") },
    { id = "Normal",    cost = 15000, label = opt("กล่องปกติ Normal (15,000)",   "Normal Case (15,000)") },
    { id = "Legendary", cost = 30000, label = opt("กล่องตำนาน Legendary (30,000)", "Legendary Case (30,000)") },
    { id = "AttUnder",  cost = 40000, label = opt("กล่องอุปกรณ์เสริม AttUnder (~40,000)", "Attachment case AttUnder (~40,000)") },
}
local CASE_RARE = { DRAGON = true, RPG = true, AWP = true, Eagle = true, RiotShield = true, MK14 = true }

local Case = { on = false, gen = 0, id = "Legendary", custom = "", delay = 3, reserve = 0, max = 0, stopRare = true }
local caseStats
local caseLearned = {}   -- ราคาจริงที่เรียนรู้จากเงินที่ลด (ก่อนหักค่าคืน)
local caseGap = {}       -- วินาทีที่เซิร์ฟเวอร์ใช้ต่อกล่อง (เรียนรู้จากการตอบ busy)
local caseToggle, casePara = nil, nil

local function caseReset()
    caseStats = { opens = 0, spent = 0, refund = 0, items = {}, lastTh = "-", lastEn = "-",
        note = { th = "ยังไม่เริ่ม", en = "Not started" } }
end
caseReset()

local function caseOfLabel(label)
    for _, c in ipairs(CASES) do if c.label.id == label then return c.id end end
    return "Legendary"
end
local function caseCurrentId() return Case.custom ~= "" and Case.custom or Case.id end
local function caseCost(id)
    if caseLearned[id] then return caseLearned[id] end
    for _, c in ipairs(CASES) do if c.id == id then return c.cost end end
    return nil
end
local function caseMoney() return tonumber(LP:GetAttribute("Money")) or 0 end
local function caseRemote()
    local rem = ReplicatedStorage:FindFirstChild("Remotes")
    return (rem and rem:FindFirstChild("OpenCase")) or ReplicatedStorage:FindFirstChild("OpenCase", true)
end

local function caseNotify(th, en)
    if UILib and UILib.Notify then
        pcall(function() UILib:Notify({ Title = { th = "เปิดกล่อง", en = "Auto Case" }, Content = { th = th, en = en }, Duration = 5 }) end)
    end
end

local function caseStatus()
    local tally = {}
    for k, v in pairs(caseStats.items) do tally[#tally + 1] = k .. "×" .. v end
    table.sort(tally)
    local got = #tally > 0 and table.concat(tally, "  ") or "-"
    local n = caseStats
    local th = ("%s\nเปิดแล้ว %d | จ่ายสุทธิ %d | คืนเงิน %d\nล่าสุด: %s\nได้: %s\nเงินตอนนี้: %d")
        :format(n.note.th, n.opens, n.spent, n.refund, n.lastTh, got, caseMoney())
    local en = ("%s\nOpened %d | Net spent %d | Refunded %d\nLast: %s\nGot: %s\nMoney now: %d")
        :format(n.note.en, n.opens, n.spent, n.refund, n.lastEn, got, caseMoney())
    local gap = caseGap[caseCurrentId()]
    if gap then
        th = th .. ("\nเซิร์ฟเวอร์ให้เปิดได้ทุก ~%d วิ (เรียนรู้เอง)"):format(math.floor(gap + 0.5))
        en = en .. ("\nServer allows one open every ~%d s (learned)"):format(math.floor(gap + 0.5))
    end
    return { th = th, en = en }
end
local function caseRefresh()
    if casePara then pcall(function() casePara:SetDesc(caseStatus()) end) end
end
local function caseNote(th, en)
    caseStats.note = { th = th, en = en }
    caseRefresh()
end
local function caseStop(th, en, toast)
    Case.on = false
    caseNote(th, en)
    if toast then caseNotify(th, en) end
    if caseToggle then pcall(function() caseToggle:Set(false) end) end
end

local function caseIsSoft(why)
    local w = tostring(why):lower()
    return w:find("busy", 1, true) or w:find("cooldown", 1, true) or w:find("rolling", 1, true) or w:find("wait", 1, true)
end

local function caseLoop(gen, token)
    local function live() return Case.on and Case.gen == gen and runToken == token end
    local function sleep(sec, th, en)
        local t0 = os.clock()
        while live() and os.clock() - t0 < sec do
            local left = math.max(0, sec - (os.clock() - t0))
            caseNote(("%s (%d วิ)"):format(th, math.ceil(left)), ("%s (%d s)"):format(en, math.ceil(left)))
            task.wait(0.5)
        end
    end

    local remote = caseRemote()
    if not remote then
        caseStop("ไม่พบ remote OpenCase ในเกมนี้", "OpenCase remote not found in this game", true)
        return
    end

    local POLL, BUSY_LIMIT = 2, 90
    local fails, lastOk, sawBusy, fakeRef = 0, nil, false, false

    while live() do
        local id = caseCurrentId()
        local before = caseMoney()
        local cost = caseCost(id)

        if cost and before < cost + Case.reserve then
            caseStop(("หยุด: เงินไม่พอ (ต้องการ %d + เก็บไว้ %d)"):format(cost, Case.reserve),
                ("Stopped: not enough money (need %d + reserve %d)"):format(cost, Case.reserve), true)
            break
        end
        if Case.max > 0 and caseStats.opens >= Case.max then
            caseStop(("หยุด: เปิดครบ %d กล่อง"):format(Case.max), ("Stopped: opened %d cases"):format(Case.max), true)
            break
        end

        local g = caseGap[id]
        if g and lastOk then
            local w = lastOk + g - os.clock()
            if w > 0 then sleep(w, "รอเซิร์ฟเวอร์ว่าง", "Waiting for the server") end
            if not live() then break end
        end

        caseNote("กำลังเปิด " .. id, "Opening " .. id)
        local ok, res = pcall(function() return remote:InvokeServer(id) end)
        local skipDelay = false

        if ok and type(res) == "table" and res.ok == true then
            fails = 0
            local now = os.clock()
            if sawBusy and lastOk and not fakeRef then
                caseGap[id] = math.max(1, now - lastOk - POLL * 0.5)
            end
            sawBusy, fakeRef, lastOk = false, false, now

            caseStats.opens = caseStats.opens + 1
            local refund = tonumber(res.refund) or 0
            local item = tostring(res.weapon or res.item or "?")
            caseStats.refund = caseStats.refund + refund
            caseStats.items[item] = (caseStats.items[item] or 0) + 1
            if res.already then
                caseStats.lastTh = ("%s (ซ้ำ คืน %d)"):format(item, refund)
                caseStats.lastEn = ("%s (duplicate, refund %d)"):format(item, refund)
            else
                caseStats.lastTh, caseStats.lastEn = item .. " (ใหม่!)", item .. " (new!)"
            end

            task.wait(0.25)  -- รอ attribute Money อัปเดต
            local delta = before - caseMoney()
            if delta > 0 then
                caseStats.spent = caseStats.spent + delta
                caseLearned[id] = delta + refund
            end
            if Case.stopRare and CASE_RARE[item] then
                caseStop("หยุด: ได้ของหายาก " .. item, "Stopped: got a rare item " .. item, true)
                break
            end
            caseNote("เปิดสำเร็จ รอรอบถัดไป", "Opened, waiting for the next one")
        else
            local why
            if not ok then why = tostring(res)
            elseif type(res) == "table" then why = tostring(res.err or res.error or res.msg or res.reason or "ok=false")
            else why = "reply: " .. tostring(res) end

            if caseIsSoft(why) and (not lastOk or os.clock() - lastOk < BUSY_LIMIT) then
                -- เซิร์ฟเวอร์ยังไม่ว่าง: ไม่นับเป็นความล้มเหลว รอแล้วลองใหม่
                if not lastOk then lastOk, fakeRef = os.clock() - POLL, true end
                sawBusy, skipDelay = true, true
                caseNote(("เซิร์ฟเวอร์ตอบ \"%s\" รอแล้วลองใหม่"):format(why), ("Server replied \"%s\", retrying"):format(why))
                task.wait(POLL)
            else
                fails = fails + 1
                caseNote(("ล้มเหลว %d/5: %s"):format(fails, why), ("Failed %d/5: %s"):format(fails, why))
                if fails >= 5 then
                    caseStop("หยุด: ล้มเหลวติดกัน 5 ครั้ง (" .. why .. ")", "Stopped: failed 5 times in a row (" .. why .. ")", true)
                    break
                end
                task.wait(4)
            end
        end
        caseRefresh()
        if not skipDelay and live() then
            task.wait(math.max(1, Case.delay) + math.random() * 0.4)
        end
    end
end

-- ── UI ─────────────────────────────────────────────────────────────────────────
local gunDropdown = nil

local function buildUI(Window)
    local parent = Window.RVXGameSection or Window
    local token = runToken

    -- ── แท็บ: ออโต้ฟาม ──────────────────────────────────────────────────────────
    local FarmTab = parent:Tab({ Title = { th = "ออโต้ฟาม", en = "Auto Farm" }, Icon = "bolt" })

    FarmTab:Section({ Title = { th = "หลัก", en = "Main" }, TextSize = 18 })
    FarmTab:Toggle({
        Title = { th = "ออโต้ฟาม", en = "Auto Farm" },
        Desc = { th = "ยืนอยู่กับที่ ล็อกหัว ยิงทีละตัว เก็บของจากศพเอง", en = "Stands still, locks the head, shoots one target at a time and loots corpses automatically" },
        Value = false,
        Flag = "SC_AUTOFARM",
        Callback = function(v)
            State.AutoFarm = v
            if v then wakeMouse() else setMouse(false) setAds(false) end
        end,
    })

    FarmTab:Section({ Title = { th = "เป้าหมายและอาวุธ", en = "Targets & weapon" }, TextSize = 18 })
    FarmTab:Dropdown({
        Title = { th = "เป้าหมาย", en = "Target" },
        Values = MODE_LABEL,
        Value = MODE_LABEL[1].id,
        Flag = "SC_FARMMODE",
        Callback = function(v) if type(v) == "string" then State.FarmMode = modeOf(v) end end,
    })

    FarmTab:Slider({
        Title = { th = "ระยะยิง (studs)", en = "Shoot range (studs)" },
        Desc = { th = "ไกลกว่านี้ไม่ยิง", en = "Won't shoot beyond this distance" },
        Step = 10,
        Value = { Min = 30, Max = 300, Default = 150 },
        Flag = "SC_FARMRANGE",
        Callback = function(v) State.FarmRange = tonumber(v) or 150 end,
    })

    local initialGuns = toolNames()
    gunDropdown = FarmTab:Dropdown({
        Title = { th = "อาวุธ", en = "Weapon" },
        Desc = { th = "ไม่เลือก = ใช้ปืนแรกที่เจอ", en = "None selected = use the first gun found" },
        Values = initialGuns,
        Flag = "SC_GUN",
        Callback = function(v) if type(v) == "string" then State.GunName = v end end,
    })

    -- อัปเดตรายชื่ออาวุธเมื่อมีการเปลี่ยนแปลง
    task.spawn(function()
        local last = table.concat(initialGuns, "|")
        while runToken == token do
            task.wait(5)
            local names = toolNames()
            local key = table.concat(names, "|")
            if key ~= last and gunDropdown then
                last = key
                pcall(function() gunDropdown:Refresh(names) end)
            end
        end
    end)

    -- ── แท็บ: ล็อกศีรษะ ─────────────────────────────────────────────────────────
    local AimTab = parent:Tab({ Title = { th = "ล็อกศีรษะ", en = "Head Lock" }, Icon = "crosshair" })

    AimTab:Section({ Title = { th = "โหมดล็อก", en = "Lock modes" }, TextSize = 18 })
    AimTab:Toggle({
        Title = { th = "ล็อกกล้องที่ศีรษะ", en = "Camera head lock" },
        Desc = { th = "ล็อกหัวคนที่ใกล้ที่สุดในวง FOV ล็อกต่อเนื่อง ไม่หลุดเมื่อขยับเล็กน้อย หมุนกล้องไปหาอีกฝั่งแล้วจะล็อกคนใหม่ทันที", en = "Locks onto the nearest head inside the FOV circle. Stays locked through small movements; turn the camera toward someone else to lock them instantly" },
        Value = false,
        Flag = "SC_CAMLOCK",
        Callback = function(v) State.CamLock = v end,
    })

    AimTab:Toggle({
        Title = { th = "ล็อกเมื่อเล็ง (ADS)", en = "Lock when aiming (ADS)" },
        Desc = { th = "กดเล็งแล้วล็อกหัวคนที่เล็งอยู่ทันที ไม่หลุดแม้หมุนกล้อง จนกว่าเป้าหมายจะตายหรือเลิกเล็ง / ใช้ได้ทั้งคอม (เมาส์ขวา) และมือถือ (ปุ่มเล็ง) / ปิดสวิตช์นี้ = ไม่มีผล", en = "Aim down sights to lock the head you're aiming at. Stays locked even if you turn the camera, until the target dies or you stop aiming. Works on PC (right mouse) and mobile (aim button). Off = no effect" },
        Value = false,
        Flag = "SC_AIMLOCK",
        Callback = function(v) State.AimLock = v if not v then AL.Model, AL.Dead = nil, false end end,
    })

    AimTab:Section({ Title = { th = "การเลือกเป้าหมาย", en = "Target selection" }, TextSize = 18 })
    AimTab:Dropdown({
        Title = { th = "เป้าหมาย", en = "Target" },
        Values = MODE_LABEL,
        Value = MODE_LABEL[3].id,
        Flag = "SC_AIMMODE",
        Callback = function(v) if type(v) == "string" then State.AimMode = modeOf(v) end end,
    })

    AimTab:Toggle({
        Title = { th = "ล็อกคนอันตรายที่สุดก่อน", en = "Lock the most dangerous first" },
        Desc = { th = "เปิด = เลือกคนในวง FOV ที่คะแนนอันตรายสูงสุด (ระยะ หันหน้าหาเรา ถือปืน เพิ่งยิงโดนเรา KillStreak K/D สถานะต่อสู้) ทับตัวเลือกใกล้/ไกลด้านล่าง / ปิด = ใช้ตัวเลือกด้านล่างตามปกติ / มีผลตอนเลือกเป้าใหม่ ล็อกที่ล็อกอยู่แล้วไม่เปลี่ยน", en = "On = picks the highest-threat person in the FOV circle (distance, facing you, holding a gun, just shot you, killstreak, K/D, combat state), overriding the nearest/farthest option below. Off = use the option below. Applies when choosing a new target; an existing lock won't change" },
        Value = false,
        Flag = "SC_DANGER",
        Callback = function(v) State.DangerFirst = v end,
    })

    AimTab:Dropdown({
        Title = { th = "เลือกเป้าหมายก่อน (เมื่อปิดโหมดอันตราย)", en = "Pick target first (when danger mode is off)" },
        Desc = { th = "ใกล้ที่สุด = คนที่อยู่ใกล้ตัวเราสุดในวง / ไกลที่สุด = คนที่อยู่ไกลสุดในวง", en = "Nearest = the closest person in the circle / Farthest = the furthest person in the circle" },
        Values = PRIO_LABEL,
        Value = PRIO_LABEL[1].id,
        Flag = "SC_PRIO",
        Callback = function(v) if type(v) == "string" then State.Priority = prioOf(v) end end,
    })

    AimTab:Section({ Title = { th = "วง FOV", en = "FOV circle" }, TextSize = 18 })
    AimTab:Slider({
        Title = { th = "ขนาดวง FOV", en = "FOV circle size" },
        Step = 5,
        Value = { Min = 50, Max = 600, Default = 220 },
        Flag = "SC_FOV",
        Callback = function(v) State.FOV = tonumber(v) or 220 end,
    })

    AimTab:Toggle({
        Title = { th = "ไม่เล็งทะลุสิ่งกีดขวาง", en = "Don't aim through walls" },
        Value = false,
        Flag = "SC_WALL",
        Callback = function(v) State.WallCheck = v end,
    })

    -- ── แท็บ: มองทะลุ ───────────────────────────────────────────────────────────
    local EspTab = parent:Tab({ Title = { th = "มองทะลุ (ESP)", en = "See-through (ESP)" }, Icon = "eye" })

    local function pick(labels, values, label, default)
        for i, l in ipairs(labels) do
            if (type(l) == "table" and l.id or l) == label then return values[i] end
        end
        return default
    end
    local function espToggle(title, desc, flag, key, default)
        EspTab:Toggle({
            Title = title, Desc = desc, Value = default, Flag = flag,
            Callback = function(v) State[key] = v end,
        })
    end
    local function espSlider(title, desc, flag, key, min, max, default, step, scale)
        EspTab:Slider({
            Title = title, Desc = desc, Step = step,
            Value = { Min = min, Max = max, Default = default },
            Flag = flag,
            Callback = function(v) State[key] = (tonumber(v) or default) * (scale or 1) end,
        })
    end
    local function espDropdown(title, desc, flag, key, labels, values, defaultIdx)
        EspTab:Dropdown({
            Title = title, Desc = desc, Values = labels, Value = type(labels[defaultIdx]) == "table" and labels[defaultIdx].id or labels[defaultIdx], Flag = flag,
            Callback = function(v)
                if type(v) == "string" then State[key] = pick(labels, values, v, values[defaultIdx]) end
            end,
        })
    end

    local T_LABELS = { opt("ผู้เล่น", "Players"), opt("NPC (ซอมบี้/บอส)", "NPC (zombies/boss)"), opt("ทั้งหมด", "All") }
    local BOX_LABELS = { opt("มุมกล่อง (Corner)", "Corner box"), opt("กล่องเต็ม (Box)", "Full box"), opt("ปิด", "Off") }

    EspTab:Section({ Title = { th = "หลัก", en = "Main" }, TextSize = 18 })
    espToggle({ th = "เปิดมองทะลุ (ESP)", en = "Enable ESP" }, { th = "บอกสถานะ หลังกำแพง / โผล่บางส่วน / เห็นเต็ม พร้อมระยะ", en = "Shows status: behind wall / partly visible / fully visible, with distance" }, "SC_ESP", "ESP", false)
    espDropdown({ th = "แสดงเป้าหมาย", en = "Show targets" }, nil, "SC_ESPTARGET", "ESPTargets", T_LABELS, { "Player", "NPC", "Both" }, 1)
    espToggle({ th = "ไม่แสดงเพื่อนร่วมทีม", en = "Hide teammates" }, nil, "SC_ESPTEAM", "ESPTeam", false)
    espSlider({ th = "ระยะแสดงผลสูงสุด (studs)", en = "Max display range (studs)" }, { th = "ไกลกว่านี้ไม่แสดง", en = "Hidden beyond this distance" }, "SC_ESPDIST_MAX", "ESPMaxDist", 100, 3000, 1500, 50)

    EspTab:Section({ Title = { th = "รูปแบบ", en = "Style" }, TextSize = 18 })
    espDropdown({ th = "กรอบตัวละคร", en = "Character box" }, nil, "SC_ESPBOX", "ESPBox", BOX_LABELS, { "Corner", "Box", "Off" }, 1)
    espToggle({ th = "แถบเลือดข้างกรอบ", en = "Health bar beside box" }, nil, "SC_ESPBAR", "ESPBar", true)
    espToggle({ th = "ไฮไลต์ตัวละคร", en = "Highlight characters" }, { th = "สูงสุด 30 ตัวที่ใกล้ที่สุด", en = "Up to the 30 nearest" }, "SC_ESPHL", "ESPHighlight", true)
    -- ── แท็บ: ตัวละคร (หมุนตัว) ─────────────────────────────────────────────────
    local CharTab = parent:Tab({ Title = { th = "ตัวละคร", en = "Character" }, Icon = "user" })

    CharTab:Section({ Title = { th = "หมุนตัว", en = "Spin" }, TextSize = 18 })
    CharTab:Toggle({
        Title = { th = "หมุนตัวละครเร็ว ๆ", en = "Fast spin" },
        Desc = { th = "คนอื่นเห็นตัวละครเราหมุนเร็ว แต่ฝั่งเรากล้องและการเดินเป็นปกติ", en = "Others see your character spinning fast, while your own camera and movement stay normal" },
        Value = false,
        Flag = "SC_SPIN",
        Callback = function(v)
            State.Spin = v
            if not v then spinRestore() end
        end,
    })

    local SPIN_LABELS = { opt("หมุนขวา", "Spin right"), opt("หมุนซ้าย", "Spin left"), opt("สลับทิศสุ่ม", "Random direction") }
    CharTab:Dropdown({
        Title = { th = "ทิศทางการหมุน", en = "Spin direction" },
        Values = SPIN_LABELS,
        Value = SPIN_LABELS[1].id,
        Flag = "SC_SPINDIR",
        Callback = function(v)
            if v == SPIN_LABELS[2].id then State.SpinDir = "Left"
            elseif v == SPIN_LABELS[3].id then State.SpinDir = "Random"
            elseif type(v) == "string" then State.SpinDir = "Right" end
        end,
    })

    CharTab:Slider({
        Title = { th = "ความเร็วหมุน (องศา/วินาที)", en = "Spin speed (deg/s)" },
        Desc = { th = "ค่ามาก = หมุนเร็วในสายตาคนอื่น", en = "Higher = faster spin as seen by others" },
        Step = 50,
        Value = { Min = 200, Max = 3000, Default = 1200 },
        Flag = "SC_SPINSPEED",
        Callback = function(v) State.SpinSpeed = tonumber(v) or 1200 end,
    })

    -- ── แท็บ: เปิดกล่อง ─────────────────────────────────────────────────────────
    local CaseTab = parent:Tab({ Title = { th = "เปิดกล่อง", en = "Auto Case" }, Icon = "box" })

    CaseTab:Section({ Title = { th = "หลัก", en = "Main" }, TextSize = 18 })
    caseToggle = CaseTab:Toggle({
        Title = { th = "ออโต้เปิดกล่อง", en = "Auto open cases" },
        Desc = { th = "เปิดกล่องที่เลือกซ้ำให้เอง ไม่มีแอนิเมชันสุ่มบนหน้าจอ (เซิร์ฟเวอร์สุ่มและหักเงินตามปกติ) ดูของที่ได้ในช่องสถานะด้านล่าง", en = "Opens the selected case over and over. No roll animation on screen (the server still rolls and charges as usual). See what you got in the status box below" },
        Value = false,
        Flag = "SC_CASE",
        Callback = function(v)
            if v then
                if Case.on then return end
                Case.gen = Case.gen + 1
                Case.on = true
                caseReset()
                task.spawn(caseLoop, Case.gen, runToken)
            else
                if Case.on then
                    Case.on = false
                    caseNote("หยุดโดยผู้ใช้", "Stopped by user")
                end
            end
        end,
    })

    local caseLabels = {}
    for i, c in ipairs(CASES) do caseLabels[i] = c.label end
    CaseTab:Dropdown({
        Title = { th = "กล่อง", en = "Case" },
        Desc = { th = "ราคา AttUnder เป็นค่าประมาณจากล็อก สคริปต์จะเรียนรู้ราคาจริงเองหลังเปิด", en = "AttUnder's price is an estimate from logs; the script learns the real price after opening" },
        Values = caseLabels,
        Value = CASES[3].label.id,
        Flag = "SC_CASEID",
        Callback = function(v) if type(v) == "string" then Case.id = caseOfLabel(v) end end,
    })

    pcall(function()
        CaseTab:Input({
            Title = { th = "รหัสกล่องเอง (ไม่บังคับ)", en = "Custom case ID (optional)" },
            Desc = { th = "ถ้ารู้รหัสกล่องอื่นจากล็อก พิมพ์ที่นี่ ว่าง = ใช้กล่องที่เลือกด้านบน", en = "If you know another case ID from logs, type it here. Empty = use the case selected above" },
            Value = "",
            Placeholder = "Legendary",
            Flag = "SC_CASECUSTOM",
            Callback = function(t) Case.custom = (tostring(t or ""):gsub("%s", "")) end,
        })
    end)

    CaseTab:Section({ Title = { th = "ตั้งค่า", en = "Settings" }, TextSize = 18 })
    CaseTab:Slider({
        Title = { th = "หน่วงระหว่างกล่อง (วินาที)", en = "Delay between cases (seconds)" },
        Desc = { th = "ถ้าเซิร์ฟเวอร์ตอบยังไม่ว่าง สคริปต์รอเองและจำช่วงที่ต้องรอ / ตั้งนานขึ้นเพื่อให้ใกล้เคียงคนเล่นจริง (แอนิเมชันในเกม ~17-19 วินาที)", en = "If the server says it's busy the script waits and remembers the interval. Raise it to look closer to a real player (the in-game animation is ~17-19 s)" },
        Step = 1,
        Value = { Min = 1, Max = 30, Default = 3 },
        Flag = "SC_CASEDELAY",
        Callback = function(v) Case.delay = tonumber(v) or 3 end,
    })

    CaseTab:Slider({
        Title = { th = "เก็บเงินไว้ไม่ต่ำกว่า", en = "Keep at least this much money" },
        Desc = { th = "หยุดเมื่อเงินเหลือน้อยกว่า ราคากล่อง + ค่านี้", en = "Stops when money would drop below case price + this value" },
        Step = 5000,
        Value = { Min = 0, Max = 500000, Default = 0 },
        Flag = "SC_CASERESERVE",
        Callback = function(v) Case.reserve = math.max(0, math.floor(tonumber(v) or 0)) end,
    })

    CaseTab:Slider({
        Title = { th = "เปิดไม่เกิน (กล่อง)", en = "Open at most (cases)" },
        Desc = { th = "0 = ไม่จำกัด", en = "0 = unlimited" },
        Step = 1,
        Value = { Min = 0, Max = 200, Default = 0 },
        Flag = "SC_CASEMAX",
        Callback = function(v) Case.max = math.max(0, math.floor(tonumber(v) or 0)) end,
    })

    CaseTab:Toggle({
        Title = { th = "หยุดเมื่อได้ของหายาก", en = "Stop on a rare item" },
        Desc = { th = "DRAGON, RPG, AWP, Eagle, RiotShield, MK14", en = "DRAGON, RPG, AWP, Eagle, RiotShield, MK14" },
        Value = true,
        Flag = "SC_CASERARE",
        Callback = function(v) Case.stopRare = v end,
    })

    CaseTab:Section({ Title = { th = "สถานะ", en = "Status" }, TextSize = 18 })
    pcall(function()
        casePara = CaseTab:Paragraph({
            Title = { th = "สถานะ", en = "Status" },
            Desc = { th = "ยังไม่เริ่ม", en = "Not started" },
        })
    end)
    task.spawn(function()
        while runToken == token do
            caseRefresh()
            task.wait(1)
        end
    end)

end

-- ── PUBLIC API ─────────────────────────────────────────────────────────────────
function M.Init(Window, UI)
    M.Unload()
    UILib = UI
    alive = true
    runToken = HttpService:GenerateGUID(false)
    buildUI(Window)
    startLoops(runToken)
end

function M.Unload()
    runToken = nil
    alive = false
    pcall(function() RunService:UnbindFromRenderStep(AIM_BIND) end)
    pcall(function() RunService:UnbindFromRenderStep(AIM_BIND .. "_Last") end)
    pcall(function() RunService:UnbindFromRenderStep(SPIN_BIND) end)
    pcall(function() RunService:UnbindFromRenderStep(SPIN_BIND .. "_Apply") end)
    State.Spin = false
    pcall(spinRestore)
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(conns)
    setMouse(false)
    setAds(false)
    Aim.Part, Farm.Target = nil, nil
    State.AutoFarm, State.CamLock, State.ESP = false, false, false
    Case.on = false
    Case.gen = Case.gen + 1
    casePara, caseToggle = nil, nil
    pcall(espClearAll)
    pcall(shotClear)
    pcall(function() if Fov.gui then Fov.gui:Destroy() end end)
    Fov.gui, Fov.frame, Fov.stroke = nil, nil, nil
    if fovCircle then
        pcall(function() fovCircle:Remove() end)
        fovCircle = nil
    end
end

return M
end)()
return RVXPort.run(__RVX_MODULE, "Urban Reload")
