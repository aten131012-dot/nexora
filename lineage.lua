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
    RVX Hub | Lineage I (สายอาชีวะ)
    Module pattern: return table with Init(Window, WindUI)

    โมดูลนี้ใช้ UI หลักของฮับ (ไม่ใช่ UI แยก) เขียนด้วยคำสั่งแบบ WindUI
    ใช้ได้ทั้ง UI เดิม (core.lua) และ RVX UI v5 (core_rvx.lua ตัวแปลงจะแปลงคำสั่งให้เอง)
    เลือก UI ที่ uiconfig.lua ไม่ต้องแก้ไฟล์นี้
    เพิ่มแท็บ "ออโต้ฟาร์ม", "ล่ามอน", "ESP / มองทะลุ" และ "วิ่ง / เดินทะลุ" ในหมวดแมพ (Window.RVXGameSection)
    ไฟล์นี้ไม่อยู่ใน STANDALONE_MODULES ของ main.lua แล้ว
    เพิ่มใน maps.lua:  [PLACE_ID] = "games/lineage.lua", -- Lineage I
--]]

local Module = {}

-- [PATCH-MIXUE] เพิ่มออโต้งานร้าน Mixue (CreateMixueEngine / BuildMixueSection) ในแท็บ ออโต้ฟาร์ม ต่อจากงานกวาดขยะ

-- [PATCH-2026-10-28b] เพิ่มออโต้งานกวาดขยะ (CreateCleanEngine / BuildCleanSection) + แก้มินิเกมวงแหวนมือถือ + เช็ดกระจกครบทุกจุด
-- [PATCH-2026-10-28] แก้ไขรอบนี้:
--   1) มือถือกดเพี้ยน: RVXM.offY บวกแถบบนเสมอบนมือถือ (เดิมคืน 0 กับ ScreenGui แบบ IgnoreGuiInset ทำให้แตะลอยเหนือปุ่ม)
--      + RVXM.tapPoint แตะกลาง "ส่วนที่เห็นจริง" ของปุ่ม (ไม่แตะส่วนที่ถูกกรอบเลื่อนบัง) + RVXM.click แตะด้วยนิ้วจำลองบนมือถือ
--   2) งานขายยา: เลือกชนิดถุงที่จะซื้อได้ (ถุงใหญ่/กลาง/เล็ก) แยกจากการเลือกยา
--   3) งานก่อสร้าง: ทำไม่ได้/มินิเกมพลาด = ข้ามจุดนั้นไปจุดถัดไปทันที (ไม่ค้างรอ 90 วิ) + กัน error ทำให้ออโต้ดับ
--   4) งานขายยา: ตัดจุดทางเลี้ยวที่ไม่จำเป็น (smoothWaypoints) เดินตรงลื่นขึ้น

-- ============================================================
-- [MOBILE-FIX] ตัวช่วยมือถือ: ตรวจอุปกรณ์ + หาค่าชดเชย GuiInset ตามจริงของ ScreenGui นั้น ๆ + ขอบจอตามขนาดจริง
-- ============================================================
local RVXM = {}
do
    local UIS0 = game:GetService("UserInputService")
    local GS0 = game:GetService("GuiService")
    -- มือถือ/อีมูเลเตอร์: มีทัช และไม่ได้มีทั้งคีย์บอร์ด+เมาส์ครบ (กัน BlueStacks/LDPlayer ที่รายงานว่ามีคีย์บอร์ด)
    RVXM.IS_MOBILE = UIS0.TouchEnabled and not (UIS0.KeyboardEnabled and UIS0.MouseEnabled)
    -- ค่า Y ที่ต้องบวกให้พิกัด UI (AbsolutePosition) เป็นพิกัดจอสำหรับ VirtualInputManager
    -- ScreenGui ที่ IgnoreGuiInset=true = 0 / ไม่งั้น = ความสูงแถบบน (บนมือถือ/เครื่อง PC ต่างกัน จึงอ่านสดทุกครั้ง)
    -- [TAP-FIX] AbsolutePosition วัดจากใต้แถบบนเสมอ แม้ ScreenGui จะเป็น IgnoreGuiInset (ดั้ม SaleUI วางที่ y=-58)
    -- พิกัดจอจริงของ VirtualInputManager = AbsolutePosition + ความสูงแถบบน -> มือถือบวกเสมอ
    -- (ตั้ง RVXM.AlwaysInsetOnMobile = false ถ้าเครื่องไหนแตะเลื่อนลงไปแทน จะกลับไปใช้ค่าเดิม)
    RVXM.AlwaysInsetOnMobile = true
    function RVXM.offY(gui)
        local ok, i = pcall(function() return GS0:GetGuiInset() end)
        local inset = (ok and i) and i.Y or 0
        if RVXM.IS_MOBILE and RVXM.AlwaysInsetOnMobile then return inset end
        local sg = gui
        while sg and not sg:IsA("ScreenGui") do sg = sg.Parent end
        if sg and sg.IgnoreGuiInset then return 0 end
        return inset
    end
    function RVXM.viewport()
        local cam = workspace.CurrentCamera
        return cam and cam.ViewportSize or Vector2.new(1920, 1080)
    end
    function RVXM.hasTouchVIM(vim)
        if not vim then return false end
        local ok, f = pcall(function() return vim.SendTouchEvent end)
        return ok and f ~= nil
    end

    -- [TAP-FIX] จุดแตะ = กึ่งกลางของ "ส่วนที่มองเห็นจริง" ของ GUI (ตัดส่วนที่ถูก ScrollingFrame/ClipsDescendants บังออก)
    -- คืน x, y เป็นพิกัดจอ (รวมแถบบนแล้ว) / คืน nil ถ้าปุ่มซ่อนอยู่หรือถูกบังจนหมด (ผู้เรียกควรใช้ firesignal แทน ไม่แตะมั่ว)
    function RVXM.tapPoint(obj)
        if not (obj and obj.Parent) then return nil end
        if obj:IsA("GuiObject") and obj.Visible == false then return nil end
        local pos, size = obj.AbsolutePosition, obj.AbsoluteSize
        local l, t, r, b = pos.X, pos.Y, pos.X + size.X, pos.Y + size.Y
        local p = obj.Parent
        while p and not p:IsA("LayerCollector") do
            if p:IsA("GuiObject") then
                if p.Visible == false then return nil end
                if p.ClipsDescendants or p:IsA("ScrollingFrame") then
                    local pp, ps = p.AbsolutePosition, p.AbsoluteSize
                    l, t = math.max(l, pp.X), math.max(t, pp.Y)
                    r, b = math.min(r, pp.X + ps.X), math.min(b, pp.Y + ps.Y)
                end
            end
            p = p.Parent
        end
        if r - l < 2 or b - t < 2 then return nil end
        local vp = RVXM.viewport()
        local x = math.clamp((l + r) / 2, 1, math.max(2, vp.X - 1))
        local y = math.clamp((t + b) / 2 + RVXM.offY(obj), 1, math.max(2, vp.Y - 1))
        return x, y
    end

    -- [TAP-FIX] แตะปุ่มด้วยนิ้วจำลอง (มือถือ) หรือเมาส์จำลอง (PC) ที่จุดกลางส่วนที่เห็น / คืน true ถ้าส่งอินพุตแล้ว
    RVXM._tapId = 200
    function RVXM.click(vim, obj, hold)
        if not (vim and obj and obj.Parent) then return false end
        local x, y = RVXM.tapPoint(obj)
        if not x then return false end
        hold = hold or 0.04
        if RVXM.IS_MOBILE and RVXM.hasTouchVIM(vim) then
            RVXM._tapId += 1
            local id = RVXM._tapId
            pcall(function() vim:SendTouchEvent(id, 0, x, y) end)
            task.wait(hold)
            pcall(function() vim:SendTouchEvent(id, 2, x, y) end)
            return true
        end
        pcall(function()
            vim:SendMouseMoveEvent(x, y, game)
            task.wait(0.03)
            vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
            task.wait(hold)
            vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
        end)
        return true
    end
end

-- ============================================================
-- [TARGET-MARK] เรืองแสงทะลุกำแพงที่ "เป้าหมายที่ออโต้กำลังเดินไปทำ" (NPC / ชิ้นส่วน / จุดขาย) + ป้ายชื่อและระยะ
-- ปิดได้ที่ ตั้งค่า > ไฮไลต์เป้าหมาย (เปิดเป็นค่าเริ่มต้น) / ตัววาดเป็นฝั่งเราเท่านั้น เกมไม่เห็น
-- ============================================================
do
    local Players0 = game:GetService("Players")
    local holder, beacon, token = nil, nil, 0
    local GOLD = Color3.fromRGB(255, 220, 60)
    RVXM.Mark = { Enabled = true }
    local function hostGui()
        local ok, h = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
        if ok and h then return h end
        return Players0.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    end
    function RVXM.markClear()
        token = token + 1
        if holder then pcall(function() holder:Destroy() end) holder = nil end
        if beacon then pcall(function() beacon:Destroy() end) beacon = nil end
    end
    -- target = ProximityPrompt / BasePart / Model / Vector3
    function RVXM.markSet(target, label)
        RVXM.markClear()
        if not RVXM.Mark.Enabled or target == nil then return end
        local my = token
        local ok = pcall(function()
            local pos, adornee, hlTarget
            if typeof(target) == "Vector3" then
                beacon = Instance.new("Part")
                beacon.Name = "RVX_TargetBeacon"
                beacon.Shape = Enum.PartType.Ball
                beacon.Size = Vector3.new(1.5, 1.5, 1.5)
                beacon.Anchored = true
                beacon.CanCollide = false
                beacon.CanTouch = false
                beacon.CanQuery = false
                beacon.CastShadow = false
                beacon.Material = Enum.Material.Neon
                beacon.Color = GOLD
                beacon.Position = target + Vector3.new(0, 2, 0)
                beacon.Parent = workspace
                pos, adornee, hlTarget = target, beacon, beacon
            else
                local part, model = target, nil
                if target:IsA("ProximityPrompt") then
                    part = target.Parent
                    if part and part:IsA("Attachment") then part = part.Parent end
                    model = target:FindFirstAncestorOfClass("Model")
                elseif target:IsA("Model") then
                    model = target
                    part = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
                else
                    model = target:FindFirstAncestorOfClass("Model")
                end
                if not (part and part:IsA("BasePart")) and model then
                    part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
                end
                if not (part and part:IsA("BasePart")) then error("no part") end
                hlTarget = part
                if model then
                    local okS, sz = pcall(function() return model:GetExtentsSize() end)
                    if okS and sz.Magnitude <= 40 then hlTarget = model end -- โมเดลใหญ่เกินไปจะไม่ไฮไลต์ทั้งหลัง
                end
                pos, adornee = part.Position, part
            end
            holder = Instance.new("Folder")
            holder.Name = "RVX_TargetMark"
            holder.Parent = hostGui()
            local hl = Instance.new("Highlight")
            hl.Adornee = hlTarget
            hl.FillColor = GOLD
            hl.FillTransparency = 0.45
            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = holder
            local bb = Instance.new("BillboardGui")
            bb.Name = "RVX_TargetTag"
            bb.Adornee = adornee
            bb.AlwaysOnTop = true
            bb.Size = UDim2.fromOffset(220, 46)
            bb.StudsOffset = Vector3.new(0, 4, 0)
            bb.MaxDistance = math.huge
            bb.Parent = holder
            local lbl = Instance.new("TextLabel")
            lbl.BackgroundTransparency = 1
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 15
            lbl.TextColor3 = GOLD
            lbl.TextStrokeTransparency = 0.2
            lbl.Text = tostring(label or "")
            lbl.Parent = bb
            task.spawn(function()
                local t0 = os.clock()
                while token == my and holder and os.clock() - t0 < 180 do
                    pcall(function()
                        local c = Players0.LocalPlayer.Character
                        local r = c and c:FindFirstChild("HumanoidRootPart")
                        local d = r and (r.Position - pos).Magnitude or 0
                        lbl.Text = string.format("🎯 %s\n%d m", tostring(label or ""), math.floor(d))
                    end)
                    task.wait(0.2)
                end
            end)
        end)
        if not ok then RVXM.markClear() end
    end
end

-- ============================================================
-- [NAV-ASSIST] เส้นทางเรืองแสงให้เห็นล่วงหน้า + แผนสำรองเดินแบบกริด (A*) ตรวจกำแพงจริงทีละช่อง
-- ใช้กับ navigate() ของทั้งออโต้ช่างและออโต้ก่อสร้าง (ครอบฟังก์ชันเดิมด้วย NavAssist.wrap)
-- สี: เขียวมิ้นต์ = เส้นทาง Pathfinding / ส้ม = แผนสำรองกริด / แดง = จุดที่ติดจริง (กากบาท) / ทองมีแท่งแสง+เพชร = ปลายทาง
-- (ตัววาดสร้างฝั่งเราเท่านั้น เซิร์ฟเวอร์ไม่เห็น และเป็น CanQuery=false เรย์/Pathfinding ไม่นับ)
-- ============================================================
local NavOpts = { ShowPath = true, GridFallback = true }
local NavHitStamp = 0 -- เวลาล่าสุดที่ระบบเดินรายงานว่าชน/ติด

-- ============================================================
-- [HOLD-CAP] จำกัดเวลากดค้าง ProximityPrompt (ปุ่ม E) ไม่ให้เกินจำนวนวินาทีที่ตั้ง (ค่าเริ่มต้น 0.4 วิ)
-- ปรับเฉพาะ HoldDuration ฝั่งเรา (ไม่แตะรีโมต/เซิร์ฟเวอร์) เฉพาะ prompt ที่ออโต้ฟาร์มกดจริง
-- prompt ที่ตั้งสั้นกว่าค่าจำกัดอยู่แล้วจะไม่ถูกแก้ / ปิดสวิตช์หรือ Cleanup แล้วคืนค่าเดิมให้ทั้งหมด
-- เซิร์ฟเวอร์ของเกมอาจตรวจเวลาเองและปฏิเสธการกดที่เร็วเกินได้ ซึ่งเป็นสิ่งที่ฝั่งเราควบคุมไม่ได้
-- ============================================================
local RVXHold = { Enabled = true, Seconds = 0.4, PickupSeconds = 2.5 }
local HoldRec = setmetatable({}, { __mode = "k" }) -- prompt -> { orig = ค่าเดิม, set = ค่าที่เราตั้ง }

-- ตั้ง HoldDuration ของ prompt ตามสวิตช์ แล้วคืนค่าเวลากดค้างที่ต้องรอจริง (เรียกก่อน InputHoldBegin เสมอ)
-- [HOLD-EXCLUDE] prompt จุดงานใต้ "งานก่อสร้าง" ไม่ถูกลดเวลากดค้าง (ทั้งออโต้และกดมือ) ใช้เวลาเดิมของเกม
-- ยกเว้น NPC รับงาน (อยู่ใต้ NPC/JobNPC) ที่ยังใช้เวลาตามการตั้งค่าเหมือนเดิม
function RVXHold.isExcluded(p)
    local q, n = p, 0
    while q and n < 12 do
        if q.Name == "NPC" or q.Name == "JobNPC" then return false end
        if q.Name == "งานก่อสร้าง" then return true end
        q = q.Parent
        n += 1
    end
    return false
end

function RVXHold.apply(p, cap)
    local ok, cur = pcall(function() return p.HoldDuration end)
    if not ok or type(cur) ~= "number" then return 0 end
    local rec = HoldRec[p]
    if RVXHold.isExcluded(p) then
        if rec and cur == rec.set then
            pcall(function() p.HoldDuration = rec.orig end)
            cur = rec.orig
        end
        HoldRec[p] = nil
        return cur
    end
    -- ถ้าเกมแก้ค่าเองหลังเราตั้ง ถือว่าค่าปัจจุบันคือค่าเดิมใหม่
    local base = (rec and cur == rec.set) and rec.orig or cur
    local on
    if cap then on = RVXHold.Manual else on = RVXHold.Enabled end
    if not on then
        if rec and cur == rec.set then pcall(function() p.HoldDuration = base end) end
        HoldRec[p] = nil
        return base
    end
    local target = math.min(base, cap or RVXHold.Seconds)
    if target < base then
        HoldRec[p] = { orig = base, set = target }
        pcall(function() p.HoldDuration = target end)
        return target
    end
    HoldRec[p] = nil
    return base
end

-- [HOLD-CAP/มือ] ให้ prompt ทุกตัวที่แสดงขึ้นบนจอ (กด E เอง) ถูกจำกัดเวลาด้วย ทำงานเมื่อเปิดทั้งสองสวิตช์
-- ต่อ Event เดียวเท่านั้น (กันซ้ำด้วยเช็ค HoldConn) และตัดการเชื่อมต่อเมื่อปิดสวิตช์หรือ Cleanup
-- prompt ที่แสดงอยู่ก่อนเปิดสวิตช์จะถูกปรับเมื่อมันแสดงขึ้นอีกครั้ง (เดินออกแล้วเข้าใหม่)
-- [PICKUP-CAP] สวิตช์ "เก็บของเร็ว" (ปิดเป็นค่าเริ่มต้น = ความเร็วปกติของเกม)
-- เปิด: จำกัดเวลากดค้าง "เฉพาะตอนเก็บของ" ไม่เกิน PickupSeconds (ค่าเริ่มต้น 2.5 วิ) / ไม่ขึ้นกับสวิตช์ออโต้ฟาร์ม
-- prompt อื่นที่ไม่ใช่การเก็บของจะไม่ถูกแตะ / prompt ที่สั้นกว่า 2.5 วิอยู่แล้วก็ไม่ถูกแก้
RVXHold.Manual = false
local HoldConn = nil
local HoldShown = setmetatable({}, { __mode = "k" }) -- prompt ที่เคยแสดง (เอาไว้ปรับใหม่ตอนเลื่อนแถบ)

-- prompt นี้คือ "การเก็บของ" ไหม: ติดอยู่กับ Tool ที่ตกอยู่ในแมพ หรือข้อความ/ชื่อมีคำว่าเก็บ/หยิบ/pick ฯลฯ
local PICK_WORDS = { "เก็บ", "หยิบ", "pick", "take", "collect", "grab", "loot" }
function RVXHold.isPickup(p)
    local okT, tool = pcall(function() return p:FindFirstAncestorOfClass("Tool") end)
    if okT and tool then return true end
    local ok, text = pcall(function()
        return string.lower(tostring(p.ActionText) .. " " .. tostring(p.ObjectText) .. " " .. tostring(p.Name))
    end)
    if not ok then return false end
    for _, w in ipairs(PICK_WORDS) do
        if string.find(text, w, 1, true) then return true end
    end
    return false
end

-- ต่อ/ตัดการเชื่อมต่อ PromptShown ให้ตรงกับสวิตช์ปัจจุบัน
function RVXHold.sync()
    local want = RVXHold.Manual
    if want and not HoldConn then
        local ok, c = pcall(function()
            return game:GetService("ProximityPromptService").PromptShown:Connect(function(p)
                if RVXHold.isPickup(p) then
                    HoldShown[p] = true
                    RVXHold.apply(p, RVXHold.PickupSeconds)
                end
            end)
        end)
        if ok then HoldConn = c end
    elseif not want and HoldConn then
        pcall(function() HoldConn:Disconnect() end)
        HoldConn = nil
    end
end

-- ปรับ prompt ที่เคยแสดงใหม่ตามค่าวินาทีล่าสุด (เรียกตอนเลื่อนแถบ)
function RVXHold.refresh()
    if not RVXHold.Manual then return end
    for p in pairs(HoldShown) do
        if p.Parent then RVXHold.apply(p, RVXHold.PickupSeconds) else HoldShown[p] = nil end
    end
end

-- คืนค่า HoldDuration เดิมให้ prompt ทุกตัวที่เคยถูกปรับ
function RVXHold.restore()
    for p, rec in pairs(HoldRec) do
        pcall(function()
            if p.Parent and p.HoldDuration == rec.set then p.HoldDuration = rec.orig end
        end)
        HoldRec[p] = nil
    end
end

-- ===== [CORNER-ESCAPE] ตัวช่วยหาทางออกเมื่อติดมุม/ชิดกำแพง =====
-- cornerBlocked: ยิงเรย์ 8 ทิศระยะ 2.4 หน่วย (3 ระดับความสูง) นับว่ามีกี่ทิศที่ถูกกำแพงบัง
-- bestOpenDirection: ยิงเรย์ 16 ทิศ + เรย์ไหล่ซ้ายขวา + เช็คว่ามีพื้นข้างหน้า เลือกทิศที่โล่งไกลที่สุด (ถ่วงเล็กน้อยให้ใกล้ทิศเป้าหมาย)
-- สร้างพารามิเตอร์ Raycast ที่ละเว้นตัวละครของผู้เล่นและน้ำ ใช้ตรวจสิ่งกีดขวางรอบตัว
local function _navRayParams()
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = { game:GetService("Players").LocalPlayer.Character }
    pcall(function() rp.RespectCanCollide = true end)
    pcall(function() rp.IgnoreWater = true end)
    return rp
end

-- นับจำนวนทิศ (จาก 8 ทิศ) ที่ถูกสิ่งกีดขวางบัง เพื่อประเมินว่าตัวละครติดมุมหรือไม่
local function cornerBlocked(root)
    local rp = _navRayParams()
    local pos = root.Position
    local n = 0
    for k = 0, 7 do
        local a = k * math.pi / 4
        local dir = Vector3.new(math.cos(a), 0, math.sin(a))
        local hit = false
        for _, h in ipairs({ -1.8, 0, 1.6 }) do
            if workspace:Raycast(pos + Vector3.new(0, h, 0), dir * 2.4, rp) then hit = true break end
        end
        if hit then n += 1 end
    end
    return n
end

-- เลือกทิศที่โล่งที่สุดสำหรับเคลื่อนที่ โดยให้น้ำหนักทิศใกล้เป้าหมาย คืนค่าทิศและระยะที่โล่ง
local function bestOpenDirection(root, toward, reach)
    reach = reach or 12
    local rp = _navRayParams()
    local pos = root.Position
    local tdir
    if toward then
        local v = Vector3.new(toward.X - pos.X, 0, toward.Z - pos.Z)
        if v.Magnitude > 0.1 then tdir = v.Unit end
    end
    local best, bs, bfree
    for k = 0, 15 do
        local a = k * math.pi / 8
        local dir = Vector3.new(math.cos(a), 0, math.sin(a))
        local free = reach
        for _, h in ipairs({ -1.8, 0, 1.6 }) do
            local res = workspace:Raycast(pos + Vector3.new(0, h, 0), dir * reach, rp)
            if res then free = math.min(free, res.Distance) end
        end
        -- ไหล่ซ้าย/ขวา: กันเลือกทางแคบที่ตัวไม่ผ่าน
        local right = Vector3.new(-dir.Z, 0, dir.X)
        for _, sd in ipairs({ -1.3, 1.3 }) do
            local res = workspace:Raycast(pos + right * sd, dir * math.min(reach, 6), rp)
            if res then free = math.min(free, res.Distance + 0.5) end
        end
        -- ต้องมีพื้นข้างหน้า (กันเดินตกขอบ)
        local ahead = pos + dir * math.min(free, 4)
        if not workspace:Raycast(ahead + Vector3.new(0, 1, 0), Vector3.new(0, -9, 0), rp) then free = math.min(free, 1) end
        local sc = free
        if tdir then sc += dir:Dot(tdir) * 3 end
        if free >= 3.5 and (not bs or sc > bs) then best, bs, bfree = dir, sc, free end
    end
    return best, bfree
end

-- ============================================================
-- [NAV-PRO] ระบบนำทางใหม่ ใช้ร่วมกันทุกออโต้ (ช่าง / ก่อสร้าง / ฮัลโลวีน / ขยะ)
--  1) วางเส้นด้วย Pathfinding รัศมีตัวละครใหญ่ก่อน (ห่างกำแพง) แล้วค่อยลดรัศมีถ้าผ่านไม่ได้
--  2) ดันทุกจุดทางเลี้ยวให้ห่างกำแพง >= 3 หน่วย (ตรวจจริงด้วยเรย์ 8 ทิศ) และเช็กว่าช่วงที่ขยับไม่ชนอะไร
--  3) เดินตามเส้นเป๊ะ: ฉายตำแหน่งลงบนเส้น มองล่วงหน้า 4.5 หน่วย ถ้าหลุดเส้น >3 หน่วย เดินกลับเข้าเส้นก่อน
--  4) กระโดดเมื่อเจอสิ่งกีดขวางเตี้ย / จุด Jump ของเส้น / ติด (ขยับไม่ถึง 0.3 หน่วยใน 0.45 วิ) แล้วไล่ขั้น: กระโดด -> เลี่ยงข้างตามผนัง -> ถอยแล้ววางใหม่ -> ถ่วงต้นทุนจุดนั้น
--  5) จำช่อง 4x4 ที่เคยเดินผ่าน ถ้ากลับเข้าช่องเดิมครบ 3 รอบ = เดินวน -> ถ่วงต้นทุนบริเวณนั้นแล้ววางเส้นใหม่ด้วยรัศมีอื่น
--  6) ปลายทางผ่านไม่ได้ (อยู่ในผนัง/วัตถุ) -> หาจุดใกล้เป้าที่ไปถึงได้ แล้วค่อยเข้าหาเป้าตรง ๆ ช่วงสั้น
-- ล้มเหลวจะคืน false/"error" ให้ผู้เรียกใช้ระบบเดิมต่อ (ไม่ทำให้ออโต้พัง) / ปิดทั้งระบบได้ด้วย RVXNAV.Enabled = false
-- ============================================================
-- OnlyPro = true: ทุกงานใช้ NAV-PRO ตัวเดียว (ล้มเหลวแล้วไปแผนสำรองกริดที่ใช้ร่วมกัน) ไม่ใช้ระบบเดินเก่าของแต่ละงานอีก
-- (ถ้า NAV-PRO พังด้วย error จริง ๆ ยังถอยไปใช้ระบบเก่าได้) / ตั้ง false เพื่อกลับไปทำงานแบบเดิม
local RVXNAV = { Enabled = true, OnlyPro = true }
do
    local PFS = game:GetService("PathfindingService")
    local Players = game:GetService("Players")
    local JUMP = Enum.PathWaypointAction.Jump
    local CLEAR = 3.0               -- ระยะห่างกำแพงที่ต้องการ (หน่วย)
    local RADII = { 3, 2.2, 1.6 }   -- รัศมีตัวละครที่ลองวางเส้น: ห่างกำแพงมาก -> น้อย
    local CELL = 4                  -- ขนาดช่องที่ใช้จับการเดินวน

    local function flat(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
    local function flatV(v) return Vector3.new(v.X, 0, v.Z) end
    local function cellKey(p) return math.floor(p.X / CELL) .. ":" .. math.floor(p.Z / CELL) end

    local DIRS = {}
    for k = 0, 7 do
        local a = k * math.pi / 4
        DIRS[k + 1] = Vector3.new(math.cos(a), 0, math.sin(a))
    end

    -- พารามิเตอร์เรย์: ละเว้นตัวละครทุกคน + ภาพเส้นทาง + โซนถ่วงต้นทุนของเรา (รีเฟรชทุก 2 วิ)
    local rpCache, rpAt = nil, 0
    local function getRP()
        local now = os.clock()
        if rpCache and now - rpAt < 2 then return rpCache end
        local list = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character then list[#list + 1] = pl.Character end
        end
        for _, n in ipairs({ "RVX_PathVis", "RVX_NavMods" }) do
            local f = workspace:FindFirstChild(n)
            if f then list[#list + 1] = f end
        end
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = list
        pcall(function() rp.RespectCanCollide = true end)
        pcall(function() rp.IgnoreWater = true end)
        rpCache, rpAt = rp, now
        return rp
    end

    -- เรย์แนวนอน: นับเฉพาะกำแพงจริง (ทางลาดที่เดินขึ้นได้ไม่นับ)
    local function wallCast(rp, origin, dir, dist)
        local res = workspace:Raycast(origin, dir * dist, rp)
        if res and res.Normal.Y > 0.65 then return nil end
        return res
    end

    -- เวกเตอร์ผลักออกจากกำแพงรอบตัวในรัศมี clear และจำนวนทิศที่ชน
    local function wallPush(rp, origin, clear)
        local push, hits = Vector3.new(0, 0, 0), 0
        for _, d in ipairs(DIRS) do
            local r = wallCast(rp, origin, d, clear)
            if r then
                push -= d * (clear - r.Distance)
                hits += 1
            end
        end
        return push, hits
    end

    local function groundAt(rp, p)
        local r = workspace:Raycast(Vector3.new(p.X, p.Y + 4, p.Z), Vector3.new(0, -14, 0), rp)
        return r and r.Position or nil
    end

    -- ดันจุดทางเลี้ยวให้ห่างกำแพง (ต้องมีพื้นรองรับ + ช่วงที่ขยับไม่ชน + ห่างกำแพงขึ้นจริงจึงใช้)
    local function refine(rp, pts)
        for i = 2, #pts - 1 do
            local q = pts[i]
            if not q.jump and not pts[i + 1].jump and not pts[i - 1].jump then
                local push, hits = wallPush(rp, q.p + Vector3.new(0, 2.2, 0), CLEAR)
                if hits > 0 and push.Magnitude > 0.2 then
                    local np = q.p + push.Unit * math.min(push.Magnitude, 2.4)
                    local g = groundAt(rp, np)
                    if g and math.abs(g.Y - q.p.Y) < 2.5 then
                        local prev = pts[i - 1].p
                        local seg = flatV(np - prev)
                        local okSeg = seg.Magnitude < 0.1
                            or not wallCast(rp, prev + Vector3.new(0, 2.2, 0), seg.Unit, seg.Magnitude)
                        if okSeg then
                            local p2 = wallPush(rp, Vector3.new(np.X, q.p.Y + 2.2, np.Z), CLEAR)
                            if p2.Magnitude <= push.Magnitude then
                                q.p = Vector3.new(np.X, g.Y, np.Z)
                            end
                        end
                    end
                end
            end
        end
    end

    -- จุดบนเส้นห่างไปข้างหน้า L หน่วย (ไม่ข้ามจุดกระโดด / ไม่เลยปลายทาง)
    local function carrotAt(pts, idx, proj, L)
        local cur, remain, i = proj, L, idx
        while i <= #pts do
            local b = pts[i].p
            local d = flat(cur, b)
            if d >= remain and d > 0.01 then
                local v = flatV(b - cur).Unit * remain
                return Vector3.new(cur.X + v.X, b.Y, cur.Z + v.Z), i
            end
            remain -= d
            cur = b
            if pts[i].jump or i == #pts then return b, i end
            i += 1
        end
        return pts[#pts].p, #pts
    end

    -- ตัวถ่วงต้นทุน: ติดโมดิฟายเออร์ที่ชิ้นส่วนที่ขวางจริง (หมดอายุเมื่อจบการเดินรอบนี้)
    local function markPart(st, inst)
        if not inst or not inst:IsA("BasePart") or inst:IsA("Terrain") or st.marked[inst] then return end
        if inst.Size.Magnitude > 60 then return end
        local ok, m = pcall(function()
            local mod = Instance.new("PathfindingModifier")
            mod.Label = "RVXBlocked"
            mod.PassThrough = false
            mod.Parent = inst
            return mod
        end)
        if ok and m then st.marked[inst] = m end
    end

    -- โซนถ่วงต้นทุน (ไม่ขวางทางเดิน แต่ Pathfinding จะเลี่ยงถ้ามีทางอื่น)
    local function addAvoid(st, pos, size)
        if #st.avoid >= 8 then return end
        pcall(function()
            local f = workspace:FindFirstChild("RVX_NavMods")
            if not f then
                f = Instance.new("Folder")
                f.Name = "RVX_NavMods"
                f.Parent = workspace
                rpAt = 0
            end
            local p = Instance.new("Part")
            p.Name = "RVXAvoid"
            p.Anchored = true
            p.CanCollide = false
            p.CanTouch = false
            p.Transparency = 1
            p.Size = size or Vector3.new(7, 10, 7)
            p.Position = pos - Vector3.new(0, 1, 0)
            local m = Instance.new("PathfindingModifier")
            m.Label = "RVXAvoid"
            m.PassThrough = true
            m.Parent = p
            p.Parent = f
            st.avoid[#st.avoid + 1] = p
        end)
    end

    local function run(o, st)
        local alive, getChar = o.alive, o.getChar
        local log = o.log or function() end
        local goal, tol, timeout, isDone = o.goal, o.tol or 2, o.timeout or 40, o.isDone
        local t0 = os.clock()

        local function reached(pos)
            if isDone then return isDone(pos) and true or false end
            return flat(pos, goal) <= tol
        end

        local radIdx = 1
        local stuckTotal, loopN, noProg, noPathN = 0, 0, 0, 0
        local stuckCells = {}
        local cells, curCell = {}, nil

        -- เดินไปจุดหนึ่งช่วงสั้น ๆ (ใช้ตอนหลบ/ถอยจากผนัง)
        local function moveFor(tgt, secs, jump)
            local ts = os.clock()
            local h0 = getChar()
            if jump and h0 then h0.Jump = true end
            while alive() and os.clock() - ts < secs do
                local h, r = getChar()
                if not h then return end
                if reached(r.Position) then return end
                h:MoveTo(tgt)
                task.wait(0.05)
            end
        end

        -- สิ่งกีดขวางเตี้ย: ระดับเท้าชน แต่ระดับหัวโล่ง = กระโดดข้ามได้
        -- [FENCE-JUMP] เดิมต้องให้ระดับหัวโล่งเลย ทำให้รั้ว/ลูกกรงที่มีราวหลายชั้นไม่ถูกนับว่ากระโดดได้ (เดินชนรั้ว)
        -- ตอนนี้: ถ้าขาชนสิ่งกีดขวาง และมีช่องโล่งอยู่เหนือมันในระดับที่กระโดดข้ามได้ (ตัวละครกระโดดสูงราว 7 หน่วย) = กระโดด
        local function lowObstacle(rp, pos, fu)
            local lowHit = workspace:Raycast(pos + Vector3.new(0, -1.7, 0), fu * 2.6, rp)
            if not lowHit or lowHit.Normal.Y > 0.65 then return false end
            -- ต้องมีช่องโล่งทั้งระดับ "กลาง" และ "หัว" เพื่อให้ตัวผ่านได้ (ช่องแค่ระหว่างลูกกรงไม่พอ)
            local midClear = workspace:Raycast(pos + Vector3.new(0, 2.4, 0), fu * 2.6, rp) == nil
            if not midClear then return false end
            -- ช่องโล่งที่ระดับหัว หรือโล่งสูงขึ้นไปอีก (รั้วสูงกว่าหัวแต่ยังต่ำกว่าเพดานกระโดด)
            local headClear = workspace:Raycast(pos + Vector3.new(0, 3.6, 0), fu * 2.6, rp) == nil
            local topClear = workspace:Raycast(pos + Vector3.new(0, 4.6, 0), fu * 2.6, rp) == nil
            return headClear or topClear
        end

        local function tryPath(from, target, rad)
            local p = PFS:CreatePath({
                AgentRadius = rad, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
                Costs = { RVXBlocked = math.huge, RVXAvoid = 18 },
            })
            local ok = pcall(function() p:ComputeAsync(from, target) end)
            if ok and p.Status == Enum.PathStatus.Success then return p end
            return nil
        end

        -- [PATH-CHECK] ตรวจเส้นทางทั้งเส้น "ก่อนเดิน" ด้วยเรย์จริง
        --   ชนกำแพง = ช่วงที่ตัวละครผ่านไม่ได้ (เรย์ระดับเอวและระดับหัวชนพร้อมกัน ที่ตำแหน่งซ้าย/กลาง/ขวาของตัว) -> คืนชิ้นส่วนที่ขวาง
        --   เดินแนบกำแพง = นับจุดตัวอย่างทุก 3 หน่วยที่มีกำแพงอยู่ใกล้ตัวไม่เกิน 2 หน่วย (ยิ่งน้อยยิ่งดี)
        -- คืน: ชิ้นส่วนที่ขวาง (หรือ nil), จำนวนจุดแนบกำแพง, ความยาวเส้น
        local function inspectPath(path)
            local okW, wps = pcall(function() return path:GetWaypoints() end)
            if not okW or not wps or #wps < 2 then return nil, 0, 0 end
            local rp = getRP()
            local hug, len = 0, 0
            for i = 2, #wps do
                local a, b = wps[i - 1].Position, wps[i].Position
                local seg = flatV(b - a)
                local L = seg.Magnitude
                len += L
                if L > 0.3 then
                    local dir = seg.Unit
                    local right = Vector3.new(-dir.Z, 0, dir.X)
                    for _, sd in ipairs({ 0, -1.1, 1.1 }) do
                        local base = right * sd
                        local waist = wallCast(rp, a + Vector3.new(0, 2.5, 0) + base, dir, L)
                        if waist then
                            local head = wallCast(rp, a + Vector3.new(0, 4.2, 0) + base, dir, L)
                            if head and waist.Instance then return waist.Instance, hug, len end
                        end
                    end
                    local n = math.max(1, math.floor(L / 3))
                    for k = 0, n - 1 do
                        local p = a + seg.Unit * (k * 3)
                        local _, hits = wallPush(rp, p + Vector3.new(0, 2.5, 0), 2.0)
                        if hits > 0 then hug += 1 end
                    end
                end
            end
            return nil, hug, len
        end

        -- วางเส้น: เส้นที่คำนวณรอไว้ -> รัศมีต่าง ๆ ไปเป้าตรง ๆ -> จุดใกล้เป้าที่ไปถึงได้
        local firstTry = true
        local function plan(from)
            if firstTry and o.firstPath then
                firstTry = false
                local fp = o.firstPath
                o.firstPath = nil
                local ok, wps = pcall(function() return fp:GetWaypoints() end)
                if ok and fp.Status == Enum.PathStatus.Success and wps and #wps >= 2 then return fp, goal end
            end
            firstTry = false
            -- [PATH-CHECK] ลองทุกรัศมี ตรวจทุกเส้นก่อนเดิน: เส้นที่ชนกำแพง = ถ่วงกำแพงนั้น (PathfindingModifier) แล้ววางใหม่ให้อ้อมทางไกลขึ้น
            -- ในบรรดาเส้นที่ไม่ชน เลือกเส้นที่ไม่แนบกำแพงที่สุด (เส้นสั้นพอ ๆ กัน เลือกเส้นที่ห่างกำแพงกว่า)
            for _ = 1, 4 do
                local bestP, bestSc, bestRi, anyBlocked = nil, math.huge, nil, false
                for k = 0, #RADII - 1 do
                    local ri = (radIdx - 1 + k) % #RADII + 1
                    local p = tryPath(from, goal, RADII[ri])
                    if p then
                        local inst, hug, len = inspectPath(p)
                        if inst then
                            anyBlocked = true
                            log("navpro", "เส้นทางทะลุกำแพง/รั้ว -> ถ่วงแล้ววางใหม่ (อ้อม)", tostring(inst.Name))
                            markPart(st, inst)
                        else
                            local sc = hug * 6 + len * 0.05
                            if sc < bestSc then bestP, bestSc, bestRi = p, sc, ri end
                        end
                    end
                end
                if bestP then radIdx = bestRi return bestP, goal end
                if not anyBlocked then break end
            end
            local rp = getRP()
            local cands = {}
            for _, rad in ipairs({ 4, 7, 11 }) do
                for k = 0, 7 do
                    local a = k * math.pi / 4
                    local q = goal + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad)
                    local g = groundAt(rp, q)
                    if g then
                        local gp = g + Vector3.new(0, 3, 0)
                        cands[#cands + 1] = { p = gp, d = flat(gp, goal), ok = isDone and reached(gp) or false }
                    end
                end
            end
            table.sort(cands, function(a, b)
                if a.ok ~= b.ok then return a.ok end
                return a.d < b.d
            end)
            for i = 1, math.min(#cands, 6) do
                for _, ri in ipairs({ 2, 3 }) do
                    local p = tryPath(from, cands[i].p, RADII[ri])
                    if p and not inspectPath(p) then
                        log("navpro", "เป้าหมายผ่านตรง ๆ ไม่ได้ -> ไปจุดใกล้เป้า", string.format("(%.0f,%.0f)", cands[i].p.X, cands[i].p.Z))
                        return p, cands[i].p
                    end
                end
            end
            return nil
        end

        -- เข้าหาเป้าตรง ๆ ช่วงสั้น (มีกระโดดเมื่อติด)
        local function finalApproach(maxT)
            local ts = os.clock()
            local lastP, lastT = nil, ts
            while alive() and os.clock() - ts < maxT and os.clock() - t0 < timeout do
                local h, r = getChar()
                if not h then return false end
                local pos = r.Position
                if reached(pos) then return true end
                local fu = flatV(goal - pos)
                if fu.Magnitude > 0.1 then
                    fu = fu.Unit
                    if lowObstacle(getRP(), pos, fu) then h.Jump = true end
                end
                h:MoveTo(goal)
                local now = os.clock()
                if not lastP then lastP, lastT = pos, now
                elseif now - lastT > 0.4 then
                    if flat(pos, lastP) < 0.2 then h.Jump = true end
                    lastP, lastT = pos, now
                end
                task.wait(0.05)
            end
            local _, r2 = getChar()
            return r2 ~= nil and reached(r2.Position)
        end

        -- เดินตามเส้นหนึ่งเส้น คืน: reached / end / blocked / stuck / loop / noprog / offpath / giveup / dead / timeout
        local function follow(path)
            local okW, wps = pcall(function() return path:GetWaypoints() end)
            if not okW or not wps or #wps < 2 then return "stuck" end
            if o.draw then pcall(o.draw, wps) end
            local pts = {}
            for i, w in ipairs(wps) do pts[i] = { p = w.Position, jump = (w.Action == JUMP) } end
            refine(getRP(), pts)

            local idx = 2
            local blockedAt = nil
            local conn = path.Blocked:Connect(function(bi) if bi >= idx - 1 then blockedAt = bi end end)
            st.conns[#st.conns + 1] = conn

            local lastP, lastT = nil, os.clock()
            local lastIdx, lastIdxT = idx, os.clock()
            local drawIdx, drawT = 0, 0
            local bestD, bestDT = math.huge, os.clock()
            local stuckLvl, lastJumpT, lastCellT = 0, 0, 0
            local result = "noprog"

            while true do
                if not alive() then result = "dead" break end
                if os.clock() - t0 > timeout then result = "timeout" break end
                local hum, root = getChar()
                if not hum then result = "dead" break end
                local pos = root.Position
                if reached(pos) then result = "reached" break end
                if blockedAt then result = "blocked" break end
                local now = os.clock()
                local rp = getRP()
                local chest = pos + Vector3.new(0, -0.8, 0)
                if o.sprint then pcall(o.sprint, flat(pos, goal)) end

                -- จับเดินวน: กลับเข้าช่อง 4x4 เดิมครบ 3 รอบ (ห่างกันเกิน 2.5 วิ)
                if now - lastCellT > 0.2 then
                    lastCellT = now
                    local k = cellKey(pos)
                    if k ~= curCell then
                        curCell = k
                        local e = cells[k]
                        if e then
                            if now - e.last > 2.5 then e.n += 1 end
                            e.last = now
                        else
                            e = { n = 1, last = now }
                            cells[k] = e
                        end
                        if e.n >= 3 then
                            loopN += 1
                            log("navpro", "เดินวน ครั้งที่", loopN, string.format("(%.0f,%.0f)", pos.X, pos.Z))
                            addAvoid(st, pos, Vector3.new(8, 10, 8))
                            cells, curCell = {}, nil
                            radIdx = radIdx % #RADII + 1
                            result = loopN >= 3 and "giveup" or "loop"
                            break
                        end
                    end
                end

                -- ไล่จุดทางเลี้ยวที่ผ่านแล้ว
                while idx < #pts do
                    local wp = pts[idx]
                    local A = pts[idx - 1].p
                    local ab = flatV(wp.p - A)
                    local d = flat(pos, wp.p)
                    local passed = false
                    if ab.Magnitude > 0.1 then
                        passed = (flatV(pos - A):Dot(ab) / (ab.Magnitude * ab.Magnitude)) >= 1 and d < 5
                    end
                    if d <= (wp.jump and 2.0 or 2.4) or passed then idx += 1 else break end
                end
                if idx > lastIdx then lastIdx, lastIdxT = idx, now end
                local wp = pts[idx]
                if idx == #pts and flat(pos, wp.p) <= 1.5 then result = "end" break end
                -- วาดเส้นที่เหลือใหม่แบบเรียลไทม์ (เริ่มจากตัวละคร) เมื่อไปถึงจุดถัดไปหรือทุก 0.25 วิ
                if o.draw and (idx ~= drawIdx or now - drawT > 0.25) then
                    drawIdx, drawT = idx, now
                    local rem = { pos }
                    for k = idx, #pts do rem[#rem + 1] = pts[k].p end
                    pcall(o.draw, rem)
                end

                local A = pts[idx - 1].p
                local ab = flatV(wp.p - A)
                local abLen = ab.Magnitude
                local t = 0
                local proj = A
                if abLen > 0.1 then
                    t = math.clamp(flatV(pos - A):Dot(ab) / (abLen * abLen), 0, 1)
                    proj = A + ab * t
                end
                local dev = flat(pos, proj)
                if dev > 4.5 then
                    log("navpro", "หลุดเส้น", string.format("%.1f", dev), "-> วางใหม่")
                    result = "offpath"
                    break
                end

                -- จุดนำ (carrot) บนเส้น: หลุดเส้นมาก = เดินกลับเข้าเส้นก่อน
                local carrot, ci
                if dev > 3.2 and abLen > 0.1 then
                    carrot = proj + ab.Unit * math.min(2.5, abLen * (1 - t))
                    ci = idx
                else
                    carrot, ci = carrotAt(pts, idx, proj, dev > 1.5 and 2.0 or 3.0)
                end
                -- เส้นสายตาไปจุดนำต้องโล่ง ไม่งั้นเดินไปจุดทางเลี้ยวถัดไปตรง ๆ / เกาะเส้นแทน
                local function clearTo(tp)
                    local v = flatV(tp - pos)
                    if v.Magnitude < 0.5 then return true end
                    return wallCast(rp, chest, v.Unit, math.min(v.Magnitude, 7) + 0.5) == nil
                end
                if not (pts[ci] and pts[ci].jump) and not clearTo(carrot) then
                    if abLen > 0.1 then
                        carrot = proj + ab.Unit * math.min(2, abLen)
                    end
                end

                -- ดันออกจากกำแพงเล็กน้อย (ปิดช่วงใกล้เป้า/จุดกระโดด)
                local target = carrot
                local nearEnd = flat(pos, goal) < 6 or flat(pos, pts[#pts].p) < 4
                local nearJump = wp.jump and flat(pos, wp.p) < 6
                if not nearEnd and not nearJump then
                    local push, hits = wallPush(rp, chest, CLEAR)
                    -- ดันออกจากกำแพงได้ไม่เกิน 1 หน่วย และเฉพาะตอนยังอยู่บนเส้น (กันเดินออกนอกเส้น)
                    if hits > 0 and push.Magnitude > 0.25 and dev < 1.5 then
                        local t2 = carrot + push.Unit * math.min(push.Magnitude, 1.0)
                        local g = groundAt(rp, t2)
                        if g and math.abs(g.Y - carrot.Y) < 3 then
                            target = Vector3.new(t2.X, carrot.Y, t2.Z)
                        end
                    end
                end

                -- กระโดด: จุด Jump ของเส้น / สิ่งกีดขวางเตี้ยข้างหน้า
                local fwd = flatV(target - pos)
                local fu = fwd.Magnitude > 0.2 and fwd.Unit or root.CFrame.LookVector
                local needJump = wp.jump and flat(pos, wp.p) < 4.5
                if not needJump and lowObstacle(rp, pos, fu) then needJump = true end
                if needJump and now - lastJumpT > 0.5 then
                    hum.Jump = true
                    lastJumpT = now
                end
                hum:MoveTo(target)

                -- ตรวจติด: 0.45 วิขยับไม่ถึง 0.3 หน่วย (ยังไม่ถึงจุดทางเลี้ยว)
                if not lastP then
                    lastP, lastT = pos, now
                elseif now - lastT >= 0.45 then
                    local moved = flat(pos, lastP)
                    if moved < 0.3 and flat(pos, wp.p) > 1.5 then
                        stuckLvl += 1
                        stuckTotal += 1
                        local ck = cellKey(pos)
                        stuckCells[ck] = (stuckCells[ck] or 0) + 1
                        local lvl = math.max(stuckLvl, stuckCells[ck])
                        log("navpro", "ติด ระดับ", lvl, "รวม", stuckTotal, string.format("(%.0f,%.0f)", pos.X, pos.Z))
                        if stuckTotal > 10 then result = "giveup" break end
                        local res = wallCast(rp, chest, fu, 3)
                        local nrm = res and flatV(res.Normal) or Vector3.new(0, 0, 0)
                        if lvl <= 1 then
                            hum.Jump = true
                            lastJumpT = now
                        elseif lvl == 2 and nrm.Magnitude > 0.1 then
                            -- เลี่ยงข้างตามแนวผนัง ไปทางที่โล่งและใกล้ทิศไปต่อ
                            local tg = Vector3.new(-nrm.Unit.Z, 0, nrm.Unit.X)
                            if tg:Dot(fu) < 0 then tg = -tg end
                            if wallCast(rp, chest, tg, 3) then tg = -tg end
                            moveFor(pos + tg * 6, 0.55, true)
                        elseif lvl <= 4 then
                            markPart(st, res and res.Instance)
                            local back = nrm.Magnitude > 0.1 and nrm.Unit or -fu
                            moveFor(pos + back * (2.5 + lvl), 0.7, true)
                            radIdx = radIdx % #RADII + 1
                            result = "stuck"
                            break
                        else
                            markPart(st, res and res.Instance)
                            addAvoid(st, pos, Vector3.new(7, 10, 7))
                            radIdx = radIdx % #RADII + 1
                            result = "stuck"
                            break
                        end
                    elseif moved > 1.2 then
                        stuckLvl = 0
                    end
                    lastP, lastT = pos, now
                end

                -- ไม่คืบหน้า: 6 วิไม่ขยับจุดทางเลี้ยวและไม่เข้าใกล้เป้า
                local dg = flat(pos, goal)
                if dg < bestD - 1.5 then bestD, bestDT = dg, now end
                if now - lastIdxT > 6 and now - bestDT > 6 then
                    noProg += 1
                    log("navpro", "ไม่คืบหน้า ครั้งที่", noProg)
                    radIdx = radIdx % #RADII + 1
                    result = noProg >= 3 and "giveup" or "noprog"
                    break
                end
                task.wait(0.04)
            end
            pcall(function() conn:Disconnect() end)
            return result
        end

        pcall(function()
            local h = getChar()
            if h then h.AutoJumpEnabled = true end
        end)

        local plans = 0
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if reached(root.Position) then return true end
            plans += 1
            if plans > 14 then break end
            local path, tgt = plan(root.Position)
            if not path then
                noPathN += 1
                log("navpro", "หาเส้นทางไม่ได้ ครั้งที่", noPathN)
                if noPathN >= 3 then return false end
                local od = bestOpenDirection(root, goal, 10)
                if od then moveFor(root.Position + od * 5, 0.8, true) end
            else
                noPathN = 0
                local res = follow(path)
                if res == "reached" then return true end
                if res == "dead" or res == "timeout" or res == "giveup" then return false end
                if res == "end" then
                    if finalApproach(2.5) then return true end
                end
            end
        end
        local _, r = getChar()
        return r ~= nil and reached(r.Position)
    end

    -- o: goal, tol, timeout, isDone, alive, getChar, log, sprint(dist), stop(), draw(wps), firstPath
    -- คืน true = ถึงเป้าหมาย / false = ยอมแพ้ / "error" = โค้ดพัง (ผู้เรียกควรใช้ระบบเดิมต่อ)
    function RVXNAV.go(o)
        local st = { conns = {}, marked = {}, avoid = {} }
        local ok, res = pcall(run, o, st)
        for _, c in ipairs(st.conns) do pcall(function() c:Disconnect() end) end
        for _, m in pairs(st.marked) do pcall(function() m:Destroy() end) end
        for _, p in ipairs(st.avoid) do pcall(function() p:Destroy() end) end
        if o.sprint then pcall(o.sprint, 0) end
        if not ok then
            if o.log then pcall(o.log, "navpro", "error", tostring(res)) end
            if o.stop then pcall(o.stop) end
            return "error"
        end
        if res ~= true and o.stop then pcall(o.stop) end
        return res
    end
end

-- สร้างโมดูลช่วยนำทาง (NavAssist) ประกอบด้วยการวาดเส้นทาง แผนสำรองแบบกริด และการเดินตามเส้นทาง
local function CreateNavAssist(deps)
    local Players = game:GetService("Players")
    local PathfindingService = game:GetService("PathfindingService")
    local alive, getChar = deps.alive, deps.getChar
    local log = deps.log or function() end
    local NA = {}

    local GREEN = Color3.fromRGB(150, 225, 255) -- เส้นทาง: ฟ้าอ่อนบาง ๆ (มินิมอล)
    local ORANGE = Color3.fromRGB(255, 160, 60)
    local RED = Color3.fromRGB(255, 70, 90)
    local YELLOW = Color3.fromRGB(255, 215, 90)

    -- คำนวณระยะห่างบนระนาบแนวราบ (ไม่นับความสูง)
    local function flat(a, b)
        return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
    end

    -- ===== วาดเส้นทาง (สไตล์ใหม่: ริบบิ้นเรืองแสง + ลูกศรชี้ทาง + แสงวิ่งตามเส้น + ป้ายปลายทาง) =====
    local RunService = game:GetService("RunService")
    local folder
    local gen = {} -- กลุ่ม -> เลขรุ่น (เพิ่มเมื่อล้าง เพื่อหยุดแอนิเมชันของกลุ่มนั้น)
    -- คืนโฟลเดอร์เก็บชิ้นส่วนที่ใช้วาดเส้นทาง และสร้างใหม่หากยังไม่มี
    local function getFolder()
        if folder and folder.Parent then return folder end
        folder = Instance.new("Folder")
        folder.Name = "RVX_PathVis"
        folder.Parent = workspace
        return folder
    end

    -- สร้างชิ้นส่วนสำหรับวาดภาพประกอบตามขนาด ตำแหน่ง สี และรูปทรงที่กำหนด
    local function mk(group, size, cf, color, shape, transp, mat)
        local p = Instance.new("Part")
        p.Name = group
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.CanQuery = false
        p.CastShadow = false
        p.Material = mat or Enum.Material.Neon
        p.Color = color
        p.Transparency = transp or 0.2
        p.Size = size
        if shape then p.Shape = shape end
        p.CFrame = cf
        p.Parent = getFolder()
        return p
    end

    -- ล้างชิ้นส่วนทั้งหมดในกลุ่มที่ระบุ และเพิ่มเลขรุ่นเพื่อหยุดแอนิเมชันของกลุ่มนั้น
    local function clearGroup(group)
        gen[group] = (gen[group] or 0) + 1
        if not (folder and folder.Parent) then return end
        for _, c in ipairs(folder:GetChildren()) do
            if c.Name == group then c:Destroy() end
        end
    end

    -- ล้างภาพประกอบทั้งหมดและหยุดแอนิเมชันทุกกลุ่ม
    function NA.clear()
        for k in pairs(gen) do gen[k] += 1 end
        if folder then pcall(function() folder:ClearAllChildren() end) end
    end

    -- ลบโฟลเดอร์ภาพประกอบทิ้งเมื่อเลิกใช้งาน
    function NA.destroy()
        for k in pairs(gen) do gen[k] += 1 end
        if folder then
            pcall(function() folder:Destroy() end)
            folder = nil
        end
    end

    -- วนแอนิเมชันจนกว่ากลุ่มจะถูกล้าง (เช็คเลขรุ่น)
    local function animate(group, fn)
        local my = gen[group]
        task.spawn(function()
            local t0 = os.clock()
            while gen[group] == my and folder and folder.Parent do
                if not pcall(fn, os.clock() - t0) then break end
                RunService.Heartbeat:Wait()
            end
        end)
    end

    -- ผสมค่าสองค่าด้วยการสอดแทรกเชิงเส้น
    local function mix(a, b, t) return a:Lerp(b, t) end

    -- วาดเส้นทางจากรายการจุดที่กำหนด พร้อมลูกศรชี้ทางและแสงที่เคลื่อนตามเส้น
    local function drawPath(pts, color, group)
        if not NavOpts.ShowPath or #pts == 0 then return end
        clearGroup(group)
        local lift = Vector3.new(0, 0.3, 0)
        local step = #pts > 120 and 2 or 1
        local idx = {}
        for i = 1, #pts, step do idx[#idx + 1] = i end
        if idx[#idx] ~= #pts then idx[#idx + 1] = #pts end

        local P = {}
        for _, i in ipairs(idx) do P[#P + 1] = pts[i] + lift end
        local total = 0
        local cum = { 0 }
        for i = 2, #P do
            total += (P[i] - P[i - 1]).Magnitude
            cum[i] = total
        end
        if total < 0.1 then return end

        local white = Color3.new(1, 1, 1)
        -- เส้นคู่ขนานบาง ๆ ที่ต่อเนื่องเรียบ ไม่มีลูกบอล/ลูกศรต่อข้อ (ดูมินิมอลและลื่นตา)
        for i = 2, #P do
            local a, prev = P[i], P[i - 1]
            local len = (a - prev).Magnitude
            if len > 0.15 then
                local cf = CFrame.lookAt((a + prev) / 2, a)
                local t = cum[i] / total
                local tr = 0.15 + 0.35 * t
                local rail = mix(color, white, 0.3)
                mk(group, Vector3.new(0.12, 0.06, len + 0.05), cf * CFrame.new(-0.32, 0, 0), rail, nil, tr)
                mk(group, Vector3.new(0.12, 0.06, len + 0.05), cf * CFrame.new(0.32, 0, 0), rail, nil, tr)
            end
        end
        -- จุดเริ่มและจุดหมายเท่านั้นที่มีลูกกลม
        mk(group, Vector3.new(0.4, 0.4, 0.4), CFrame.new(P[1]), white, Enum.PartType.Ball, 0.2)
        mk(group, Vector3.new(0.4, 0.4, 0.4), CFrame.new(P[#P]), color, Enum.PartType.Ball, 0.3)

        -- จุดแสงวิ่งตามเส้นทางจากตัวละครไปเป้าหมาย (มีฮาโลรอบ)
        local core = mk(group, Vector3.new(0.7, 0.7, 0.7), CFrame.new(P[1]), white, Enum.PartType.Ball, 0.05)
        local halo = mk(group, Vector3.new(1.8, 1.8, 1.8), CFrame.new(P[1]), color, Enum.PartType.Ball, 0.8)
        local speed = 26
        -- คืนตำแหน่งบนเส้นทาง ณ ระยะสะสมที่กำหนด
        local function at(d)
            for i = 2, #P do
                if d <= cum[i] then
                    local seg = cum[i] - cum[i - 1]
                    return P[i - 1]:Lerp(P[i], seg > 0 and (d - cum[i - 1]) / seg or 0)
                end
            end
            return P[#P]
        end
        animate(group, function(t)
            local d = (t * speed) % (total + 6)
            local pos = at(math.min(d, total))
            local fade = d > total and math.clamp((d - total) / 6, 0, 1) or 0
            core.CFrame = CFrame.new(pos)
            halo.CFrame = CFrame.new(pos)
            core.Transparency = 0.05 + fade * 0.95
            halo.Transparency = 0.8 + fade * 0.2
            halo.Size = Vector3.one * (1.6 + math.sin(t * 8) * 0.25)
        end)
    end

    -- ป้ายปลายทาง: วงแหวนที่พื้นแผ่ขยายเป็นระลอก + แท่งแสงบาง + เพชรหมุนลอย
    local function pillar(pos, color, group, h)
        if not NavOpts.ShowPath then return end
        clearGroup(group)
        h = math.min(h or 10, 12)
        local ground = pos - Vector3.new(0, 2.8, 0)
        pcall(function()
            local rp = RaycastParams.new()
            rp.FilterType = Enum.RaycastFilterType.Exclude
            rp.FilterDescendantsInstances = { getFolder(), Players.LocalPlayer.Character }
            local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), rp)
            if hit then ground = hit.Position end
        end)
        local g = ground + Vector3.new(0, 0.12, 0)
        local flatRot = CFrame.Angles(0, 0, math.pi / 2)
        local white = Color3.new(1, 1, 1)

        -- สร้างวงแหวนทรงกระบอกที่พื้นตามขนาด ความโปร่งใส และสีที่กำหนด
        local function ringPart(d, tr, col)
            return mk(group, Vector3.new(0.1, d, d), CFrame.new(g) * flatRot, col, Enum.PartType.Cylinder, tr)
        end
        local base = ringPart(4.2, 0.55, color)
        local inner = ringPart(1.6, 0.25, white)
        local ripple = ringPart(1, 0.5, color)
        local beam = mk(group, Vector3.new(0.35, h, 0.35), CFrame.new(g + Vector3.new(0, h / 2, 0)), color, nil, 0.7)
        local gem = mk(group, Vector3.new(1.1, 1.1, 1.1), CFrame.new(g + Vector3.new(0, h * 0.45, 0)), white, nil, 0.1)

        animate(group, function(t)
            local k = (t * 0.9) % 1
            local d = 1.5 + k * 7
            ripple.Size = Vector3.new(0.1, d, d)
            ripple.CFrame = CFrame.new(g) * flatRot
            ripple.Transparency = 0.35 + k * 0.65
            base.Transparency = 0.5 + math.sin(t * 3) * 0.08
            local y = g.Y + h * 0.45 + math.sin(t * 2.2) * 0.5
            gem.CFrame = CFrame.new(g.X, y, g.Z) * CFrame.Angles(t * 1.4, t * 2.2, math.rad(45))
            beam.Transparency = 0.7 + math.sin(t * 4) * 0.1
        end)
    end

    -- จุดที่ติดจริง: กากบาท X สีแดงเรืองแสง + จุดกลางเต้นเป็นจังหวะ
    local function markSpot(p)
        if not NavOpts.ShowPath then return end
        local c = p + Vector3.new(0, 0.5, 0)
        local base = CFrame.new(c)
        local x1 = mk("bad", Vector3.new(0.3, 0.12, 2.2), base * CFrame.Angles(0, math.rad(45), 0), RED, nil, 0.1)
        local x2 = mk("bad", Vector3.new(0.3, 0.12, 2.2), base * CFrame.Angles(0, math.rad(-45), 0), RED, nil, 0.1)
        local dot = mk("bad", Vector3.new(0.7, 0.7, 0.7), base, Color3.fromRGB(255, 190, 190), Enum.PartType.Ball, 0.15)
        local my = gen["bad"] or 0
        task.spawn(function()
            local t0 = os.clock()
            while dot.Parent and (gen["bad"] or 0) == my do
                local t = os.clock() - t0
                dot.Size = Vector3.one * (0.6 + math.abs(math.sin(t * 5)) * 0.35)
                x1.Transparency = 0.1 + math.abs(math.sin(t * 5)) * 0.3
                x2.Transparency = x1.Transparency
                RunService.Heartbeat:Wait()
            end
        end)
    end

    -- วาดเส้นทาง Pathfinding ปกติล่วงหน้า (เขียว) ถ้าหาเส้นไม่ได้วาดเส้นแดงตรงไปเป้าหมาย
    function NA.preview(root, goal)
        if not NavOpts.ShowPath then return end
        -- ลองรัศมีตัวละครเหมือนที่ระบบเดินจริงลอง (2 / 1.2 / 2.8 / 3.6) เอาอันแรกที่หาทางได้
        for _, rad in ipairs({ 2, 1.2, 2.8, 3.6 }) do
            local ok, path = pcall(function()
                local p = PathfindingService:CreatePath({
                    AgentRadius = rad, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
                })
                p:ComputeAsync(root.Position, goal)
                return p
            end)
            if ok and path and path.Status == Enum.PathStatus.Success then
                local pts = {}
                for _, w in ipairs(path:GetWaypoints()) do pts[#pts + 1] = w.Position end
                drawPath(pts, GREEN, "pf")
                return
            end
        end
        -- หาทางล่วงหน้าไม่ได้: ไม่วาดเส้นตรงทะลุกำแพง (ของจริงจะวาดตอนระบบเดินคำนวณเส้นทางได้เอง)
        clearGroup("pf")
    end

    -- เส้นทางที่ระบบเดินใช้จริง: ระบบเดินเรียกทุกครั้งที่คำนวณเส้นทางใหม่สำเร็จ -> วาดทับเส้นพรีวิวให้ตรงกับที่เดินจริง
    function NA.live(wps)
        if not NavOpts.ShowPath or type(wps) ~= "table" or #wps < 2 then return end
        local pts = {}
        for _, w in ipairs(wps) do
            pts[#pts + 1] = typeof(w) == "Vector3" and w or w.Position
        end
        drawPath(pts, GREEN, "pf")
    end

    -- ===== ตรวจสิ่งกีดขวางจริง =====
    local BODY = Vector3.new(2.4, 4.0, 2.4)

    -- รวบรวมวัตถุที่ต้องละเว้นในการตรวจชน ได้แก่ โฟลเดอร์ภาพประกอบและตัวละครของผู้เล่นทุกคน
    local function ignoreList()
        local t = { getFolder() }
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character then t[#t + 1] = pl.Character end
        end
        return t
    end

    -- สร้างพารามิเตอร์ Raycast จากรายการที่ละเว้น (กรณีตรวจพื้นจะนับเฉพาะวัตถุที่ชนได้)
    local function newParams(ign, forGround)
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = ign
        if forGround then
            pcall(function() rp.RespectCanCollide = true end)
            pcall(function() rp.IgnoreWater = true end)
        end
        return rp
    end

    -- ชนของแข็งไหม (ใช้ Blockcast ขนาดตัวจริง ข้ามของที่ CanCollide=false และตัวละคร/NPC)
    local function solidHit(origin, vec, ign)
        local list = table.clone(ign)
        local rp = newParams(list, false)
        for _ = 1, 5 do
            local res
            local ok = pcall(function() res = workspace:Blockcast(CFrame.new(origin), BODY, vec, rp) end)
            if not ok then res = workspace:Raycast(origin, vec, rp) end
            if not res then return nil end
            local inst = res.Instance
            local m = inst and inst:FindFirstAncestorOfClass("Model")
            local isChar = m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil
            if inst and inst.CanCollide and not isChar then return res end
            list[#list + 1] = isChar and m or inst
            rp.FilterDescendantsInstances = list
        end
        return nil
    end

    -- ความสูงพื้นที่ (x,z) : ยิงลงจากเหนือจุดอ้างอิง 6 หน่วย ไม่นับพื้นที่ชันเกิน
    local function groundAt(x, z, refY, rp)
        local res = workspace:Raycast(Vector3.new(x, refY + 6, z), Vector3.new(0, -30, 0), rp)
        if res and res.Normal.Y > 0.55 then return res.Position.Y end
        return nil
    end

    -- ===== A* บนกริด =====
    local DIRS = {
        { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 },
        { 1, 1, 1.4142 }, { 1, -1, 1.4142 }, { -1, 1, 1.4142 }, { -1, -1, 1.4142 },
    }

    local Heap = {}
    Heap.__index = Heap
    -- สร้างกองลำดับความสำคัญ (Min-Heap) ว่าง สำหรับอัลกอริทึม A*
    local function newHeap() return setmetatable({ n = 0, a = {} }, Heap) end
    -- เพิ่มสมาชิกเข้ากองและจัดลำดับขึ้นตามค่า
    function Heap:push(e)
        self.n += 1
        local a, i = self.a, self.n
        a[i] = e
        while i > 1 do
            local p = math.floor(i / 2)
            if a[p].f <= a[i].f then break end
            a[p], a[i] = a[i], a[p]
            i = p
        end
    end
    -- นำสมาชิกที่มีค่าต่ำสุดออกจากกองและจัดลำดับใหม่
    function Heap:pop()
        local a = self.a
        local top = a[1]
        if not top then return nil end
        local last = a[self.n]
        a[self.n] = nil
        self.n -= 1
        if self.n > 0 then
            a[1] = last
            local i, n = 1, self.n
            while true do
                local l, r, s = i * 2, i * 2 + 1, i
                if l <= n and a[l].f < a[s].f then s = l end
                if r <= n and a[r].f < a[s].f then s = r end
                if s == i then break end
                a[s], a[i] = a[i], a[s]
                i = s
            end
        end
        return top
    end

    -- คืน: เส้นทาง (ตำแหน่งที่พื้น), ถึงเป้าหมายจริงไหม, จำนวนช่องที่ตรวจ  / nil ถ้าวางไม่ได้
    -- กริดอิงตำแหน่งเริ่ม ช่อง 3 หน่วย (4 ถ้าไกลเกิน 120) ตรวจทุกขอบด้วยการกวาดขนาดตัวจริง
    -- bad = จุดที่เคยติดจริง (เลี่ยงรัศมี 3.5 หน่วย)
    function NA.plan(startPos, goal, tol, isDone, bad)
        local ign = ignoreList()
        local gRP = newParams(ign, true)
        local dist = flat(startPos, goal)
        local cs = dist > 120 and 4 or 3
        local pad = math.clamp(dist * 0.8, 50, 150)
        local ox, oz = startPos.X, startPos.Z
        local iMin = math.floor((math.min(ox, goal.X) - pad - ox) / cs)
        local iMax = math.ceil((math.max(ox, goal.X) + pad - ox) / cs)
        local jMin = math.floor((math.min(oz, goal.Z) - pad - oz) / cs)
        local jMax = math.ceil((math.max(oz, goal.Z) + pad - oz) / cs)
        local goalTol = math.max(tol or 2, cs * 0.8)

        -- สร้างรหัสเฉพาะของช่องกริดจากดัชนี (i, j)
        local function key(i, j) return (i + 20000) * 40000 + (j + 20000) end
        -- แปลงดัชนีกริดแนว X เป็นพิกัดโลก
        local function cx(i) return ox + i * cs end
        -- แปลงดัชนีกริดแนว Z เป็นพิกัดโลก
        local function cz(j) return oz + j * cs end
        -- ตรวจว่าพิกัดอยู่ใกล้จุดที่เคยติดหรือไม่
        local function isBad(x, z)
            for _, b in ipairs(bad) do
                if flat(b.p, Vector3.new(x, 0, z)) < 3.5 then return true end
            end
            return false
        end

        local sy = groundAt(ox, oz, startPos.Y, gRP) or (startPos.Y - 3)
        local nodes, gcache, heap = {}, {}, newHeap()
        local start = { i = 0, j = 0, y = sy, g = 0, closed = false }
        nodes[key(0, 0)] = start
        heap:push({ f = flat(startPos, goal), n = start })
        local best, bestH = start, flat(startPos, goal)
        local found
        local expanded, evals = 0, 0
        local tStart = os.clock()
        local slice = os.clock() -- [FAST-PLAN] ยอมให้คำนวณต่อเนื่องได้ทีละ ~6ms แล้วค่อยพักเฟรม (เดิมพักทุก 40 ช่อง ทำให้ใช้เวลาหลายวินาทีตัวละครยืนนิ่ง)

        while heap.n > 0 and expanded < 4500 and os.clock() - tStart < 6 do
            if not alive() then return nil end
            local e = heap:pop()
            local cur = e.n
            if not cur.closed then
                cur.closed = true
                expanded += 1
                local px, pz = cx(cur.i), cz(cur.j)
                local hip = Vector3.new(px, cur.y + 3, pz)
                local hd = flat(hip, goal)
                if (isDone and isDone(hip)) or hd <= goalTol then
                    found = cur
                    break
                end
                if hd < bestH then best, bestH = cur, hd end
                for _, d in ipairs(DIRS) do
                    local ni, nj = cur.i + d[1], cur.j + d[2]
                    if ni >= iMin and ni <= iMax and nj >= jMin and nj <= jMax then
                        local nk = key(ni, nj)
                        local nn = nodes[nk]
                        if not (nn and nn.closed) then
                            local nx, nz = cx(ni), cz(nj)
                            if not isBad(nx, nz) then
                                local ny = gcache[nk]
                                if ny == nil then
                                    ny = groundAt(nx, nz, cur.y, gRP) or false
                                    gcache[nk] = ny
                                end
                                if ny and math.abs(ny - cur.y) <= 3 then
                                    evals += 1
                                    if os.clock() - slice > 0.006 then
                                        task.wait()
                                        slice = os.clock()
                                        if not alive() then return nil end
                                    end
                                    local base = math.max(cur.y, ny) + 3
                                    local hit = solidHit(Vector3.new(px, base, pz), Vector3.new(nx - px, 0, nz - pz), ign)
                                    if not hit then
                                        local ng = cur.g + d[3] * cs + math.abs(ny - cur.y) * 0.6
                                        if not nn then
                                            nn = { i = ni, j = nj, y = ny, g = math.huge, closed = false }
                                            nodes[nk] = nn
                                        end
                                        if ng < nn.g then
                                            nn.g, nn.parent = ng, cur
                                            heap:push({ f = ng + flat(Vector3.new(nx, 0, nz), goal), n = nn })
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        local endNode = found or best
        if endNode == start then return nil, false, expanded end
        local pts = {}
        local n = endNode
        while n do
            pts[#pts + 1] = Vector3.new(cx(n.i), n.y, cz(n.j))
            n = n.parent
        end
        for a = 1, math.floor(#pts / 2) do pts[a], pts[#pts - a + 1] = pts[#pts - a + 1], pts[a] end

        -- ลดจุด: ข้ามไปจุดไกลสุด (ไม่เกิน 12 จุดข้างหน้า) ที่เดินตรงถึงได้จริง พื้นเสมอ ไม่ชนอะไร
        local function lineFree(a, b)
            if math.abs(a.Y - b.Y) > 1.2 then return false end
            local len = flat(a, b)
            local steps = math.ceil(len / 3)
            for k = 1, steps - 1 do
                local t = k / steps
                local gy = groundAt(a.X + (b.X - a.X) * t, a.Z + (b.Z - a.Z) * t, a.Y, gRP)
                if not gy or math.abs(gy - a.Y) > 1.6 then return false end
            end
            return solidHit(Vector3.new(a.X, a.Y + 3, a.Z), Vector3.new(b.X - a.X, 0, b.Z - a.Z), ign) == nil
        end
        local out = { pts[1] }
        local i, checks = 1, 0
        while i < #pts do
            local j = math.min(#pts, i + 12)
            while j > i + 1 do
                checks += 1
                if os.clock() - slice > 0.006 then task.wait() slice = os.clock() end
                if lineFree(pts[i], pts[j]) then break end
                j -= 1
            end
            out[#out + 1] = pts[j]
            i = j
        end
        return out, found ~= nil, expanded
    end

    -- เดินตามจุดของกริด: "ok" ถึงแล้ว / "replan" ติดจริง (ทำเครื่องหมายแดงไว้แล้ว) / "end" หมดเส้นแต่ยังไม่ถึงระยะ / "fail"
    function NA.follow(wps, goal, tol, isDone, deadline, bad)
        -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
        local function reached(pos)
            if isDone then return isDone(pos) end
            return flat(pos, goal) <= tol
        end
        for idx = 2, #wps do
            local wp = wps[idx]
            local lastP, lastT, stuckN, wt = nil, os.clock(), 0, os.clock()
            while alive() and os.clock() < deadline do
                local hum, root = getChar()
                if not hum then return "fail" end
                local pos = root.Position
                if reached(pos) then return "ok" end
                local d = flat(pos, wp)
                if d <= (idx == #wps and 1.2 or 2.2) then break end
                if deps.sprint then pcall(deps.sprint, flat(pos, goal)) end
                hum:MoveTo(Vector3.new(wp.X, wp.Y + 3, wp.Z))
                if deps.autoJump then pcall(deps.autoJump, hum, root, wp) end
                local now = os.clock()
                -- บันทึกจุดที่ติดจริงลงรายการ bad และทำเครื่องหมายบนภาพประกอบ
                local function blockedHere()
                    local v = Vector3.new(wp.X - pos.X, 0, wp.Z - pos.Z)
                    local ahead = v.Magnitude > 0.1 and (pos + v.Unit * 2.6) or pos
                    bad[#bad + 1] = { p = ahead }
                    markSpot(ahead - Vector3.new(0, 3, 0))
                end
                if now - lastT > 0.5 then
                    if lastP and flat(pos, lastP) < 0.3 then
                        stuckN += 1
                        if stuckN == 1 then
                            hum.Jump = true
                        else
                            log("grid", "ติดระหว่างเดินตามกริด -> ทำเครื่องหมาย + วางใหม่", string.format("(%.0f,%.0f)", pos.X, pos.Z))
                            blockedHere()
                            return "replan"
                        end
                    else
                        stuckN = 0
                    end
                    lastP, lastT = pos, now
                end
                if now - wt > 5 then
                    log("grid", "ไปจุดนี้ไม่คืบหน้า -> วางใหม่")
                    blockedHere()
                    return "replan"
                end
                task.wait(0.05)
            end
            if not alive() or os.clock() >= deadline then break end
        end
        local _, root = getChar()
        if root and reached(root.Position) then return "ok" end
        return "end"
    end

    -- ติดมุม/ชิดกำแพง: เดินออกไปทางที่โล่งที่สุดก่อน (ไม่ดันเข้ากำแพงซ้ำ) แล้วค่อยวางเส้นทาง
    function NA.escape(goal)
        local hum, root = getChar()
        if not hum then return false end
        local dir, free = bestOpenDirection(root, goal, 12)
        if not dir then
            log("escape", "ไม่เจอทิศโล่งเลย")
            return false
        end
        local dist = math.clamp((free or 6) - 2, 3, 9)
        local p0 = root.Position
        local tgt = p0 + dir * dist
        log("escape", "ติดมุม -> เดินออกทางโล่ง", string.format("ทิศ(%.1f,%.1f) ระยะ %.1f", dir.X, dir.Z, dist))
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 1.8 do
            local h, r = getChar()
            if not h then return false end
            if flat(r.Position, tgt) < 1.5 then break end
            h:MoveTo(tgt)
            task.wait(0.05)
        end
        local _, r2 = getChar()
        return r2 ~= nil and flat(r2.Position, p0) > 1.5
    end

    -- เดินไปยังเป้าหมายด้วยแผนสำรองแบบกริด โดยวางแผนใหม่ได้สูงสุด 4 รอบภายในเวลาที่กำหนด
    function NA.walk(goal, tol, budget, isDone)
        local deadline = os.clock() + budget
        local bad = {}
        -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
        local function reached(pos)
            if isDone then return isDone(pos) end
            return flat(pos, goal) <= tol
        end
        for attempt = 1, 4 do
            if not alive() or os.clock() >= deadline then break end
            local hum, root = getChar()
            if not hum then return false end
            if reached(root.Position) then return true end
            if cornerBlocked(root) >= 3 then
                NA.escape(goal)
                local h2, r2 = getChar()
                if not h2 then return false end
                root = r2
            end
            local wps, found, expanded = NA.plan(root.Position, goal, tol, isDone, bad)
            if not wps or #wps < 2 then
                log("grid", "วางเส้นทางกริดไม่ได้", "ครั้งที่", attempt)
                -- ลองออกจากจุดที่ติดก่อนแล้ววางใหม่ (ถ้าขยับได้)
                if attempt < 4 and NA.escape(goal) then continue end
                return false
            end
            log("grid", "วางเส้นทางแล้ว จุด", #wps, "ช่องที่ตรวจ", expanded,
                found and "ถึงเป้าหมายได้" or "ไปได้ใกล้สุดเท่านี้", "ครั้งที่", attempt)
            drawPath(wps, ORANGE, "grid")
            local r = NA.follow(wps, goal, tol, isDone, deadline, bad)
            if r == "ok" then return true end
            if r == "fail" then return false end
            if r == "end" then
                local ts = os.clock()
                while alive() and os.clock() - ts < 1.5 do
                    local h, r2 = getChar()
                    if not h then return false end
                    if reached(r2.Position) then return true end
                    h:MoveTo(goal)
                    task.wait(0.1)
                end
                local _, r3 = getChar()
                return r3 ~= nil and reached(r3.Position)
            end
        end
        return false
    end

    -- ครอบ navigate เดิม: วาดเส้นล่วงหน้า -> ให้ Pathfinding เดินก่อน (มีตัวจับเดินวน/ติดที่เดิม) -> ถ้าติดใช้แผนสำรองกริด
    function NA.wrap(navPF)
        return function(goal, tol, timeout, assist, isDone)
            tol = tol or 2
            timeout = timeout or 40
            NA.token = (NA.token or 0) + 1
            local myTok = NA.token
            -- ล้มเหลว: คงเส้น/แท่งปลายทางไว้ให้ดูสักครู่ (6 วิ) ไม่ให้หายวับ ถ้าไม่มีการเดินรอบใหม่มาทับค่อยล้าง
            local function lingerClear()
                task.delay(6, function()
                    if NA.token == myTok then NA.clear() end
                end)
            end
            local _, root0 = getChar()
            if not root0 then return navPF(goal, tol, timeout, assist, isDone) end
            local gridOn = NavOpts.GridFallback and timeout >= 8
            local t0 = os.clock()

            if NavOpts.ShowPath then
                NA.clear()
                pillar(goal, YELLOW, "goal", 10)
                NA.preview(root0, goal)
                if timeout >= 30 then task.wait(0.8) end
            end

            -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
            local function reached(pos)
                if isDone then return isDone(pos) end
                return flat(pos, goal) <= tol
            end

            -- [NAV-PRO] ระบบนำทางใหม่ทำก่อน (ตามเส้นเป๊ะ/ห่างกำแพง/กระโดดเมื่อติด/กันวน) ถ้าไม่สำเร็จค่อยใช้ระบบเดิมต่อ (ไม่ทะลุ)
            local proErr = false
            if RVXNAV.Enabled then
                local rN = RVXNAV.go({
                    goal = goal, tol = tol, timeout = timeout * 0.7, isDone = isDone,
                    alive = alive, getChar = getChar, log = log,
                    sprint = deps.sprint, stop = deps.stop,
                    draw = function(w) NA.live(w) end,
                })
                if rN == true then NA.clear() return true end
                if not alive() then NA.clear() return false end
                local _, rr = getChar()
                if rr and reached(rr.Position) then NA.clear() return true end
                proErr = (rN == "error")
                log("nav-assist", "NAV-PRO ไม่สำเร็จ ->", tostring(rN), (RVXNAV.OnlyPro and gridOn and not proErr) and "ไปแผนสำรองกริดที่ใช้ร่วมกัน" or "ใช้ระบบเดิมต่อ")
                timeout = math.max(6, timeout - (os.clock() - t0))
                t0 = os.clock()
            end

            -- ตอนเริ่มเดินแล้วชิดมุมอยู่ -> ออกจากมุมก่อน ไม่ให้ Pathfinding ดันกำแพงตั้งแต่ต้น
            if gridOn and cornerBlocked(root0) >= 3 then NA.escape(goal) end

            local bail, why = false, nil
            NavHitStamp = 0
            local pfIsDone = isDone
            if gridOn then
                local samples, lastS = {}, 0
                local hitP, hitT = nil, 0
                local startT = os.clock()
                local bestD, bestT = flat(root0.Position, goal), startT
                -- ตัดสินว่าควรหยุดเดินด้วย Pathfinding หรือไม่ (ถึงเป้าหมาย ชน หรือไม่คืบหน้า) เพื่อสลับไปใช้แผนสำรอง
                pfIsDone = function(pos)
                    if reached(pos) then return true end
                    local now = os.clock()
                    -- ชนตามที่ระบบเดินรายงาน (ติด/หลบสิ่งกีดขวาง/เดินวน) -> สลับทันที
                    if NavHitStamp > startT then
                        bail, why = true, "เดินชน"
                        return true
                    end
                    if now - startT < 1.0 then return false end
                    -- เดินชน: สั่งเดินอยู่ (MoveDirection) แต่ตัวไม่ขยับ ~1.2 วิ -> สลับแผนสำรองกริดทันที
                    local hC, rC = getChar()
                    if hC and rC then
                        if hC.MoveDirection.Magnitude > 0.1 then
                            if not hitP or flat(rC.Position, hitP) > 1.5 then
                                hitP, hitT = rC.Position, now
                            elseif now - hitT >= 1.0 then
                                bail, why = true, "เดินชน"
                                return true
                            end
                        else
                            hitP = nil
                        end
                    end
                    if now - lastS < 0.2 then return false end
                    lastS = now
                    samples[#samples + 1] = { now, pos }
                    while #samples > 1 and now - samples[1][1] > 5 do table.remove(samples, 1) end
                    -- ติดที่เดิม: 4 วิที่ผ่านมาตัวละครอยู่ในกรอบไม่ถึง 4.5 หน่วย
                    if now - samples[1][1] >= 4 then
                        local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
                        for _, s in ipairs(samples) do
                            x0, x1 = math.min(x0, s[2].X), math.max(x1, s[2].X)
                            z0, z1 = math.min(z0, s[2].Z), math.max(z1, s[2].Z)
                        end
                        if math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) < 4.5 then
                            bail, why = true, "ติดอยู่จุดเดิม"
                            return true
                        end
                    end
                    -- เดินวนไกล ๆ แต่ 12 วิไม่เข้าใกล้เป้าหมายขึ้นเลย
                    local d = flat(pos, goal)
                    if d < bestD - 3 then bestD, bestT = d, now end
                    if now - bestT > 12 then
                        bail, why = true, "ไม่เข้าใกล้เป้าหมาย"
                        return true
                    end
                    return false
                end
            end

            local pfTimeout = timeout
            if gridOn then pfTimeout = math.min(timeout, timeout >= 30 and 22 or timeout * 0.55) end
            -- [ONE-NAV] ทุกงานใช้ NAV-PRO ตัวเดียว: NAV-PRO ล้มเหลวแล้ว (ไม่ใช่ error) ข้ามระบบเดินเก่าของงานนั้น ไปแผนสำรองกริดเลย
            local skipLegacy = RVXNAV.Enabled and RVXNAV.OnlyPro and gridOn and not proErr and not bail
            local ok = false
            if not skipLegacy then ok = navPF(goal, tol, pfTimeout, assist, pfIsDone) end
            if ok and not bail then
                NA.clear()
                return true
            end
            if not alive() then
                NA.clear()
                return false
            end
            if gridOn then
                local _, r = getChar()
                if r and reached(r.Position) then
                    NA.clear()
                    return true
                end
                log("nav-assist", bail and ("Pathfinding " .. tostring(why) .. " -> ใช้แผนสำรองกริด") or "Pathfinding ไม่สำเร็จ -> ใช้แผนสำรองกริด")
                if r then markSpot(r.Position - Vector3.new(0, 3, 0)) end
                if deps.stop then pcall(deps.stop) end
                local left = math.clamp(timeout - (os.clock() - t0), 6, 40)
                local ok2 = NA.walk(goal, tol, left, isDone)
                if ok2 then
                    NA.clear()
                else
                    local _, rf = getChar()
                    log("nav-assist", "เดินไม่ถึงเป้าหมาย (ทั้ง Pathfinding และกริด) เหลือ",
                        rf and string.format("%.1f", flat(rf.Position, goal)) or "?")
                    lingerClear()
                end
                return ok2
            end
            if ok then
                NA.clear()
            else
                local _, rf = getChar()
                log("nav-assist", "เดินไม่ถึงเป้าหมาย (Pathfinding) เหลือ",
                    rf and string.format("%.1f", flat(rf.Position, goal)) or "?")
                lingerClear()
            end
            return ok
        end
    end

    return NA
end

-- ============================================================
-- ออโต้ช่าง (Mechanic) : engine ทำงานเบื้องหลัง ควบคุมจากสวิตช์ใน UI
-- deps.on(key)   -> true เมื่อสวิตช์ใน UI เปิดอยู่ (รวม MasterOn)
-- deps.turnOff() -> ปิดสวิตช์ MechFarm ใน UI (ใช้ตอนหยุดเอง เช่น ครบจำนวน / พลาดติดกัน)
-- ============================================================
-- สร้างเอนจินออโต้ฟาร์มงานช่างซ่อมรถ ควบคุมการเดิน การสมัครงาน และมินิเกม
local function CreateMechanicEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local PathfindingService = game:GetService("PathfindingService")
    local RunService = game:GetService("RunService")
    local GuiService = game:GetService("GuiService")
    local VIM
    do
        local ok, svc = pcall(function() return game:GetService("VirtualInputManager") end)
        if ok then VIM = svc end
    end
    local lp = Players.LocalPlayer
    local on, turnOff = deps.on, deps.turnOff

    local CFG = {
        LogFile = "mechanic_auto_log.txt",
        AutoHire = true,
        WalkToNpc = true,
        CollectEveryJobs = 3,
        MaxJobs = 0,
        MaxFails = 6,
        NpcFallbackPos = Vector3.new(1920.69, 3.91, -1039.82),
        NoclipToNpc = false,
        Sprint = true,
        SprintKey = Enum.KeyCode.LeftShift,
        SprintMinDist = 12,
        StaminaMin = 0.55,
        StaminaResume = 0.8,
        StaminaFullPx = 256,
        SprintBudget = 25,
        RecoverRate = 1.5,
    }
    local SITE_KEY = { EngineSite = "MechEngine", OilSite = "MechOil", WheelSite = "MechWheel", Sweep1Site = "MechSweep" }

    local statusText = "พร้อมใช้งาน"
    local running = true
    local manual = false   -- กดสมัครงานจากปุ่มใน UI (ทำได้แม้สวิตช์ฟาร์มปิด)
    local ready = false    -- instance ของเกมโหลดครบแล้ว
    local mech, MiniGame, MiniGameDone, gui, mgui, carRoot
    local state = {
        employed = false,
        earnings = 0, jobs = 0,
        miniCount = 0, miniSite = nil, miniDone = 0, triggered = 0,
        openGui = nil,
        zoneWarn = false,
        lastNotif = "",
    }
    -- ตรวจว่าระบบยังทำงานอยู่ (เปิดออโต้หรือถูกสั่งด้วยตนเอง)
    local function alive() return running and (manual or on("MechFarm")) end

    pcall(writefile, CFG.LogFile, "")
    -- บันทึกข้อความลงล็อก และแจ้ง NavAssist เมื่อระบบเดินรายงานว่าติดหรือเดินวน
    local function log(...)
        local a = table.pack(...)
        -- [HIT-HOOK] ระบบเดินรายงานว่าติด/หลบสิ่งกีดขวาง -> บอก NavAssist ให้สลับแผนสำรองทันที
        if (a[1] == "nav" or a[1] == "nav2") and type(a[2]) == "string"
            and (a[2]:find("ติด", 1, true) or a[2]:find("หลบ", 1, true) or a[2]:find("เดินวน", 1, true) or a[2]:find("ไม่คืบหน้า", 1, true)) then
            NavHitStamp = os.clock()
        end
        local p = {}
        for i = 1, a.n do p[i] = tostring(a[i]) end
        local line = string.format("[%0.1f] %s", os.clock(), table.concat(p, " | "))
        if appendfile then pcall(appendfile, CFG.LogFile, line .. "\n") end
    end

    -- ===== ตัวช่วย =====
    -- รอจนเงื่อนไขเป็นจริงหรือหมดเวลา คืน true เมื่อเงื่อนไขสำเร็จ
    local function waitFor(cond, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if not alive() then return false end
            if cond() then return true end
            task.wait(0.05)
        end
        return false
    end

    -- เรียกใช้การเชื่อมต่อทั้งหมดของสัญญาณที่กำหนด เพื่อจำลองการกดปุ่ม
    local function fire(signal)
        if not getconnections then return false end
        local n = 0
        for _, c in ipairs(getconnections(signal)) do
            pcall(function() c:Fire() end)
            n += 1
        end
        return n > 0
    end

    -- คืนตำแหน่งในโลกของวัตถุ (Part, Attachment หรือ Model)
    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then return inst:GetPivot().Position end
    end

    -- คืนตำแหน่งของ ProximityPrompt จากวัตถุแม่
    local function promptPos(p)
        return posOf(p.Parent) or posOf(p:FindFirstAncestorOfClass("Model"))
    end

    -- คืน Humanoid และ HumanoidRootPart ของตัวละครที่ยังมีชีวิต
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end

    -- คำนวณระยะห่างบนระนาบแนวราบ
    local function flatDist(a, b)
        return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
    end

    -- ===== ทะลุแมพ =====
    -- ปิด CanCollide + CanTouch ทุกชิ้นของตัวละครทุกเฟรม (Stepped + Heartbeat กัน Humanoid เปิดคืน)
    local noclipConns = {}
    -- ปิดการชนและการสัมผัสของทุกชิ้นส่วนในตัวละคร
    local function applyNoclip()
        local c = lp.Character
        if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanCollide = false
                p.CanTouch = false
            end
        end
    end
    -- เปิดหรือปิดโหมดทะลุสิ่งกีดขวางของตัวละคร
    local function setNoclip(on)
        if on and #noclipConns == 0 then
            applyNoclip()
            noclipConns[1] = RunService.Stepped:Connect(applyNoclip)
            noclipConns[2] = RunService.Heartbeat:Connect(applyNoclip)
        elseif not on and #noclipConns > 0 then
            for _, c in ipairs(noclipConns) do c:Disconnect() end
            noclipConns = {}
            local c = lp.Character
            if c then
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") then p.CanTouch = true end
                end
            end
        end
    end
    -- ตรวจว่าโหมดทะลุสิ่งกีดขวางเปิดอยู่หรือไม่
    local function isNoclip() return #noclipConns > 0 end

    -- ===== วิ่ง + หลอดกำลัง =====
    local staminaBar, staminaBox
    local lastScan = -100
    -- ค้นหา GUI หลอดกำลังของเกม (สแกนไม่ถี่กว่าทุก 5 วินาที)
    local function findStaminaBar()
        if staminaBar and staminaBar.Parent then return staminaBar end
        if os.clock() - lastScan < 5 then return nil end
        lastScan = os.clock()
        for _, d in ipairs(gui:GetDescendants()) do
            if d.Name == "StaminaBar" and d:IsA("GuiObject") then
                staminaBar = d
                staminaBox = gui:FindFirstChild("StaminaContainer", true)
                log("stamina", "พบหลอด", d:GetFullName())
                return d
            end
        end
        log("stamina", "ไม่พบ StaminaBar ใช้โมเดลสำรองตามเวลา")
    end

    local sprintUsed, sprintKeyDown, sprintLogs, triedKeypress = 0, false, 0, false

    -- คืนค่าหลอดกำลังเป็นสัดส่วน 0 ถึง 1
    local function stamina()
        local bar = findStaminaBar()
        if bar then
            local full = CFG.StaminaFullPx
            if staminaBox and staminaBox.AbsoluteSize.X > 10 then full = staminaBox.AbsoluteSize.X - 4 end
            return math.clamp(bar.AbsoluteSize.X / full, 0, 1)
        end
        return 1 - math.clamp(sprintUsed / CFG.SprintBudget, 0, 1)
    end

    RunService.Heartbeat:Connect(function(dt)
        if sprintKeyDown then
            sprintUsed += dt
        else
            sprintUsed = math.max(0, sprintUsed - dt * CFG.RecoverRate)
        end
    end)

    -- กดหรือปล่อยปุ่มวิ่งของเกม
    local function sprintSet(on)
        if on == sprintKeyDown then return end
        sprintKeyDown = on
        local sent = false
        if VIM then
            sent = pcall(function() VIM:SendKeyEvent(on, CFG.SprintKey, false, game) end)
        end
        if (not sent or triedKeypress) and keypress and CFG.SprintKey == Enum.KeyCode.LeftShift then
            pcall(on and keypress or keyrelease, 0xA0)
        end
        if on and sprintLogs < 4 then
            sprintLogs += 1
            task.delay(0.8, function()
                local h = getChar()
                if h and sprintKeyDown then
                    log("sprint", "WalkSpeed", h.WalkSpeed, "stamina", string.format("%.2f", stamina()))
                    if h.WalkSpeed < 12 and keypress and not triedKeypress and CFG.SprintKey == Enum.KeyCode.LeftShift then
                        triedKeypress = true
                        log("sprint", "VIM ไม่ได้ผล ลอง keypress")
                        pcall(keypress, 0xA0)
                    end
                end
            end)
        end
    end

    local sprintOK = true
    -- ควบคุมการวิ่งตามระยะทางและหลอดกำลัง โดยเปลี่ยนเป็นเดินเมื่อหลอดต่ำ
    local function sprintGuard(dist)
        if not CFG.Sprint or dist < CFG.SprintMinDist then sprintSet(false) return end
        local s = stamina()
        if sprintOK and s <= CFG.StaminaMin then
            sprintOK = false
            log("sprint", "หลอดต่ำ -> เดินแทน", string.format("%.2f", s))
        elseif not sprintOK and s >= CFG.StaminaResume then
            sprintOK = true
            log("sprint", "หลอดฟื้น -> วิ่งต่อ", string.format("%.2f", s))
        end
        sprintSet(sprintOK)
    end

    -- ทะลุด้วยฟิสิกส์ปกติ: ปิดการชนที่ตัวละคร แล้วสั่ง Humanoid เดินตรงไป (เซิร์ฟเวอร์เห็นเป็นการเคลื่อนที่ธรรมดา ไม่ใช่การวาป)
    -- ถ้าโดนเซิร์ฟเวอร์ดึงกลับ (ตำแหน่งกระโดดถอยหลัง) -> log พิกัด แล้วเลิกทะลุ ใช้ Pathfinding แทนตั้งแต่ครั้งต่อไป
    local banded = 0
    -- เดินตรงไปยังเป้าหมายแบบทะลุสิ่งกีดขวาง
    local function walkStraight(goal, tol, timeout)
        tol = tol or 2
        local h0, r0 = getChar()
        if not h0 then return false end
        log("walk", "ทะลุตรงไป", string.format("(%.0f,%.0f)->(%.0f,%.0f)", r0.Position.X, r0.Position.Z, goal.X, goal.Z),
            "ระยะ", string.format("%.1f", flatDist(r0.Position, goal)))
        local t0, lastTrace = os.clock(), os.clock()
        local prev = r0.Position
        local chkPos, chkT = r0.Position, os.clock()
        local bounced = false
        while alive() and os.clock() - t0 < (timeout or 25) do
            local h, root = getChar()
            if not h then break end
            local pos = root.Position
            -- ตรวจโดนดึงกลับ: ตำแหน่งกระโดดไกลในเฟรมเดียว และห่างเป้าหมายมากขึ้น
            if (pos - prev).Magnitude > 7 and flatDist(pos, goal) > flatDist(prev, goal) + 5 then
                banded += 1
                bounced = true
                log("rubberband", "โดนดึงกลับ จาก", string.format("(%.1f,%.1f,%.1f)", prev.X, prev.Y, prev.Z),
                    "เป็น", string.format("(%.1f,%.1f,%.1f)", pos.X, pos.Y, pos.Z), "ครั้งที่", banded)
                break
            end
            prev = pos
            local d = flatDist(pos, goal)
            if d <= tol then break end
            sprintGuard(d)
            h:MoveTo(Vector3.new(goal.X, pos.Y, goal.Z))
            if os.clock() - lastTrace > 1 then
                lastTrace = os.clock()
                log("trace", string.format("(%.1f,%.1f,%.1f)", pos.X, pos.Y, pos.Z), "เหลือ", string.format("%.1f", d))
            end
            if os.clock() - chkT > 1.5 then
                if flatDist(pos, chkPos) < 1 then
                    log("walk", "ไม่ขยับ", string.format("(%.0f,%.0f)", pos.X, pos.Z))
                    h.Jump = true
                end
                chkPos, chkT = pos, os.clock()
            end
            task.wait()
        end
        sprintSet(false)
        if bounced and banded >= 2 then
            log("walk", "โดนดึงกลับซ้ำ -> เลิกทะลุ ใช้ Pathfinding แทน")
            setNoclip(false)
        end
        local _, root = getChar()
        local ok = root ~= nil and flatDist(root.Position, goal) <= tol
        log("walk", "ถึงจุด", ok, root and string.format("เหลือ %.1f", flatDist(root.Position, goal)) or "")
        return ok
    end

    -- ตรวจว่าควรใช้โหมดทะลุหรือไม่ (เปิดอยู่และตัวนับ banded ยังไม่ถึงเกณฑ์)
    local function useNoclip() return false end -- [NAV-PRO] ห้ามเดินทะลุ: เดินด้วย Pathfinding จริงเท่านั้น

    -- ===== นำทาง: วิ่งตามเส้นทางสั้นที่สุด (Pathfinding) + หลบสิ่งกีดขวางเอง =====
    -- ถูกขวาง/ติด -> กระโดด + ก้าวหลบข้าง + คำนวณเส้นทางใหม่ (เปลี่ยนขนาดตัวทุกครั้งที่ลองใหม่)
    local AGENT_RADII = { 2, 1.2, 3 }

    -- สร้างพารามิเตอร์ Raycast ที่ละเว้นตัวละครของผู้เล่น
    local function rayParams()
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        return rp
    end

    -- ไม่มีเส้นทาง: เดินเข้าหาเป้าหมายโดยยิงเรย์ดูข้างหน้า ถ้ามีของขวางเบนไปทางที่โล่ง
    local function steerTo(goal, tol, secs)
        local t0 = os.clock()
        local rp = rayParams()
        while alive() and os.clock() - t0 < secs do
            local hum, root = getChar()
            if not hum then return end
            local d = flatDist(root.Position, goal)
            if d <= tol then return end
            sprintGuard(d)
            local dir = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Unit
            local origin = root.Position - Vector3.new(0, 1, 0)
            local chosen = dir
            for _, ang in ipairs({ 0, 40, -40, 80, -80, 130, -130 }) do
                local rot = CFrame.Angles(0, math.rad(ang), 0)
                local try = rot:VectorToWorldSpace(dir)
                if not workspace:Raycast(origin, try * 5, rp) then chosen = try break end
            end
            hum:MoveTo(root.Position + chosen * 6)
            task.wait(0.1)
        end
    end

    -- กระโดดข้ามของเตี้ย ๆ (แม่แรง ยาง โต๊ะ): เรย์ระดับเท้าชนแต่ระดับหัวโล่ง -> กระโดด (เช็ค 3 ทิศข้างหน้า)
    local lastJump = 0
    -- กระโดดอัตโนมัติเมื่อตรวจพบสิ่งกีดขวางด้านหน้า (เว้นระยะอย่างน้อย 0.5 วินาที)
    local function autoJump(hum, r, toward)
        if os.clock() - lastJump < 0.5 then return end
        local md = hum.MoveDirection
        local dir
        if md.Magnitude > 0.1 then
            dir = Vector3.new(md.X, 0, md.Z).Unit
        elseif toward then
            local v = Vector3.new(toward.X - r.Position.X, 0, toward.Z - r.Position.Z)
            if v.Magnitude > 0.1 then dir = v.Unit end
        end
        if not dir then return end
        local rp = rayParams()
        local lowO = r.Position - Vector3.new(0, 2.2, 0)
        local highO = r.Position + Vector3.new(0, 2.5, 0)
        for _, ang in ipairs({ 0, 25, -25 }) do
            local dv = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(dir)
            if workspace:Raycast(lowO, dv * 3.5, rp) and not workspace:Raycast(highO, dv * 3.5, rp) then
                hum.Jump = true
                lastJump = os.clock()
                return
            end
        end
    end

    -- แกะตัวละครออกจากของที่ติด: เลือกทิศที่โล่ง (ซ้าย/ขวา/ถอยหลัง) แล้วถอยออกไป ยิ่งติดซ้ำยิ่งถอยไกล
    local function unstick(hum, r, toward, level)
        local rp = rayParams()
        local d = Vector3.new(toward.X - r.Position.X, 0, toward.Z - r.Position.Z)
        d = d.Magnitude > 0.1 and d.Unit or r.CFrame.LookVector
        local right = Vector3.new(-d.Z, 0, d.X)
        local dist = level >= 4 and 7 or (level >= 3 and 5.5 or 4)
        local cands = { right, -right, -d, (right - d).Unit, (-right - d).Unit }
        if math.random() < 0.5 then cands[1], cands[2] = cands[2], cands[1] end
        local pick
        for _, c in ipairs(cands) do
            if not workspace:Raycast(r.Position - Vector3.new(0, 2, 0), c * (dist + 1), rp)
                and not workspace:Raycast(r.Position, c * (dist + 1), rp) then
                pick = c
                break
            end
        end
        -- [CORNER-ESCAPE] เลือกทิศที่โล่งจริงที่สุดแทนการเดาซ้ายขวา (ติดมุมสองด้านจะไม่ถอยเข้ากำแพงอีก)
        local od, ofree = bestOpenDirection(r, toward, 12)
        if od then
            pick = od
            dist = math.clamp((ofree or dist) - 2, dist, 9)
        end
        pick = pick or -d
        log("nav", "หลบสิ่งกีดขวาง ระดับ", level)
        hum.Jump = true
        hum:MoveTo(r.Position + pick * dist)
        local t0, p0 = os.clock(), r.Position
        while alive() and os.clock() - t0 < 0.9 and flatDist(r.Position, p0) < dist * 0.7 do task.wait(0.05) end
    end

    local liveDraw = function() end -- ถูกตั้งเป็น NavAssist.live หลังสร้าง NavAssist
    -- นำทางไปยังเป้าหมายด้วย Pathfinding พร้อมกระโดดและหลบสิ่งกีดขวางเมื่อติด
    local function navigate(goal, tol, timeout, assist, isDone)
        tol = tol or 2
        -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
        local function reached(pos)
            if isDone then return isDone(pos) end
            return flatDist(pos, goal) <= tol
        end
        timeout = timeout or 40
        local t0 = os.clock()
        local attempt = 0
        -- assist: ถ้าเข้าใกล้เป้าหมายไม่ได้เลยเกิน 3.5 วิ (เดินวน) -> ยอมแพ้จุดนี้ ไปจุดถัดไป
        -- เดินวน = ใน 4 วิ ตัวละครไม่ได้ออกห่างจากจุดเดิมเกิน 3 หน่วย (ไม่วัดระยะถึงเป้าหมาย เพราะต้องเดินอ้อมกำแพงได้)
        local anchorP, anchorT = nil, os.clock()
        local stuckN, stuckAnchor, circleN = 0, nil, 0
        -- ตรวจว่าตัวละครวนอยู่บริเวณเดิมนานเกิน 4 วินาทีหรือไม่
        local function circling(pos)
            if not anchorP or flatDist(pos, anchorP) > 3 then anchorP, anchorT = pos, os.clock() return false end
            return assist and os.clock() - anchorT > 4
        end
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if reached(root.Position) then return true end
            pcall(function() hum.AutoJumpEnabled = true end)
            attempt += 1

            local path = PathfindingService:CreatePath({
                AgentRadius = AGENT_RADII[(attempt - 1) % #AGENT_RADII + 1],
                AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
            })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            if assist then
                log("nav", "path", ok and tostring(path.Status) or "error", "ครั้งที่", attempt,
                    "เหลือ", string.format("%.1f", flatDist(root.Position, goal)))
            end
            local replan = false
            local giveUp = false

            if ok and path.Status == Enum.PathStatus.Success then
                local blocked = false
                local conn = path.Blocked:Connect(function() blocked = true end)
                local wps = path:GetWaypoints()
                pcall(liveDraw, wps)
                for i = 2, #wps do
                    if not alive() or blocked then break end
                    local wp = wps[i]
                    if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wp.Position)
                    local tw, lastP, lastT = os.clock(), root.Position, os.clock()
                    while alive() and not blocked and os.clock() - tw < 3 do
                        local _, r = getChar()
                        if not r then break end
                        sprintGuard(flatDist(r.Position, goal))
                        autoJump(hum, r, wp.Position)
                        if circling(r.Position) then
                            circleN += 1
                            if circleN >= 2 then
                                log("nav", "เดินวนไม่เข้าใกล้เป้าหมาย -> ยอมแพ้จุดนี้", string.format("(%.0f,%.0f)", r.Position.X, r.Position.Z))
                                hum.Jump = true
                                giveUp = true
                                break
                            end
                            log("nav", "เดินวน -> ลองหลบแรง ๆ ก่อน")
                            unstick(hum, r, wp.Position, 4)
                            anchorP = nil
                            replan = true
                            break
                        end
                        if flatDist(r.Position, wp.Position) <= 2.5 then break end
                        if reached(r.Position) then break end
                        -- ติด: แทบไม่ขยับใน 0.45 วิ -> ครั้งแรกกระโดด / ครั้งต่อไปถอยหลบทีละขั้น แล้วคำนวณเส้นทางใหม่
                        if os.clock() - lastT > 0.45 then
                            if flatDist(r.Position, lastP) < 0.25 and flatDist(r.Position, wp.Position) > 2.5 then
                                if not stuckAnchor or flatDist(r.Position, stuckAnchor) > 4 then stuckN = 0 end
                                stuckAnchor = r.Position
                                stuckN += 1
                                log("nav", "ติด ครั้งที่", stuckN, string.format("(%.0f,%.0f)", r.Position.X, r.Position.Z))
                                if stuckN == 1 then
                                    hum.Jump = true
                                    hum:MoveTo(wp.Position)
                                else
                                    unstick(hum, r, wp.Position, stuckN)
                                    replan = true
                                    break
                                end
                            end
                            lastP, lastT = r.Position, os.clock()
                        end
                        task.wait(0.05)
                    end
                    if replan or giveUp then break end
                    local _, r = getChar()
                    if r and reached(r.Position) then break end
                end
                conn:Disconnect()
                if giveUp then return false end
                if blocked then log("nav", "เส้นทางถูกขวาง -> คำนวณใหม่") end
            else
                log("nav", "หาเส้นทางไม่ได้ ครั้งที่", attempt, "-> เดินหลบสิ่งกีดขวางเอง")
                steerTo(goal, isDone and 1.5 or tol, 3)
            end
        end
        local _, root = getChar()
        return root ~= nil and reached(root.Position)
    end

    -- [NAV-ASSIST] ครอบ navigate ด้วยตัวแสดงเส้นทาง + แผนสำรองกริด
    local NavAssist = CreateNavAssist({
        alive = alive, getChar = getChar, log = log,
        sprint = sprintGuard, autoJump = autoJump,
        stop = function()
            local h, r = getChar()
            if h and r then pcall(function() h:MoveTo(r.Position) end) end
        end,
    })
    navigate = NavAssist.wrap(navigate)
    liveDraw = NavAssist.live

    -- เรียกระบบนำทางหลักไปยังเป้าหมาย
    local function walkToInner(goal, tol, timeout, assist)
        return navigate(goal, tol, timeout, assist)
    end

    -- เดินไปยังเป้าหมายและปล่อยปุ่มวิ่งเมื่อสิ้นสุด
    local function walkTo(goal, tol, timeout, assist)
        local r = walkToInner(goal, tol, timeout, assist)
        sprintSet(false)
        return r
    end

    -- หันตัวละครไปทางตำแหน่งที่กำหนด
    local function faceTo(pos)
        local _, root = getChar()
        if root then
            pcall(function()
                root.CFrame = CFrame.lookAt(root.Position, Vector3.new(pos.X, root.Position.Y, pos.Z))
            end)
        end
    end

    -- กดค้าง ProximityPrompt ตามระยะเวลาที่เกมกำหนด
    local function holdPrompt(p)
        local before = state.triggered
        local holdT = RVXHold.apply(p)
        p:InputHoldBegin()
        task.wait(holdT + 0.15 + math.random() * 0.1)
        p:InputHoldEnd()
        if waitFor(function() return state.triggered > before end, 1.5) then return true end
        if fireproximityprompt then
            pcall(fireproximityprompt, p)
            return waitFor(function() return state.triggered > before end, 1.5)
        end
        return false
    end

    -- ===== UI ของเกม (mechanicUI) =====
    -- คืนองค์ประกอบใน mechanicUI ตามลำดับชื่อที่ระบุ
    local function ui(...)
        local o = gui:FindFirstChild("mechanicUI")
        for _, n in ipairs({ ... }) do o = o and o:FindFirstChild(n) end
        return o
    end
    -- ปิดหน้าต่างสมัครงาน
    local function closeJobGui()
        local c = ui("MainFrame", "Header", "CloseBtn")
        if c then fire(c.MouseButton1Click) end
    end

    -- ===== จุดซ่อมเครื่องยนต์ =====
    local SITE_NAMES = { "EngineSite", "OilSite", "WheelSite", "Sweep1Site" }
    -- ระบุชื่อจุดซ่อมจากเส้นทางของ prompt
    local function siteNameOf(prompt)
        local full = prompt:GetFullName()
        for _, n in ipairs(SITE_NAMES) do
            if on(SITE_KEY[n]) and full:find("." .. n .. ".", 1, true) then return n end
        end
    end

    -- รวบรวมจุดซ่อมรถ (ProximityPrompt) พร้อมตำแหน่ง
    local function engineSites(includeDisabled)
        local list = {}
        local _, root = getChar()
        for _, d in ipairs(carRoot:GetDescendants()) do
            if d:IsA("ProximityPrompt") and (includeDisabled or d.Enabled) then
                local name = siteNameOf(d)
                local p = name and promptPos(d)
                if p and root then
                    list[#list + 1] = { prompt = d, pos = p, name = name, dist = (root.Position - p).Magnitude }
                end
            end
        end
        table.sort(list, function(a, b) return a.dist < b.dist end)
        return list
    end

    -- จุดยืน: เครื่องยนต์ใช้จุดฝั่งตะวันตก (ตามล็อกจริง) / จุดอื่นใช้วงรอบจุดซ่อม เรียงจากจุดที่ใกล้ตัวที่สุด
    local OFFSETS = {
        Vector3.new(-3, 0, 0), Vector3.new(-2.6, 0, 2.6), Vector3.new(-2.6, 0, -2.6),
        Vector3.new(-3.5, 0, 0), Vector3.new(0, 0, 3.5), Vector3.new(0, 0, -3.5),
    }
    -- คำนวณตำแหน่งยืนรอบจุดซ่อมตามชนิดของจุด
    local function standSpots(sitePos, name)
        local t = {}
        if name == "EngineSite" or not name then
            for i, o in ipairs(OFFSETS) do t[i] = sitePos + o end
            return t
        end
        for _, r in ipairs({ 3.2, 2.2 }) do
            for k = 0, 7 do
                local ang = math.rad(k * 45)
                t[#t + 1] = Vector3.new(sitePos.X + math.cos(ang) * r, sitePos.Y, sitePos.Z + math.sin(ang) * r)
            end
        end
        local _, root = getChar()
        if root then
            table.sort(t, function(x, y) return flatDist(x, root.Position) < flatDist(y, root.Position) end)
        end
        return t
    end

    -- เดินกลับเข้าเขตพื้นที่ทำงาน
    local function goWorkArea()
        local sites = engineSites(true)
        if sites[1] then
            statusText = "กำลังกลับเข้าเขตงาน"
            local site = sites[1]
            local spot = standSpots(site.pos, site.name)[1]
            if useNoclip() then
                walkStraight(spot, 2, 25)
            else
                -- เข้าใกล้จุดซ่อมในระยะ 5 หน่วยก็พอ (กลับเข้าเขตงานเร็ว ไม่ต้องเป๊ะ) ไม่เดินวนเกิน 15 วิ
                navigate(spot, 2, 15, true, function(p) return (p - site.pos).Magnitude <= 5 end)
                sprintSet(false)
            end
        end
    end

    -- ===== สมัครงาน =====
    -- ค้นหา ProximityPrompt ของ NPC สมัครงาน
    local function findNpcPrompt()
        local npc = carRoot:FindFirstChild("NPC")
        local jn = npc and npc:FindFirstChild("JobNPC")
        local hrp = jn and jn:FindFirstChild("HumanoidRootPart")
        return hrp and hrp:FindFirstChildWhichIsA("ProximityPrompt")
    end

    -- เรียกรับค่าตอบแทนจากเซิร์ฟเวอร์ (Collect) และบันทึกผลลงล็อก
    local function collect()
        if not on("MechCollect") then return end -- [COLLECT-SW] ปิดปุ่ม "รับเงินออโต้" = ไม่เก็บเงินให้เอง
        local ok, r1, r2 = pcall(function() return mech.Collect:InvokeServer() end)
        log("Collect", ok, r1, r2)
    end

    -- ขั้นตอนสมัครงานช่าง: เดินไปหา NPC และโต้ตอบเพื่อสมัครงาน
    local function hireFlowInner()
        local p = findNpcPrompt()
        local npcPos = (p and promptPos(p)) or CFG.NpcFallbackPos
        local range = p and p.MaxActivationDistance or 5
        state.openGui = nil
        if p then pcall(function() p.RequiresLineOfSight = false end) end

        local opened = false
        for attempt = 1, 2 do
            if not alive() or opened then break end
            if CFG.WalkToNpc then
                statusText = "กำลังเดินไปสมัครงาน"
                local reached = walkTo(npcPos, math.max(2, range - 2.5), 45, true)
                local _, rr = getChar()
                log("hire", "เดินไปหา NPC", reached, "ครั้งที่", attempt,
                    rr and string.format("ที่ (%.0f,%.0f) ห่าง NPC %.1f", rr.Position.X, rr.Position.Z, flatDist(rr.Position, npcPos)) or "")
            end
            if not alive() then break end
            if p then
                statusText = "กำลังสนทนากับ NPC"
                faceTo(npcPos)
                local trig = holdPrompt(p)
                opened = trig and waitFor(function() return state.openGui ~= nil end, 2.5)
                log("hire", "prompt NPC", trig, "openGui", opened)
            end
        end
        if not alive() then return false end

        if state.openGui and state.openGui.emp then
            state.employed = true
            log("hire", "เป็นพนักงานอยู่แล้ว เงินค้าง", state.openGui.earn)
        else
            statusText = "กำลังสมัครงาน"
            local hb = ui("MainFrame", "HirePage", "HireBtn")
            if hb then fire(hb.MouseButton1Click) end
            task.wait(0.3)
            local ok, r1, r2 = pcall(function() return mech.Hire:InvokeServer() end)
            log("Hire", ok, r1, r2)
            if ok then state.employed = true end
        end
        closeJobGui()

        if not state.employed then return false end

        if false then setNoclip(true) end
        goWorkArea()
        if state.earnings > 0 then collect() end
        return state.employed
    end

    -- ครอบขั้นตอนสมัครงานด้วย pcall และคืนสถานะต่าง ๆ เมื่อสิ้นสุด
    local function hireFlow()
        if false then setNoclip(true) end
        local ok, r = pcall(hireFlowInner)
        setNoclip(false)
        sprintSet(false)
        if not ok then log("hire", "error", r) return false end
        return r
    end

    -- ===== มินิเกมเครื่องยนต์ =====
    -- ตรวจหาปุ่มน็อตที่ถูกไฮไลต์ในมินิเกมเครื่องยนต์
    local function highlighted(bolt)
        for i = 1, 3 do
            local b = bolt:FindFirstChild("BoltBtn" .. i)
            if b then
                local c = b.BackgroundColor3
                if math.abs(c.R * 255 - 200) < 3 and math.abs(c.G * 255 - 160) < 3 and math.abs(c.B * 255 - 40) < 3 then
                    return b
                end
            end
        end
    end

    -- เล่นมินิเกมเครื่องยนต์
    local function playEngine(doneBefore)
        local frame = mgui:WaitForChild("EngineFrame")
        task.wait(0.8)
        local oil = frame:FindFirstChild("OilFrame")
        local oilBtn = oil and oil:FindFirstChild("OilBtn")
        local bolt = frame:FindFirstChild("BoltFrame2")
        if not (oilBtn and bolt) then return false, "ไม่พบปุ่มมินิเกม" end

        statusText = "กำลังเติมน้ำมัน"
        if not fire(oilBtn.MouseButton1Down) then return false, "ไม่สามารถกดปุ่มน้ำมันได้ (ตรวจสอบ getconnections)" end
        if not waitFor(function() return bolt.Visible end, 12) then return false, "ขั้นตอนเติมน้ำมันไม่เสร็จสิ้น" end

        statusText = "กำลังกดน็อต"
        local t0 = os.clock()
        local sl = frame:FindFirstChild("StatusLabel")
        while alive() and os.clock() - t0 < 20 and state.miniDone <= doneBefore do
            if sl and sl.Text:find("เสร็จ") then break end
            local btn = highlighted(bolt)
            if btn then
                task.wait(0.15 + math.random() * 0.2)
                fire(btn.MouseButton1Click)
                task.wait(0.25)
            else
                task.wait(0.1)
            end
        end
        return true
    end

    -- ===== มินิเกมจุดอื่น (ใช้ UI/สัญญาณของเกมเอง ไม่ส่ง MiniGameInput/MiniGameDone เอง) =====
    -- เติมน้ำมัน: เกมนับเมื่อ "กลางกระป๋อง" อยู่ห่างท่อไม่เกิน 60px แล้วส่งอินพุตเองทุกเฟรม -> เราแค่ย้ายกระป๋องไปทับท่อ
    local function playOil(doneBefore)
        local frame = mgui:WaitForChild("OilFrame")
        task.wait(0.8)
        local can, spout = frame:FindFirstChild("CanLabel"), frame:FindFirstChild("SpoutLabel")
        if not (can and spout) then return false, "ไม่พบกระป๋องหรือท่อน้ำมัน" end
        statusText = "กำลังเทน้ำมัน"
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 25 and state.miniDone <= doneBefore do
            local sl = frame:FindFirstChild("StatusLabel")
            if sl and sl.Text:find("เต็ม") then break end
            local cc = can.AbsolutePosition + can.AbsoluteSize * 0.5
            local sc = spout.AbsolutePosition + spout.AbsoluteSize * 0.5
            local diff = sc - cc
            if diff.Magnitude > 12 then
                can.Position = can.Position + UDim2.fromOffset(diff.X, diff.Y)
            end
            task.wait(0.1)
        end
        return true
    end

    -- ล้อ: น็อต 4 ตัว กดค้างตัวละ ~3 วิ กดพร้อมกันได้ -> ยิงสัญญาณกดค้างทุกตัวซ้ำ ๆ จนครบ
    local function playWheel(doneBefore)
        local frame = mgui:WaitForChild("WheelFrame")
        task.wait(0.8)
        local bolts = {}
        for i = 1, 4 do
            local b = frame:FindFirstChild("BoltBtn" .. i)
            if b then bolts[#bolts + 1] = b end
        end
        if #bolts == 0 then return false, "ไม่พบน็อตล้อ" end
        statusText = "กำลังขันน็อตล้อ"
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 25 and state.miniDone <= doneBefore do
            local sl = frame:FindFirstChild("StatusLabel")
            if sl and (sl.Text:find("4 / 4") or sl.Text:find("ครบ")) then break end
            for _, b in ipairs(bolts) do fire(b.MouseButton1Down) end
            task.wait(0.4)
        end
        return true
    end

    -- เช็ดกระจก: เกมต้อง "กดค้าง + ขยับเมาส์" -> ยิงสัญญาณกดค้างที่ _InputCatcher แล้วจำลองเมาส์ส่ายไปมาบนพื้นที่เช็ด
    local function moveMouse(x, y)
        if VIM then
            local ok = pcall(function() VIM:SendMouseMoveEvent(x, y, game) end)
            if ok then return true end
        end
        if mousemoveabs then
            return pcall(mousemoveabs, x, y)
        end
        return false
    end

    -- เล่นมินิเกมเช็ดกระจก
    -- [MOBILE-FIX] มือถือใช้การแตะ (SendTouchEvent: 0=แตะลง 1=ลาก 2=ปล่อย) แทนเมาส์จำลอง เพราะมือถือไม่รับเมาส์จำลอง
    -- (แบบเดียวกับมินิเกมส่องไฟ) / ค่าชดเชยแถบบนอ่านสดจาก ScreenGui จริงของมินิเกม / พิกัดถูกบีบให้อยู่ในจอ
    -- ถ้าแตะแล้วหลอดไม่ขยับ 2.5 วิ จะสลับไปเมาส์ให้หนึ่งครั้ง / บน PC ทำงานเหมือนเดิมทุกอย่าง
    local function sweepTri(p) -- คลื่นสามเหลี่ยม 0..1 (ไปถึงขอบจริงทั้งสองฝั่ง)
        p = p % 1
        return p < 0.5 and p * 2 or (2 - p * 2)
    end
    -- โซนโฟกัสเมื่อหลอดค้าง (ขอบบน/ล่าง/ซ้าย/ขวา/กลางบน): { x0, x1, y0, y1 } เป็นสัดส่วนของพื้นที่
    local SWEEP_FOCUS = {
        { 0.00, 1.00, 0.00, 0.14 }, { 0.00, 1.00, 0.86, 1.00 },
        { 0.00, 0.14, 0.00, 1.00 }, { 0.86, 1.00, 0.00, 1.00 },
        { 0.25, 0.75, 0.00, 0.07 },
    }
    local function playSweep1(doneBefore)
        local frame = mgui:WaitForChild("Sweep")
        task.wait(0.8)
        local floor = frame:FindFirstChild("FloorBg")
        local catcher = floor and floor:WaitForChild("_InputCatcher", 3)
        if not catcher then return false, "ไม่พบพื้นที่เช็ดกระจก" end
        statusText = "กำลังเช็ดกระจก"
        local fill = mgui:FindFirstChild("ProgressBg") and mgui.ProgressBg:FindFirstChild("ProgressFill")
        local pcInset = GuiService:GetGuiInset()
        local useTouch = RVXM.IS_MOBILE and RVXM.hasTouchVIM(VIM)
        local touchOn, lx, ly = false, 0, 0
        local function touch(st, x, y)
            return pcall(function() VIM:SendTouchEvent(1, st, x, y) end)
        end
        -- ปล่อยนิ้วจำลอง (เรียกซ้ำได้ ไม่ปล่อยซ้ำ)
        local function releaseTouch()
            if touchOn then
                touchOn = false
                touch(2, lx, ly)
            end
        end
        local failMsg
        local t0, lastProg, lastProgT = os.clock(), 0, os.clock()
        log("sweep", "เริ่มเช็ดกระจก", useTouch and "touch" or "mouse", "mobile", tostring(RVXM.IS_MOBILE))
        fire(catcher.MouseButton1Down)
        while alive() and os.clock() - t0 < 40 and state.miniDone <= doneBefore do
            local pos, size = floor.AbsolutePosition, floor.AbsoluteSize
            local t = os.clock() - t0
            -- [SWEEP-FULL] เดิมส่ายแค่ 20%..80% ของความสูง ทำให้จุดขอบบน/ล่างไม่โดนเช็ด
            -- ตอนนี้กวาดแบบแถวต่อแถวเต็มพื้นที่ (0%..100%) และถ้าหลอดค้างจะไล่กวาดขอบ/มุมซ้ำ ๆ จนครบ
            local stallNow = os.clock() - lastProgT
            local fx, fy
            if stallNow > 1.2 and lastProg > 0.05 then
                local z = SWEEP_FOCUS[(math.floor(t / 0.8) % #SWEEP_FOCUS) + 1]
                fx = z[1] + (z[2] - z[1]) * sweepTri(t * 2.4)
                fy = z[3] + (z[4] - z[3]) * sweepTri(t * 3.3)
            else
                fx = sweepTri(t * 1.6)
                fy = sweepTri(t * 0.2)
            end
            local x = pos.X + size.X * math.clamp(fx, 0.004, 0.996)
            local y = pos.Y + size.Y * math.clamp(fy, 0.004, 0.996)
            if RVXM.IS_MOBILE then
                local vp = RVXM.viewport()
                y = y + RVXM.offY(floor)
                x, y = math.clamp(x, 1, math.max(2, vp.X - 1)), math.clamp(y, 1, math.max(2, vp.Y - 1))
            else
                y = y + pcInset.Y
            end
            if useTouch then
                lx, ly = x, y
                if touchOn then
                    touch(1, x, y)
                else
                    touchOn = true
                    touch(0, x, y)
                end
            elseif not moveMouse(x, y) then
                failMsg = "ไม่สามารถจำลองเมาส์ได้ (VIM หรือ mousemoveabs ไม่รองรับ)"
                break
            end
            if fill then
                local prog = fill.Size.X.Scale
                if prog > lastProg + 0.01 then lastProg, lastProgT = prog, os.clock() end
                if prog >= 0.99 then break end
                local stall = os.clock() - lastProgT
                -- [SWEEP-STALL] หลอดเดินแล้วค้างช่วงท้าย (เหลือจุดเดียว) ไม่ใช่เกมไม่รับอินพุต -> ห้ามสลับ/ล้มเลิก
                if useTouch and stall > 2.5 and lastProg < 0.05 then
                    -- แตะแล้วเกมไม่นับ: สลับไปเมาส์หนึ่งครั้ง (ไม่สลับกลับไปมา)
                    releaseTouch()
                    useTouch = false
                    lastProgT = os.clock()
                    log("sweep", "touch ไม่ถูกนับ -> ลองเมาส์")
                elseif stall > (lastProg < 0.05 and 5 or 14) then
                    failMsg = "การเช็ดกระจกไม่ตอบสนอง (เกมไม่รับอินพุตจำลอง)"
                    break
                end
            end
            if (t % 1) < 0.05 then fire(catcher.MouseButton1Down) end
            task.wait(0.03)
        end
        releaseTouch()
        fire(catcher.MouseButton1Up)
        if failMsg then return false, failMsg end
        return true
    end

    -- เลือกเล่นมินิเกมตามชื่อจุดซ่อม
    local function playGame(name, doneBefore)
        if name == "EngineSite" then return playEngine(doneBefore)
        elseif name == "OilSite" then return playOil(doneBefore)
        elseif name == "WheelSite" then return playWheel(doneBefore)
        elseif name == "Sweep1Site" then return playSweep1(doneBefore) end
        return false, "ไม่รู้จักมินิเกม " .. tostring(name)
    end

    local siteBlock = {} -- จุดที่ไปไม่ถึง/ถูกใช้อยู่ พักไว้ชั่วคราว (prompt -> เวลาที่หมดโทษ)
    -- หยุดการเคลื่อนที่ของตัวละคร
    local function stopMoving()
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
    end

    -- ทำ 1 งาน: เลือกจุดว่างที่ใกล้สุด -> เดินเข้าหาตรง ๆ -> เข้าระยะกด E ได้ก็หยุดแล้วกดทันที
    -- ไปไม่ถึงภายใน 14 วิ = ข้ามจุดนั้น (พัก 25 วิ) ไปจุดถัดไป ไม่เดินวนลองจุดยืนหลายจุด
    -- ความว่างของจุดซ่อมดูจาก prompt.Enabled ของเกมอย่างเดียว (ไม่เช็คผู้เล่นคนอื่นที่อยู่ใกล้)
    local function doEngineJob()
        local list = {}
        for _, s in ipairs(engineSites(false)) do
            if (siteBlock[s.prompt] or 0) < os.clock() then list[#list + 1] = s end
        end
        if #list == 0 then return false, "NOSITE" end
        local skipped = false

        for _, s in ipairs(list) do
            if not alive() then return false, "หยุด" end
            if not state.employed then return false, "UNEMPLOYED" end


            pcall(function() s.prompt.RequiresLineOfSight = false end)
            local range = s.prompt.MaxActivationDistance
            -- ตรวจว่าตำแหน่งอยู่ในระยะกระตุ้นของจุดซ่อมหรือไม่
            local function inRange(pos) return (pos - s.pos).Magnitude <= range - 0.8 end

            statusText = "กำลังไปยังจุดซ่อม " .. s.name
            local _, root0 = getChar()
            if not root0 then return false, "ตัวละครไม่พร้อม" end
            -- จุดเป้าหมาย = ห่างจุดซ่อม 2.5 หน่วยในฝั่งที่เราอยู่ (ไม่เล็งเข้าไปในตัวรถ)
            local toMe = Vector3.new(root0.Position.X - s.pos.X, 0, root0.Position.Z - s.pos.Z)
            local dir = toMe.Magnitude > 0.1 and toMe.Unit or Vector3.new(-1, 0, 0)
            local aim = Vector3.new(s.pos.X + dir.X * 2.5, root0.Position.Y, s.pos.Z + dir.Z * 2.5)

            local arrived = inRange(root0.Position) or navigate(aim, 1.5, 14, true, inRange)
            stopMoving()
            sprintSet(false)
            if not arrived then
                local _, r = getChar()
                log("diag", "ไปไม่ถึงจุด", s.name, r and string.format("เหลือ %.1f", (r.Position - s.pos).Magnitude) or "")
                siteBlock[s.prompt] = os.clock() + 25
                continue
            end

            for attempt = 1, 3 do
                if not alive() then return false, "หยุด" end
                if not state.employed then return false, "UNEMPLOYED" end
                if not s.prompt.Enabled then
                    siteBlock[s.prompt] = os.clock() + 8
                    log("skip", "จุดนี้ถูกใช้อยู่ (prompt ปิด) ข้ามไปจุดอื่น", s.name)
                    break
                end

                faceTo(s.pos)
                local miniBefore, doneBefore = state.miniCount, state.miniDone
                statusText = "กำลังกด E ค้าง"
                if holdPrompt(s.prompt) then
                    statusText = "รอแถบโหลด"
                    waitFor(function()
                        return state.miniCount > miniBefore or not state.employed
                    end, 30)
                    if not state.employed then return false, "UNEMPLOYED" end
                    if state.miniCount <= miniBefore then
                        -- กดแล้วไม่มีมินิเกม = จุดนี้น่าจะมีคนใช้อยู่ -> ข้ามไปจุดอื่น (ไม่นับเป็นความล้มเหลว)
                        skipped = true
                        siteBlock[s.prompt] = os.clock() + 8
                        log("skip", "กดแล้วไม่มีมินิเกม (น่าจะมีคนทำอยู่) ข้ามไปจุดอื่น", s.name)
                        break
                    end
                    if state.miniSite ~= s.name then
                        return false, "มินิเกมที่ขึ้นไม่ตรงกับจุดที่กำหนด " .. s.name .. ": " .. tostring(state.miniSite)
                    end
                    log("game", s.name, "เริ่มมินิเกม")
                    local ok, why = playGame(s.name, doneBefore)
                    if not ok then return false, why end
                    statusText = "รอเกมยืนยัน"
                    if waitFor(function() return state.miniDone > doneBefore end, 25) then return true end
                    return false, "รอ MiniGameDone หมดเวลา"
                elseif not state.employed then
                    return false, "UNEMPLOYED"
                end

                -- กดไม่ติด: ขยับเข้าใกล้อีกนิด (ไม่เกิน 2.8 หน่วย) แล้วกดใหม่ทันที
                local _, r = getChar()
                log("diag", "กดไม่ติด ครั้งที่", attempt, s.name, r and string.format("ระยะ %.1f", (r.Position - s.pos).Magnitude) or "",
                    "enabled", s.prompt.Enabled, "notif", state.lastNotif)
                navigate(s.pos, 1, 4, true, function(pos) return (pos - s.pos).Magnitude <= 2.8 end)
                stopMoving()
            end
            siteBlock[s.prompt] = math.max(siteBlock[s.prompt] or 0, os.clock() + 15)
        end
        return false, skipped and "NOSITE" or "ไม่สามารถเข้าถึงจุดซ่อมได้"
    end


    -- [RESUME] เปิดออโต้ตอนที่มินิเกมค้างเปิดอยู่ -> เล่นต่อจากที่ค้างเลย ไม่เดินไปเริ่มงานใหม่
    local function resumeMini()
        local names = { EngineFrame = "EngineSite", OilFrame = "OilSite", WheelFrame = "WheelSite", Sweep = "Sweep1Site" }
        local site
        if mgui and mgui.Enabled then
            for fname, sname in pairs(names) do
                local f = mgui:FindFirstChild(fname)
                if f and f.Visible then site = sname break end
            end
        end
        if not site then return false end
        statusText = "ทำมินิเกมที่ค้างอยู่ต่อ"
        log("resume", "มินิเกมค้างอยู่", site)
        local doneBefore = state.miniDone
        local ok, why = playGame(site, doneBefore)
        if ok and waitFor(function() return state.miniDone > doneBefore end, 25) then
            state.jobs += 1
            state.employed = true
            log("resume", "ทำต่อจนจบ", site)
        else
            log("resume", "ทำต่อไม่สำเร็จ", tostring(why))
        end
        return true
    end

    -- หยุดการเคลื่อนที่ พร้อมปิดการวิ่งและโหมดทะลุ
    local function haltMovement()
        sprintSet(false)
        setNoclip(false)
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
        statusText = "หยุดทำงาน"
    end

    local api = {}
    -- คืนข้อความสถานะปัจจุบัน
    function api.status() return statusText end
    -- คืนข้อมูลตัวนับงาน
    function api.jobs() return state.jobs end
    -- สมัครงานช่างด้วยตนเองหนึ่งครั้ง
    function api.hire()
        if not ready or manual then return end
        manual = true
        local ok, err = pcall(hireFlow)
        manual = false
        if not ok then log("hire", "manual error", err) end
    end
    -- หยุดการทำงานของเอนจินและคืนสถานะตัวละคร
    function api.stop()
        running = false
        setNoclip(false)
        sprintSet(false)
    end

    task.spawn(function()
        local Job = RS:WaitForChild("Job")
        mech = Job:WaitForChild("mechanic")
        local cons = Job:WaitForChild("Construction")
        MiniGame = cons:WaitForChild("MiniGame")
        MiniGameDone = cons:WaitForChild("MiniGameDone")
        gui = lp:WaitForChild("PlayerGui")
        mgui = gui:WaitForChild("MiniGameUI")
        carRoot = workspace:WaitForChild("Job"):WaitForChild("ซ่อมรถ")

        mech.UpdateEarnings.OnClientEvent:Connect(function(n) state.earnings = tonumber(n) or state.earnings end)
        mech.ShowNotif.OnClientEvent:Connect(function(text)
            if type(text) ~= "string" then return end
            state.lastNotif = text
            if text:find("ลาออก", 1, true) then
                state.employed = false
                log("employ", "หลุดงาน(ลาออก)", text)
            elseif text:find("ต้องสมัครงาน", 1, true) then
                state.employed = false
                log("employ", "เซิร์ฟเวอร์บอกว่าต้องสมัครงานก่อน")
            end
        end)
        mech.OpenJobGUI.OnClientEvent:Connect(function(emp, earn)
            state.openGui = { emp = emp, earn = earn }
        end)
        mech.ZoneWarning.OnClientEvent:Connect(function(a1, a2)
            state.zoneWarn = (a1 == "start")
            log("zone", a1, a2)
        end)
        MiniGame.OnClientEvent:Connect(function(site)
            state.miniCount += 1
            state.miniSite = site
        end)
        MiniGameDone.OnClientEvent:Connect(function() state.miniDone += 1 end)
        PPS.PromptTriggered:Connect(function(_, who)
            if who == lp then state.triggered += 1 end
        end)
        ready = true
        log("Mechanic engine พร้อม")

        local fails, hireFails = 0, 0
        local wasOn = false
        local resumePending = false
        while running do
            task.wait(0.5)
            if not on("MechFarm") then
                if wasOn then haltMovement() end
                wasOn = false
                fails, hireFails = 0, 0
                if not manual then statusText = "หยุดทำงาน" end
            else
                if not wasOn then resumePending = true end
                wasOn = true
                if resumePending then
                    resumePending = false
                    pcall(resumeMini)
                end
                if not state.employed then
                    if CFG.AutoHire then
                        if hireFlow() then
                            hireFails = 0
                        elseif on("MechFarm") then
                            hireFails += 1
                            log("hire", "สมัครไม่สำเร็จ ครั้งที่", hireFails)
                            if hireFails >= 3 then
                                -- ไม่ปิดออโต้: พักแล้วลองสมัครใหม่
                                log("auto", "สมัครงานพลาดติดกัน 3 ครั้ง พักแล้วลองใหม่")
                                hireFails = 0
                                task.wait(5)
                            end
                        end
                    else
                        statusText = "ยังไม่ได้สมัครงาน (ปิดการสมัครอัตโนมัติ)"
                    end
                end

                if on("MechFarm") and state.employed then
                    if state.zoneWarn then
                        setNoclip(false)
                        goWorkArea()
                        setNoclip(false)
                    end
                    local ok, why = doEngineJob()
                    if ok then
                        fails = 0
                        state.jobs += 1
                        log("job", "สำเร็จ", state.jobs)
                        if state.jobs % CFG.CollectEveryJobs == 0 then collect() end
                        if CFG.MaxJobs > 0 and state.jobs >= CFG.MaxJobs then
                            -- ไม่ปิดออโต้: เก็บเงินแล้วนับรอบใหม่ต่อเนื่อง
                            collect()
                            state.jobs = 0
                            statusText = "ครบรอบงานแล้ว กำลังเริ่มรอบใหม่"
                        end
                    elseif why == "หยุด" then
                        statusText = "หยุดทำงาน"
                    elseif why == "UNEMPLOYED" then
                        log("job", "หลุดงาน -> จะสมัครใหม่")
                        statusText = "ออกจากงานแล้ว กำลังสมัครใหม่"
                    elseif why == "NOSITE" then
                        statusText = "รอจุดซ่อมว่าง"
                        task.wait(2)
                    else
                        fails += 1
                        log("job", "ล้มเหลว", why, "ครั้งที่", fails)
                        statusText = "ไม่สำเร็จ: " .. tostring(why)
                        if fails == 3 then
                            log("auto", "พลาด 3 ครั้ง -> กู้สถานะ (กลับเขตงาน + สมัครใหม่)")
                            state.employed = false
                            setNoclip(false)
                            goWorkArea()
                            setNoclip(false)
                        elseif fails >= CFG.MaxFails then
                            -- ไม่ปิดออโต้: พักสั้น ๆ แล้วทำต่อ
                            log("auto", "พลาดติดกัน " .. fails .. " ครั้ง พักแล้วทำต่อ")
                            fails = 0
                            task.wait(3)
                        end
                    end
                end
                task.wait(0.3 + math.random() * 0.4)
            end
        end
    end)

    return api
end

-- ============================================================
-- ESP engine (Drawing API สำหรับกรอบ/เส้น/ข้อความ + Highlight สำหรับ Chams)
-- ============================================================
-- สร้างระบบ ESP (กรอบ ป้ายชื่อ เส้นโยง ไฮไลต์) และระบบล็อคเป้า
local function CreateESP()
    local Players = game:GetService("Players")
    local Teams = game:GetService("Teams")
    local RunService = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local Lighting = game:GetService("Lighting")
    local lp = Players.LocalPlayer
    local hasDrawing = type(Drawing) == "table" or type(Drawing) == "userdata"
    -- [RVX-FIX reload] รันซ้ำ/โหลดรอบสอง: ล้างของรอบก่อนทิ้งก่อน (ไฮไลท์/ป้าย/Drawing/ปุ่มล็อคเก่าที่ค้าง)
    do
        local G0 = (getgenv and getgenv()) or _G
        if type(G0.RVX_ESPDestroy) == "function" then pcall(G0.RVX_ESPDestroy) end
        G0.RVX_ESPDestroy = nil
        G0.RVX_ESPGen = (G0.RVX_ESPGen or 0) + 1
        for _, root in ipairs({ (gethui and gethui()) or nil, game:GetService("CoreGui"), lp:FindFirstChild("PlayerGui") }) do
            if root then
                pcall(function()
                    for _, ch in ipairs(root:GetChildren()) do
                        if ch.Name == "RVX_ESP" or ch.Name == "RVX_ESP_Lines" then ch:Destroy() end
                    end
                end)
            end
        end
    end

    local S = {
        Enabled = false,
        ShowAllies = true,        -- แสดงคนในทีมเดียวกัน
        Box = true,
        Name = true,
        Distance = true,
        Health = true,
        HealthBar = true,
        Tracer = false,
        TracerOrigin = "ล่าง",    -- ล่าง / กลาง / บน
        Chams = false,
        RenderMode = "Drawing", -- [RVX-SAFE] ค่าเริ่มต้น Drawing (ไม่สร้าง Instance ในเกม) / ไฮไลท์+ป้ายชื่อ (ใช้ Instance)  [RVX-FIX] ไฮไลท์+ป้ายชื่อ (ใช้ได้ทุก executor) / Drawing (กรอบ-เส้น)
        FillTransparency = 0.6,
        OutlineTransparency = 0,
        MaxDistance = 1500,
        TextSize = 14,
        Thickness = 1,
        ColorMode = "ตามทีมในเกม", -- สีทีมของเกม / ศัตรู-พวกเดียวกัน / สีเดียว
        EnemyColor = Color3.fromRGB(255, 70, 70),
        AllyColor = Color3.fromRGB(80, 255, 120),
        NeutralColor = Color3.fromRGB(255, 255, 255), -- คนไม่มีทีม
        SingleColor = Color3.fromRGB(255, 255, 0),
        -- ฟังก์ชันเสริม
        Fullbright = false,
        FOVOn = false, FOV = 90,
        InfJump = false,
        SpeedOn = false, Speed = 32,
        Noclip = false,
    }

    local objects = {}
    local conns = {}
    local alive = true
    local api
    local myGen = ((getgenv and getgenv()) or _G).RVX_ESPGen
    warn("[RVX] ESP v2 (compat box/tracer) โหลดแล้ว gen=" .. tostring(myGen))

    -- โฟลเดอร์เก็บ Highlight
    local holder = Instance.new("Folder")
    holder.Name = "RVX_ESP"
    do
        local ok = pcall(function()
            holder.Parent = (gethui and gethui()) or game:GetService("CoreGui")
        end)
        if not ok or not holder.Parent then
            holder.Parent = lp:WaitForChild("PlayerGui")
        end
        pcall(function()
            local msg = "[RVX] ESP holder อยู่ที่: " .. holder.Parent:GetFullName() .. " | gethui=" .. tostring(gethui ~= nil)
            print(msg)
            if writefile then writefile("esp_log.txt", msg .. "\n") end
        end)
    end

    -- เลเยอร์เส้นโยงแบบ GUI (ไม่ใช้ Drawing)
    local lines = Instance.new("ScreenGui")
    lines.Name = "RVX_ESP_Lines"
    lines.IgnoreGuiInset = true
    lines.ResetOnSpawn = false
    lines.DisplayOrder = 50
    do
        local ok = pcall(function() lines.Parent = holder.Parent end)
        if not ok or not lines.Parent then lines.Parent = lp:WaitForChild("PlayerGui") end
    end

    -- สร้างวัตถุ Drawing ตามชนิดและกำหนดคุณสมบัติ
    local function newDrawing(kind, props)
        local d = Drawing.new(kind)
        for k, v in pairs(props) do d[k] = v end
        return d
    end

    local drawOK = hasDrawing -- กลายเป็น false ถ้าสร้างวัตถุ Drawing ไม่ได้ (executor ไม่รองรับ) -> ใช้ Highlight + ป้ายชื่อแทน
    local lastErr
    local ensureInst
    -- สร้างชุดองค์ประกอบ ESP ของผู้เล่นหนึ่งคน
    local function create(p)
        if objects[p] then return end
        local o = { d = {} }
        local okD = drawOK and pcall(function()
            o.d.boxOut = newDrawing("Square", { Thickness = 3, Filled = false, Color = Color3.new(0, 0, 0), ZIndex = 1, Visible = false })
            o.d.box = newDrawing("Square", { Thickness = 1, Filled = false, ZIndex = 2, Visible = false })
            o.d.hpBg = newDrawing("Square", { Filled = true, Color = Color3.new(0, 0, 0), ZIndex = 1, Visible = false })
            o.d.hpBar = newDrawing("Square", { Filled = true, ZIndex = 2, Visible = false })
            o.d.name = newDrawing("Text", { Center = true, Outline = true, ZIndex = 3, Visible = false })
            o.d.info = newDrawing("Text", { Center = true, Outline = true, ZIndex = 3, Visible = false })
            o.d.tracer = newDrawing("Line", { ZIndex = 1, Visible = false })
        end)
        if drawOK and not okD then
            drawOK = false
            for _, d in pairs(o.d) do pcall(function() d:Remove() end) end
            o.d = {}
            warn("[RVX] ESP: Drawing API ใช้ไม่ได้ -> ใช้ Highlight/ป้ายชื่อแทน")
        end
        objects[p] = o
        if not drawOK or S.RenderMode ~= "Drawing" then ensureInst(o) end
    end

    -- [RVX-SAFE] สร้าง Highlight/Billboard เฉพาะตอนต้องใช้จริง (โหมด Drawing ล้วนไม่แตะ Instance)
    ensureInst = function(o)
        if o.hl then return end
        local bb = Instance.new("BillboardGui")
        bb.AlwaysOnTop = true
        bb.Size = UDim2.fromOffset(190, 34)
        bb.StudsOffset = Vector3.new(0, 3.8, 0)
        bb.Enabled = false
        bb.ResetOnSpawn = false
        bb.Parent = holder
        local tl = Instance.new("TextLabel")
        tl.BackgroundTransparency = 1
        tl.Size = UDim2.fromScale(1, 1)
        tl.Font = Enum.Font.GothamBold
        tl.TextSize = 14
        tl.TextStrokeTransparency = 0
        tl.Text = ""
        tl.Parent = bb
        o.bb, o.tl = bb, tl
        -- [RVX-FIX compat] กรอบ + หลอดเลือด + เส้นโยง แบบไม่ใช้ Drawing (ใช้ได้ทุก executor)
        local bx = Instance.new("BillboardGui")
        bx.AlwaysOnTop = true
        bx.Size = UDim2.new(3.6, 0, 6, 0)
        bx.StudsOffset = Vector3.new(0, -0.2, 0)
        bx.ResetOnSpawn = false
        bx.Enabled = false
        bx.Parent = holder
        local boxF = Instance.new("Frame")
        boxF.BackgroundTransparency = 1
        boxF.Size = UDim2.fromScale(1, 1)
        boxF.Parent = bx
        local boxS = Instance.new("UIStroke")
        boxS.Thickness = 1
        boxS.Parent = boxF
        local hpBg = Instance.new("Frame")
        hpBg.BackgroundColor3 = Color3.new(0, 0, 0)
        hpBg.BorderSizePixel = 0
        hpBg.AnchorPoint = Vector2.new(1, 0)
        hpBg.Position = UDim2.new(0, -3, 0, 0)
        hpBg.Size = UDim2.new(0, 4, 1, 0)
        hpBg.Parent = boxF
        local hpFill = Instance.new("Frame")
        hpFill.BorderSizePixel = 0
        hpFill.AnchorPoint = Vector2.new(0, 1)
        hpFill.Position = UDim2.new(0, 1, 1, -1)
        hpFill.Size = UDim2.new(1, -2, 1, -2)
        hpFill.Parent = hpBg
        o.bx, o.boxS, o.hpBg, o.hpFill = bx, boxS, hpBg, hpFill
        local tr = Instance.new("Frame")
        tr.BorderSizePixel = 0
        tr.AnchorPoint = Vector2.new(0.5, 0.5)
        tr.Visible = false
        tr.Parent = lines
        o.tr = tr
        local hl = Instance.new("Highlight")
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Enabled = false
        hl.Parent = holder
        o.hl = hl
    end

    -- ซ่อนองค์ประกอบ ESP ทั้งหมดของผู้เล่นหนึ่งคน
    local function hide(o)
        for _, d in pairs(o.d) do d.Visible = false end
        if o.hl then o.hl.Enabled = false end
        if o.bb then o.bb.Enabled = false end
        if o.bx then o.bx.Enabled = false end
        if o.tr then o.tr.Visible = false end
    end

    -- ลบองค์ประกอบ ESP ของผู้เล่นและคืนทรัพยากร
    local function remove(p)
        local o = objects[p]
        if not o then return end
        for _, d in pairs(o.d) do pcall(function() d:Remove() end) end
        if o.hl then pcall(function() o.hl:Destroy() end) end
        if o.bb then pcall(function() o.bb:Destroy() end) end
        if o.bx then pcall(function() o.bx:Destroy() end) end
        if o.tr then pcall(function() o.tr:Destroy() end) end
        objects[p] = nil
    end

    -- ตรวจว่าเป็นผู้เล่นทีมเดียวกันหรือไม่
    local function isAlly(p)
        return lp.Team ~= nil and p.Team == lp.Team
    end

    -- เลือกสีของผู้เล่นตามโหมดสีที่ตั้งไว้
    local function colorOf(p)
        if S.ColorMode == "สีเดียว" then
            return S.SingleColor
        elseif S.ColorMode == "ศัตรู / ฝ่ายเดียวกัน" or S.ColorMode == "ศัตรู-พวกเดียวกัน" then
            return isAlly(p) and S.AllyColor or S.EnemyColor
        end
        if p.Team then return p.Team.TeamColor.Color end
        return S.NeutralColor
    end

    -- สรุปทีม: "ชื่อทีม: N คน" (+ ชื่อผู้เล่น)
    local function S_TeamSummary()
        local groups, order = {}, {}
        for _, p in ipairs(Players:GetPlayers()) do
            local key = p.Team and p.Team.Name or "ไม่มีทีม"
            if not groups[key] then groups[key] = {} order[#order + 1] = key end
            local g = groups[key]
            g[#g + 1] = p.DisplayName
        end
        table.sort(order)
        local lines = {}
        for _, k in ipairs(order) do
            local g = groups[k]
            local names = table.concat(g, ", ", 1, math.min(#g, 8))
            if #g > 8 then names ..= " ..." end
            lines[#lines + 1] = string.format("%s (%d): %s", k, #g, names)
        end
        return table.concat(lines, "\n")
    end

    -- ===== ฟังก์ชันเสริม =====
    local lightBackup
    -- เปิดหรือปิดโหมดสว่างเต็มที่ โดยสำรองและคืนค่าแสงเดิม
    local function setFullbright(on)
        if on and not lightBackup then
            lightBackup = {}
            for _, k in ipairs({ "Brightness", "ClockTime", "FogEnd", "GlobalShadows", "Ambient", "OutdoorAmbient" }) do
                local ok, v = pcall(function() return Lighting[k] end)
                if ok then lightBackup[k] = v end
            end
        elseif not on and lightBackup then
            for k, v in pairs(lightBackup) do pcall(function() Lighting[k] = v end) end
            lightBackup = nil
        end
    end

    -- กำหนดค่าแสงของฉากให้สว่างสูงสุด
    local function applyFullbright()
        -- ตั้งค่าคุณสมบัติของ Lighting อย่างปลอดภัย
        local function set(k, v) pcall(function() Lighting[k] = v end) end
        set("Brightness", 2)
        set("ClockTime", 14)
        set("FogEnd", 1e6)
        set("GlobalShadows", false)
        set("Ambient", Color3.new(1, 1, 1))
        set("OutdoorAmbient", Color3.new(1, 1, 1))
    end

    conns[#conns + 1] = UIS.JumpRequest:Connect(function()
        if not (alive and S.InfJump) then return end
        local c = lp.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end)

    conns[#conns + 1] = RunService.Stepped:Connect(function()
        if not (alive and S.Noclip) then return end
        local c = lp.Character
        if not c then return end
        for _, part in ipairs(c:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = false end
        end
    end)

    -- ===== วาด ESP ทุกเฟรม =====
    local function update(p, o, cam)
        local char = p.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not (S.Enabled and hum and root and hum.Health > 0) or (not S.ShowAllies and isAlly(p)) then
            return hide(o)
        end
        local dist = (cam.CFrame.Position - root.Position).Magnitude
        if dist > S.MaxDistance then return hide(o) end

        local col = colorOf(p)

        local useDraw = drawOK and S.RenderMode == "Drawing"
        if not useDraw then
            ensureInst(o)
            for _, dd in pairs(o.d) do dd.Visible = false end
        elseif o.bb then
            o.bb.Enabled = false
            o.bx.Enabled = false
            o.tr.Visible = false
        end

        -- Chams (ถ้าไม่ได้ใช้ Drawing บังคับเปิดเป็นตัวแสดงหลัก)
        if S.Chams or not useDraw then
            ensureInst(o)
            if o.hl.Adornee ~= char then o.hl.Adornee = char end
            o.hl.FillColor = col
            o.hl.OutlineColor = col
            o.hl.FillTransparency = S.FillTransparency
            o.hl.OutlineTransparency = S.OutlineTransparency
            o.hl.Enabled = true
        elseif o.hl then
            o.hl.Enabled = false
        end

        if not useDraw then
            local parts = {}
            if S.Name then parts[#parts + 1] = p.DisplayName end
            local info = {}
            if S.Distance then info[#info + 1] = string.format("%dm", math.floor(dist)) end
            if S.Health then info[#info + 1] = string.format("HP %d", math.floor(hum.Health)) end
            if #info > 0 then parts[#parts + 1] = table.concat(info, " | ") end
            o.bb.Adornee = root
            o.tl.Text = table.concat(parts, "\n")
            o.tl.TextColor3 = col
            o.tl.TextSize = S.TextSize
            o.bb.Enabled = #parts > 0
            -- กรอบ + หลอดเลือด
            o.bx.Adornee = root
            o.bx.Enabled = S.Box or S.HealthBar
            o.boxS.Enabled = S.Box
            o.boxS.Color = col
            o.boxS.Thickness = S.Thickness
            o.hpBg.Visible = S.HealthBar
            local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
            o.hpFill.Size = UDim2.new(1, -2, ratio, -2)
            o.hpFill.BackgroundColor3 = Color3.fromHSV(ratio * 0.33, 1, 1)
            -- เส้นโยง
            local tp, tOn = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
            if S.Tracer and tOn and tp.Z > 0 then
                local vs = cam.ViewportSize
                local oy = S.TracerOrigin == "บน" and 0 or (S.TracerOrigin == "กลาง" and vs.Y / 2 or vs.Y)
                local a, b = Vector2.new(vs.X / 2, oy), Vector2.new(tp.X, tp.Y)
                local d = b - a
                o.tr.Size = UDim2.fromOffset(d.Magnitude, S.Thickness)
                o.tr.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
                o.tr.Rotation = math.deg(math.atan2(d.Y, d.X))
                o.tr.BackgroundColor3 = col
                o.tr.Visible = true
            else
                o.tr.Visible = false
            end
            return
        end

        local top, topOn = cam:WorldToViewportPoint(root.Position + Vector3.new(0, 2.8, 0))
        local bot = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
        if not topOn or top.Z <= 0 then
            for _, d in pairs(o.d) do d.Visible = false end
            return
        end

        local h = math.abs(bot.Y - top.Y)
        local w = h * 0.55
        local x, y = top.X - w / 2, top.Y
        local d = o.d

        d.boxOut.Visible = S.Box
        d.box.Visible = S.Box
        if S.Box then
            d.boxOut.Position, d.boxOut.Size = Vector2.new(x, y), Vector2.new(w, h)
            d.box.Position, d.box.Size = Vector2.new(x, y), Vector2.new(w, h)
            d.box.Color, d.box.Thickness = col, S.Thickness
        end

        local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        d.hpBg.Visible = S.HealthBar
        d.hpBar.Visible = S.HealthBar
        if S.HealthBar then
            d.hpBg.Position, d.hpBg.Size = Vector2.new(x - 6, y - 1), Vector2.new(4, h + 2)
            d.hpBar.Position = Vector2.new(x - 5, y + h * (1 - ratio))
            d.hpBar.Size = Vector2.new(2, h * ratio)
            d.hpBar.Color = Color3.fromHSV(ratio * 0.33, 1, 1)
        end

        d.name.Visible = S.Name
        if S.Name then
            d.name.Text = p.DisplayName
            d.name.Size, d.name.Color = S.TextSize, col
            d.name.Position = Vector2.new(top.X, y - S.TextSize - 3)
        end

        local parts = {}
        if S.Distance then parts[#parts + 1] = string.format("%dm", math.floor(dist)) end
        if S.Health then parts[#parts + 1] = string.format("HP %d", math.floor(hum.Health)) end
        d.info.Visible = #parts > 0
        if #parts > 0 then
            d.info.Text = table.concat(parts, " | ")
            d.info.Size, d.info.Color = S.TextSize - 1, col
            d.info.Position = Vector2.new(top.X, y + h + 2)
        end

        d.tracer.Visible = S.Tracer
        if S.Tracer then
            local vs = cam.ViewportSize
            local oy = S.TracerOrigin == "บน" and 0 or (S.TracerOrigin == "กลาง" and vs.Y / 2 or vs.Y)
            d.tracer.From = Vector2.new(vs.X / 2, oy)
            d.tracer.To = Vector2.new(top.X, y + h)
            d.tracer.Color, d.tracer.Thickness = col, S.Thickness
        end
    end

    conns[#conns + 1] = RunService.RenderStepped:Connect(function()
        if not alive then return end
        -- ถ้ามีรอบใหม่ถูกโหลดทับ รอบนี้ปิดตัวเอง (กันป้าย/เส้นซ้อนกัน)
        if ((getgenv and getgenv()) or _G).RVX_ESPGen ~= myGen then
            if api and api.Destroy then pcall(api.Destroy) end
            return
        end
        local cam = workspace.CurrentCamera
        if not cam then return end

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp then
                local okC, errC = pcall(create, p)
                if not okC and lastErr ~= tostring(errC) then
                    lastErr = tostring(errC)
                    warn("[RVX] ESP create error:", errC)
                end
            end
        end
        for p, o in pairs(objects) do
            if p.Parent == nil then
                remove(p)
            else
                local ok, err = pcall(update, p, o, cam)
                if not ok then
                    hide(o)
                    if lastErr ~= tostring(err) then
                        lastErr = tostring(err)
                        warn("[RVX] ESP update error:", err)
                    end
                end
            end
        end

        pcall(function()
            if S.Fullbright then
                setFullbright(true)
                applyFullbright()
            elseif lightBackup then
                setFullbright(false)
            end
        end)
        if S.FOVOn then cam.FieldOfView = S.FOV end
        if S.SpeedOn then
            local c = lp.Character
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if h then h.WalkSpeed = S.Speed end
        end
    end)

    conns[#conns + 1] = Players.PlayerRemoving:Connect(remove)

    api = { S = S, hasDrawing = hasDrawing, DrawOK = function() return drawOK end, TeamSummary = S_TeamSummary }
    -- ยกเลิกการทำงานของ ESP และล้างการเชื่อมต่อกับองค์ประกอบทั้งหมด
    function api.Destroy()
        alive = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        for p in pairs(objects) do remove(p) end
        setFullbright(false)
        pcall(function() holder:Destroy() end)
        pcall(function() lines:Destroy() end)
    end
    do
        local G1 = (getgenv and getgenv()) or _G
        G1.RVX_ESPDestroy = api.Destroy
    end
    return api
end

-- ============================================================
-- สร้างแท็บ ESP ใน WindUI (คืนฟังก์ชัน cleanup)
-- ============================================================
-- สร้างแท็บตั้งค่า ESP และการล็อคเป้าใน UI
local function BuildESPTab(Window, WindUI, Parent, Notify)
    local Tab = Parent:Tab({ Title = "มองทะลุ (ESP)", Icon = "eye" })
    local okEsp, esp = pcall(CreateESP)
    if not okEsp then
        warn("[RVX] ESP error:", esp)
        Tab:Paragraph({ Title = "ไม่สามารถเริ่มระบบ ESP ได้", Desc = tostring(esp) })
        return function() end
    end
    local S = esp.S

    -- สร้างสวิตช์ใน UI ที่ผูกกับค่าตั้งของ ESP
    local function toggle(tab, title, desc, key, after)
        tab:Toggle({
            Title = title, Desc = desc, Value = S[key],
            Callback = function(v) S[key] = v if after then after(v) end end,
        })
    end
    -- สร้างแถบเลื่อนใน UI ที่ผูกกับค่าตั้งของ ESP
    local function slider(tab, title, key, min, max, step, desc)
        tab:Slider({
            Title = title, Desc = desc, Step = step or 1,
            Value = { Min = min, Max = max, Default = S[key] },
            Callback = function(v) S[key] = v end,
        })
    end
    -- สร้างตัวเลือกสีใน UI ที่ผูกกับค่าตั้งของ ESP
    local function color(tab, title, key)
        tab:Colorpicker({
            Title = title, Default = S[key],
            Callback = function(c) S[key] = c end,
        })
    end

    Tab:Section({ Title = "ESP" })
    toggle(Tab, "เปิด ESP", nil, "Enabled", function(v)
        pcall(function()
            if appendfile then appendfile("esp_log.txt", string.format("[%0.1f] ESP %s | mode=%s | chams=%s\n", os.clock(), v and "เปิด" or "ปิด", tostring(S.RenderMode), tostring(S.Chams))) end
        end)
        if v and not esp.DrawOK() then
            Notify("ESP", "Executor นี้ไม่รองรับ Drawing ระบบจะแสดงผลด้วยไฮไลต์และป้ายชื่อแทน")
        end
    end)
    Tab:Dropdown({
        Title = "รูปแบบการแสดงผล",
        Values = { "ไฮไลต์ + ป้ายชื่อ", "Drawing" }, Value = S.RenderMode,
        Callback = function(v)
            S.RenderMode = v
            if v == "Drawing" and not esp.DrawOK() then
                Notify("ESP", "Executor นี้ไม่รองรับ Drawing ระบบจะแสดงผลด้วยไฮไลต์และป้ายชื่อแทน")
            end
        end,
    })
    toggle(Tab, "แสดงผู้เล่นในทีมเดียวกัน", nil, "ShowAllies")
    slider(Tab, "ระยะสูงสุด", "MaxDistance", 100, 5000, 50)

    Tab:Section({ Title = "รายการแสดงผล" })
    toggle(Tab, "กรอบ (Box)", nil, "Box")
    toggle(Tab, "ชื่อ", nil, "Name")
    toggle(Tab, "ระยะทาง", nil, "Distance")
    toggle(Tab, "ค่าพลังชีวิต (ตัวเลข)", nil, "Health")
    toggle(Tab, "แถบพลังชีวิต", nil, "HealthBar")
    toggle(Tab, "เส้นโยง (Tracer)", nil, "Tracer")
    Tab:Dropdown({
        Title = "ตำแหน่งเริ่มต้นของเส้นโยง", Values = { "ล่าง", "กลาง", "บน" }, Value = S.TracerOrigin,
        Callback = function(v) S.TracerOrigin = v end,
    })
    toggle(Tab, "Chams (ไฮไลต์ตัวละคร)", nil, "Chams")
    slider(Tab, "ความโปร่งใสสีเติม", "FillTransparency", 0, 1, 0.05)
    slider(Tab, "ความโปร่งใสขอบ", "OutlineTransparency", 0, 1, 0.05)

    Tab:Section({ Title = "สีและทีม" })
    Tab:Dropdown({
        Title = "รูปแบบสี",
        Values = { "ตามทีมในเกม", "ศัตรู / ฝ่ายเดียวกัน", "สีเดียว" }, Value = S.ColorMode,
        Callback = function(v) S.ColorMode = v end,
    })
    color(Tab, "สีศัตรู", "EnemyColor")
    color(Tab, "สีฝ่ายเดียวกัน", "AllyColor")
    color(Tab, "สีผู้เล่นไม่มีทีม", "NeutralColor")
    color(Tab, "สีเดียว", "SingleColor")
    slider(Tab, "ขนาดตัวอักษร", "TextSize", 10, 24, 1)
    slider(Tab, "ความหนาเส้น", "Thickness", 1, 4, 1)

        local teamPara = Tab:Paragraph({ Title = "ทีมในเซิร์ฟเวอร์", Desc = esp.TeamSummary() })
    local running = true
    task.spawn(function()
        while running do
            pcall(function() teamPara:SetDesc(esp.TeamSummary()) end)
            task.wait(1.5)
        end
    end)

    -- ===== แท็บ ล็อคเป้า: กระสุนติดตาม (เปิดปุ่มเดียวใช้ได้เลย) =====
    -- ไม่ใช้ hookmetamethod/hookfunction (เกมนี้ตรวจ namecall hook) และ "ไม่ยุ่งกับกล้องของเรา"
    -- เป้า = ผู้เล่นที่อยู่ใกล้จุดเล็งของเรามากที่สุด (กลางจอ / ตำแหน่งเมาส์) มีวงกลมแดงขึ้นที่ตัวคนนั้น
    -- ยิงแล้วกระสุนจะพุ่งเข้าหาตัวคนที่มีวงกลมทันที
    local Plrs = game:GetService("Players")
    local RS = game:GetService("RunService")
    local UIS2 = game:GetService("UserInputService")
    local GS2 = game:GetService("GuiService")
    local me = Plrs.LocalPlayer

    local HB = {
        Enabled = false,
        Range = 1000,       -- ระยะสูงสุดที่ล็อค (studs) / ใช้เป็นระยะยิงอัตโนมัติเมื่ออ่านระยะของปืนไม่ได้
        UseHead = true,     -- เล็งหัวแทนลำตัว
        Current = nil,      -- ส่วนตัวของเป้าที่ล็อคอยู่ตอนนี้ (มีวงกลมแสดง)
        marker = nil,
        FovOn = false,      -- ล็อคเฉพาะคนที่อยู่ในวง FOV (ค่าเริ่มต้นปิด)
        Fov = 200,          -- รัศมีวง FOV (พิกเซล)
        ShowFov = false,    -- แสดงวง FOV (ค่าเริ่มต้นปิด)
        ShowLine = false,   -- เส้นจากจุดเล็งไปหาเป้า (ค่าเริ่มต้นปิด)
        Lead = false,       -- [LEAD] ดักทางเป้าที่วิ่ง (ใช้ BulletSpeed ของปืน) ค่าเริ่มต้นปิด
        ShowMarker = true,  -- แสดงวงกลมที่ตัวเป้า (ปิดได้ กระสุนยังติดตามเหมือนเดิม)
        HitFlash = false,   -- ยิงโดนผู้เล่นที่ล็อคอยู่ -> ตัวละครนั้นกระพริบแดง (ค่าเริ่มต้นปิด)
        SkipSafe = false,   -- [SAFE] ไม่เลือกผู้เล่นที่อยู่ในเขตปลอดภัย/มีเกราะป้องกัน (ค่าเริ่มต้นปิด)
        AutoPart = false,   -- [AUTOPART] ไกลเกินระยะที่ตั้ง -> เล็งลำตัวแทนหัวอัตโนมัติ (ค่าเริ่มต้นปิด)
        AutoPartDist = 150, -- studs: ใกล้กว่านี้เล็งหัว ไกลกว่านี้เล็งลำตัว
        ShrinkMarker = false, -- [MARKER] วงกลมที่เป้าเล็กลงตามระยะ (ค่าเริ่มต้นปิด)
        Tracer = false,     -- [TRACER] เส้นวิถีกระสุนจากปลายปืนไปจุดที่เล็ง (ค่าเริ่มต้นปิด)
        TracerTime = 0.6,   -- วินาทีที่เส้นอยู่ก่อนจางหาย
        lastTracer = 0,
        lastShot = 0, lastScan = 0, lastTargetChar = nil, lastTargetAt = 0, flashes = {},
        lastPick = 0, firing = false, mouseDown = false,
    }
    local hbConns, hooked = {}, setmetatable({}, { __mode = "k" })

    -- [PERSIST-GUN] ค่าเดิมของปืนต้องอยู่รอดแม้รันสคริปต์ซ้ำ (เช่นมือถือที่รันซ้ำบ่อย/รอบก่อนปิดไม่สนิท)
    -- เดิมเก็บค่าเดิมไว้ในตัวแปรของรอบนั้น รอบใหม่จึงไม่รู้ว่าปืนถูกแก้ค้างไว้ (เช่น Auto=true) แล้วไม่คืนให้ -> ยิงออโต้ค้าง
    -- RVX_GM_GEN = เลขรุ่น: รอบเก่าที่ยังเหลืออยู่ (ยังวนแก้ค่าปืนตามสวิตช์เก่า) จะเห็นว่าตัวเองล้าสมัยแล้วคืนค่า+ปิดตัวเอง
    local RVXG = (getgenv and getgenv()) or _G
    RVXG.RVX_GM_ORIG = RVXG.RVX_GM_ORIG or setmetatable({}, { __mode = "k" })   -- [Setting] = ค่าเดิมของ GUNMODS
    RVXG.RVX_KICK_ORIG = RVXG.RVX_KICK_ORIG or setmetatable({}, { __mode = "k" }) -- [Setting] = { [key] = ค่าเดิมของ recoil/knockback }
    RVXG.RVX_GM_GEN = (RVXG.RVX_GM_GEN or 0) + 1
    local gmGen = RVXG.RVX_GM_GEN

    local function myRoot()
        local c = me.Character
        return c and c:FindFirstChild("HumanoidRootPart")
    end

    -- รายการที่ raycast ต้องข้าม: ตัวละครผู้เล่นทุกคน (ไม่นับเป็นกำแพง)
    local function buildIgnore()
        local ig = {}
        for _, p in ipairs(Plrs:GetPlayers()) do
            if p.Character then ig[#ig + 1] = p.Character end
        end
        return ig
    end

    -- [PERF] จำรายการข้ามไว้ 0.5 วิ (เดิมสร้างใหม่ทุกเฟรม) และจำผลเช็กกำแพงต่อเป้า 0.1 วิ (เดิม raycast ทุกเฟรมทุกคน)
    local igCache, igAt = {}, 0
    local function getIgnore()
        local now = os.clock()
        if now - igAt > 0.5 then igCache, igAt = buildIgnore(), now end
        return igCache
    end
    local visCache = setmetatable({}, { __mode = "k" })
    local isVisible
    local function isVisibleCached(part, base)
        local now = os.clock()
        local e = visCache[part]
        if e and now - e.t < 0.1 then return e.v end
        local v = isVisible(part, base)
        visCache[part] = { t = now, v = v }
        return v
    end

    -- ตรวจว่า "เห็นเป้าตรงๆ" ไหม จากกล้องถึงเป้าต้องไม่มีกำแพง/สิ่งของทึบบัง
    function isVisible(part, baseIgnore)
        local cam = workspace.CurrentCamera
        if not (cam and part and part.Parent) then return false end
        local ig = {}
        for i, v in ipairs(baseIgnore or buildIgnore()) do ig[i] = v end
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.IgnoreWater = true
        local from = cam.CFrame.Position
        for _ = 1, 6 do
            rp.FilterDescendantsInstances = ig
            local res = workspace:Raycast(from, part.Position - from, rp)
            if not res then return true end
            local h = res.Instance
            if h:IsA("Terrain") then return false end
            if h.CanCollide and h.Transparency < 0.9 then return false end
            ig[#ig + 1] = h -- ของโปร่งใส/ไม่ชน ข้ามไปแล้วยิงต่อ
            from = res.Position
        end
        return true
    end

    -- จุดเล็งบนหน้าจอ (พิกัดเดียวกับ WorldToViewportPoint และ Drawing): เมาส์ปกติ = ตำแหน่งเมาส์ / ล็อคกลางจอและมือถือ = กลางจอ
    local function aimPoint()
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(960, 540)
        if not (RVXM and RVXM.IS_MOBILE) and UIS2.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
            local ok, m = pcall(function() return UIS2:GetMouseLocation() end)
            if ok and m then return m end
        end
        return vp / 2
    end

    -- ===== [SAFE] ตรวจเขตปลอดภัย / ผู้เล่นที่ยิงไม่เข้า =====
    -- ไม่รู้กลไกเขตปลอดภัยของเกมแน่ชัด จึงตรวจหลายทางพร้อมกัน (ข้อใดข้อหนึ่งเข้าเงื่อนไข = ถือว่าปลอดภัย):
    --  1) ตัวละครมี ForceField  2) Attribute ของตัวละคร/Humanoid/ผู้เล่นที่ชื่อบ่งว่าปลอดภัย/อมตะ
    --  3) ยืนอยู่ในชิ้นส่วนแมพที่ชื่อเหมือนเขตปลอดภัย (สแกนทุก 10 วิ)
    local zoneParts, zoneScanAt, zoneScanning = {}, -1e9, false
    local function nameIsSafeZone(n)
        n = string.lower(n)
        return n:find("safezone", 1, true) or n:find("safe_zone", 1, true) or n:find("safe zone", 1, true)
            or n:find("safearea", 1, true) or n:find("safe_area", 1, true) or n:find("nopvp", 1, true)
            or n:find("no_pvp", 1, true) or n:find("greenzone", 1, true) or n:find("sanctuary", 1, true)
            or n:find("ปลอดภัย", 1, true)
    end
    local function scanZones()
        if zoneScanning then return end
        zoneScanning = true
        task.spawn(function()
            local found, n = {}, 0
            local ok = pcall(function()
                for _, inst in ipairs(workspace:GetDescendants()) do
                    n += 1
                    if n % 4000 == 0 then task.wait() end -- แบ่งทำทีละช่วง กันกระตุก
                    if nameIsSafeZone(inst.Name) then
                        if inst:IsA("BasePart") then
                            found[#found + 1] = inst
                        elseif inst:IsA("Model") or inst:IsA("Folder") then
                            local c = 0
                            for _, d in ipairs(inst:GetDescendants()) do
                                if d:IsA("BasePart") then
                                    found[#found + 1] = d
                                    c += 1
                                    if c >= 80 then break end
                                end
                            end
                        end
                    end
                end
            end)
            if ok then zoneParts = found end
            zoneScanAt = os.clock()
            zoneScanning = false
        end)
    end
    local function inPart(part, pos)
        local ok, res = pcall(function()
            local rel = part.CFrame:PointToObjectSpace(pos)
            local h = part.Size / 2
            -- เผื่อความสูงด้านบน 20 studs (เขตที่เป็นแผ่นบางๆ ที่ผู้เล่นยืนอยู่บน)
            return math.abs(rel.X) <= h.X and math.abs(rel.Z) <= h.Z and rel.Y <= h.Y + 20 and rel.Y >= -h.Y - 5
        end)
        return ok and res
    end
    local function attrSafe(inst)
        if not inst then return false end
        local ok, attrs = pcall(function() return inst:GetAttributes() end)
        if not (ok and type(attrs) == "table") then return false end
        for k, v in pairs(attrs) do
            local kl = string.lower(tostring(k))
            if kl:find("safe", 1, true) or kl:find("invinc", 1, true) or kl:find("godmode", 1, true)
                or kl:find("protect", 1, true) or kl:find("forcefield", 1, true) then
                if v == true or (type(v) == "number" and v > 0) then return true end
            elseif kl:find("pvp", 1, true) and v == false then
                return true
            end
        end
        return false
    end
    local safeCache = setmetatable({}, { __mode = "k" })
    local function isSafePlayer(p, ch, root)
        local now = os.clock()
        local e = safeCache[ch]
        if e and now - e.t < 0.25 then return e.v end
        local v = false
        if ch:FindFirstChildOfClass("ForceField") then
            v = true
        elseif attrSafe(ch) or attrSafe(ch:FindFirstChildOfClass("Humanoid")) or attrSafe(p) then
            v = true
        else
            local pos = root.Position
            if now - zoneScanAt > 10 then scanZones() end
            for _, part in ipairs(zoneParts) do
                if part.Parent and inPart(part, pos) then v = true break end
            end
        end
        safeCache[ch] = { t = now, v = v }
        return v
    end

    -- หาศัตรูที่ใกล้จุดเล็งที่สุด (วัดบนหน้าจอ) และต้องไม่มีกำแพงบัง -> คืนกลางตัว (HumanoidRootPart)
    -- [STICKY] เป้าเดิมที่ยังใช้ได้จะถูกล็อคต่อ จนกว่าจะมีคนใหม่ใกล้จุดเล็งกว่าชัดเจน (กันวงกลม/เล็งสลับไปมา)
    local function pickTarget()
        local cam = workspace.CurrentCamera
        local origin = myRoot()
        if not (cam and origin) then return nil end
        local aim = aimPoint()
        local cur = HB.Current
        local cands, curC = {}, nil
        for _, p in ipairs(Plrs:GetPlayers()) do
            if p ~= me and not (me.Team ~= nil and p.Team == me.Team) then
                local ch = p.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                local root = ch and ch:FindFirstChild("HumanoidRootPart")
                if hum and root and hum.Health > 0
                    and (root.Position - origin.Position).Magnitude <= HB.Range
                    and not (HB.SkipSafe and isSafePlayer(p, ch, root)) then
                    local v, onScreen = cam:WorldToViewportPoint(root.Position)
                    if onScreen and v.Z > 0 then
                        local dd = (Vector2.new(v.X, v.Y) - aim).Magnitude
                        local lim = HB.Fov * ((root == cur) and 1.25 or 1) -- เป้าเดิมได้ขอบวงกว้างขึ้น 25% (ไม่หลุดง่ายตรงขอบ)
                        if not HB.FovOn or dd <= lim then -- [FOV] ล็อคเฉพาะคนที่อยู่ในวง
                            local c = { part = root, d = dd }
                            cands[#cands + 1] = c
                            if root == cur then curC = c end
                        end
                    end
                end
            end
        end
        table.sort(cands, function(a, b) return a.d < b.d end)
        local base = getIgnore()
        local curOk = curC ~= nil and isVisibleCached(curC.part, base)
        for _, c in ipairs(cands) do
            if isVisibleCached(c.part, base) then -- คนที่ใกล้จุดเล็งสุดและไม่หลังกำแพง
                if curOk and c.part ~= cur and c.d > curC.d * 0.65 then return cur end
                return c.part
            end
        end
        return nil
    end

    local function targetAlive(part)
        if not part or not part.Parent then return false end
        local hum = part.Parent:FindFirstChildOfClass("Humanoid")
        return hum ~= nil and hum.Health > 0
    end

    -- วงกลมเล็กมินิมอลที่กลางตัวเป้า (วงแหวนบางสีขาว + จุดเล็ก)
    local function ensureMarker()
        if HB.marker and HB.marker.Parent then return HB.marker end
        local bb = Instance.new("BillboardGui")
        bb.Name = "RVX_HomingMark"
        bb.AlwaysOnTop = true
        bb.LightInfluence = 0
        bb.Size = UDim2.fromOffset(26, 26)
        local ring = Instance.new("Frame")
        ring.Size = UDim2.fromScale(1, 1)
        ring.BackgroundColor3 = Color3.new(1, 1, 1)
        ring.BackgroundTransparency = 0.9
        ring.BorderSizePixel = 0
        ring.Parent = bb
        local c1 = Instance.new("UICorner") c1.CornerRadius = UDim.new(1, 0) c1.Parent = ring
        local st = Instance.new("UIStroke")
        st.Color = Color3.new(1, 1, 1)
        st.Thickness = 1.5
        st.Transparency = 0.1
        st.Parent = ring
        local dot = Instance.new("Frame")
        dot.AnchorPoint = Vector2.new(0.5, 0.5)
        dot.Position = UDim2.fromScale(0.5, 0.5)
        dot.Size = UDim2.fromOffset(4, 4)
        dot.BackgroundColor3 = Color3.new(1, 1, 1)
        dot.BorderSizePixel = 0
        dot.Parent = ring
        local c2 = Instance.new("UICorner") c2.CornerRadius = UDim.new(1, 0) c2.Parent = dot
        local host
        if gethui then local ok, h = pcall(gethui) if ok then host = h end end
        host = host or game:GetService("CoreGui")
        if not pcall(function() bb.Parent = host end) then
            bb.Parent = me:FindFirstChild("PlayerGui")
        end
        HB.marker = bb
        return bb
    end

    -- ===== ล็อคเป้าผ่าน Crosshair ของปืน =====
    -- ทิศยิงของ GunScript_Local = GunGUI.Crosshair.AbsolutePosition -> ScreenPointToRay -> CastRay จากกล้อง
    -- เราเลื่อน Crosshair ไปทับตัวเป้าทุกเฟรม (หลังปืนวางตำแหน่งของมันแล้ว) ปืนคำนวณแล้วยิงเองตามปกติ
    -- ไม่ hook ไม่ยิง Remote เอง ไม่แตะกล้อง
    local crossCache, crossNext = nil, 0
    local function findCrosshair()
        if crossCache and crossCache.Parent then return crossCache end
        crossCache = nil
        local now = os.clock()
        if now < crossNext then return nil end
        crossNext = now + 0.5
        local pg = me:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end
        for _, g in ipairs(pg:GetDescendants()) do
            if g.Name == "Crosshair" and g:IsA("GuiObject") and g:FindFirstChild("Main") then
                crossCache = g
                return g
            end
        end
        return nil
    end

    local function aimPart(root)
        if HB.UseHead then
            -- [AUTOPART] ไกลเกินระยะที่ตั้ง -> ใช้ลำตัว (หัวเล็กและกระสุนพลาดง่ายเมื่อไกล)
            if HB.AutoPart then
                local cam = workspace.CurrentCamera
                if cam and (root.Position - cam.CFrame.Position).Magnitude > HB.AutoPartDist then
                    return root
                end
            end
            local h = root.Parent and root.Parent:FindFirstChild("Head")
            if h then return h end
        end
        return root
    end

    local leadFn = nil -- กำหนดทีหลัง (ต้องใช้ settingOf ที่ประกาศภายหลัง)
    local function aimWorldPos(tgt)
        if HB.Lead and leadFn then
            local ok, p = pcall(leadFn, tgt)
            if ok and typeof(p) == "Vector3" then return p end
        end
        return aimPart(tgt).Position
    end

    -- ย้ายจุดเล็ง (Crosshair) ของปืนไปทับเป้าหมายที่ล็อกอยู่
    local function aimCrosshair()
        local tgt = HB.Current
        local cam = workspace.CurrentCamera
        if not (tgt and tgt.Parent and cam) then return end
        local cross = findCrosshair()
        local parent = cross and cross.Parent
        if not (parent and parent:IsA("GuiBase2d")) then return end
        local v = cam:WorldToScreenPoint(aimWorldPos(tgt))
        if v.Z <= 0 then return end
        -- ตั้ง Position จากพิกัดหน้าจอโดยตรง (ไม่อ่าน AbsolutePosition ของตัวเอง กันค่าค้างสะสม)
        local pa, ap, sz = parent.AbsolutePosition, cross.AnchorPoint, cross.AbsoluteSize
        cross.Position = UDim2.fromOffset(v.X - pa.X + ap.X * sz.X, v.Y - pa.Y + ap.Y * sz.Y)
    end

    -- ===== [FOV/LINE] วง FOV + เส้นไปหาเป้า (ใช้ Drawing ถ้ามี ไม่มีใช้ GUI แทน) =====
    local ov = { ready = false, useDraw = (type(Drawing) == "table" or type(Drawing) == "userdata") }
    local function ovInit()
        if ov.ready then return end
        ov.ready = true
        if ov.useDraw then
            local ok = pcall(function()
                ov.circle = Drawing.new("Circle")
                ov.circle.Thickness, ov.circle.NumSides, ov.circle.Filled = 1.5, 64, false
                ov.circle.Color, ov.circle.Transparency, ov.circle.Visible = Color3.new(1, 1, 1), 0.85, false
                ov.line = Drawing.new("Line")
                ov.line.Thickness, ov.line.Color, ov.line.Transparency, ov.line.Visible = 1.5, Color3.fromRGB(255, 80, 80), 1, false
            end)
            if ok then return end
            ov.useDraw = false
            pcall(function() if ov.circle then ov.circle:Remove() end end)
            pcall(function() if ov.line then ov.line:Remove() end end)
            ov.circle, ov.line = nil, nil
        end
        local sg = Instance.new("ScreenGui")
        sg.Name = "RVX_AimOverlay"
        sg.IgnoreGuiInset = true
        sg.ResetOnSpawn = false
        sg.DisplayOrder = 999
        local c = Instance.new("Frame")
        c.AnchorPoint, c.BackgroundTransparency, c.Visible = Vector2.new(0.5, 0.5), 1, false
        c.Parent = sg
        local cc = Instance.new("UICorner") cc.CornerRadius = UDim.new(1, 0) cc.Parent = c
        local st = Instance.new("UIStroke") st.Color, st.Thickness, st.Transparency = Color3.new(1, 1, 1), 1.5, 0.15 st.Parent = c
        local l = Instance.new("Frame")
        l.AnchorPoint, l.BorderSizePixel, l.BackgroundColor3, l.Visible = Vector2.new(0.5, 0.5), 0, Color3.fromRGB(255, 80, 80), false
        l.Parent = sg
        local host
        if gethui then local okH, h = pcall(gethui) if okH then host = h end end
        host = host or game:GetService("CoreGui")
        if not pcall(function() sg.Parent = host end) then sg.Parent = me:FindFirstChild("PlayerGui") end
        ov.gui, ov.gCircle, ov.gLine = sg, c, l
    end
    local function ovCircle(show, pos, r)
        if ov.useDraw then
            if not ov.circle then return end
            ov.circle.Visible = show
            if show then ov.circle.Position, ov.circle.Radius = pos, r end
        elseif ov.gCircle then
            ov.gCircle.Visible = show
            if show then
                ov.gCircle.Position = UDim2.fromOffset(pos.X, pos.Y)
                ov.gCircle.Size = UDim2.fromOffset(r * 2, r * 2)
            end
        end
    end
    local function ovLine(show, a, b)
        if ov.useDraw then
            if not ov.line then return end
            ov.line.Visible = show
            if show then ov.line.From, ov.line.To = a, b end
        elseif ov.gLine then
            ov.gLine.Visible = show
            if show then
                local d = b - a
                ov.gLine.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
                ov.gLine.Size = UDim2.fromOffset(math.max(1, d.Magnitude), 2)
                ov.gLine.Rotation = math.deg(math.atan2(d.Y, d.X))
            end
        end
    end
    local function ovHide()
        if not ov.ready then return end
        ovCircle(false) ovLine(false)
    end
    local function ovDestroy()
        pcall(function() if ov.circle then ov.circle:Remove() end end)
        pcall(function() if ov.line then ov.line:Remove() end end)
        pcall(function() if ov.gui then ov.gui:Destroy() end end)
        ov.circle, ov.line, ov.gui, ov.gCircle, ov.gLine, ov.ready = nil, nil, nil, nil, nil, false
    end
    local function updateOverlay()
        local cam = workspace.CurrentCamera
        if not cam then return end
        ovInit()
        local aim = aimPoint()
        ovCircle(HB.Enabled and HB.FovOn and HB.ShowFov, aim, HB.Fov)
        local showL, tp = false, nil
        if HB.Enabled and HB.ShowLine and HB.Current and HB.Current.Parent then
            local v = cam:WorldToViewportPoint(aimPart(HB.Current).Position)
            if v.Z > 0 then showL, tp = true, Vector2.new(v.X, v.Y) end
        end
        ovLine(showL, aim, tp)
    end

    -- ===== [GUN] หาค่ารีคอยล์/แรงผลักของปืนที่ถืออยู่ (จากชื่อ Attribute และ Value ในปืน) =====
    local function currentTool()
        local ch = me.Character
        return ch and ch:FindFirstChildOfClass("Tool")
    end
    local gmTbl  = setmetatable({}, { __mode = "k" })   -- [Tool] = Setting
    local function settingOf(tool)
        if not tool then return nil end
        local S = gmTbl[tool]
        if S then return S end
        local sm = tool:FindFirstChild("Setting")
        if not (sm and sm:IsA("ModuleScript")) then return nil end
        local ok, t = pcall(require, sm)
        if ok and type(t) == "table" then gmTbl[tool] = t return t end
        return nil
    end
    -- [LEAD] จุดเล็งดักทาง: เป้าวิ่งแนวราบ x เวลากระสุนบิน (ระยะ / BulletSpeed ของปืน) / ปืนที่อ่านความเร็วไม่ได้ = ไม่ดัก
    leadFn = function(part)
        local cam = workspace.CurrentCamera
        local pos = aimPart(part).Position
        local root = part.Parent and part.Parent:FindFirstChild("HumanoidRootPart")
        local S = settingOf(currentTool())
        local speed = S and tonumber(rawget(S, "BulletSpeed"))
        if not (cam and root and speed and speed > 0) then return pos end
        local t = math.min((pos - cam.CFrame.Position).Magnitude / speed, 0.5)
        local vel = root.AssemblyLinearVelocity
        return pos + Vector3.new(vel.X, 0, vel.Z) * t
    end
    -- รอบเก่าที่ยังเหลืออยู่ (มีรอบใหม่เริ่มแล้ว) ให้เก็บกวาดเฉพาะของรอบนี้
    local function onHeartbeat()
        if RVXG.RVX_GM_GEN ~= gmGen then
            HB.Enabled = false
            for hl in pairs(HB.flashes) do pcall(function() hl:Destroy() end) end
            table.clear(HB.flashes)
            if HB.trClear then pcall(HB.trClear) end
            pcall(ovDestroy)
            if HB.marker then pcall(function() HB.marker:Destroy() end) HB.marker = nil end
            for _, c in ipairs(hbConns) do pcall(function() c:Disconnect() end) end
            table.clear(hbConns)
        end
    end

    -- ===== [HITFLASH] ยิงโดนเป้าที่ล็อคอยู่ -> ตัวละครกระพริบแดง =====
    -- ตรวจจาก "เลือดของผู้เล่นลดลง" ภายใน 0.9 วิหลังเรายิง และต้องเป็นคนที่เรากำลังล็อค/เพิ่งล็อค
    -- (ไม่ยิง Remote ไม่ hook) เอฟเฟกต์ใช้ Highlight วางใน gethui จึงไม่ยุ่งกับตัวละครในเกม
    local hpCache = setmetatable({}, { __mode = "k" })
    local lastFlashAt = setmetatable({}, { __mode = "k" })
    local TweenSvc = game:GetService("TweenService")
    local function flashChar(ch)
        if not (ch and ch.Parent) then return end
        local now = os.clock()
        if lastFlashAt[ch] and now - lastFlashAt[ch] < 0.2 then return end
        lastFlashAt[ch] = now
        local hl = Instance.new("Highlight")
        hl.Name = "RVX_HitFlash"
        hl.Adornee = ch
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillColor = Color3.fromRGB(255, 0, 0)
        hl.OutlineColor = Color3.fromRGB(255, 60, 60)
        hl.FillTransparency = 1
        hl.OutlineTransparency = 1
        local host
        if gethui then local ok, h = pcall(gethui) if ok then host = h end end
        host = host or game:GetService("CoreGui")
        if not pcall(function() hl.Parent = host end) then hl.Parent = me:FindFirstChild("PlayerGui") end
        HB.flashes[hl] = true
        task.spawn(function()
            -- กระพริบ 2 ครั้ง: สว่างแดงทันที แล้วจางลง
            for _ = 1, 2 do
                if not hl.Parent then break end
                hl.FillTransparency, hl.OutlineTransparency = 0.25, 0
                local tw = TweenSvc:Create(hl, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    { FillTransparency = 1, OutlineTransparency = 1 })
                tw:Play()
                task.wait(0.2)
            end
            HB.flashes[hl] = nil
            pcall(function() hl:Destroy() end)
        end)
    end
    local function checkHits(now)
        if now - HB.lastScan < 0.05 then return end
        HB.lastScan = now
        if HB.firing then HB.lastShot = now end -- กดค้างยิงต่อเนื่อง
        local recent = (now - HB.lastShot) <= 0.9
        local curChar = HB.Current and HB.Current.Parent
        if curChar then HB.lastTargetChar, HB.lastTargetAt = curChar, now end
        for _, p in ipairs(Plrs:GetPlayers()) do
            if p ~= me then
                local ch = p.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                if hum then
                    local hp, prev = hum.Health, hpCache[hum]
                    hpCache[hum] = hp
                    if prev and hp < prev and recent
                        and (ch == curChar or (ch == HB.lastTargetChar and now - HB.lastTargetAt < 1.2)) then
                        flashChar(ch)
                    end
                end
            end
        end
    end

    -- ===== [TRACER] เส้นวิถีกระสุน: ยิงแล้วมีเส้นบางๆ จากปลายปืนไปจุดที่เล็ง แล้วจางหาย =====
    -- ปลายเส้นคือ "จุดที่ล็อคเล็งจริง" (รวมค่าชดเชย Lead ถ้าเปิดอยู่) มีจุดกลมที่ปลาย
    -- ใช้ดูว่า Lead ดักเป้าที่วิ่งได้ถูกจุดไหม / วาดบนหน้าจอ (Drawing หรือ GUI ใน gethui) ไม่สร้างของในแมพ
    local tracers = {}
    local trDraw = (type(Drawing) == "table" or type(Drawing) == "userdata")
    local trGui = nil
    local TR_COL = Color3.fromRGB(120, 220, 255)
    local TR_DOT = Color3.fromRGB(255, 90, 90)
    local function trEnsureGui()
        if trGui and trGui.Parent then return trGui end
        local sg = Instance.new("ScreenGui")
        sg.Name = "RVX_TracerGui"
        sg.IgnoreGuiInset = true
        sg.ResetOnSpawn = false
        sg.DisplayOrder = 998
        local host
        if gethui then local ok, h = pcall(gethui) if ok then host = h end end
        host = host or game:GetService("CoreGui")
        if not pcall(function() sg.Parent = host end) then sg.Parent = me:FindFirstChild("PlayerGui") end
        trGui = sg
        return sg
    end
    local function trNew()
        local o = {}
        if trDraw then
            local ok = pcall(function()
                o.line = Drawing.new("Line")
                o.line.Thickness, o.line.Color, o.line.Visible = 1.5, TR_COL, false
                o.dot = Drawing.new("Circle")
                o.dot.Radius, o.dot.NumSides, o.dot.Filled, o.dot.Color, o.dot.Visible = 4, 16, true, TR_DOT, false
            end)
            if ok then o.draw = true return o end
            pcall(function() if o.line then o.line:Remove() end end)
            pcall(function() if o.dot then o.dot:Remove() end end)
            o.line, o.dot = nil, nil
            trDraw = false
        end
        local sg = trEnsureGui()
        local l = Instance.new("Frame")
        l.AnchorPoint, l.BorderSizePixel, l.BackgroundColor3, l.Visible = Vector2.new(0.5, 0.5), 0, TR_COL, false
        l.Parent = sg
        local d = Instance.new("Frame")
        d.AnchorPoint, d.BorderSizePixel, d.BackgroundColor3, d.Visible = Vector2.new(0.5, 0.5), 0, TR_DOT, false
        d.Size = UDim2.fromOffset(8, 8)
        local dc = Instance.new("UICorner") dc.CornerRadius = UDim.new(1, 0) dc.Parent = d
        d.Parent = sg
        o.gl, o.gd = l, d
        return o
    end
    local function trFree(o)
        pcall(function() if o.line then o.line:Remove() end end)
        pcall(function() if o.dot then o.dot:Remove() end end)
        pcall(function() if o.gl then o.gl:Destroy() end end)
        pcall(function() if o.gd then o.gd:Destroy() end end)
    end
    -- alpha: 1 = ชัดสุด -> 0 = หายไป
    local function trSet(o, show, a, b, alpha)
        if o.draw then
            o.line.Visible, o.dot.Visible = show, show
            if show then
                o.line.From, o.line.To, o.line.Transparency = a, b, alpha
                o.dot.Position, o.dot.Transparency = b, alpha
            end
        else
            o.gl.Visible, o.gd.Visible = show, show
            if show then
                local d = b - a
                o.gl.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
                o.gl.Size = UDim2.fromOffset(math.max(1, d.Magnitude), 2)
                o.gl.Rotation = math.deg(math.atan2(d.Y, d.X))
                o.gl.BackgroundTransparency = 1 - alpha
                o.gd.Position = UDim2.fromOffset(b.X, b.Y)
                o.gd.BackgroundTransparency = 1 - alpha
            end
        end
    end
    local function trClear()
        for _, t in ipairs(tracers) do trFree(t.o) end
        table.clear(tracers)
        pcall(function() if trGui then trGui:Destroy() end end)
        trGui = nil
    end
    HB.trClear = trClear
    -- ปลายปืน: Attachment/ชิ้นส่วนชื่อ Muzzle/FirePoint ถ้าไม่มีใช้ Handle ของปืน ไม่มีอีกใช้ตัวเรา
    local function muzzlePos()
        local tool = currentTool()
        if tool then
            local m = tool:FindFirstChild("Muzzle", true) or tool:FindFirstChild("FirePoint", true) or tool:FindFirstChild("Handle")
            if m then
                if m:IsA("Attachment") then return m.WorldPosition end
                if m:IsA("BasePart") then return m.Position end
            end
        end
        local r = myRoot()
        return r and r.Position
    end
    local function trInterval()
        local S = settingOf(currentTool())
        local fr = S and tonumber(rawget(S, "FireRate"))
        return math.clamp(fr or 0.2, 0.06, 1)
    end
    local function trSpawn(now)
        local tgt = HB.Current
        if not (tgt and tgt.Parent) then return end
        local a = muzzlePos()
        if not a then return end
        HB.lastTracer = now
        local okB, b = pcall(aimWorldPos, tgt)
        if not (okB and typeof(b) == "Vector3") then return end
        if #tracers >= 10 then
            trFree(tracers[1].o)
            table.remove(tracers, 1)
        end
        local okN, o = pcall(trNew)
        if not okN or not o then return end
        tracers[#tracers + 1] = { o = o, a = a, b = b, t0 = now }
    end
    local function trUpdate(now)
        local cam = workspace.CurrentCamera
        local life = math.max(0.1, HB.TracerTime)
        for i = #tracers, 1, -1 do
            local t = tracers[i]
            local age = now - t.t0
            if age >= life or not cam then
                trFree(t.o)
                table.remove(tracers, i)
            else
                local va = cam:WorldToViewportPoint(t.a)
                local vb = cam:WorldToViewportPoint(t.b)
                trSet(t.o, va.Z > 0 and vb.Z > 0, Vector2.new(va.X, va.Y), Vector2.new(vb.X, vb.Y), 1 - age / life)
            end
        end
    end

    local function step(dt)
        if HB.Enabled then
            local now = os.clock()
            if HB.HitFlash then checkHits(now) end
            if HB.Current and not targetAlive(HB.Current) then HB.Current = nil end
            if now - HB.lastPick >= 0.05 then -- [PERF] เลือกเป้า 20 ครั้ง/วิ (เดิมทุกเฟรม) ส่วนการเล็งยังทำทุกเฟรม
                HB.lastPick = now
                local newT = pickTarget()
                HB.Current = newT
            end
            local mk = ensureMarker()
            mk.Adornee = HB.Current
            mk.Enabled = HB.ShowMarker and HB.Current ~= nil
            do -- [MARKER] ยิ่งไกลวงยิ่งเล็ก (26px ที่ระยะ <= 80 studs ลดลงถึง 8px)
                local px = 26
                local cam0 = workspace.CurrentCamera
                if HB.ShrinkMarker and HB.Current and cam0 then
                    local d0 = (HB.Current.Position - cam0.CFrame.Position).Magnitude
                    px = math.clamp(26 * 80 / math.max(d0, 1), 8, 26)
                end
                mk.Size = UDim2.fromOffset(px, px)
            end
            aimCrosshair()
            updateOverlay()
            if HB.Tracer then
                if HB.firing and HB.Current and HB.Current.Parent and now - HB.lastTracer >= trInterval() then
                    trSpawn(now)
                end
                trUpdate(now)
            elseif #tracers > 0 then
                trClear()
            end
        else
            if #tracers > 0 then trClear() end
            if HB.marker then HB.marker.Enabled = false end
            HB.Current = nil
            ovHide()
        end
    end
    -- ลำดับท้ายสุดของเฟรม เพื่อให้ทับตำแหน่งที่ปืนตั้งเอง
    pcall(function() RS:UnbindFromRenderStep("RVX_HomingCross") end)
    pcall(function() RS:BindToRenderStep("RVX_HomingCross", Enum.RenderPriority.Last.Value + 10, step) end)
    -- ก่อนปืนรับคลิก ย้ำตำแหน่งอีกรอบ
    hbConns[#hbConns + 1] = UIS2.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if HB.Enabled and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
            HB.firing = true
            HB.lastShot = os.clock()
            if t == Enum.UserInputType.MouseButton1 then HB.mouseDown = true end
            pcall(aimCrosshair)
        end
    end)
    hbConns[#hbConns + 1] = UIS2.InputEnded:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 then HB.mouseDown = false end
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then HB.firing = false end
    end)
    hbConns[#hbConns + 1] = RS.Heartbeat:Connect(function() pcall(onHeartbeat) end)

    function HB.Destroy()
        HB.Enabled = false
        for hl in pairs(HB.flashes) do pcall(function() hl:Destroy() end) end
        table.clear(HB.flashes)
        if HB.trClear then pcall(HB.trClear) end
        pcall(ovDestroy)
        for _, c in ipairs(hbConns) do pcall(function() c:Disconnect() end) end
        table.clear(hbConns)
        pcall(function() RS:UnbindFromRenderStep("RVX_HomingCross") end)
        if HB.marker then pcall(function() HB.marker:Destroy() end) HB.marker = nil end
    end

    local AimTab = Parent:Tab({ Title = "ล็อกเป้าหมาย", Icon = "crosshair" })
    AimTab:Section({ Title = "กระสุนติดตามเป้าหมาย" })
    AimTab:Toggle({
        Title = "เปิดใช้งานกระสุนติดตาม",
        Desc = "แสดงวงกลมที่ตัวผู้เล่นซึ่งอยู่ใกล้จุดเล็งที่สุด (ไม่รวมผู้ที่อยู่หลังสิ่งกีดขวาง) กระสุนจะโดนเป้าหมายนั้นโดยไม่ล็อกมุมกล้อง",
        Value = HB.Enabled,
        Callback = function(v) HB.Enabled = v end,
    })
    AimTab:Toggle({
        Title = "แสดงวงกลมที่เป้าหมาย",
        Desc = "ปิดแล้วจะไม่เห็นวงกลมที่ตัวผู้เล่น แต่กระสุนยังติดตามเป้าหมายตามปกติ",
        Value = HB.ShowMarker,
        Callback = function(v)
            HB.ShowMarker = v
            if not v and HB.marker then HB.marker.Enabled = false end
        end,
    })
    AimTab:Toggle({
        Title = "กระพริบแดงเมื่อยิงโดน",
        Desc = "เมื่อยิงโดนผู้เล่นที่ล็อกอยู่ ตัวละครนั้นจะกระพริบสีแดง (ตรวจจากเลือดที่ลดลงหลังยิง หากมีคนอื่นทำดาเมจพร้อมกันอาจกระพริบได้เช่นกัน)",
        Value = HB.HitFlash,
        Callback = function(v) HB.HitFlash = v end,
    })
    AimTab:Toggle({
        Title = "ไม่เล็งผู้เล่นในเขตปลอดภัย",
        Desc = "ข้ามผู้เล่นที่มีเกราะป้องกัน/อยู่ในเขตปลอดภัย (ตรวจจาก ForceField เช่น SafeZoneFF/JailFF, สถานะของตัวละคร และชิ้นส่วนแมพที่ชื่อเหมือนเขตปลอดภัย)",
        Value = HB.SkipSafe,
        Callback = function(v) HB.SkipSafe = v end,
    })
    AimTab:Toggle({
        Title = "เล็งลำตัวอัตโนมัติเมื่ออยู่ไกล",
        Desc = "เมื่อเลือก \"หัว\" ไว้ ถ้าเป้าไกลเกินระยะที่ตั้งจะเล็งลำตัวแทนอัตโนมัติ เพราะหัวเล็กและกระสุนพลาดง่ายเมื่อไกล",
        Value = HB.AutoPart,
        Callback = function(v) HB.AutoPart = v end,
    })
    AimTab:Slider({
        Title = "ระยะเปลี่ยนจากหัวเป็นลำตัว", Desc = "หน่วย studs", Step = 10,
        Value = { Min = 30, Max = 600, Default = HB.AutoPartDist },
        Callback = function(v) HB.AutoPartDist = v end,
    })
    AimTab:Toggle({
        Title = "วงกลมเล็กลงเมื่อเป้าอยู่ไกล",
        Desc = "ยิ่งเป้าไกลวงกลมที่ตัวเป้ายิ่งเล็กลง (จาก 26 เหลือต่ำสุด 8 พิกเซล) ไม่บังเป้าตอนยิงระยะไกล",
        Value = HB.ShrinkMarker,
        Callback = function(v) HB.ShrinkMarker = v end,
    })
    AimTab:Toggle({
        Title = "เส้นวิถีกระสุน (Tracer)",
        Desc = "ยิงแล้วมีเส้นบางจากปลายปืนไปยังจุดที่ล็อกเล็ง ปลายเส้นมีจุดสีแดง แล้วจางหายไป ใช้ตรวจว่าการชดเชยเป้าหมายที่เคลื่อนที่ตรงจุดหรือไม่",
        Value = HB.Tracer,
        Callback = function(v)
            HB.Tracer = v
            if not v and HB.trClear then pcall(HB.trClear) end
        end,
    })
    AimTab:Slider({
        Title = "ระยะเวลาที่เส้นวิถีค้างอยู่", Desc = "หน่วยมิลลิวินาที", Step = 100,
        Value = { Min = 200, Max = 2000, Default = math.floor(HB.TracerTime * 1000) },
        Callback = function(v) HB.TracerTime = v / 1000 end,
    })
    AimTab:Dropdown({
        Title = "ตำแหน่งที่เล็ง", Values = { "ลำตัว", "หัว" }, Value = "หัว",
        Callback = function(v) HB.UseHead = (v == "หัว") end,
    })
    AimTab:Slider({
        Title = "ระยะล็อกสูงสุด", Desc = "หน่วย studs ผู้เล่นที่อยู่ไกลกว่าค่านี้จะไม่ถูกล็อก", Step = 50,
        Value = { Min = 100, Max = 3000, Default = HB.Range },
        Callback = function(v) HB.Range = v end,
    })

    AimTab:Toggle({
        Title = "ชดเชยการเคลื่อนที่ของเป้าหมาย",
        Desc = "เล็งนำหน้าเป้าหมายที่กำลังเคลื่อนที่ตามความเร็วกระสุนของอาวุธ เหมาะกับอาวุธที่กระสุนมีเวลาเดินทาง หากเป็นอาวุธที่ถึงเป้าหมายทันทีให้ปิดใช้งาน",
        Value = HB.Lead,
        Callback = function(v) HB.Lead = v end,
    })

    AimTab:Section({ Title = "วง FOV และเส้นนำเล็ง" })
    AimTab:Toggle({
        Title = "ล็อกเฉพาะผู้เล่นในวง FOV",
        Desc = "เปิดใช้งาน: ล็อกเฉพาะผู้เล่นที่อยู่ในวง ปิดใช้งาน: ล็อกผู้เล่นทุกคนที่อยู่ในหน้าจอ",
        Value = HB.FovOn,
        Callback = function(v) HB.FovOn = v end,
    })
    AimTab:Toggle({
        Title = "แสดงวง FOV", Value = HB.ShowFov,
        Callback = function(v) HB.ShowFov = v end,
    })
    AimTab:Slider({
        Title = "ขนาดวง FOV", Desc = "รัศมีหน่วยพิกเซล", Step = 5,
        Value = { Min = 30, Max = 600, Default = HB.Fov },
        Callback = function(v) HB.Fov = v end,
    })
    AimTab:Toggle({
        Title = "เส้นเชื่อมไปยังเป้าหมาย",
        Desc = "แสดงเส้นจากจุดเล็งไปยังเป้าหมายที่ถูกล็อก",
        Value = HB.ShowLine,
        Callback = function(v) HB.ShowLine = v end,
    })

    -- ส่วน "ภาพและมุมมอง" ถูกเพิ่มเข้าแท็บ ผู้เล่น (เรียกจาก BuildRunTab)
    local function addPlayerVisuals(PTab)
        PTab:Section({ Title = "ภาพและมุมมอง" })
        toggle(PTab, "Fullbright", "เพิ่มความสว่างทั้งแมพ ไม่มีเงามืด", "Fullbright")
        toggle(PTab, "ปรับมุมกล้อง (FOV)", nil, "FOVOn")
        slider(PTab, "ค่ามุมกล้อง (FOV)", "FOV", 40, 120, 1)
    end

    return function()
        running = false
        pcall(HB.Destroy)
        pcall(esp.Destroy)
    end, addPlayerVisuals
end

-- ============================================================
-- [A] เอนจินวิ่ง / เดินทะลุ (ล็อคหลอดพลังผ่าน upvalue ของ RunSystem)
-- ============================================================
-- สร้างเอนจินวิ่งไม่เหนื่อย โดยอ่านและปรับตัวแปรของสคริปต์วิ่งในเกม
local function CreateRunEngine()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local lp = Players.LocalPlayer
    local E = {}
    local ctx, locked, lockConn, active, abort = nil, false, nil, false, false
    local status = "พร้อมใช้งาน"

    -- คืน Humanoid และตัวละครของผู้เล่น
    local function getHum()
        local c = lp.Character
        return c and c:FindFirstChildOfClass("Humanoid"), c
    end
    -- อ่านค่าหลอดกำลังจาก GUI เป็นเปอร์เซ็นต์
    local function barPct()
        local ok, v = pcall(function()
            return lp.PlayerGui.StaminaGui.StaminaContainer.BarBg.StaminaBar.Size.X.Scale * 100
        end)
        return ok and v or nil
    end

    -- หา upvalue ของ RunSystem (หลอด=#10, วิ่ง=#3, หมดแรง=#5, ฟื้น=#11, ลด=#12)
    local function tryBind()
        local hum = getHum()
        local rs = lp.PlayerGui:FindFirstChild("RunSystem")
        if not (hum and rs and getconnections and debug and debug.getupvalues and debug.setupvalue) then return false end
        local ok, conns = pcall(getconnections, RunService.RenderStepped)
        if not ok then return false end
        for _, c in ipairs(conns) do
            local fn = c.Function
            if fn and (not islclosure or islclosure(fn)) then
                local okE, env = pcall(getfenv, fn)
                if okE and env and env.script == rs then
                    local okU, ups = pcall(debug.getupvalues, fn)
                    if okU and type(ups) == "table" then
                        local pct = barPct()
                        local cands = { 10 }
                        for i, v in pairs(ups) do
                            if type(v) == "number" and v >= 0 and v <= 100 and i ~= 10 then cands[#cands + 1] = i end
                        end
                        for _, i in ipairs(cands) do
                            local v, regen, drain = ups[i], ups[i + 1], ups[i + 2]
                            if type(v) == "number" and type(ups[i - 7]) == "boolean" and type(ups[i - 5]) == "boolean"
                                and (regen == 2.5 or regen == 3.5) and (drain == 1.5 or drain == 0.9)
                                and (pct == nil or math.abs(pct - v) < 3) then
                                ctx = { fn = fn, hum = hum, rs = rs, s = i, run = i - 7, exh = i - 5, drain = i + 2 }
                                return true
                            end
                        end
                    end
                end
            end
        end
        return false
    end
    -- ตรวจว่ายังผูกกับสคริปต์วิ่งของเกมอยู่ (หากหลุดจะพยายามผูกใหม่)
    local function bound()
        if ctx and ctx.hum == getHum() and ctx.rs.Parent then return true end
        ctx = nil
        return tryBind()
    end
    -- อ่านค่า upvalue ลำดับที่กำหนด
    local function up(i)
        local ok, a, b = pcall(debug.getupvalue, ctx.fn, i)
        if not ok then return nil end
        if b ~= nil then return b end
        return a
    end
    -- ตั้งค่า upvalue ลำดับที่กำหนด
    local function setUp(i, v) return pcall(debug.setupvalue, ctx.fn, i, v) end

    -- ตรวจว่าเกมบล็อกหลอดกำลังอยู่หรือไม่
    local function blocked()
        local rs = lp.PlayerGui:FindFirstChild("RunSystem")
        return rs ~= nil and rs:GetAttribute("BlockStamina") == true
    end
    -- อ่านค่าหลอดกำลังปัจจุบัน
    local function getStamina() if bound() then return up(ctx.s) end end
    -- ตรวจว่าตัวละครอยู่ในสถานะหมดแรงหรือไม่
    local function exhausted() return bound() and up(ctx.exh) == true end

    -- เปิดหรือปิดการวิ่ง พร้อมปรับความเร็วเดิน
    local function setRun(on)
        if not bound() then return false end
        if on then
            if blocked() or exhausted() or (up(ctx.s) or 0) <= 0 then return false end
            setUp(ctx.run, true)
            ctx.hum.WalkSpeed = (up(ctx.drain) == 0.9) and 22 or 18
            return true
        elseif up(ctx.run) then
            setUp(ctx.run, false)
            ctx.hum.WalkSpeed = 8
        end
        return true
    end

    -- ล็อกหลอดกำลังให้เต็มและยกเลิกสถานะหมดแรงทุกเฟรม
    function E.Lock(on)
        locked = on and true or false
        if lockConn then lockConn:Disconnect() lockConn = nil end
        if not locked then return end
        lockConn = RunService.Heartbeat:Connect(function()
            if not bound() then return end
            local v = up(ctx.s)
            if type(v) == "number" and v < 100 then setUp(ctx.s, 100) end
            if up(ctx.exh) == true then setUp(ctx.exh, false) end
        end)
    end
    -- ตรวจว่าผูกกับสคริปต์วิ่งของเกมสำเร็จหรือไม่
    function E.IsBound() return bound() end
    -- เปิดหรือปิดการวิ่ง
    function E.SetRun(on) return setRun(on) end
    -- คืนค่าหลอดกำลังปัจจุบัน
    function E.Stamina() return getStamina() end

    -- สั่งหยุดการเดินที่กำลังทำงานอยู่
    function E.Stop() abort = true end
    -- คืนข้อความสถานะปัจจุบัน
    function E.Status() return status end

    -- เดินทะลุตรงไปจุดหมาย: วิ่งเมื่อหลอดพอ / หลอดต่ำ (<=18) เดินแทน จนฟื้นถึง 55 แล้ววิ่งต่อ
    function E.Go(target, stopDist)
        stopDist = stopDist or 3
        if active then return false end
        local hum, char = getHum()
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp) then return false end
        active, abort = true, false
        bound()

        local saved = {}
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then saved[p] = p.CanCollide end
        end
        local step = RunService.Stepped:Connect(function()
            for p in pairs(saved) do if p.Parent then p.CanCollide = false end end
        end)

        local d0 = Vector3.new(target.X - hrp.Position.X, 0, target.Z - hrp.Position.Z).Magnitude
        local timeout = d0 / 8 + 10
        local t0, reached, running = os.clock(), false, true
        local prev = hrp.Position

        while not abort do
            hum, char = getHum()
            hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not (hum and hrp) or hum.Health <= 0 then break end
            local pos = hrp.Position
            local d = target - pos
            local flat = Vector3.new(d.X, 0, d.Z)
            if flat.Magnitude <= stopDist then reached = true break end
            if os.clock() - t0 > timeout then status = "หมดเวลา" break end
            -- โดนเซิร์ฟเวอร์ดึงกลับ -> หยุด
            if (pos - prev).Magnitude > 7 and (target - pos).Magnitude > (target - prev).Magnitude + 5 then
                status = "ถูกดึงกลับ ระบบหยุดเดินทะลุ"
                break
            end
            prev = pos

            local s = getStamina()
            if locked or s == nil then running = true
            elseif running and (s <= 18 or exhausted()) then running = false
            elseif not running and s >= 55 then running = true end
            setRun(running)
            status = string.format("%s เหลืออีก %.0f", running and "กำลังวิ่งทะลุ" or "กำลังเดินทะลุ (พลังงานต่ำ)", flat.Magnitude)

            hum:MoveTo(pos + flat.Unit * 40 + Vector3.new(0, d.Y, 0))
            task.wait()
        end

        local h, c = getHum()
        local r = c and c:FindFirstChild("HumanoidRootPart")
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
        step:Disconnect()
        for p, v in pairs(saved) do if p.Parent then p.CanCollide = v end end
        if not locked then setRun(false) end
        active = false
        if reached then status = "ถึงจุดหมายแล้ว" elseif abort then status = "หยุดทำงานแล้ว" end
        return reached
    end

    -- หยุดการทำงานและปลดล็อกหลอดกำลัง
    function E.Destroy()
        abort = true
        E.Lock(false)
    end
    return E
end

-- สร้างแท็บวิ่งใน UI
local function BuildRunTab(Parent, Notify, eng, addVisuals)
    local Tab = Parent:Tab({ Title = "ผู้เล่น", Icon = "user" })

    Tab:Section({ Title = "การเคลื่อนที่" })
    Tab:Toggle({
        Title = "วิ่งไม่จำกัดพลังงาน",
        Desc = "คงค่าพลังงานการวิ่งไว้ ไม่ให้ลดลงขณะวิ่ง",
        Value = false,
        Callback = function(v)
            eng.Lock(v)
        end,
    })
    if addVisuals then pcall(addVisuals, Tab) end

    return function()
        pcall(eng.Destroy)
    end
end

-- ============================================================
-- ออโต้งานก่อสร้าง (ตอกตะปู 22 จุด) : เดินหาจุดว่าง -> กดค้าง -> เล่นมินิเกมผ่าน UI ของเกมเอง
-- ไม่ส่ง MiniGameInput / MiniGameDone เอง (เกมเป็นคนส่งเองจากการกดปุ่มจริงบน UI)
-- deps.on(key) / deps.turnOff() / deps.notify(t, msg) / deps.run (เอนจินวิ่ง ไม่บังคับ)
-- ล็อกไฟล์: construction_auto_log.txt
-- ============================================================
-- สร้างเอนจินออโต้ฟาร์มงานก่อสร้าง (ตอกตะปู เชื่อม เจาะ)
local function CreateConstructionEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local PathfindingService = game:GetService("PathfindingService")
    local RunService = game:GetService("RunService")
    local GuiService = game:GetService("GuiService")
    local VIM
    do
        local okV, svc = pcall(function() return game:GetService("VirtualInputManager") end)
        if okV then VIM = svc end
    end
    local lp = Players.LocalPlayer
    local on, turnOff, notify, runEng = deps.on, deps.turnOff, deps.notify, deps.run

    local CFG = {
        LogFile = "construction_auto_log.txt",
        CollectEveryJobs = 3,
        MaxFails = 8,          -- พลาดติดกันเท่านี้ครั้ง -> ปิดออโต้เอง
        HireMaxFails = 3,
        SiteCooldown = 6,      -- วินาที: พักจุดที่เพิ่งทำเสร็จ กันวนทำจุดเดิม
        BlockTime = 25,        -- วินาที: พักจุดที่ไปไม่ถึง/ใช้ไม่ได้
        WalkTimeout = 20,
        MiniTimeout = 18,        -- LoadBar ของเกมนับ 15 วิ
        ClickGap = 0.1,        -- ช่องว่างขั้นต่ำระหว่างการกดปุ่มมินิเกม
    }
    local RADII = { 2, 1.2, 3 }

    local running, manual, ready = true, false, false
    local statusText = "รอโหลดข้อมูลเกม"
    local cons, mgui, gui
    local conns = {}
    local state = {
        employed = false, earnings = 0, jobs = 0,
        miniCount = 0, miniSite = nil, miniDone = 0, triggered = 0, loadStart = 0,
        openGui = nil, zoneWarn = false, lastNotif = "",
    }
    local siteBlock = setmetatable({}, { __mode = "k" }) -- prompt -> เวลาที่หมดโทษ
    local lastDone = setmetatable({}, { __mode = "k" })  -- prompt -> เวลาที่ทำเสร็จล่าสุด
    local diagDumped = false
    local sprinting = true

    -- ตรวจว่าระบบยังทำงานอยู่ (เปิดออโต้หรือถูกสั่งด้วยตนเอง)
    local function alive() return running and (manual or on("ConstFarm")) end

    pcall(writefile, CFG.LogFile, "")
    -- บันทึกข้อความลงล็อก และแจ้ง NavAssist เมื่อระบบเดินรายงานว่าติดหรือเดินวน
    local function log(...)
        local a = table.pack(...)
        -- [HIT-HOOK] ระบบเดินรายงานว่าติด/หลบสิ่งกีดขวาง -> บอก NavAssist ให้สลับแผนสำรองทันที
        if (a[1] == "nav" or a[1] == "nav2") and type(a[2]) == "string"
            and (a[2]:find("ติด", 1, true) or a[2]:find("หลบ", 1, true) or a[2]:find("เดินวน", 1, true) or a[2]:find("ไม่คืบหน้า", 1, true)) then
            NavHitStamp = os.clock()
        end
        local p = {}
        for i = 1, a.n do p[i] = tostring(a[i]) end
        local line = string.format("[%0.1f] %s", os.clock(), table.concat(p, " | "))
        if appendfile then pcall(appendfile, CFG.LogFile, line .. "\n") end
    end

    -- ===== ตัวช่วย =====
    -- รอจนเงื่อนไขเป็นจริงหรือหมดเวลา คืน true เมื่อเงื่อนไขสำเร็จ
    local function waitFor(cond, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if not alive() then return false end
            if cond() then return true end
            task.wait(0.05)
        end
        return false
    end

    -- เรียกใช้การเชื่อมต่อทั้งหมดของสัญญาณที่กำหนด เพื่อจำลองการกดปุ่ม
    local function fire(signal)
        if not getconnections then return false end
        local ok, list = pcall(getconnections, signal)
        if not ok then return false end
        local n = 0
        for _, c in ipairs(list) do
            pcall(function() c:Fire() end)
            n += 1
        end
        return n > 0
    end

    -- คืน Humanoid และ HumanoidRootPart ของตัวละครที่ยังมีชีวิต
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end

    -- คำนวณระยะห่างบนระนาบแนวราบ
    local function flatDist(a, b)
        return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
    end

    -- คืนตำแหน่งในโลกของวัตถุ (Part, Attachment หรือ Model)
    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then return inst:GetPivot().Position end
    end
    -- คืนตำแหน่งของ ProximityPrompt จากวัตถุแม่
    local function promptPos(p)
        return posOf(p.Parent) or posOf(p:FindFirstAncestorOfClass("Model"))
    end

    -- หยุดการเคลื่อนที่ของตัวละคร
    local function stopMoving()
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
    end

    -- หันตัวละครไปทางตำแหน่งที่กำหนด
    local function faceTo(pos)
        local _, root = getChar()
        if root then
            pcall(function()
                root.CFrame = CFrame.lookAt(root.Position, Vector3.new(pos.X, root.Position.Y, pos.Z))
            end)
        end
    end

    -- เปิดหรือปิดการวิ่งผ่านเอนจินวิ่ง (หากมี)
    local function runSet(v)
        if runEng and runEng.SetRun then pcall(runEng.SetRun, v) end
    end
    -- ควบคุมการวิ่งตามระยะทางและหลอดกำลัง
    local function sprintTick(dist)
        if not (runEng and runEng.Stamina) then return end
        if dist < 15 then runSet(false) return end
        local okS, s = pcall(runEng.Stamina)
        if not okS or type(s) ~= "number" then return end -- ผูกระบบวิ่งไม่ได้ -> เดินปกติ
        if sprinting and s <= 18 then sprinting = false
        elseif not sprinting and s >= 55 then sprinting = true end
        runSet(sprinting)
    end

    -- ===== หาจุดทำงานจริง (22 จุด ชื่อ NailSite ซ้ำกัน จึงต้องไล่ทุก ProximityPrompt ใต้โฟลเดอร์ตะปู) =====
    local function nailRoot()
        local o = workspace:FindFirstChild("Job")
        for _, n in ipairs({ "งานก่อสร้าง", "งาน", "ตะปู" }) do
            o = o and o:FindFirstChild(n)
        end
        return o
    end

    -- [RVX-PATCH weld-drill] โฟลเดอร์งาน: ตะปู / เหล็ก(WeldSite) / หิน(DrillSite)
    local function jobRoots()
        local roots = {}
        local o = workspace:FindFirstChild("Job")
        o = o and o:FindFirstChild("งานก่อสร้าง")
        o = o and o:FindFirstChild("งาน")
        if not o then return roots end
        for _, n in ipairs({ "ตะปู", "เหล็ก", "หิน" }) do
            local r = o:FindFirstChild(n)
            if r then roots[#roots + 1] = r end
        end
        return roots
    end

    -- จำแนกชนิดจุดงาน (ตะปู เชื่อม เจาะ) จากชื่อของวัตถุแม่
    local function siteKind(p)
        local a = p
        while a and a ~= workspace do
            if a.Name == "WeldSite" then return "weld" end
            if a.Name == "DrillSite" then return "drill" end
            a = a.Parent
        end
        return "nail"
    end

    -- รวบรวมจุดงานทั้งหมดจากโฟลเดอร์งานก่อสร้าง
    local function allSites()
        local list = {}
        for _, root in ipairs(jobRoots()) do
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("ProximityPrompt") then
                    local pos = promptPos(d)
                    if pos then list[#list + 1] = { prompt = d, pos = pos } end
                end
            end
        end
        return list
    end

    -- จุดที่ใช้ได้ตอนนี้ เรียงจากใกล้ไปไกล (จุดที่เพิ่งทำเสร็จถูกถ่วงให้ไปท้ายแถว)
    local function candidates()
        local _, root = getChar()
        local list = {}
        if not root then return list end
        local now = os.clock()
        for _, s in ipairs(allSites()) do
            local p = s.prompt
            local kindKey = ({ nail = "ConstNail", weld = "ConstWeld", drill = "ConstDrill" })[siteKind(p)]
            if p.Enabled and (siteBlock[p] or 0) < now and on(kindKey) then
                local cost = (root.Position - s.pos).Magnitude
                if (lastDone[p] or -1e9) + CFG.SiteCooldown > now then cost += 500 end
                s.cost = cost
                list[#list + 1] = s
            end
        end
        table.sort(list, function(a, b) return a.cost < b.cost end)
        return list
    end

    -- ===== เดิน =====
    -- ปรับตำแหน่งเป้าหมายให้อยู่ที่ระดับพื้น
    local function groundGoal(pos)
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), rp)
        if hit then return hit.Position + Vector3.new(0, 3, 0) end
        return pos
    end

    -- ===== นำทางแบบเดียวกับออโต้ช่าง: Pathfinding + กระโดดข้ามของเตี้ย + ถอยหลบเมื่อติด + เดินวนก็ยอมแพ้ =====
    -- สร้างพารามิเตอร์ Raycast ที่ละเว้นตัวละครของผู้เล่น
    local function rayParams()
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        return rp
    end

    local liveDraw = function() end -- ถูกตั้งเป็น NavAssist.live หลังสร้าง NavAssist
    local unstick
    -- เดินเข้าหาเป้าหมายโดยตรงและเบี่ยงเมื่อมีสิ่งกีดขวาง (ใช้เมื่อไม่มีเส้นทาง)
    local function steerTo(goal, tol, secs)
        local t0 = os.clock()
        local rp = rayParams()
        local sLastP, sLastT, sStuck = nil, os.clock(), 0
        while alive() and os.clock() - t0 < secs do
            local hum, root = getChar()
            if not hum then return end
            local d = flatDist(root.Position, goal)
            if d <= tol then return end
            sprintTick(d)
            if os.clock() - sLastT > 0.6 then
                if sLastP and flatDist(root.Position, sLastP) < 0.4 then
                    sStuck += 1
                    unstick(hum, root, goal, math.min(2 + sStuck, 4))
                end
                sLastP, sLastT = root.Position, os.clock()
            end
            local dir = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
            if dir.Magnitude < 0.05 then return end
            dir = dir.Unit
            local origin = root.Position - Vector3.new(0, 1, 0)
            local chosen = dir
            for _, ang in ipairs({ 0, 40, -40, 80, -80, 130, -130 }) do
                local try = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(dir)
                if not workspace:Raycast(origin, try * 5, rp) then chosen = try break end
            end
            hum:MoveTo(root.Position + chosen * 6)
            task.wait(0.1)
        end
    end

    local lastJump = 0
    -- กระโดดอัตโนมัติเมื่อตรวจพบสิ่งกีดขวางด้านหน้า (เว้นระยะอย่างน้อย 0.5 วินาที)
    local function autoJump(hum, r, toward)
        if os.clock() - lastJump < 0.5 then return end
        local md = hum.MoveDirection
        local dir
        if md.Magnitude > 0.1 then
            dir = Vector3.new(md.X, 0, md.Z).Unit
        elseif toward then
            local v = Vector3.new(toward.X - r.Position.X, 0, toward.Z - r.Position.Z)
            if v.Magnitude > 0.1 then dir = v.Unit end
        end
        if not dir then return end
        local rp = rayParams()
        local lowO = r.Position - Vector3.new(0, 2.2, 0)
        local highO = r.Position + Vector3.new(0, 2.5, 0)
        for _, ang in ipairs({ 0, 25, -25 }) do
            local dv = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(dir)
            if workspace:Raycast(lowO, dv * 3.5, rp) and not workspace:Raycast(highO, dv * 3.5, rp) then
                hum.Jump = true
                lastJump = os.clock()
                return
            end
        end
    end

    -- ถอยออกจากจุดที่ติดไปยังทิศที่โล่ง ยิ่งติดซ้ำยิ่งถอยไกล
    unstick = function(hum, r, toward, level)
        local rp = rayParams()
        local d = Vector3.new(toward.X - r.Position.X, 0, toward.Z - r.Position.Z)
        d = d.Magnitude > 0.1 and d.Unit or r.CFrame.LookVector
        local right = Vector3.new(-d.Z, 0, d.X)
        local dist = level >= 4 and 7 or (level >= 3 and 5.5 or 4)
        local cands = { right, -right, -d, (right - d).Unit, (-right - d).Unit }
        if math.random() < 0.5 then cands[1], cands[2] = cands[2], cands[1] end
        local pick
        for _, cd in ipairs(cands) do
            if not workspace:Raycast(r.Position - Vector3.new(0, 2, 0), cd * (dist + 1), rp)
                and not workspace:Raycast(r.Position, cd * (dist + 1), rp) then
                pick = cd
                break
            end
        end
        -- [CORNER-ESCAPE] เลือกทิศที่โล่งจริงที่สุดแทนการเดาซ้ายขวา (ติดมุมสองด้านจะไม่ถอยเข้ากำแพงอีก)
        local od, ofree = bestOpenDirection(r, toward, 12)
        if od then
            pick = od
            dist = math.clamp((ofree or dist) - 2, dist, 9)
        end
        pick = pick or -d
        log("nav", "หลบสิ่งกีดขวาง ระดับ", level)
        hum.Jump = true
        hum:MoveTo(r.Position + pick * dist)
        local t0, p0 = os.clock(), r.Position
        while alive() and os.clock() - t0 < 0.9 and flatDist(r.Position, p0) < dist * 0.7 do task.wait(0.05) end
    end

    -- ระบบนำทางเดิม (ใช้เป็นระบบสำรองเมื่อระบบนำทางใหม่เกิดข้อผิดพลาด)
    local function navigateLegacy(goal, tol, timeout, assist, isDone)
        tol = tol or 2
        -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
        local function reached(pos)
            if isDone then return isDone(pos) end
            return flatDist(pos, goal) <= tol
        end
        timeout = timeout or 40
        local t0 = os.clock()
        local attempt = 0
        local anchorP, anchorT = nil, os.clock()
        local stuckN, stuckAnchor, circleN, noPathN = 0, nil, 0, 0
        -- ตรวจว่าตัวละครวนอยู่บริเวณเดิมนานเกิน 4 วินาทีหรือไม่
        local function circling(pos)
            if not anchorP or flatDist(pos, anchorP) > 3 then anchorP, anchorT = pos, os.clock() return false end
            return assist and os.clock() - anchorT > 4
        end
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if reached(root.Position) then return true end
            pcall(function() hum.AutoJumpEnabled = true end)
            attempt += 1

            local path = PathfindingService:CreatePath({
                AgentRadius = RADII[(attempt - 1) % #RADII + 1],
                AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
            })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            if assist then
                log("nav", "path", ok and tostring(path.Status) or "error", "ครั้งที่", attempt,
                    "เหลือ", string.format("%.1f", flatDist(root.Position, goal)))
            end
            local replan, giveUp = false, false

            if ok and path.Status == Enum.PathStatus.Success then
                noPathN = 0
                local blocked = false
                local conn = path.Blocked:Connect(function() blocked = true end)
                local wps = path:GetWaypoints()
                pcall(liveDraw, wps)
                for i = 2, #wps do
                    if not alive() or blocked then break end
                    local wp = wps[i]
                    if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wp.Position)
                    local tw, lastP, lastT = os.clock(), root.Position, os.clock()
                    while alive() and not blocked and os.clock() - tw < 3 do
                        local _, r = getChar()
                        if not r then break end
                        sprintTick(flatDist(r.Position, goal))
                        autoJump(hum, r, wp.Position)
                        if circling(r.Position) then
                            circleN += 1
                            if circleN >= 2 then
                                log("nav", "เดินวนไม่เข้าใกล้เป้าหมาย -> ยอมแพ้จุดนี้", string.format("(%.0f,%.0f)", r.Position.X, r.Position.Z))
                                hum.Jump = true
                                giveUp = true
                                break
                            end
                            log("nav", "เดินวน -> ลองหลบแรง ๆ ก่อน")
                            unstick(hum, r, wp.Position, 4)
                            anchorP = nil
                            replan = true
                            break
                        end
                        if flatDist(r.Position, wp.Position) <= 2.5 then break end
                        if reached(r.Position) then break end
                        if os.clock() - lastT > 0.45 then
                            if flatDist(r.Position, lastP) < 0.25 and flatDist(r.Position, wp.Position) > 2.5 then
                                if not stuckAnchor or flatDist(r.Position, stuckAnchor) > 4 then stuckN = 0 end
                                stuckAnchor = r.Position
                                stuckN += 1
                                log("nav", "ติด ครั้งที่", stuckN, string.format("(%.0f,%.0f)", r.Position.X, r.Position.Z))
                                if stuckN == 1 then
                                    hum.Jump = true
                                    hum:MoveTo(wp.Position)
                                else
                                    unstick(hum, r, wp.Position, stuckN)
                                    replan = true
                                    break
                                end
                            end
                            lastP, lastT = r.Position, os.clock()
                        end
                        task.wait(0.05)
                    end
                    if replan or giveUp then break end
                    local _, r = getChar()
                    if r and reached(r.Position) then break end
                end
                conn:Disconnect()
                if giveUp then runSet(false) return false end
                if blocked then log("nav", "เส้นทางถูกขวาง -> คำนวณใหม่") end
            else
                noPathN += 1
                log("nav", "หาเส้นทางไม่ได้ ครั้งที่", attempt)
                if noPathN >= 2 then
                    stopMoving()
                    runSet(false)
                    return false
                end
                steerTo(goal, isDone and 1.5 or tol, 1.5)
            end
        end
        runSet(false)
        local _, root = getChar()
        return root ~= nil and reached(root.Position)
    end

    -- ===== [RVX-PATCH smart-nav] ระบบเดินแบบฉลาด =====
    -- 1) Pathfinding วางเส้นทางหลัก  2) มองหน้าด้วย Blockcast ขนาดตัวจริง (ไม่ใช่เส้นเดียว) เห็นของที่แผนที่นำทางไม่รู้
    -- 3) เจอของขวางก็เลี้ยวเลี่ยง/ไถลตามกำแพง/กระโดดข้ามของเตี้ย  4) ติดแล้วไล่ระดับ: กระโดด > ไถล > ถอย+วางใหม่ > เปลี่ยนรัศมี
    -- 5) จำจุดที่เคยติด + ทำเครื่องหมายสิ่งกีดขวางให้ Pathfinding เลี่ยง  6) ถ้าไม่คืบหน้าจริงจะยอมแพ้ ไม่ชนกำแพงซ้ำไปเรื่อย ๆ
    local BODY = Vector3.new(2.6, 4.2, 2.6)

    -- ยิงทดสอบด้านหน้าด้วยขนาดตัว: ข้ามของที่ชนไม่ได้ (CanCollide=false) และตัวผู้เล่นคนอื่น
    local function castSolid(origin, dir, dist)
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        local ign = { lp.Character }
        rp.FilterDescendantsInstances = ign
        for _ = 1, 4 do
            local res
            local ok = pcall(function() res = workspace:Blockcast(CFrame.new(origin), BODY, dir * dist, rp) end)
            if not ok then res = workspace:Raycast(origin, dir * dist, rp) end
            if not res then return nil end
            local inst = res.Instance
            local m = inst and inst:FindFirstAncestorOfClass("Model")
            local isChar = m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil
            if inst and inst.CanCollide and not isChar then return res end
            ign[#ign + 1] = isChar and m or inst
            rp.FilterDescendantsInstances = ign
        end
        return nil
    end

    local badSpots = {}
    local lastHeading = nil
    -- ตรวจว่าตำแหน่งอยู่ใกล้จุดที่เคยติดในช่วงที่ผ่านมาหรือไม่
    local function nearBad(p)
        local now = os.clock()
        for i = #badSpots, 1, -1 do
            local b = badSpots[i]
            if now - b.t > 60 then
                table.remove(badSpots, i)
            elseif flatDist(p, b.p) < 4 then
                return true
            end
        end
        return false
    end

    -- เลือกทิศที่โล่งและใกล้ทิศเป้าหมายที่สุด (ให้คะแนน: ระยะโล่ง + ตรงเป้า + ต่อเนื่อง - เคยติดแถวนั้น)
    local function pickHeading(root, target)
        local d = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
        if d.Magnitude < 0.05 then return nil end
        d = d.Unit
        local origin = root.Position + Vector3.new(0, 0.6, 0)
        local best, bs = nil, -1e9
        for _, ang in ipairs({ 0, 25, -25, 50, -50, 80, -80, 110, -110, 145, -145, 180 }) do
            local dir = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(d)
            local hit = castSolid(origin, dir, 7)
            local free = hit and hit.Distance or 7
            if free >= 2.2 then
                local sc = free / 7 + dir:Dot(d) * 1.2
                if lastHeading then sc += math.max(dir:Dot(lastHeading), 0) * 0.35 end
                if nearBad(root.Position + dir * 4) then sc -= 1.0 end
                if sc > bs then bs, best = sc, dir end
            end
        end
        lastHeading = best
        return best
    end

    -- ทำเครื่องหมายสิ่งกีดขวางที่ติดจริง ให้ Pathfinding คิดต้นทุนสูงสุด (หมดอายุเองใน 90 วิ)
    local markedParts = {}
    -- ทำเครื่องหมายชิ้นส่วนที่ขวางทาง (ไม่ซ้ำ) จากผลการตรวจชน
    local function markBlocked(res)
        local inst = res and res.Instance
        if not inst or markedParts[inst] or not inst:IsA("BasePart") or inst:IsA("Terrain") then return end
        if res.Normal.Y > 0.3 or inst.Size.Magnitude > 60 then return end
        markedParts[inst] = true
        local ok, m = pcall(function()
            local mod = Instance.new("PathfindingModifier")
            mod.Label = "RVXBlocked"
            mod.PassThrough = false
            mod.Parent = inst
            return mod
        end)
        task.delay(90, function()
            markedParts[inst] = nil
            if ok and m then pcall(function() m:Destroy() end) end
        end)
    end

    -- ระบบนำทางใหม่ ใช้ Pathfinding ร่วมกับการตรวจสิ่งกีดขวางและการเลือกทิศ
    local function navigateSmart(goal, tol, timeout, assist, isDone)
        tol = tol or 2
        timeout = timeout or 40
        local JUMP = Enum.PathWaypointAction.Jump
        -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
        local function reached(pos)
            if isDone then return isDone(pos) end
            return flatDist(pos, goal) <= tol
        end
        local RADS = { 2, 2.8, 1.5, 3.6 }
        local t0 = os.clock()
        local plans, noPathN, noProgN = 0, 0, 0
        lastHeading = nil

        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if reached(root.Position) then runSet(false) return true end
            pcall(function() hum.AutoJumpEnabled = true end)
            plans += 1
            local radius = RADS[(plans - 1) % #RADS + 1]
            local path = PathfindingService:CreatePath({
                AgentRadius = radius, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
                Costs = { RVXBlocked = math.huge },
            })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            local status = ok and path.Status or nil
            if assist then
                log("nav2", "path", tostring(status), "ครั้งที่", plans, "รัศมี", radius,
                    "เหลือ", string.format("%.1f", flatDist(root.Position, goal)))
            end
            local replan, giveUp = false, false

            if ok and status == Enum.PathStatus.Success then
                noPathN = 0
                local blocked = false
                local conn = path.Blocked:Connect(function() blocked = true end)
                local wps = path:GetWaypoints()
                pcall(liveDraw, wps)
                local idx = 2
                local stuckN = 0
                local lastP, lastT = root.Position, os.clock()
                local lastIdx, lastIdxT = idx, os.clock()

                while alive() and os.clock() - t0 < timeout and idx <= #wps and not blocked do
                    local h, r = getChar()
                    if not h then break end
                    local pos = r.Position
                    if reached(pos) then conn:Disconnect() runSet(false) return true end
                    sprintTick(flatDist(pos, goal))
                    local wp = wps[idx]
                    local dWp = flatDist(pos, wp.Position)
                    if dWp <= 2.4 then
                        idx += 1
                        continue
                    end
                    -- ตัดมุม: ถ้ามองเห็นจุดถัดไปโล่งและไม่ต้องกระโดด ข้ามจุดนี้ไปเลย (เดินลื่นไม่สะดุดทุกจุด)
                    local nxt = wps[idx + 1]
                    if nxt and wp.Action ~= JUMP and dWp < 6 and math.abs(nxt.Position.Y - pos.Y) < 2.5 then
                        local v = Vector3.new(nxt.Position.X - pos.X, 0, nxt.Position.Z - pos.Z)
                        if v.Magnitude > 0.5 and v.Magnitude < 9 and not castSolid(pos + Vector3.new(0, 0.6, 0), v.Unit, v.Magnitude) then
                            idx += 1
                            continue
                        end
                    end
                    if idx ~= lastIdx then lastIdx, lastIdxT = idx, os.clock() end

                    local toWp = Vector3.new(wp.Position.X - pos.X, 0, wp.Position.Z - pos.Z)
                    local dirWp = toWp.Magnitude > 0.05 and toWp.Unit or r.CFrame.LookVector
                    local origin = pos + Vector3.new(0, 0.6, 0)
                    if wp.Action == JUMP and dWp < 4.5 then h.Jump = true end
                    local ahead = castSolid(origin, dirWp, math.min(dWp, 4) + 1)
                    if ahead and wp.Action ~= JUMP then
                        autoJump(h, r, wp.Position)
                        local hd = pickHeading(r, wp.Position)
                        if hd then h:MoveTo(pos + hd * 5) else h:MoveTo(wp.Position) end
                    else
                        lastHeading = nil
                        autoJump(h, r, wp.Position)
                        h:MoveTo(wp.Position)
                    end

                    local now = os.clock()
                    if now - lastT > 0.45 then
                        local moved = flatDist(pos, lastP)
                        if moved < 0.3 and dWp > 2.4 then
                            stuckN += 1
                            badSpots[#badSpots + 1] = { p = pos, t = now }
                            if #badSpots > 30 then table.remove(badSpots, 1) end
                            log("nav2", "ติด ครั้งที่", stuckN, string.format("(%.0f,%.0f)", pos.X, pos.Z))
                            local res = castSolid(origin, dirWp, 3)
                            local n = res and Vector3.new(res.Normal.X, 0, res.Normal.Z) or Vector3.zero
                            if stuckN == 1 then
                                h.Jump = true
                                h:MoveTo(wp.Position)
                            elseif cornerBlocked(r) >= 3 then
                                -- ติดมุม/กำแพงสองด้าน: เดินออกทางที่โล่งที่สุด ไม่ไถลตามกำแพง
                                local od, ofr = bestOpenDirection(r, goal, 12)
                                markBlocked(res)
                                if od then
                                    h.Jump = true
                                    h:MoveTo(pos + od * math.clamp((ofr or 6) - 2, 3, 9))
                                    task.wait(0.8)
                                end
                                replan = true
                            elseif stuckN == 2 and n.Magnitude > 0.1 then
                                -- ไถลตามผนัง: เดินเฉียงไปตามแนวกำแพงฝั่งที่ใกล้ทิศเป้าหมาย
                                local tg = Vector3.new(-n.Unit.Z, 0, n.Unit.X)
                                if tg:Dot(dirWp) < 0 then tg = -tg end
                                if castSolid(origin, tg, 3) then tg = -tg end
                                h.Jump = true
                                h:MoveTo(pos + tg * 7)
                                task.wait(0.6)
                            elseif stuckN <= 4 then
                                -- ถอยออกจากผนัง ทำเครื่องหมาย แล้ววางเส้นทางใหม่
                                markBlocked(res)
                                local back = n.Magnitude > 0.1 and n.Unit or -dirWp
                                h.Jump = true
                                h:MoveTo(pos + back * (3 + stuckN))
                                task.wait(0.7)
                                replan = true
                            elseif stuckN <= 6 then
                                local hd = pickHeading(r, goal)
                                if hd then
                                    h.Jump = true
                                    h:MoveTo(pos + hd * 8)
                                    task.wait(0.8)
                                end
                                replan = true
                            else
                                giveUp = true
                            end
                        elseif moved >= 1.2 then
                            stuckN = 0
                        end
                        lastP, lastT = pos, now
                    end
                    if replan or giveUp then break end
                    -- จุดเดิมนานเกิน 7 วิ = ไม่คืบหน้า / หลุดทางไกล -> วางใหม่ (ครบ 3 ครั้งยอมแพ้)
                    if os.clock() - lastIdxT > 7 or dWp > 14 then
                        noProgN += 1
                        log("nav2", "ไม่คืบหน้า/หลุดเส้นทาง ครั้งที่", noProgN)
                        if noProgN >= 3 then giveUp = true else replan = true end
                        break
                    end
                    task.wait(0.05)
                end
                conn:Disconnect()
                if giveUp then
                    log("nav2", "ยอมแพ้จุดนี้", string.format("(%.0f,%.0f)", root.Position.X, root.Position.Z))
                    stopMoving()
                    runSet(false)
                    return false
                end
                if blocked then log("nav2", "เส้นทางถูกขวาง -> คำนวณใหม่") end
                if not replan and not blocked then
                    -- เดินครบทุกจุดแล้วแต่ยังไม่ถึงระยะ: เดินเข้าเป้าตรง ๆ ช่วงสั้น ๆ
                    local ts = os.clock()
                    while alive() and os.clock() - ts < 1.5 do
                        local h, r = getChar()
                        if not h then return false end
                        if reached(r.Position) then runSet(false) return true end
                        h:MoveTo(goal)
                        autoJump(h, r, goal)
                        task.wait(0.1)
                    end
                end
            else
                noPathN += 1
                log("nav2", "หาเส้นทางไม่ได้ ครั้งที่", noPathN)
                if noPathN >= 3 then
                    stopMoving()
                    runSet(false)
                    return false
                end
                local ts = os.clock()
                while alive() and os.clock() - ts < 2 do
                    local h, r = getChar()
                    if not h then return false end
                    if reached(r.Position) then runSet(false) return true end
                    local hd = pickHeading(r, goal)
                    h:MoveTo(hd and (r.Position + hd * 6) or goal)
                    autoJump(h, r, goal)
                    task.wait(0.1)
                end
            end
        end
        runSet(false)
        local _, root = getChar()
        return root ~= nil and reached(root.Position)
    end

    -- ใช้ระบบเดินใหม่ ถ้าพังด้วย error ค่อยถอยกลับไปใช้ระบบเดิม
    local function navigate(goal, tol, timeout, assist, isDone)
        local ok, res = pcall(navigateSmart, goal, tol, timeout, assist, isDone)
        if ok then return res end
        log("nav2", "error", tostring(res), "-> ใช้ระบบเดินเดิม")
        runSet(false)
        return navigateLegacy(goal, tol, timeout, assist, isDone)
    end

    -- [NAV-ASSIST] ครอบ navigate ด้วยตัวแสดงเส้นทาง + แผนสำรองกริด
    local NavAssist = CreateNavAssist({
        alive = alive, getChar = getChar, log = log,
        sprint = sprintTick, autoJump = autoJump,
        stop = stopMoving,
    })
    navigate = NavAssist.wrap(navigate)
    liveDraw = NavAssist.live

    -- เดินไปยังจุดงานและปล่อยปุ่มวิ่งเมื่อสิ้นสุด
    local function walkTo(goal, inRange, timeout)
        local r = navigate(goal, 1.5, timeout, true, inRange)
        runSet(false)
        return r
    end

    -- ===== กดค้าง prompt =====
    -- กดค้าง ProximityPrompt และตรวจว่าเกิดการทริกเกอร์สำเร็จหรือไม่
    local function holdPrompt(p)
        local before = state.triggered
        pcall(function() p.RequiresLineOfSight = false end)
        -- [CONSTRUCTION-HOLD] จุดงานก่อสร้างใช้เวลาเดิมของเกม / NPC รับงานใช้เวลาตามการตั้งค่า (จัดการใน RVXHold.apply)
        local holdT = RVXHold.apply(p)
        log("hold", "[v-hold-orig]", (p.Parent and p.Parent.Name) or "?", "กดค้าง", holdT)
        p:InputHoldBegin()
        task.wait(holdT + 0.15 + math.random() * 0.1)
        p:InputHoldEnd()
        if waitFor(function() return state.triggered > before end, 1.5) then return true end
        if fireproximityprompt then
            pcall(fireproximityprompt, p)
            return waitFor(function() return state.triggered > before end, 1.5)
        end
        return false
    end

    -- ===== UI สมัครงาน =====
    -- คืนองค์ประกอบใน ConstructionUI ตามลำดับชื่อที่ระบุ
    local function ui(...)
        local o = gui and gui:FindFirstChild("ConstructionUI")
        for _, n in ipairs({ ... }) do o = o and o:FindFirstChild(n) end
        return o
    end
    -- ปิดหน้าต่างสมัครงาน
    local function closeJobGui()
        local c = ui("MainFrame", "Header", "CloseBtn")
        if c then fire(c.MouseButton1Click) end
    end
    -- ค้นหา ProximityPrompt ของ NPC สมัครงานก่อสร้าง
    local function npcPrompt()
        local o = workspace:FindFirstChild("Job")
        for _, n in ipairs({ "งานก่อสร้าง", "NPC", "JobNPC", "HumanoidRootPart" }) do
            o = o and o:FindFirstChild(n)
        end
        return o and o:FindFirstChildWhichIsA("ProximityPrompt")
    end

    -- เรียกรับค่าตอบแทนจากเซิร์ฟเวอร์ (Collect) และบันทึกผลลงล็อก
    local function collect()
        if not on("ConstCollect") then return end -- [COLLECT-SW] ปิดปุ่ม "รับเงินออโต้" = ไม่เก็บเงินให้เอง
        local ok, r1, r2 = pcall(function() return cons.Collect:InvokeServer() end)
        log("Collect", ok, r1, r2)
    end

    -- ขั้นตอนสมัครงานก่อสร้าง: เดินไปหา NPC และโต้ตอบเพื่อสมัครงาน
    local function hireFlow()
        local p = npcPrompt()
        if not p then log("hire", "ไม่พบ NPC สมัครงานก่อสร้าง") return false end
        local npcPos = promptPos(p)
        local range = p.MaxActivationDistance
        state.openGui = nil
        local opened = false
        for attempt = 1, 2 do
            if not alive() or opened then break end
            statusText = "กำลังเดินไปสมัครงาน"
            local goal = groundGoal(npcPos)
            local reached = walkTo(goal, function(pos) return (pos - npcPos).Magnitude <= math.max(2, range - 1.5) end, 45)
            log("hire", "เดินไปหา NPC", reached, "ครั้งที่", attempt)
            if not alive() then break end
            statusText = "กำลังสนทนากับ NPC"
            faceTo(npcPos)
            local trig = holdPrompt(p)
            opened = trig and waitFor(function() return state.openGui ~= nil end, 3)
            log("hire", "prompt NPC", trig, "openGui", opened)
        end
        if not alive() then return false end
        if not opened then return false end

        if state.openGui and state.openGui.emp then
            state.employed = true
            log("hire", "เป็นพนักงานอยู่แล้ว เงินค้าง", state.openGui.earn)
        else
            statusText = "กำลังสมัครงาน"
            local hb = ui("MainFrame", "HirePage", "HireBtn")
            if hb and fire(hb.MouseButton1Click) then
                local hp, wpg = ui("MainFrame", "HirePage"), ui("MainFrame", "WorkPage")
                local worked, tw = false, os.clock()
                while alive() and os.clock() - tw < 3 do
                    worked = ((wpg and wpg.Visible) or (hp and not hp.Visible)) and true or false
                    if worked then break end
                    task.wait(0.1)
                end
                log("hire", "กด HireBtn แล้ว WorkPage.Visible", wpg and wpg.Visible, "HirePage.Visible", hp and hp.Visible)
                if worked then state.employed = true end
            else
                log("hire", "ไม่พบ/กด HireBtn ไม่ได้ (getconnections?)")
            end
        end
        closeJobGui()
        if state.employed and state.earnings > 0 then collect() end
        return state.employed
    end

    -- ===== มินิเกมตอกตะปู (NailFrame: NailBtn1-4, HitCount, ProgressFill) =====
    -- บันทึกข้อมูลวินิจฉัยของมินิเกมลงล็อก
    local function dumpFrame(frame, tag)
        log("diag", tag, "NailFrame.Visible", frame.Visible, "mgui.Enabled", mgui.Enabled)
        local n = 0
        for _, d in ipairs(frame:GetDescendants()) do
            if d:IsA("GuiObject") then
                n += 1
                if n > 40 then break end
                local extra = ""
                if d:IsA("TextLabel") or d:IsA("TextButton") then extra = " text=" .. tostring(d.Text) end
                if d:IsA("ImageButton") or d:IsA("ImageLabel") then
                    extra = string.format(" imgColor=%s imgTr=%.2f", tostring(d.ImageColor3), d.ImageTransparency)
                end
                log("diag", d.Name, "vis=" .. tostring(d.Visible),
                    string.format("pos=(%.0f,%.0f) size=(%.0f,%.0f)", d.AbsolutePosition.X, d.AbsolutePosition.Y, d.AbsoluteSize.X, d.AbsoluteSize.Y),
                    "bg=" .. tostring(d.BackgroundColor3), string.format("bgTr=%.2f", d.BackgroundTransparency) .. extra)
            end
        end
    end

    -- [MOBILE-FIX] ตัวช่วยหาจุดสีเหลืองในปุ่ม (ใช้เฉพาะบนมือถือ)
    local function yel(c) return (c.R - c.B) * 0.6 + (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) * 0.4 end
    -- ความเหลืองของวัตถุ UI หนึ่งชิ้น (พื้นหลัง/รูป) / -1 = ไม่มีให้ดู
    local function elemYel(o)
        local sc = -1
        if o:IsA("GuiObject") and o.Visible and o.AbsoluteSize.X > 0 then
            if o.BackgroundTransparency < 0.9 then sc = math.max(sc, yel(o.BackgroundColor3)) end
            if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.ImageTransparency < 0.9 then
                sc = math.max(sc, yel(o.ImageColor3))
            end
        end
        return sc
    end
    -- จุดที่ควรแตะ: ถ้ามีส่วนย่อยของปุ่มที่เหลืองกว่าตัวปุ่มชัดเจน แตะกึ่งกลางส่วนนั้น ไม่งั้นแตะกึ่งกลางปุ่ม
    local function tapPoint(b)
        local bp, bsz = b.AbsolutePosition, b.AbsoluteSize
        local obj, bs = b, elemYel(b)
        local n = 0
        for _, d in ipairs(b:GetDescendants()) do
            n += 1
            if n > 12 then break end
            local sc = elemYel(d)
            if sc > bs + 0.15 then
                -- [NAIL-M2] ใช้ส่วนย่อยเฉพาะที่อยู่ในปุ่มจริงและไม่เล็กเกินไป (เอฟเฟกต์เหลือง ๆ ที่โผล่หลังตอกโดนจะไม่ดึงจุดแตะหลุดปุ่ม)
                local dc = d.AbsolutePosition + d.AbsoluteSize * 0.5
                local inside = dc.X >= bp.X and dc.X <= bp.X + bsz.X and dc.Y >= bp.Y and dc.Y <= bp.Y + bsz.Y
                if inside and d.AbsoluteSize.X >= bsz.X * 0.25 and d.AbsoluteSize.Y >= bsz.Y * 0.25 then
                    obj, bs = d, sc
                end
            end
        end
        local c = obj.AbsolutePosition + obj.AbsoluteSize * 0.5
        -- บีบจุดแตะให้อยู่กลางปุ่มเสมอ (กันแตะขอบ/นอกปุ่ม)
        local mx, my = bsz.X * 0.3, bsz.Y * 0.3
        c = Vector2.new(math.clamp(c.X, bp.X + mx, bp.X + bsz.X - mx), math.clamp(c.Y, bp.Y + my, bp.Y + bsz.Y - my))
        return c, obj
    end

    local nailTaps = 0
    local nailTouchId = 1
    local nailVariant, lastTapN = 0, -1 -- [NAIL-EXACT] จุดแตะสำรองในปุ่มเดียวกัน (เพิ่มเมื่อแตะแล้วเกมไม่ขยับ)

    -- ============================================================
    -- [NAIL-EXACT] มือถือ: แตะตะปูแบบ "วัดแล้วแก้เอง" ไม่เดา
    --  1) ขัดกึ่งกลางปุ่มจริงในพิกัดที่ระบบรับนิ้วใช้ (แบ่งครึ่งหาขอบทั้ง 4 ด้านด้วย GetGuiObjectsAtPosition)
    --  2) เลือกจุดแตะที่ "ปุ่มนี้อยู่บนสุดจริง" (ไม่มีปุ่ม/เอฟเฟกต์อื่นทับ)
    --  3) แตะแล้วฟังว่านิ้วไปตกตรงไหน ถ้าคลาดจะแก้สมการพิกัดทันที (เลื่อนนิ้วเข้าจุดที่ถูกก่อนปล่อย แล้วแตะซ้ำ)
    --  4) ก่อนเริ่มเล่น แตะวัดบนพื้นที่ว่างด้านบนจอก่อน 1 ครั้ง เพื่อให้ตะปูตัวแรกแม่นด้วย
    -- ============================================================
    local NT = { ax = 1, ay = 1, bx = 0, by = 0, init = false, probed = false, fixes = 0, prev = nil, miss = 0, blind = false }
    local ntG = nil -- { g = ค่าเลื่อนพิกัดที่ขัดแล้ว, vp = ขนาดจอตอนที่หา }
    local NTUIS = game:GetService("UserInputService")
    local function ntInit()
        if NT.init then return end
        NT.init = true
        local ok, i = pcall(function() return GuiService:GetGuiInset() end)
        NT.by = -((ok and i) and i.Y or 0) -- ค่าเริ่มต้น: เกมเห็น = ที่ส่ง - ความสูงแถบบน (แล้วแก้ตามที่วัดได้)
    end
    local function ntHits(x, y)
        local par = mgui and mgui.Parent
        if not par then return nil end
        local ok, list = pcall(function() return par:GetGuiObjectsAtPosition(x, y) end)
        if not ok or type(list) ~= "table" then return nil end
        return list
    end
    local function ntHitSelf(x, y, obj)
        local list = ntHits(x, y)
        if not list then return false end
        for _, o in ipairs(list) do
            if o == obj then return true end
        end
        return false
    end
    -- จุดนี้ ปุ่มบนสุดที่รับการแตะคือปุ่มของเราไหม
    local function ntTopIsOurs(x, y, b)
        if not (b:IsA("GuiButton") or b.Active) then return true end
        local list = ntHits(x, y)
        if not list or #list == 0 then return true end
        for _, o in ipairs(list) do
            if o:IsA("GuiButton") or (o:IsA("GuiObject") and o.Active) then
                return o == b or o:IsDescendantOf(b) or b:IsDescendantOf(o)
            end
        end
        return false
    end
    local function ntRefine(obj, g0)
        local kc = obj.AbsolutePosition + obj.AbsoluteSize / 2
        local x0, y0 = kc.X + g0.X, kc.Y + g0.Y
        if not ntHitSelf(x0, y0, obj) then return nil end
        local maxD = math.max(obj.AbsoluteSize.X, obj.AbsoluteSize.Y) + 80
        local function dist(dx, dy)
            if ntHitSelf(x0 + dx * maxD, y0 + dy * maxD, obj) then return nil end
            local lo, hi = 0, maxD
            for _ = 1, 10 do
                local mid = (lo + hi) / 2
                if ntHitSelf(x0 + dx * mid, y0 + dy * mid, obj) then lo = mid else hi = mid end
            end
            return (lo + hi) / 2
        end
        local r, l, b, t = dist(1, 0), dist(-1, 0), dist(0, 1), dist(0, -1)
        if not (r and l and b and t) then return nil end
        if math.abs(r + l - obj.AbsoluteSize.X) > 4 or math.abs(b + t - obj.AbsoluteSize.Y) > 4 then return nil end
        return Vector2.new(x0 + (r - l) / 2 - kc.X, y0 + (b - t) / 2 - kc.Y)
    end
    -- ค่าเลื่อนระหว่างพิกัด UI กับพิกัดฝั่งอินพุต (จำไว้จนกว่าขนาดจอจะเปลี่ยน)
    local function ntSpace(obj)
        local vpNow = RVXM.viewport()
        if ntG and ntG.vp == vpNow then return ntG.g end
        local ok, ins = pcall(function() return GuiService:GetGuiInset() end)
        local iy = (ok and ins) and ins.Y or 0
        local kc, ks = obj.AbsolutePosition + obj.AbsoluteSize / 2, obj.AbsoluteSize
        local cands = { Vector2.new(0, 0), Vector2.new(0, -iy), Vector2.new(0, iy) }
        local pts = { Vector2.zero, Vector2.new(ks.X * 0.3, 0), Vector2.new(-ks.X * 0.3, 0), Vector2.new(0, ks.Y * 0.3), Vector2.new(0, -ks.Y * 0.3) }
        local best, bs = nil, 0
        for _, g in ipairs(cands) do
            local sc = 0
            for _, o in ipairs(pts) do
                local q = kc + o + g
                if ntHitSelf(q.X, q.Y, obj) then sc += 1 end
            end
            if sc > bs then best, bs = g, sc end
        end
        if not best then
            return Vector2.new(0, (mgui and mgui.IgnoreGuiInset) and -iy or 0) -- ทดสอบไม่ได้ ใช้ตามกฎมาตรฐาน (ไม่จำค่านี้)
        end
        local ex = ntRefine(obj, best)
        if ex then
            log("tap", "ขัดพิกัดละเอียด g", string.format("%.2f,%.2f", ex.X, ex.Y), "(ก่อนขัด", string.format("%.0f,%.0f)", best.X, best.Y))
            best = ex
        end
        ntG = { g = best, vp = vpNow }
        return best
    end
    local function ntToS(px, py, vp)
        return math.clamp((px - NT.bx) / NT.ax, 1, math.max(2, vp.X - 1)), math.clamp((py - NT.by) / NT.ay, 1, math.max(2, vp.Y - 1))
    end
    -- แตะลงที่ (sx,sy) รอฟัง 1 เหตุการณ์ว่าเกมเห็นนิ้วที่ไหน / holdUp = true จะปล่อยนิ้วให้เลย
    local function ntDown(sx, sy)
        local lastR, n = nil, 0
        local function onIn(i)
            if i.UserInputType == Enum.UserInputType.Touch then
                lastR = Vector2.new(i.Position.X, i.Position.Y)
                n += 1
            end
        end
        local c1, c2 = NTUIS.InputBegan:Connect(onIn), NTUIS.InputChanged:Connect(onIn)
        pcall(function() VIM:SendTouchEvent(nailTouchId, 0, sx, sy) end)
        local t = os.clock()
        -- [NAIL-EXACT] ถ้าวัดไม่ได้ติดกัน 3 ครั้ง = UIS ไม่เห็นนิ้วจำลอง เลิกรอ (กันแตะช้าลงทุกครั้ง)
        while n == 0 and not NT.blind and os.clock() - t < 0.12 do RunService.Heartbeat:Wait() end
        if n > 0 then NT.miss = 0 elseif not NT.blind then
            NT.miss += 1
            if NT.miss >= 3 then NT.blind = true end
        end
        pcall(function() c1:Disconnect() end)
        pcall(function() c2:Disconnect() end)
        return n > 0 and lastR or nil
    end
    -- ก่อนเริ่มเล่น: แตะวัดบนพื้นที่ว่างด้านบนจอ 2 จุด (ไม่ไปโดนปุ่มเกม) เพื่อรู้การเลื่อน/สเกลของนิ้วจำลอง
    local function nailProbe()
        if NT.probed or not (RVXM.IS_MOBILE and VIM and RVXM.hasTouchVIM(VIM)) then return end
        NT.probed = true
        ntInit()
        local vp = RVXM.viewport()
        local ok, ins = pcall(function() return GuiService:GetGuiInset() end)
        local iy = (ok and ins) and ins.Y or 0
        local function clear(x, y)
            for _, yy in ipairs({ y, y - iy, y + iy }) do
                local list = ntHits(x, yy)
                if list then
                    for _, o in ipairs(list) do
                        if o:IsA("GuiButton") or (o:IsA("GuiObject") and o.Active) then return false end
                    end
                end
            end
            return true
        end
        local ys
        for _, fy in ipairs({ 0.06, 0.1, 0.16, 0.22 }) do
            if clear(vp.X * 0.38, vp.Y * fy) and clear(vp.X * 0.62, vp.Y * fy) then ys = vp.Y * fy break end
        end
        if not ys then log("tap", "probe ข้าม (ไม่พบพื้นที่ว่างด้านบนจอ)") return end
        local s1x, s2x = vp.X * 0.38, vp.X * 0.62
        local r1 = ntDown(s1x, ys)
        pcall(function() VIM:SendTouchEvent(nailTouchId, 2, s1x, ys) end)
        task.wait(0.05)
        local r2 = ntDown(s2x, ys)
        pcall(function() VIM:SendTouchEvent(nailTouchId, 2, s2x, ys) end)
        if not r1 then NT.blind = true log("tap", "probe วัดไม่ได้ (เกมไม่ส่งอินพุตให้ UIS เห็น) ใช้ค่าเริ่มต้น") return end
        local a = 1
        if r2 then
            local k = (r2.X - r1.X) / (s2x - s1x)
            if k > 0.5 and k < 2 and math.abs(k - 1) > 0.02 then a = k end
        end
        NT.ax, NT.ay = a, a
        NT.bx, NT.by = r1.X - a * s1x, r1.Y - a * ys
        log("tap", "probe สเกล", string.format("%.3f", a), "เลื่อน", string.format("%.1f,%.1f", NT.bx, NT.by), "vp", string.format("%.0fx%.0f", vp.X, vp.Y))
    end

    local function nailTapExact(b)
        ntInit()
        local vp = RVXM.viewport()
        local c, obj = tapPoint(b)
        local g = ntSpace(b)
        local bsz = b.AbsoluteSize
        local offs = { { 0, 0 }, { 0.18, 0 }, { -0.18, 0 }, { 0, 0.18 }, { 0, -0.18 }, { 0.18, 0.18 }, { -0.18, -0.18 }, { 0.18, -0.18 }, { -0.18, 0.18 } }
        local pt, pick = c, 1
        for k = 0, #offs - 1 do
            local idx = (nailVariant + k) % #offs + 1
            local o = offs[idx]
            local q = Vector2.new(c.X + o[1] * bsz.X, c.Y + o[2] * bsz.Y)
            if ntTopIsOurs(q.X + g.X, q.Y + g.Y, b) then pt, pick = q, idx break end
        end
        for pass = 1, 2 do
            local want = pt + g
            local sx, sy = ntToS(want.X, want.Y, vp)
            local r = ntDown(sx, sy)
            local e = r and (r - want) or nil
            local tol = math.max(3, math.min(bsz.X, bsz.Y) * 0.12)
            nailTaps += 1
            if nailTaps <= 12 or nailVariant > 0 or (e and e.Magnitude > tol) then
                local tops = {}
                if nailVariant > 0 then
                    for i, o in ipairs(ntHits(want.X, want.Y) or {}) do
                        if i > 4 then break end
                        tops[#tops + 1] = o.Name
                    end
                end
                log("tap", b.Name, obj.Name, string.format("ส่ง(%.0f,%.0f)", sx, sy),
                    r and string.format("เกมเห็น(%.0f,%.0f) คลาด %.1f", r.X, r.Y, e.Magnitude) or "วัดไม่ได้",
                    "จุด#" .. pick, "ลองซ้ำ", nailVariant, #tops > 0 and ("ทับอยู่: " .. table.concat(tops, ",")) or "")
            end
            if r then
                -- วัดได้จริง = ปรับสมการให้เป๊ะ (ค่าเลื่อน แล้วสเกลจากตัวอย่างก่อนหน้าถ้าห่างพอ)
                NT.bx, NT.by = r.X - NT.ax * sx, r.Y - NT.ay * sy
                local prev = NT.prev
                if prev and math.abs(sx - prev.sx) > 80 then
                    local k = (r.X - prev.r.X) / (sx - prev.sx)
                    if k > 0.5 and k < 2 and math.abs(k - NT.ax) > 0.02 then
                        NT.ax, NT.ay = k, k
                        NT.bx, NT.by = r.X - k * sx, r.Y - k * sy
                    end
                end
                NT.prev = { sx = sx, sy = sy, r = r }
            end
            if e and e.Magnitude > tol and pass == 1 then
                -- นิ้วตกผิดที่: เลื่อนเข้าจุดที่ถูกด้วยสมการใหม่ ปล่อยตรงนั้น (ไม่คลิกปุ่มอื่น) แล้วแตะซ้ำอีกรอบ
                NT.fixes += 1
                local nx, ny = ntToS(want.X, want.Y, vp)
                pcall(function() VIM:SendTouchEvent(nailTouchId, 1, nx, ny) end)
                RunService.Heartbeat:Wait()
                pcall(function() VIM:SendTouchEvent(nailTouchId, 2, nx, ny) end)
                task.wait(0.03)
            else
                task.wait(0.05) -- กดค้างสั้น ๆ ให้เกมรับ
                pcall(function() VIM:SendTouchEvent(nailTouchId, 2, sx, sy) end)
                return true
            end
        end
        return true
    end

    -- คลิกผ่าน VirtualInputManager: PC = เมาส์จริงที่กึ่งกลางปุ่ม / มือถือ = แตะนิ้วจำลองแบบวัดแล้วแก้เอง
    local function realClick(b)
        if not VIM then return false end
        if RVXM.IS_MOBILE and RVXM.hasTouchVIM(VIM) then
            local ok, r = pcall(nailTapExact, b)
            if not ok then log("tap", "nailTapExact error", tostring(r)) return false end
            return r ~= false
        end
        local center = b.AbsolutePosition + b.AbsoluteSize * 0.5
        local inset = GuiService:GetGuiInset()
        local x, y = center.X, center.Y + inset.Y
        local ok = pcall(function()
            VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
            VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
        return ok
    end

    -- วิธีกด: 1=Click 2=Activated 3=Down+Up 4=เมาส์จริงผ่าน VirtualInputManager
    local function press(btn, mode)
        if mode == 1 then
            -- ยิงทุกสัญญาณของปุ่มพร้อมกัน (เหมือนคลิกจริง: Down/Up/Click/Activated)
            local a = fire(btn.MouseButton1Down)
            local b = fire(btn.MouseButton1Up)
            local c = fire(btn.MouseButton1Click)
            local d = fire(btn.Activated)
            return a or b or c or d
        end
        if mode == 2 then return fire(btn.Activated) end
        if mode == 3 then
            local a = fire(btn.MouseButton1Down)
            local b = fire(btn.MouseButton1Up)
            return a or b
        end
        return realClick(btn)
    end

    -- คำนวณความสว่างของสี
    local function lum(c) return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B end
    -- คืนความสว่างของปุ่มจากสีพื้นหลังหรือสีภาพ
    local function brightness(b)
        if b.BackgroundTransparency < 0.9 then return lum(b.BackgroundColor3) end
        return lum(b.ImageColor3)
    end

    -- สร้างลายเซ็นข้อความจากลักษณะของปุ่ม เพื่อใช้เปรียบเทียบความเปลี่ยนแปลง
    local function sig(b)
        local st = b:FindFirstChildOfClass("UIStroke")
        return table.concat({
            tostring(b.ImageColor3), string.format("%.2f", b.ImageTransparency),
            tostring(b.BackgroundColor3), string.format("%.2f", b.BackgroundTransparency),
            tostring(b.AbsoluteSize), st and tostring(st.Color) or "", st and string.format("%.1f", st.Thickness) or "",
        }, "|")
    end

    -- ปุ่มที่ควรกดตอนนี้: (1) ปุ่มที่สว่าง/เหลืองกว่าพวกชัดเจน (จากภาพจริง: ปุ่มที่ต้องตอกเป็นสีเหลือง ที่เหลือม่วงเข้ม)
    -- (2) ปุ่มที่โผล่มาไม่ครบ (3) ปุ่มหน้าตาต่างจากพวก / nil = ดูไม่ออก
    local function activeButtons(btns)
        local vis = {}
        for _, b in ipairs(btns) do
            if b.Visible and b.AbsoluteSize.X > 0 then vis[#vis + 1] = b end
        end
        if #vis == 0 then return {} end
        if #vis > 1 then
            local best, bv, second = nil, -1, -1
            for _, b in ipairs(vis) do
                local v = brightness(b)
                if v > bv then second = bv bv = v best = b
                elseif v > second then second = v end
            end
            if best and bv - second >= 0.12 then return { best } end
        end
        if #vis < #btns then return vis end
        local cnt, by, maxc = {}, {}, 0
        for _, b in ipairs(vis) do
            local s = sig(b)
            cnt[s] = (cnt[s] or 0) + 1
            by[s] = by[s] or {}
            table.insert(by[s], b)
            if cnt[s] > maxc then maxc = cnt[s] end
        end
        local distinct = 0
        for _ in pairs(cnt) do distinct += 1 end
        if distinct <= 1 then return nil end
        local out = {}
        for s, cc in pairs(cnt) do
            if cc < maxc then
                for _, b in ipairs(by[s]) do out[#out + 1] = b end
            end
        end
        if #out == 0 then return nil end
        return out
    end

    -- ตัดสินปุ่มที่ "สว่าง" จากสีเหลือง (R สูง B ต่ำ) เทียบกับปุ่มอื่น ไม่ดูขนาดปุ่มแล้ว
    -- (ปุ่มล่างซ้ายในเกมใหญ่กว่าปุ่มอื่น ของเดิมเลยเลือกผิดตอนไม่มีปุ่มไหนสว่าง)
    local function btnFeatures(b)
        local okS, st = pcall(function() return b:FindFirstChildOfClass("UIStroke") end)
        local okI, ic = pcall(function() return b.ImageColor3 end)
        return {
            bg = (b.BackgroundTransparency < 0.9) and lum(b.BackgroundColor3) or 0,
            img = okI and lum(ic) or 0,
            stroke = (okS and st) and lum(st.Color) or 0,
            size = b.AbsoluteSize.X,
        }
    end

    -- ประเมินความเหลืองของสี
    local function yellowness(c)
        return (c.R - c.B) * 0.6 + lum(c) * 0.4
    end

    -- ให้คะแนนความสว่างของปุ่มจากสีพื้นหลังหรือสีภาพ
    local function litScore(b)
        local s = -1
        if b.BackgroundTransparency < 0.9 then s = math.max(s, yellowness(b.BackgroundColor3)) end
        if b:IsA("ImageButton") and b.ImageTransparency < 0.9 then
            s = math.max(s, yellowness(b.ImageColor3))
        end
        return s
    end

    -- เลือกปุ่มที่สว่างที่สุดจากรายการปุ่มที่มองเห็นอยู่
    local function pickLit(btns)
        local vis, sc = {}, {}
        for _, b in ipairs(btns) do
            if b.Visible and b.AbsoluteSize.X > 0 then
                vis[#vis + 1] = b
                sc[#sc + 1] = litScore(b)
            end
        end
        if #vis == 0 then return nil, 0 end
        if #vis == 1 then return vis[1], 1 end
        local sorted = table.clone(sc)
        table.sort(sorted)
        local med = sorted[math.ceil(#sorted / 2)]
        local best, bs = nil, -1e9
        for i, b in ipairs(vis) do
            if sc[i] > bs then bs, best = sc[i], b end
        end
        local diff = bs - med
        if diff >= 0.2 then return best, diff end
        return nil, diff
    end

    -- [MOBILE-FIX] สำรอง (ใช้เฉพาะมือถือ เมื่อ pickLit ดูไม่ออก): ดูสีเหลืองจากเส้นขอบและส่วนย่อยของปุ่มด้วย
    local function pickLitDeep(btns)
        local vis, sc = {}, {}
        for _, b in ipairs(btns) do
            if b.Visible and b.AbsoluteSize.X > 0 then
                local v = elemYel(b)
                local okS, st = pcall(function() return b:FindFirstChildOfClass("UIStroke") end)
                if okS and st and st.Enabled and st.Thickness > 0 then v = math.max(v, yel(st.Color)) end
                local n = 0
                for _, d in ipairs(b:GetDescendants()) do
                    n += 1
                    if n > 12 then break end
                    v = math.max(v, elemYel(d))
                end
                vis[#vis + 1] = b
                sc[#sc + 1] = v
            end
        end
        if #vis < 2 then return nil, 0 end
        local sorted = table.clone(sc)
        table.sort(sorted)
        local med = sorted[math.ceil(#sorted / 2)]
        local best, bs = nil, -1e9
        for i, b in ipairs(vis) do
            if sc[i] > bs then bs, best = sc[i], b end
        end
        local diff = bs - med
        if diff >= 0.2 then return best, diff end
        return nil, diff
    end

    -- อ่านความคืบหน้าของมินิเกมจาก HitCount และแถบความคืบหน้า
    local function progress(frame)
        local n = 0
        local hc = frame:FindFirstChild("HitCount")
        if hc and hc:IsA("TextLabel") then n = tonumber(tostring(hc.Text):match("(%d+)")) or 0 end
        local pb = mgui:FindFirstChild("ProgressBg")
        local pf = pb and pb:FindFirstChild("ProgressFill")
        return n, (pf and pf.Size.X.Scale or 0)
    end

    -- ตรวจว่าหน้าต่างตอกตะปูแสดงอยู่หรือไม่
    local function nailVisible()
        local f = mgui and mgui:FindFirstChild("NailFrame")
        return f ~= nil and mgui.Enabled and f.Visible
    end
    -- ตรวจว่ามินิเกมเริ่มแล้วหรือไม่
    local function miniStarted(mb, lb)
        return state.miniCount > mb or state.loadStart > lb or nailVisible()
    end

    -- เล่นมินิเกมตอกตะปู
    local function playNail(doneBefore)
        local frame = mgui:FindFirstChild("NailFrame")
        if not frame then return false, "ไม่พบ NailFrame" end
        statusText = "รอแถบโหลดเสร็จสิ้น"
        -- ตรวจว่าหน้าต่างตอกตะปูพร้อมให้เล่นหรือไม่
        local function nailShown()
            if not (mgui.Enabled and frame.Visible) then return false end
            if state.loadEnd and state.loadAt and state.loadEnd >= state.loadAt then return true end
            for i = 1, 4 do
                local b = frame:FindFirstChild("NailBtn" .. i)
                if b and b.Visible and b.AbsoluteSize.X > 0 then return true end
            end
            return false
        end
        -- บันทึกสถานะปัจจุบันของตัวละครและมินิเกมลงล็อก
        local function snapshot(tag)
            local hum, root = getChar()
            -- อ่านข้อความของ TextLabel ตามชื่อ
            local function txt(name)
                local o = mgui:FindFirstChild(name)
                return (o and o:IsA("TextLabel")) and o.Text or "-"
            end
            local shown = {}
            for _, c in ipairs(mgui:GetChildren()) do
                if c:IsA("GuiObject") and c.Visible then shown[#shown + 1] = c.Name end
            end
            log("diag", tag, "mgui.Enabled", mgui.Enabled, "NailFrame.Visible", frame.Visible,
                "Title", txt("TitleLabel"), "Sub", txt("SubLabel"), "เห็นอยู่", table.concat(shown, ","),
                "WalkSpeed", hum and hum.WalkSpeed or "-", "Anchored", root and root.Anchored or "-")
        end
        -- แถบโหลดของเกมนับ ~15 วิ แล้วมินิเกมถึงจะขึ้น: ยืนนิ่ง ๆ รอ ห้ามขยับ/เดินหนี
        local startAt = (state.loadAt and os.clock() - state.loadAt < 25) and state.loadAt or os.clock()
        local limit = startAt + (state.loadDur or 15) + 14
        local lastSnap = -10
        while alive() and os.clock() < limit do
            if state.miniDone > doneBefore then return true end
            if nailShown() then break end
            if os.clock() - lastSnap >= 3 then
                lastSnap = os.clock()
                pcall(snapshot, "รอมินิเกมขึ้น")
            end
            task.wait(0.1)
        end
        if not alive() then return false, "หยุด" end
        if not nailShown() then
            pcall(snapshot, "ไม่พบมินิเกม")
            return false, "NailFrame ไม่แสดงหลังแถบโหลดเสร็จสิ้น"
        end
        pcall(snapshot, "มินิเกมขึ้นแล้ว")
        local btns = {}
        for i = 1, 4 do
            local b = frame:FindFirstChild("NailBtn" .. i)
            if b then btns[#btns + 1] = b end
        end
        if #btns == 0 then return false, "ไม่พบ NailBtn" end
        task.wait(0.15)
        if not diagDumped then
            diagDumped = true
            dumpFrame(frame, "เริ่มมินิเกม")
            task.delay(2, function() pcall(dumpFrame, frame, "หลังเริ่ม 2 วิ") end)
        end

        pcall(nailProbe) -- [NAIL-EXACT] มือถือ: วัดการเลื่อน/สเกลของนิ้วจำลองบนพื้นที่ว่างก่อนเริ่มตอก
        -- [RVX-PATCH nail-loop2] ลูปใหม่: ไม่หลุดลูปง่าย ๆ / error ไม่ฆ่าเธรด / กดซ้ำทุก 0.5 วิถ้าปุ่มยังสว่าง
        statusText = "กำลังตอกตะปู"
        local MINI_MAX = 45
        local t0 = os.clock()
        -- [MOBILE-FIX] มือถือเริ่มที่การแตะนิ้วจำลองตรงจุดสีเหลือง (โหมด 4) ก่อน แล้วค่อยลองสัญญาณปุ่ม / PC ลำดับเดิม
        local order = RVXM.IS_MOBILE and { 4, 1, 4, 2, 4, 3 } or { 1, 2, 3, 4 } -- มือถือ: กลับมาลองการแตะนิ้วบ่อย ๆ
        local mi = 1
        local mode, switches, clicks = order[1], 0, 0
        local lastClick, lastChange = 0, os.clock()
        local lastBtn, lastLit
        local noLitSince, hidSince = nil, nil
        local rr = 0
        local lastN, lastF = progress(frame)
        local sawPositive = lastN > 0
        local hcExists = frame:FindFirstChild("HitCount") ~= nil
        local logged, errN = 0, 0
        local nailBumpAt = 0

        -- ประมวลผลการเล่นมินิเกมหนึ่งรอบ
        local function step()
            local now = os.clock()
            if not (mgui.Enabled and frame.Visible) then
                hidSince = hidSince or now
                if now - hidSince > 2.5 then return "break" end
                return
            end
            hidSince = nil

            local n, f = progress(frame)
            if n > 0 then sawPositive = true end
            if n ~= lastN or f > lastF + 0.005 then lastN, lastF, lastChange = n, f, now end
            -- [FIX nail-start] ProgressFill อาจค้างเต็มจากแถบโหลดก่อนหน้า -> ห้ามเลิกตั้งแต่ยังไม่ได้กดอะไร
            -- เลิกก็ต่อเมื่อกดไปแล้ว และเลขนับหมด (หรือไม่มีตัวนับ) เท่านั้น
            if f >= 0.99 and clicks > 0 and (not hcExists or n == 0) then return "break" end
            -- ตอกครบแล้ว (เคยเห็นเลข > 0 แล้วกลับเป็น 0) รอเกมประกาศเอง ไม่ต้องกดต่อ
            if hcExists and sawPositive and n == 0 then return end

            local lit, score = pickLit(btns)
            if not lit and RVXM.IS_MOBILE then lit, score = pickLitDeep(btns) end
            local target
            if lit then
                noLitSince = nil
                if lit ~= lastLit then lastChange = now end -- ปุ่มสว่างย้ายที่ = เกมเดินหน้า
                if (lit ~= lastBtn and now - lastClick >= CFG.ClickGap) or now - lastClick > (RVXM.IS_MOBILE and 0.3 or 0.5) then
                    target = lit
                end
            else
                noLitSince = noLitSince or now
                -- ดูไม่ออกว่าปุ่มไหนสว่างนานเกิน 1.2 วิ ค่อยกดเวียน (กันนิ่งค้าง)
                if now - noLitSince > 1.2 and now - lastClick > 0.5 then
                    rr = rr % #btns + 1
                    if btns[rr].Visible then target = btns[rr] end
                end
            end
            if lit ~= lastLit and logged < 40 then
                logged += 1
                log("lit", lit and lit.Name or "ไม่พบ", string.format("diff=%.2f", score or 0), "เหลือ", n)
            end
            lastLit = lit

            if target then
                -- [NAIL-EXACT] ปุ่มเดิมแตะซ้ำโดยตัวเลขไม่ลด = จุดเดิมไม่ได้ผล เปลี่ยนไปจุดอื่นในปุ่มเดียวกัน
                if target == lastBtn and n == lastTapN then nailVariant += 1 else nailVariant = 0 end
                lastTapN = n
                local okP = press(target, mode)
                lastClick, lastBtn = now, target
                clicks += 1
                if clicks <= 40 then log("click", target.Name, "mode", mode, "fired", okP, "เหลือ", n) end
            end

            -- [NAIL-M2] มือถือ: นิ่งเกิน 0.6 วิ ลองเปลี่ยนเลขนิ้วจำลองก่อน แล้วค่อยสลับวิธีกด
            if RVXM.IS_MOBILE and mode == 4 and clicks >= 1 and now - lastChange > 0.6 and now - lastClick > 0.3
                and now - (nailBumpAt or 0) > 0.6 then
                nailBumpAt = now
                nailTouchId = nailTouchId % 4 + 1
                log("mini", "นิ่ง -> เปลี่ยนเลขนิ้วจำลองเป็น", nailTouchId)
            end
            -- กดแล้วเกมไม่ขยับเกิน 1 วิ = วิธีกดนี้ไม่ได้ผล สลับวิธี
            if clicks >= 1 and now - lastChange > 1.0 and now - lastClick > 0.3 then
                mi = mi % #order + 1
                mode = order[mi]
                switches += 1
                lastChange = now
                log("mini", "ไม่มีความคืบหน้า สลับวิธีกด ->", mode, "ครั้งที่", switches)
                if switches >= 10 then return "fail" end
            end
        end

        while alive() and os.clock() - t0 < MINI_MAX do
            if state.miniDone > doneBefore then return true end
            local ok, r = pcall(step)
            if not ok then
                errN += 1
                log("nail", "error ในลูป", tostring(r))
                if errN >= 5 then return false, "เกิดข้อผิดพลาดในการตอกตะปู: " .. tostring(r) end
                task.wait(0.1)
            elseif r == "break" then
                break
            elseif r == "fail" then
                return false, "ไม่สามารถกดปุ่มมินิเกมได้"
            end
            task.wait(0.03)
        end
        if waitFor(function() return state.miniDone > doneBefore end, 4) then return true end
        if clicks > 0 and not nailVisible() and sawPositive and lastN == 0 then return true end
        return false, "รอ MiniGameDone หมดเวลา"
    end

    -- [RVX-PATCH weld-drill] มินิเกมวงแหวน: WeldFrame(WeldRing,WeldBtn) / DrillFrame(DrillRing,DrillBtn)
    -- ยังไม่เห็นซอร์สของเกม จึงเดาจากรูปทรง: ดูวงแหวนหดเข้าหาปุ่ม กดตอนขนาดวงแหวนใกล้ขนาดปุ่ม
    -- และลงล็อกค่าจริงทุก 0.25 วิ (ช่วง 6 วิแรก) เพื่อปรับให้ตรงในรอบหน้า
    -- [RVX-PATCH weld-hold] งานเชื่อม: กดปุ่มค้างไว้จนแถบเต็ม (ไม่ใช่คลิกเป็นจังหวะ)
    local function holdWeld(kind, frame, ring, btn, doneBefore)
        local downPos = nil
        -- [RVX-FIX weld-hold2] เดิมบังคับ "สัญญาณปุ่มล้วน" ทำให้เกมบางเวอร์ชันไม่รับ -> นิ่งเฉย
        -- ตอนนี้ลองทั้ง 3 โหมดวนไปเรื่อย ๆ: both (เมาส์จริง+สัญญาณ) -> real -> signal
        local modes = { "both", "real", "signal" }
        local modeIdx = VIM and 1 or 3
        local usingReal = (modes[modeIdx] ~= "signal")
        local useSignal = (modes[modeIdx] ~= "real")
        -- คืนพิกัดกึ่งกลางปุ่มบนหน้าจอ
        local function centerOf()
            local c = btn.AbsolutePosition + btn.AbsoluteSize * 0.5
            local inset = GuiService:GetGuiInset()
            return Vector2.new(c.X, c.Y + inset.Y)
        end
        -- ยิงสัญญาณปุ่มทุกแบบที่เกมอาจฟังอยู่ (MouseButton1Down / InputBegan / InputEnded / MouseButton1Up)
        local function fireArgs(signal, ...)
            if not getconnections then return false end
            local ok, list = pcall(getconnections, signal)
            if not ok then return false end
            local n, args = 0, table.pack(...)
            for _, c in ipairs(list) do
                local okc = pcall(function() c:Fire(table.unpack(args, 1, args.n)) end)
                if not okc and c.Function then
                    pcall(c.Function, table.unpack(args, 1, args.n))
                end
                n += 1
            end
            return n > 0
        end
        -- สร้างข้อมูลอินพุตจำลองสำหรับสัญญาณ InputBegan และ InputEnded
        local function fakeInput(state)
            local pos = centerOf()
            return {
                UserInputType = Enum.UserInputType.MouseButton1,
                UserInputState = state,
                KeyCode = Enum.KeyCode.Unknown,
                Position = Vector3.new(pos.X, pos.Y, 0),
                Delta = Vector3.new(0, 0, 0),
            }
        end
        -- ส่งสัญญาณกดปุ่มลงทุกแบบที่เกมอาจรับฟัง
        local function sigDown()
            local a = false
            pcall(function() a = fire(btn.MouseButton1Down) end)
            local b = fireArgs(btn.InputBegan, fakeInput(Enum.UserInputState.Begin), false)
            return a or b
        end
        -- ส่งสัญญาณปล่อยปุ่มทุกแบบที่เกมอาจรับฟัง
        local function sigUp()
            pcall(function() fire(btn.MouseButton1Up) end)
            fireArgs(btn.InputEnded, fakeInput(Enum.UserInputState.End), false)
        end
        local UIS = game:GetService("UserInputService")
        local selfT, rehold = -10, false
        -- เริ่มกดปุ่มค้างตามโหมดที่เลือกอยู่
        local function down()
            selfT = os.clock()
            local ok = false
            if usingReal and VIM then
                local c = centerOf()
                pcall(function() VIM:SendMouseMoveEvent(c.X, c.Y, game) end)
                local okr = pcall(function() VIM:SendMouseButtonEvent(c.X, c.Y, 0, true, game, 0) end)
                if okr then downPos = c ok = true end
            else
                downPos = nil
            end
            if useSignal then
                if sigDown() then ok = true end
            end
            return ok
        end
        -- ปล่อยปุ่มที่กดค้างอยู่
        local function up()
            selfT = os.clock()
            if usingReal and VIM and downPos then
                pcall(function() VIM:SendMouseButtonEvent(downPos.X, downPos.Y, 0, false, game, 0) end)
            end
            if useSignal then sigUp() end
            downPos = nil
        end
        -- สลับไปใช้โหมดการกดค้างถัดไป
        local function nextMode()
            modeIdx = modeIdx % #modes + 1
            if not VIM and modes[modeIdx] ~= "signal" then modeIdx = 3 end
            usingReal = (modes[modeIdx] ~= "signal")
            useSignal = (modes[modeIdx] ~= "real")
            log("mini", "สลับโหมดกดค้าง ->", modes[modeIdx])
        end
        local holdConns = {
            UIS.InputEnded:Connect(function(i)
                if os.clock() - selfT < 0.25 then return end -- อินพุตที่เราส่งเอง ไม่นับ
                local t = i.UserInputType
                if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then rehold = true end
            end),
            UIS.WindowFocused:Connect(function() rehold = true end),
            UIS.WindowFocusReleased:Connect(function() rehold = true end),
        }

        statusText = kind == "weld" and "กำลังเชื่อมเหล็ก (กดค้าง)" or "กำลังเจาะหิน (กดค้าง)"
        local t0 = os.clock()
        local _, f0 = progress(frame)
        local lastF, lastChange, lastSample, sampled, switches = f0, os.clock(), -10, 0, 0
        local fullAt = nil
        local peakF, lastRehold = f0, -10
        log(kind, "เริ่มกดค้าง mode=", modes[modeIdx], "ok=", down())
        local result, why = false, "รอ MiniGameDone หมดเวลา"
        while alive() and os.clock() - t0 < CFG.MiniTimeout + 12 do
            if state.miniDone > doneBefore then result = true break end
            if not (mgui.Enabled and frame.Visible) then
                if os.clock() - t0 > 1.5 then break end
                task.wait(0.05)
            else
                local _, f = progress(frame)
                if f > lastF + 0.005 then lastF, lastChange = f, os.clock() end
                if rehold and f < 0.97 then
                    rehold = false
                    up()
                    down()
                    lastRehold = os.clock()
                end
                -- [HOLD-LOCK] ย้ำตำแหน่งเมาส์ไว้ที่ปุ่มทุกเฟรม: ผู้ใช้ขยับเมาส์จริงไปที่อื่น/เปิดหน้าอื่น เกมก็ยังเห็นว่าเมาส์อยู่บนปุ่ม
                if downPos and usingReal and VIM then
                    local c = centerOf()
                    pcall(function() VIM:SendMouseMoveEvent(c.X, c.Y, game) end)
                end
                -- ถ้าแถบลดลง = โดนปล่อยไปแล้ว (เช่น ผู้ใช้คลิกที่อื่น) กดค้างใหม่ทันที
                if f > peakF then peakF = f end
                if f < 0.97 and f < peakF - 0.015 and os.clock() - lastRehold > 0.4 then
                    lastRehold = os.clock()
                    peakF = f
                    up()
                    down()
                end
                if sampled < 24 and os.clock() - lastSample >= 0.25 then
                    lastSample = os.clock()
                    sampled += 1
                    local st = ring:FindFirstChildOfClass("UIStroke")
                    log("ring", kind, string.format("ringSize=%.0f btnSize=%.0f fill=%.2f", ring.AbsoluteSize.X, btn.AbsoluteSize.X, f),
                        "stroke=" .. (st and tostring(st.Color) or "-"), "btnImg=" .. tostring(btn.ImageColor3))
                end
                -- ปุ่มย้ายตำแหน่งไกลจริง ๆ (และแถบยังไม่ใกล้เต็ม) ถึงจะปล่อยแล้วกดใหม่ ห้ามปล่อยพร่ำเพรื่อ แถบจะลดทันที
                if downPos and usingReal and f < 0.8 and (centerOf() - downPos).Magnitude > 30 then
                    up()
                    down()
                end
                -- แถบเต็มแล้วก็ยังกดค้างต่อ รอเกมประกาศเสร็จเอง (ห้ามปล่อยก่อน ไม่งั้นแถบลดหมด) รอได้ไม่เกิน 4 วิ
                if f >= 0.97 then
                    fullAt = fullAt or os.clock()
                    if os.clock() - fullAt > 4 then break end
                else
                    fullAt = nil
                end
                -- กดอยู่แต่แถบไม่ขยับ: สลับวิธีกด (เมาส์จริง <-> สัญญาณปุ่ม) ไม่สลับถ้าแถบใกล้เต็มแล้ว
                if f < 0.9 and os.clock() - lastChange > 2.5 then
                    up()
                    switches += 1
                    lastChange = os.clock()
                    log("mini", "กดค้างแล้วแถบไม่ขยับ ลองโหมดอื่น ครั้งที่", switches)
                    if switches >= 6 then why = "ไม่สามารถกดค้างปุ่มเชื่อมได้ (เกมไม่รับสัญญาณปุ่ม)" break end
                    nextMode()
                    task.wait(0.2)
                    down()
                end
                task.wait(0.05)
            end
        end
        up()
        for _, hc in ipairs(holdConns) do pcall(function() hc:Disconnect() end) end
        if result then return true end
        if waitFor(function() return state.miniDone > doneBefore end, 4) then return true end
        return false, why
    end

    -- เล่นมินิเกมวงแหวน (งานเชื่อมหรืองานเจาะ)
    local function playRing(kind, doneBefore)
        local fname = kind == "weld" and "WeldFrame" or "DrillFrame"
        local frame = mgui:FindFirstChild(fname)
        if not frame then return false, "ไม่พบ " .. fname end
        local ring = frame:FindFirstChild(kind == "weld" and "WeldRing" or "DrillRing")
        local btn = frame:FindFirstChild(kind == "weld" and "WeldBtn" or "DrillBtn")
        if not (ring and btn) then return false, "ไม่พบวงแหวนหรือปุ่ม" end

        statusText = "รอแถบโหลดเสร็จสิ้น"
        local startAt = (state.loadAt and os.clock() - state.loadAt < 25) and state.loadAt or os.clock()
        local limit = startAt + (state.loadDur or 15) + 14
        while alive() and os.clock() < limit do
            if state.miniDone > doneBefore then return true end
            if mgui.Enabled and frame.Visible and btn.AbsoluteSize.X > 0 then break end
            task.wait(0.1)
        end
        if not alive() then return false, "หยุด" end
        if not (mgui.Enabled and frame.Visible) then
            log("diag", "ไม่พบมินิเกม", fname, "mgui.Enabled", mgui.Enabled, "Visible", frame.Visible)
            return false, fname .. " ไม่แสดงหลังแถบโหลดเสร็จสิ้น"
        end

        -- เชื่อมเหล็กและเจาะหินเป็นมินิเกมแบบกดปุ่มค้างเหมือนกัน
        do return holdWeld(kind, frame, ring, btn, doneBefore) end
        local t0 = os.clock()
        local mode, switches, clicks = 1, 0, 0
        local lastClick, lastChange, lastSample = 0, os.clock(), -10
        local prevRatio, lastN, lastF = nil, progress(frame)
        local sampled = 0
        while alive() and os.clock() - t0 < CFG.MiniTimeout do
            if state.miniDone > doneBefore then return true end
            if not (mgui.Enabled and frame.Visible) then
                if clicks > 0 or os.clock() - t0 > 1.5 then break end
                task.wait(0.05)
            else
                local bw = math.max(btn.AbsoluteSize.X, 1)
                local ratio = ring.AbsoluteSize.X / bw
                local n, f = progress(frame)
                if n ~= lastN or f > lastF + 0.005 then
                    lastN, lastF, lastChange = n, f, os.clock()
                end
                if sampled < 24 and os.clock() - lastSample >= 0.25 then
                    lastSample = os.clock()
                    sampled += 1
                    local st = ring:FindFirstChildOfClass("UIStroke")
                    log("ring", kind, string.format("ratio=%.3f ringSize=%.0f btnSize=%.0f rot=%.0f", ratio, ring.AbsoluteSize.X, btn.AbsoluteSize.X, ring.Rotation),
                        "ringTr=" .. string.format("%.2f", ring.BackgroundTransparency),
                        "stroke=" .. (st and tostring(st.Color) or "-"), "hit", n, "fill", string.format("%.2f", f))
                end
                -- วงแหวนหดผ่านขนาดปุ่มลงมา (หรือพอดีปุ่ม) = จังหวะกด
                local cross = prevRatio and ((prevRatio > 1.12 and ratio <= 1.12) or (prevRatio < 0.88 and ratio >= 0.88))
                local near = ratio >= 0.9 and ratio <= 1.12
                if (cross or near) and os.clock() - lastClick >= 0.35 then
                    press(btn, mode)
                    lastClick = os.clock()
                    clicks += 1
                    if clicks <= 12 then log("click", btn.Name, "mode", mode, "ratio", string.format("%.2f", ratio), "hit", n) end
                end
                prevRatio = ratio
                if f >= 0.99 then break end
                if os.clock() - lastChange > 2.5 and clicks >= 3 then
                    mode = mode % 4 + 1
                    switches += 1
                    lastChange = os.clock()
                    log("mini", "ไม่มีความคืบหน้า สลับวิธีกด ->", mode, "ครั้งที่", switches)
                    if switches >= 6 then return false, "ไม่สามารถกดปุ่มมินิเกมได้" end
                end
                task.wait(0.02)
            end
        end
        if waitFor(function() return state.miniDone > doneBefore end, 4) then return true end
        return false, "รอ MiniGameDone หมดเวลา"
    end

    -- เลือกจุดยืนรอบจุดตะปูที่ Pathfinding เดินถึงได้จริง (กันเป้าอยู่อีกฝั่งกำแพง/ในตัวโครงสร้าง)
    local function pickGoal(s, rootPos, range)
        local base = s.pos
        local toMe = Vector3.new(rootPos.X - base.X, 0, rootPos.Z - base.Z)
        local d0 = toMe.Magnitude > 0.1 and toMe.Unit or Vector3.new(-1, 0, 0)
        local baseAng = math.atan2(d0.Z, d0.X)
        local tries = 0
        for _, r in ipairs({ 2.5, 3.8 }) do
            for _, off in ipairs({ 0, 45, -45, 90, -90, 135, -135, 180 }) do
                local ang = baseAng + math.rad(off)
                local cand = groundGoal(Vector3.new(base.X + math.cos(ang) * r, base.Y, base.Z + math.sin(ang) * r))
                if (cand - base).Magnitude <= range - 0.8 then
                    tries += 1
                    local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
                    local ok = pcall(function() path:ComputeAsync(rootPos, cand) end)
                    if ok and path.Status == Enum.PathStatus.Success then return cand end
                end
            end
        end
        log("nav", "ไม่มีจุดยืนที่เดินถึงได้รอบจุดนี้ ลองไป", tries, "จุด")
        return nil
    end

    -- [RVX-PATCH construction-wait]
    -- ตัวละครถูกเกมล็อคอยู่ไหม (ระหว่างแถบโหลด/มินิเกม): สั่งเดินสั้น ๆ แล้วดูว่าขยับจริงหรือเปล่า
    -- ใช้หลังมินิเกมพลาด ไม่ให้สคริปต์วิ่งหาจุดใหม่ทั้งที่ตัวยังถูกล็อค
    local function waitFree(maxSecs)
        local t0 = os.clock()
        while alive() and os.clock() - t0 < maxSecs do
            local hum, root = getChar()
            if not (hum and root) then return false end
            local p0 = root.Position
            pcall(function() hum:MoveTo(p0 + root.CFrame.LookVector * 4) end)
            task.wait(0.6)
            local _, r = getChar()
            if r and (r.Position - p0).Magnitude > 1.2 then
                stopMoving()
                return true
            end
            statusText = "รอตัวละครว่าง (ถูกเกมล็อกอยู่)"
            task.wait(1.4)
        end
        stopMoving()
        return false
    end

    -- ===== ทำ 1 งาน =====
    -- ดำเนินงานหนึ่งรอบ: เลือกจุดงาน เดินไป และเล่นมินิเกมตามชนิดของจุด
    local function doJob()
        local list = candidates()
        if #list == 0 then return false, "NOSITE" end
        local skipped = false
        local lastFail = nil -- [SKIP] เหตุผลที่จุดล่าสุดล้มเหลว (ข้ามไปจุดถัดไปแทนที่จะหยุดทั้งรอบ)
        for idx, s in ipairs(list) do
            if not alive() then return false, "หยุด" end
            if not state.employed then return false, "UNEMPLOYED" end
            local p = s.prompt
            if p.Parent and p.Enabled then
                local range = p.MaxActivationDistance
                -- ตรวจว่าตำแหน่งอยู่ในระยะกระตุ้นของจุดงานหรือไม่
                local function inRange(pos) return (pos - s.pos).Magnitude <= range - 0.8 end
                statusText = string.format("กำลังเดินไปจุดที่ %d/%d", idx, #list)
                local _, r0 = getChar()
                if not r0 then return false, "ตัวละครไม่พร้อม" end
                local arrived = inRange(r0.Position)
                if not arrived then
                    local aimGoal = pickGoal(s, r0.Position, range)
                    if aimGoal then
                        arrived = walkTo(aimGoal, inRange, CFG.WalkTimeout)
                    else
                        siteBlock[p] = os.clock() + 60
                    end
                end
                stopMoving()
                if not arrived then
                    log("diag", "ไปไม่ถึงจุด", string.format("(%.0f,%.0f,%.0f)", s.pos.X, s.pos.Y, s.pos.Z))
                    siteBlock[p] = math.max(siteBlock[p] or 0, os.clock() + CFG.BlockTime)
                else
                    local gotResult, resultOk, resultWhy = false, false, nil
                    for attempt = 1, 3 do
                        if not alive() then return false, "หยุด" end
                        if not state.employed then return false, "UNEMPLOYED" end
                        if not p.Enabled then
                            siteBlock[p] = os.clock() + 8
                            log("skip", "จุดนี้ถูกใช้อยู่ (prompt ปิด)")
                            break
                        end
                        faceTo(s.pos)
                        local miniBefore, doneBefore, loadBefore = state.miniCount, state.miniDone, state.loadStart
                        statusText = "กำลังกด E ค้าง"
                        if holdPrompt(p) then
                            statusText = "รอแถบโหลด"
                            waitFor(function() return miniStarted(miniBefore, loadBefore) or not state.employed end, 12)
                            if not state.employed then return false, "UNEMPLOYED" end
                            if not miniStarted(miniBefore, loadBefore) then
                                skipped = true
                                siteBlock[p] = os.clock() + 8
                                log("skip", "กดแล้วไม่มีมินิเกม (น่าจะมีคนทำอยู่)")
                                break
                            end
                            log("game", "เริ่มมินิเกม site=", tostring(state.miniSite))
                            local kind = siteKind(p)
                            -- [SKIP] ครอบ pcall: มินิเกม error = นับว่าพลาดแล้วข้ามจุด (เดิม error ทำให้ออโต้ก่อสร้างดับทั้งตัว)
                            local okP, rOk, rWhy
                            if kind == "nail" then
                                okP, rOk, rWhy = pcall(playNail, doneBefore)
                            else
                                okP, rOk, rWhy = pcall(playRing, kind, doneBefore)
                            end
                            if okP then
                                resultOk, resultWhy = rOk, rWhy
                            else
                                resultOk, resultWhy = false, "error: " .. tostring(rOk)
                                log("diag", "มินิเกม error", tostring(rOk))
                            end
                            gotResult = true
                            break
                        elseif not state.employed then
                            return false, "UNEMPLOYED"
                        end
                        log("diag", "กดไม่ติด ครั้งที่", attempt, "enabled", p.Enabled, "notif", state.lastNotif)
                        walkTo(groundGoal(s.pos), function(pos) return (pos - s.pos).Magnitude <= 2.8 end, 4)
                        stopMoving()
                    end
                    if gotResult then
                        if resultOk then
                            lastDone[p] = os.clock()
                            return true
                        end
                        log("diag", "มินิเกมพลาด -> ข้ามจุดนี้ รอตัวละครว่างแล้วไปจุดถัดไป", tostring(resultWhy))
                        siteBlock[p] = os.clock() + 30
                        lastFail = resultWhy
                        -- [SKIP] เดิมรอสูงสุด 90 วิแล้วหยุดทั้งรอบ / ตอนนี้รอไม่เกิน 25 วิ ถ้าตัวละครว่างแล้วไปทำจุดถัดไปต่อเลย
                        if not waitFree(25) then return false, resultWhy end
                    end
                end
            end
        end
        if lastFail then return false, lastFail end
        return false, skipped and "NOSITE" or "ไม่สามารถเข้าถึงจุดได้"
    end

    -- [RESUME] เปิดออโต้ตอนที่งานค้างอยู่ (กำลังโหลดแถบ/มินิเกมเปิดอยู่) -> ทำต่อจากที่ค้างเลย ไม่เดินไปเริ่มใหม่
    local function activeMini()
        if not (mgui and mgui.Enabled) then return nil end
        for kind, fname in pairs({ nail = "NailFrame", weld = "WeldFrame", drill = "DrillFrame" }) do
            local f = mgui:FindFirstChild(fname)
            if f and f.Visible then return kind end
        end
    end
    -- ตรวจว่าแถบโหลดของงานยังทำงานอยู่หรือไม่
    local function loadingNow()
        return state.loadAt ~= nil and (not state.loadEnd or state.loadEnd < state.loadAt)
            and os.clock() - state.loadAt < (state.loadDur or 15) + 3
    end
    -- ทำงานต่อจากมินิเกมหรือแถบโหลดที่ค้างอยู่
    local function resumeMini()
        local kind = activeMini()
        if not kind and loadingNow() then
            statusText = "รอแถบโหลดที่ค้างอยู่"
            waitFor(function()
                kind = activeMini()
                return kind ~= nil or not loadingNow()
            end, 20)
        end
        if not kind then return false end
        statusText = "ทำมินิเกมที่ค้างอยู่ต่อ"
        log("resume", "มินิเกมค้างอยู่", kind)
        local doneBefore = state.miniDone
        local ok, why
        if kind == "nail" then ok, why = playNail(doneBefore) else ok, why = playRing(kind, doneBefore) end
        if ok then
            state.jobs += 1
            state.employed = true
            log("resume", "ทำต่อจนจบ", kind)
        else
            log("resume", "ทำต่อไม่สำเร็จ", tostring(why))
        end
        return true
    end

    -- เดินกลับเข้าเขตพื้นที่ทำงาน
    local function goWorkArea()
        local list = allSites()
        local _, root = getChar()
        if not root or #list == 0 then return end
        table.sort(list, function(a, b) return (root.Position - a.pos).Magnitude < (root.Position - b.pos).Magnitude end)
        local s = list[1]
        statusText = "กำลังกลับเข้าเขตงาน"
        walkTo(groundGoal(s.pos), function(pos) return (pos - s.pos).Magnitude <= 6 end, 20)
        stopMoving()
    end

    local api = {}
    -- คืนข้อความสถานะปัจจุบัน
    function api.status() return statusText end
    -- คืนข้อมูลตัวนับงาน
    function api.jobs() return state.jobs end
    -- สมัครงานก่อสร้างด้วยตนเองหนึ่งครั้ง
    function api.hire()
        if not ready or manual then return end
        manual = true
        local ok, err = pcall(hireFlow)
        manual = false
        if not ok then log("hire", "manual error", err) end
    end
    -- หยุดการทำงานของเอนจิน และยกเลิกการเชื่อมต่อสัญญาณทั้งหมด
    function api.stop()
        running = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        runSet(false)
        pcall(stopMoving)
    end

    task.spawn(function()
        local Job = RS:WaitForChild("Job")
        cons = Job:WaitForChild("Construction")
        gui = lp:WaitForChild("PlayerGui")
        mgui = gui:WaitForChild("MiniGameUI")
        if not running then return end

        -- ผูกฟังก์ชันเข้ากับสัญญาณ OnClientEvent ของ Remote
        local function hook(remote, fn)
            local ok, sig2 = pcall(function() return remote.OnClientEvent end)
            if ok and sig2 then conns[#conns + 1] = sig2:Connect(fn) end
        end
        local siteLogs = 0
        hook(cons.UpdateEarnings, function(n) state.earnings = tonumber(n) or state.earnings end)
        hook(cons.ShowNotif, function(text)
            if type(text) ~= "string" then return end
            state.lastNotif = text
            if text:find("ลาออก", 1, true) then
                state.employed = false
                log("employ", "หลุดงาน(ลาออก)", text)
            elseif text:find("ต้องสมัครงาน", 1, true) then
                state.employed = false
                log("employ", "เซิร์ฟเวอร์บอกว่าต้องสมัครงานก่อน")
            end
        end)
        hook(cons.OpenJobGUI, function(emp, earn) state.openGui = { emp = emp, earn = earn } end)
        hook(cons.ZoneWarning, function(a1, a2)
            state.zoneWarn = (a1 == "start")
            log("zone", a1, a2)
        end)
        hook(cons.MiniGame, function(site, ...)
            state.miniCount += 1
            state.miniSite = site
            log("MiniGame", site, ...)
        end)
        hook(cons.MiniGameDone, function(...)
            state.miniDone += 1
            log("MiniGameDone", ...)
        end)
        -- ล็อกอย่างเดียว (ไว้วิเคราะห์รอบถัดไป) ไม่ตอบสนองอะไร
        hook(cons.MiniGameChallenge, function(...) log("challenge", ...) end)
        hook(cons.ChallengeKeyUpdate, function(...) log("challengeKey", ...) end)
        hook(cons.LoadBar, function(a1, a2, ...)
            if a1 == true then
                state.loadStart += 1
                state.loadAt = os.clock()
                state.loadDur = tonumber(a2) or 15
            else
                state.loadEnd = os.clock()
            end
            log("loadbar", a1, a2, ...)
        end)
        hook(cons.SiteUpdate, function(...)
            siteLogs += 1
            if siteLogs <= 25 then log("siteUpdate", ...) end
        end)
        conns[#conns + 1] = PPS.PromptTriggered:Connect(function(_, who)
            if who == lp then state.triggered += 1 end
        end)
        ready = true
        statusText = "หยุดทำงาน"
        log("Construction engine พร้อม จุดทั้งหมด", #allSites())

        local fails, hireFails, wasOn = 0, 0, false
        local resumePending = false
        while running do
            task.wait(0.4)
            if not on("ConstFarm") then
                if wasOn then
                    runSet(false)
                    stopMoving()
                    statusText = "หยุดทำงาน"
                end
                wasOn = false
                fails, hireFails = 0, 0
                if not manual then statusText = "หยุดทำงาน" end
            else
                if not wasOn then resumePending = true end
                wasOn = true
                if not getChar() then
                    statusText = "รอตัวละครเกิดใหม่"
                    task.wait(1)
                elseif resumePending then
                    resumePending = false
                    pcall(resumeMini)
                elseif not state.employed then
                    if hireFlow() then
                        hireFails = 0
                    elseif on("ConstFarm") then
                        hireFails += 1
                        log("hire", "สมัครไม่สำเร็จ ครั้งที่", hireFails)
                        if hireFails >= CFG.HireMaxFails then
                            -- ไม่ปิดออโต้: พักแล้วลองสมัครใหม่
                            statusText = "สมัครงานไม่สำเร็จ รอสักครู่แล้วลองใหม่"
                            log("auto", "สมัครงานพลาดติดกัน", hireFails, "ครั้ง พักแล้วลองใหม่")
                            hireFails = 0
                            task.wait(5)
                        end
                    end
                else
                    if state.zoneWarn then goWorkArea() end
                    local ok, why = doJob()
                    if ok then
                        fails = 0
                        state.jobs += 1
                        log("job", "สำเร็จ", state.jobs)
                        if state.jobs % CFG.CollectEveryJobs == 0 then collect() end
                    elseif why == "หยุด" then
                        statusText = "หยุดทำงาน"
                    elseif why == "UNEMPLOYED" then
                        log("job", "หลุดงาน -> จะสมัครใหม่")
                        statusText = "ออกจากงานแล้ว กำลังสมัครใหม่"
                    elseif why == "NOSITE" then
                        statusText = "รอจุดว่าง"
                        task.wait(1.5)
                    else
                        fails += 1
                        log("job", "ล้มเหลว", why, "ครั้งที่", fails)
                        statusText = "ไม่สำเร็จ: " .. tostring(why)
                        if fails == 4 then
                            log("auto", "พลาด 4 ครั้ง -> กู้สถานะ (กลับเขตงาน + สมัครใหม่)")
                            state.employed = false
                            goWorkArea()
                        elseif fails >= CFG.MaxFails then
                            -- ไม่ปิดออโต้: พักสั้น ๆ แล้วทำต่อ
                            statusText = "ไม่สำเร็จหลายครั้ง รอสักครู่แล้วดำเนินการต่อ"
                            log("auto", "พลาดติดกัน", fails, "ครั้ง พักแล้วทำต่อ")
                            fails = 0
                            task.wait(3)
                        end
                    end
                end
                task.wait(0.15)
            end
        end
    end)

    return api
end

-- ============================================================
-- ออโต้คุ้ยขยะ (ส่องไฟ)  [TRASH-AUTO]
-- คุ้ย: เดินไปกองขยะ -> กดค้าง prompt -> เกมส่ง MiniGame("TrashDigSite") -> เราจำลองเมาส์กดค้างส่องไฟทับเป้าทีละอัน
--       (เกมนับเวลาส่องเองฝั่งไคลเอนต์ แล้วส่ง MiniGameInput / TrashDigProgress / DigResult / MiniGameDone เอง เราไม่ส่งปลอม)
-- deps.on(key) / deps.cfg() / deps.turnOff() / deps.notify / deps.run / deps.otherBusy
-- ล็อกไฟล์: trash_auto_log.txt
-- ============================================================
local function CreateTrashEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local PathfindingService = game:GetService("PathfindingService")
    local GuiService = game:GetService("GuiService")
    local okV, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
    if not okV then VIM = nil end
    local lp = Players.LocalPlayer
    local on, turnOff, notify, runEng = deps.on, deps.turnOff, deps.notify, deps.run
    local cfg = deps.cfg -- ตารางค่าตั้ง (อ่านสดทุกครั้ง)

    local LOG = "trash_auto_log.txt"
    pcall(function() if writefile then writefile(LOG, "") end end)
    local function log(...)
        local parts = { string.format("[%.1f]", os.clock()) }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        local line = table.concat(parts, " ")
        if appendfile then pcall(appendfile, LOG, line .. "\n") end
    end

    local running = true
    local statusText = "หยุดทำงาน"
    local counts = { dig = 0, fails = 0 }
    local conns = {}
    local triggered = 0
    local lastTry = setmetatable({}, { __mode = "k" })
    local cache = { at = -1e9, dig = {} }
    local TRASH_SKIP_KW = "purchaser,selling,scrap,รับซื้อ,ขายขยะ"
    local TRASH_SKIP_EX = "drug,ยา,medicine,pharm,ปืน,gun,weapon"
    local manual = false
    local trashActive, miniDoneCount, lastSite = false, 0, nil

    local function alive() return running and (manual or on("Dig")) end

    -- ===== ตัวช่วยทั่วไป =====
    local function waitFor(cond, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if not alive() then return false end
            if cond() then return true end
            task.wait(0.05)
        end
        return false
    end
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end
    local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then return inst:GetPivot().Position end
    end
    local function promptPos(p) return posOf(p.Parent) or posOf(p:FindFirstAncestorOfClass("Model")) end
    local function stopMoving()
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
    end
    local function runSet(v) if runEng and runEng.SetRun then pcall(runEng.SetRun, v) end end

    local RADII = { 2, 1.2, 3 }
    local function navigate(goal, inRange, timeout)
        local t0, attempt = os.clock(), 0
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if inRange(root.Position) then return true end
            attempt += 1
            pcall(function() hum.AutoJumpEnabled = true end)
            local path = PathfindingService:CreatePath({
                AgentRadius = RADII[(attempt - 1) % #RADII + 1], AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
            })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            if ok and path.Status == Enum.PathStatus.Success then
                local blocked = false
                local bc = path.Blocked:Connect(function() blocked = true end)
                local wps = path:GetWaypoints()
                for i = 2, #wps do
                    if not alive() or blocked then break end
                    local wp = wps[i]
                    if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wp.Position)
                    local tw, lastP, lastT = os.clock(), root.Position, os.clock()
                    while alive() and not blocked and os.clock() - tw < 3 do
                        local _, r = getChar()
                        if not r then break end
                        runSet(flatDist(r.Position, goal) > 15)
                        if inRange(r.Position) then bc:Disconnect(); runSet(false); return true end
                        if flatDist(r.Position, wp.Position) <= 2.5 then break end
                        if os.clock() - lastT > 0.5 then
                            if flatDist(r.Position, lastP) < 0.3 then hum.Jump = true; break end
                            lastP, lastT = r.Position, os.clock()
                        end
                        task.wait(0.05)
                    end
                end
                bc:Disconnect()
            else
                hum:MoveTo(goal)
                task.wait(1)
            end
        end
        runSet(false)
        local _, root = getChar()
        return root ~= nil and inRange(root.Position)
    end

    -- [NAV-PRO] ระบบนำทางใหม่ก่อน ล้มเหลวค่อยใช้ระบบเดิม / ไม่ทะลุ
    local navigateLegacyT = navigate
    navigate = function(goal, inRange, timeout)
        if RVXNAV.Enabled then
            local tS = os.clock()
            local rN = RVXNAV.go({
                goal = goal, tol = 2, timeout = timeout * 0.75, isDone = inRange,
                alive = alive, getChar = getChar, log = log, stop = stopMoving,
            })
            runSet(false)
            if rN == true then return true end
            if not alive() then return false end
            local _, rr = getChar()
            if rr and inRange(rr.Position) then return true end
            timeout = math.max(5, timeout - (os.clock() - tS))
        end
        return navigateLegacyT(goal, inRange, timeout)
    end


    -- [NAV-SHOW] ให้เส้นทางที่คำนวณได้แสดงบนจอ (ตามสวิตช์ "แสดงเส้นทางล่วงหน้า" ในแท็บตั้งค่า)
    -- เดิมเอนจินนี้ใช้ navigate ของตัวเองที่ไม่ได้ผูกกับตัวแสดงเส้นทาง จึงไม่เห็นเส้นเลย
    local NAShow = CreateNavAssist({
        alive = alive, getChar = getChar, log = function() end,
        sprint = function() end, autoJump = function() end,
        stop = function() pcall(stopMoving) end,
    })
    local navRawShow = navigate
    navigate = function(goal, inRange, timeout)
        local _, root0 = getChar()
        local show = NavOpts.ShowPath and root0 ~= nil
        if show then pcall(function() NAShow.clear(); NAShow.preview(root0, goal) end) end
        local res = navRawShow(goal, inRange, timeout)
        if show then pcall(function() NAShow.clear() end) end
        return res
    end
    local function holdPrompt(p, until_)
        local before = triggered
        pcall(function() p.RequiresLineOfSight = false end)
        local holdT = RVXHold.apply(p)
        p:InputHoldBegin()
        task.wait(holdT + 0.15 + math.random() * 0.1)
        p:InputHoldEnd()
        if waitFor(function() return triggered > before or (until_ and until_()) end, 1.5) then return true end
        if fireproximityprompt then
            pcall(fireproximityprompt, p)
            return waitFor(function() return triggered > before or (until_ and until_()) end, 1.5)
        end
        return false
    end

    -- ===== หา prompt กองขยะ (จับจากข้อความ+ชื่อ ปรับคำค้นได้ใน UI) =====
    local function textOf(p)
        local t = { p.ActionText, p.ObjectText, p.Name }
        local q, n = p.Parent, 0
        while q and q ~= workspace and n < 3 do t[#t + 1] = q.Name; q = q.Parent; n += 1 end
        return table.concat(t, " "):lower()
    end
    local function matchAny(s, csv)
        for kw in tostring(csv or ""):gmatch("[^,]+") do
            kw = kw:gsub("^%s+", ""):gsub("%s+$", ""):lower()
            if kw ~= "" and s:find(kw, 1, true) then return true end
        end
        return false
    end
    local function rescan(force)
        if not force and os.clock() - cache.at < 20 then return end
        cache.at = os.clock()
        local dig = {}
        local c = cfg()
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Name ~= "KnockPrompt" and d.Name ~= "GravePrompt" then
                local s = textOf(d)
                -- ข้าม prompt ของร้านรับซื้อ (ชื่ออาจมีคำว่า ขยะ ปนอยู่) ไม่นับเป็นกองขยะ
                if matchAny(s, TRASH_SKIP_KW) and not matchAny(s, TRASH_SKIP_EX) then
                elseif matchAny(s, c.DigKw) then dig[#dig + 1] = d end
            end
        end
        cache.dig = dig
    end
    local function nearest(list, useCooldown)
        local _, root = getChar()
        if not root then return nil end
        local best, bd, now = nil, math.huge, os.clock()
        for _, p in ipairs(list) do
            if p.Parent and p.Enabled and (not useCooldown or (lastTry[p] or 0) < now) then
                local pos = promptPos(p)
                if pos then
                    local d = (root.Position - pos).Magnitude
                    if d < bd then best, bd = { prompt = p, pos = pos }, d end
                end
            end
        end
        return best
    end
    local function walkTo(s, label)
        local p = s.prompt
        local range = p.MaxActivationDistance
        local function inRange(pos) return (pos - s.pos).Magnitude <= math.max(2, range - 1) or not p.Enabled end
        local _, r0 = getChar()
        if not r0 then return false end
        statusText = "กำลังเดินไป" .. label
        local goal = s.pos
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        local hit = workspace:Raycast(s.pos + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), rp)
        if hit then goal = hit.Position + Vector3.new(0, 3, 0) end
        local ok = navigate(goal, inRange, 45)
        stopMoving()
        return ok and p.Enabled
    end

    -- ===== เล่นมินิเกมส่องไฟ =====
    local function inset(guiObj)
        -- [MOBILE-FIX] ใช้ IgnoreGuiInset ของ ScreenGui มินิเกมจริง (มือถือแต่ละเครื่องแถบบนไม่เท่ากัน)
        if guiObj then return Vector2.new(0, RVXM.offY(guiObj)) end
        local ok, i = pcall(function() return GuiService:GetGuiInset() end)
        return ok and i or Vector2.new(0, 36)
    end
    -- (ถอนระบบดัก GetMouseLocation ออกแล้ว: เกมมีตัวตรวจจับ namecall hook ทำให้โดนเตะ ห้ามใช้ hookmetamethod/hookfunction ในเกมนี้)
    local function pointer(x, y)
        if VIM then pcall(function() VIM:SendMouseMoveEvent(x, y, game) end) elseif mousemoveabs then pcall(mousemoveabs, x, y) end
    end
    local function button(x, y, down)
        if VIM then pcall(function() VIM:SendMouseButtonEvent(x, y, 0, down, game, 1) end)
        elseif down and mouse1press then pcall(mouse1press) elseif (not down) and mouse1release then pcall(mouse1release) end
    end
    local function findDark()
        local pg = lp:FindFirstChild("PlayerGui")
        local g = pg and pg:FindFirstChild("MiniGameUI")
        return g, g and g:FindFirstChild("DarkBox", true)
    end
    local function counter(dark)
        local l = dark and dark:FindFirstChild("CounterLabel", true)
        local a, b = tostring(l and l.Text or ""):match("(%d+)%s*/%s*(%d+)")
        return tonumber(a) or 0, tonumber(b) or 0
    end
    local function centerOf(g) return g.AbsolutePosition + g.AbsoluteSize / 2 end

    -- [INPUT-FIX] helpers shared by playDig/runPlay
    -- root cause: the injected pointer (VIM mouse) and the REAL cursor write the same pointer state. Outside the window the real
    -- cursor sends nothing, so the injected position sticks; inside the window every real WM_MOUSEMOVE overwrites it and the old
    -- 10 Hz re-assert lost to it. Fixes: per-frame re-assert, live coordinate refresh, contention detection with one-way
    -- fallback to touch injection, focus/viewport handling and guaranteed release on every exit path.
    local function dbg() return cfg().DebugInput == true end
    local function clampVp(x, y)
        local vp = RVXM.viewport()
        return math.clamp(x, 1, math.max(2, vp.X - 1)), math.clamp(y, 1, math.max(2, vp.Y - 1))
    end
    local activeRelease = nil -- idempotent cleanup of the dig that is currently running (runPlay calls it after errors too)

    local function playDig()
        local gui, dark
        do
            -- [DIG-M5] ตรวจทุกเฟรม (เดิมโพลล์ทุก 0.05 วิ + รออีก) แล้วลงมือทันที
            local okOpen, tw = false, os.clock()
            local HB = game:GetService("RunService").Heartbeat
            while alive() and os.clock() - tw < 6 do
                gui, dark = findDark()
                if dark and dark.Parent and dark.AbsoluteSize.X > 50 and gui.Enabled then okOpen = true break end
                HB:Wait()
            end
            if not okOpen then return false, "ไม่พบหน้ามินิเกมส่องไฟ" end
        end
        if not RVXM.IS_MOBILE then task.wait(0.15) end
        if activeRelease then pcall(activeRelease); activeRelease = nil end -- stale hold from a previous run
        local UIS = game:GetService("UserInputService")
        local RunService = game:GetService("RunService")
        -- เกมเทียบ GetMouseLocation() กับ AbsolutePosition ของเป้าตรงๆ จึงใช้ค่าชดเชย 0 ก่อน (สลับเป็น GuiInset ถ้าไม่เห็นแสงเรืองที่เป้า)
        -- โหมดสัมผัส: เกมเทียบตำแหน่งจากอีเวนต์ (พิกัดไม่รวม inset) จึงเริ่มด้วย +inset / โหมดเมาส์: เริ่มด้วย 0
        local useTouch = false
        local hasTouch = RVXM.hasTouchVIM(VIM)
        -- [MOBILE-FIX] มือถือบังคับโหมดสัมผัสเสมอ (เมาส์จำลองไม่ทำงานบนมือถือ) และไม่สลับกลับไปเมาส์
        if (cfg().TouchMode or RVXM.IS_MOBILE) and hasTouch then useTouch = true end
        local mobileOnly = RVXM.IS_MOBILE and hasTouch
        local touchRejected = false -- touch produced no light once -> never go back to touch in this run (no ping-pong)
        -- [INPUT-FIX] the inset is read live every time (orientation / safe-area / UI-scale changes), not cached once
        local useInset = useTouch
        local searchOff = Vector2.zero -- [DIG-M] ออฟเซ็ตที่ได้จากการกวาดหาจุดบนมือถือ (จำไว้ใช้กับเป้าถัดไป)
        local function curOff() return (useInset and inset(dark).Y or 0) + searchOff.Y end
        local lastInjected
        local stats = { drift = 0, driftTotal = 0 }
        local function ptr(x, y)
            x, y = clampVp(x, y)
            lastInjected = Vector2.new(x, y)
            if useTouch then pcall(function() VIM:SendTouchEvent(1, 1, x, y) end) else pointer(x, y) end
        end
        local function btn(x, y, down)
            x, y = clampVp(x, y)
            lastInjected = Vector2.new(x, y)
            if useTouch then pcall(function() VIM:SendTouchEvent(1, down and 0 or 2, x, y) end) else button(x, y, down) end
        end
        local targets = {}
        for _, c in ipairs(dark:GetChildren()) do
            if c.Name == "Target" and c:IsA("GuiObject") then targets[#targets + 1] = c end
        end
        local t0 = os.clock()
        local miniDoneStart = miniDoneCount
        log("dig", "เริ่มส่องไฟ เป้า", #targets, "ต้องหา", select(2, counter(dark)), "mode", useTouch and "touch" or "mouse",
            "mobile", tostring(RVXM.IS_MOBILE), "mouseBehavior", tostring(UIS.MouseBehavior))
        statusText = "กำลังส่องไฟคุ้ยขยะ"

        local held, cur, curTg, busy = false, nil, nil, false
        local holdPos -- [DIG-PAIR] กำหนดไว้ด้านล่าง (จุดวางวงไฟของเป้า: กลางเป้า หรือกึ่งกลางคู่เป้าที่อยู่ใกล้กัน)
        local focusLost, needRepress = false, false
        local cns = {}
        local done = false
        local mbSaved = nil
        -- a locked cursor (shift-lock / first-person) ignores injected absolute positions: free it temporarily, restore afterwards
        local function freeCursor()
            if useTouch then return end
            local mb = UIS.MouseBehavior
            if mb ~= Enum.MouseBehavior.Default then
                if mbSaved == nil then mbSaved = mb end
                log("dig", "MouseBehavior", tostring(mb), "-> Default (temporary)")
                pcall(function() UIS.MouseBehavior = Enum.MouseBehavior.Default end)
            end
        end
        local function cleanup()
            if done then return end
            done = true
            for _, cn in ipairs(cns) do pcall(function() cn:Disconnect() end) end
            if held and lastInjected then btn(lastInjected.X, lastInjected.Y, false) end
            held = false
            if mbSaved ~= nil and UIS.MouseBehavior == Enum.MouseBehavior.Default then
                pcall(function() UIS.MouseBehavior = mbSaved end) -- only restore what we changed, never clobber the game's own change
            end
            if activeRelease == cleanup then activeRelease = nil end
        end
        activeRelease = cleanup

        -- focus: Roblox can drop a held button when the window loses focus -> re-press once focus is back
        cns[#cns + 1] = UIS.WindowFocusReleased:Connect(function() focusLost = true; log("dig", "window focus lost") end)
        cns[#cns + 1] = UIS.WindowFocused:Connect(function()
            if focusLost then focusLost = false; needRepress = true; log("dig", "window focus regained -> re-press") end
        end)
        local cam = workspace.CurrentCamera
        if cam then
            cns[#cns + 1] = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
                local vp = cam.ViewportSize
                log("dig", "viewport changed", string.format("%.0fx%.0f", vp.X, vp.Y), vp.X >= vp.Y and "landscape" or "portrait")
            end)
        end
        -- per-frame re-assert of the injected pointer (mouse mode only) + detection of real-cursor interference
        local prevMl
        cns[#cns + 1] = RunService.RenderStepped:Connect(function()
            if busy or not held or not curTg or not curTg.Parent then prevMl = nil; return end
            if not useTouch then
                local ml = UIS:GetMouseLocation()
                if prevMl and (ml - prevMl).Magnitude > 1.5 then stats.drift += 1; stats.driftTotal += 1 end -- we inject the same point every frame, so any change was a real mouse event
                prevMl = ml
            end
            -- [DIG-M] มือถือก็ย้ำตำแหน่งทุกเฟรม (เดิมย้ำทุก 0.1 วิ จอหน่วงแล้วไฟหลุดจากเป้า)
            local c = holdPos(curTg)
            ptr(c.X + searchOff.X, c.Y + curOff())
        end)

        local function finished()
            if not dark.Parent or not gui.Enabled then return true end
            local q = dark
            while q and not q:IsA("ScreenGui") do
                if q:IsA("GuiObject") and not q.Visible then return true end
                q = q.Parent
            end
            return false
        end
        local function lightOn()
            local li = dark:FindFirstChild("Light")
            return li ~= nil and li.Visible
        end
        -- เป้าที่เจอแล้วเกมจะเปลี่ยนไอคอนเป็นสีเขียว (120,220,140)
        local function isFound(tg)
            local ic = tg:FindFirstChild("Icon")
            if ic and ic:IsA("ImageLabel") then
                local c = ic.ImageColor3
                return math.abs(c.R * 255 - 120) < 8 and math.abs(c.G * 255 - 220) < 8 and math.abs(c.B * 255 - 140) < 8
            end
            return false
        end
        local pf, pt = 0, 0 -- last non-empty counter reading (the counter is gone once the UI closes)
        local function snap()
            local f, t = counter(dark)
            if t > 0 then pf, pt = f, t end
            return f, t
        end

        -- (กด)ค้างใหม่ที่จุด c: ปล่อยของเก่าก่อน แล้วกดใหม่ ถ้าไฟไม่ติดสั่งผ่านตัวรับการกดของเกมอีกทาง
        local function press(c)
            busy = true
            if held then btn(c.X + searchOff.X, c.Y + curOff(), false); task.wait(0.03) end
            ptr(c.X + searchOff.X, c.Y + curOff()); task.wait(0.03)
            btn(c.X + searchOff.X, c.Y + curOff(), true); held = true
            if useTouch then
                -- [DIG-M3] ไฟขึ้นเมื่อไหร่ไปต่อทันที (สูงสุด 0.25 วิ) ไม่รอเต็มเวลา
                local tl = os.clock()
                while not lightOn() and os.clock() - tl < 0.25 do RunService.Heartbeat:Wait() end
            else
                task.wait(0.25)
            end
            if not lightOn() and useTouch and not mobileOnly then
                log("dig", "โหมดสัมผัสไฟไม่ติด สลับไปใช้โหมดเมาส์")
                btn(c.X + searchOff.X, c.Y + curOff(), false)
                touchRejected = true
                useTouch = false
                useInset = false
                freeCursor()
                ptr(c.X + searchOff.X, c.Y + curOff()); task.wait(0.03)
                btn(c.X + searchOff.X, c.Y + curOff(), true); held = true
                task.wait(0.25)
            end
            if not lightOn() and not useTouch then
                local catcher = dark:FindFirstChild("InputCatcher")
                if catcher and getconnections then
                    for _, cn in ipairs(getconnections(catcher.MouseButton1Down)) do pcall(function() cn:Fire() end) end
                end
                task.wait(0.15)
            end
            busy = false
            return lightOn()
        end
        local function moveSmooth(from, to)
            busy = true
            if useTouch then
                -- [DIG-M] มือถือ: เดินทีละ ~45px ตามเฟรมจริง (เครื่องกระตุกก็ไม่ข้ามช่วง) แล้วย้ำจุดปลายทางอีกครั้ง
                local steps = math.clamp(math.ceil((to - from).Magnitude / 45), 3, 40)
                for i = 1, steps do
                    local pt2 = from:Lerp(to, i / steps)
                    ptr(pt2.X + searchOff.X, pt2.Y + curOff())
                    RunService.Heartbeat:Wait()
                end
                ptr(to.X + searchOff.X, to.Y + curOff())
            else
                local n = math.max(2, math.floor((to - from).Magnitude / 120))
                for i = 1, n do
                    local pt2 = from:Lerp(to, i / n)
                    ptr(pt2.X, pt2.Y + curOff())
                    task.wait(0.016)
                end
            end
            busy = false
        end
        -- real cursor keeps overriding the injected one: touch injection is a separate pointer, so move there (once)
        local function switchToTouch(why)
            if useTouch or touchRejected or mobileOnly or not hasTouch or cfg().TouchMode == false then return false end
            log("dig", "switch mouse -> touch", why)
            if held and lastInjected then btn(lastInjected.X, lastInjected.Y, false) end
            held = false
            useTouch = true
            useInset = true
            return true
        end

        -- [DIG-M5] เป้าอาจโผล่ทีหลังมินิเกมเปิด: สแกนใหม่ถ้าว่าง/ทุก 0.5 วิ (เดิมสแกนครั้งเดียวตอนเริ่ม ถ้าว่างจะนั่งรอเฉย ๆ)
        local lastRescan = 0
        local function refreshTargets()
            local now = os.clock()
            if #targets > 0 and now - lastRescan < 0.5 then return end
            lastRescan = now
            local list = {}
            for _, c in ipairs(dark:GetChildren()) do
                if c.Name == "Target" and c:IsA("GuiObject") then list[#list + 1] = c end
            end
            if #list ~= #targets then targets = list end
        end
        -- [DIG-M5] มือถือ: เกมอาจยังไม่รับนิ้วช่วงแรก -> กด/ปล่อย/กดใหม่ทุก ~0.07 วิ จนไฟติด แล้วไปต่อทันที (แทนวงรอบละ ~0.5 วิ)
        local function fastArm(c)
            busy = true
            local t1 = os.clock()
            while alive() and not finished() and os.clock() - t1 < 4 do
                if held then btn(c.X + searchOff.X, c.Y + curOff(), false); held = false; RunService.Heartbeat:Wait() end
                ptr(c.X + searchOff.X, c.Y + curOff())
                btn(c.X + searchOff.X, c.Y + curOff(), true); held = true
                local tl = os.clock()
                while not lightOn() and os.clock() - tl < 0.07 do RunService.Heartbeat:Wait() end
                if lightOn() then break end
                if curTg and curTg.Parent then c = holdPos(curTg) end -- ตำแหน่งสดของเป้า
            end
            busy = false
            return lightOn()
        end

        local attempts = {}
        local function nextTarget()
            local best, bk = nil, nil
            for _, tg in ipairs(targets) do
                if tg.Parent and not isFound(tg) then
                    local c = centerOf(tg)
                    local d = cur and (c - cur).Magnitude or 0
                    local key = (attempts[tg] or 0) * 100000 + d -- ลองน้อยครั้งกว่าก่อน แล้วเลือกที่ใกล้สุด
                    if not bk or key < bk then best, bk = tg, key end
                end
            end
            return best
        end

        -- [DIG-PAIR] จากโค้ดมินิเกม (Minigameclient): ทุก Heartbeat เกมนับเวลาให้ "ทุกเป้า" ที่ห่างจากวงไฟน้อยกว่า 60px พร้อมกัน
        --   เป้าละ 8 วิ ถ้ามีเป้าสองอันห่างกันไม่เกิน 100px วางวงไฟกึ่งกลาง (ห่างแต่ละอัน <= 50px เผื่อคลาด 10px) จะได้ 2 เป้าในเวลา 8 วิเดียว
        --   ไม่ได้ส่งอะไรเพิ่มให้เซิร์ฟเวอร์ ยังเป็นการกดค้างจริงเหมือนเดิม / ถ้าวางกึ่งกลางแล้วไม่เรืองจะถอยกลับไปทีละเป้า (solo)
        local PAIR_MAX = 100
        local solo = setmetatable({}, { __mode = "k" })
        local everGlow, pairLogged = false, setmetatable({}, { __mode = "k" })
        holdPos = function(tg)
            local c = centerOf(tg)
            if cfg().PairHold == false or solo[tg] then return c end
            local best, bd
            for _, o in ipairs(targets) do
                if o ~= tg and o.Parent and not isFound(o) and not solo[o] then
                    local d = (centerOf(o) - c).Magnitude
                    if d <= PAIR_MAX and (not bd or d < bd) then best, bd = o, d end
                end
            end
            if best then return (c + centerOf(best)) / 2, best, bd end
            return c
        end

        -- [DIG-M] ลากไปแล้วไม่มีจุดเรืองที่เป้า -> กวาดหารอบๆ (ทั้งแกนที่ GuiInset อาจคลาด และก้นหอยรอบเป้า) จนเจอ ไม่ค้างนิ่ง
        local learned = Vector2.zero
        local function glowOn(tg)
            local gr = tg:FindFirstChild("GlowRing")
            return gr ~= nil and gr.BackgroundTransparency < 0.98
        end
        -- [DIG-M4] ระบบหาจุดบนมือถือ 2 ชั้น ทำงานต่อเนื่องทุกเฟรม ไม่มีช่วงนิ่ง
        --   ชั้น 1 (ป้อนกลับ): อ่านตำแหน่งวงไฟ (Light) จริงของเกม เทียบกับเป้า แล้วเลื่อนจุดสัมผัสชดเชยทีละเฟรมจนวงไฟทับเป้า
        --   ชั้น 2 (ก้นหอย): ถ้ายังไม่เจอวงเรือง วนก้นหอยออกจากเป้าอย่างต่อเนื่อง (ไกลสุด ~4 เท่าของเป้า) ไม่หยุดรอ
        local lightTracks = nil -- nil = ยังไม่รู้ / false = วงไฟไม่ตามนิ้วหรืออ่านไม่ได้ -> ข้ามชั้น 1
        local spiral, fb
        local function resetSearch() spiral = nil; fb = { prev = math.huge, bad = 0, convAt = nil } end
        resetSearch()
        local function lightCenter()
            local li = dark:FindFirstChild("Light")
            if li and li:IsA("GuiObject") and li.Visible and li.AbsoluteSize.X > 2 then return centerOf(li) end
            return nil
        end
        local function clampOff(v)
            local m = v.Magnitude
            if m > 450 then return v / m * 450 end
            return v
        end
        local function touchAssist(tg, elapsed)
            local function apply()
                local c2 = holdPos(tg)
                ptr(c2.X + searchOff.X, c2.Y + curOff())
            end
            if lightTracks ~= false and not spiral then
                local lc = lightCenter()
                if lc then
                    local err = holdPos(tg) - lc
                    local m = err.Magnitude
                    if m <= 10 then
                        fb.convAt = fb.convAt or os.clock()
                        if os.clock() - fb.convAt > 0.8 then
                            lightTracks = false -- วงไฟทับเป้าแล้วแต่เกมไม่เรือง = การอ่านตำแหน่งแบบนี้ใช้ไม่ได้ ไปก้นหอย
                            log("dig", "วงไฟทับเป้าแต่ไม่เรือง -> ใช้ก้นหอย")
                        end
                    elseif m < 700 then
                        fb.convAt = nil
                        if m >= fb.prev * 0.95 then fb.bad += 1 else fb.bad = 0 end
                        fb.prev = m
                        if fb.bad >= 8 then
                            lightTracks = false
                            log("dig", "วงไฟไม่ตอบสนองต่อการชดเชย -> ใช้ก้นหอย")
                        else
                            searchOff = clampOff(searchOff + err * 0.7)
                            apply()
                        end
                    end
                end
            end
            if (lightTracks == false and elapsed > 0.4) or elapsed > 1.2 then
                local now = os.clock()
                if not spiral then spiral = { th = 0, last = now, laps = 0 } end
                local dtS = math.clamp(now - spiral.last, 0.001, 0.05)
                spiral.last = now
                local sz = math.max(tg.AbsoluteSize.X, tg.AbsoluteSize.Y, 30)
                local vp = RVXM.viewport()
                local rMax = math.clamp(sz * 4, 160, math.max(160, math.min(vp.X, vp.Y) * 0.35))
                local pitch = math.max(sz * 0.9, 36)
                local r = pitch * spiral.th / (2 * math.pi)
                spiral.th += math.min(0.6, 900 * dtS / math.max(r, 18))
                r = pitch * spiral.th / (2 * math.pi)
                if r > rMax then spiral.th = 0; spiral.laps += 1; r = 0 end
                searchOff = Vector2.new(math.cos(spiral.th), math.sin(spiral.th)) * r
                apply()
                if spiral.laps >= 2 then return "giveup" end
            end
            return nil
        end

        local resumes, warned = 0, false
        freeCursor()
        -- วนจนครบทุกเป้า/เกมปิด/หมดเวลา: ถ้าแสงหลุด (กดหลุด เมาส์จริงมาแย่ง ฯลฯ) กดค้างใหม่แล้วทำต่อที่เป้าเดิม ไม่เริ่มใหม่
        while alive() and not finished() and os.clock() - t0 < 110 do
            local found, total = snap()
            if total > 0 and found >= total then break end
            refreshTargets()
            local tg = nextTarget()
            if not tg then
                task.wait(0.03)
            else
                attempts[tg] = (attempts[tg] or 0) + 1
                local c, partner0, pd0 = holdPos(tg)
                if partner0 and not pairLogged[tg] then
                    pairLogged[tg] = true
                    log("dig", "จับคู่ส่องพร้อมกัน 2 เป้า ห่าง", string.format("%.0f", pd0), "px")
                end
                if (not held) or (not lightOn()) then
                    if useTouch then curTg = tg; fastArm(c) else press(c) end
                elseif cur then
                    moveSmooth(cur, c)
                end
                searchOff = learned -- [DIG-M] ใช้ออฟเซ็ตที่เรียนรู้จากเป้าก่อนหน้า
                resetSearch()
                cur, curTg = c, tg
                local tStart, lastAssert, lastDiag, glowSeen, lostAt = os.clock(), 0, 0, false, nil
                while alive() and not finished() and os.clock() - tStart < 16 do
                    -- advance only when the game confirms it: icon turned green or the counter went up
                    if isFound(tg) or snap() > found then break end
                    c = holdPos(tg) -- live position (UI scale / orientation / viewport can change while digging)
                    cur = c
                    if needRepress then
                        needRepress = false
                        press(c)
                    end
                    if not lightOn() then
                        lostAt = lostAt or os.clock()
                        if os.clock() - lostAt > (useTouch and 0.06 or 0.2) then
                            resumes += 1
                            log("dig", "แสงหลุด กดค้างใหม่ที่เป้าเดิม ครั้งที่", resumes)
                            if useTouch then fastArm(c) else press(c) end
                            lostAt = nil
                        end
                    else
                        lostAt = nil
                        local gr = tg:FindFirstChild("GlowRing")
                        if gr and gr.BackgroundTransparency < 0.98 then glowSeen = true; everGlow = true end
                        -- [DIG-PAIR] วางกึ่งกลางคู่แล้ว 1.5 วิยังไม่เรืองที่เป้านี้ (ทั้งที่เคยเรืองมาแล้วในรอบนี้/โหมดเมาส์) -> ถอยกลับไปส่องทีละเป้า
                        if not glowSeen and (everGlow or not useTouch) and os.clock() - tStart > 1.5 then
                            local _, pr = holdPos(tg)
                            if pr then
                                solo[tg] = true
                                log("dig", "วางกึ่งกลางคู่แล้วไม่เรือง -> ส่องทีละเป้า")
                            end
                        end
                        if useTouch then
                            if glowSeen then
                                if spiral or searchOff ~= learned then log("dig", "เจอจุดเรือง off=" .. string.format("%.0f,%.0f", searchOff.X, searchOff.Y)) end
                                learned = searchOff -- จำค่าที่ใช้ได้ไว้ใช้กับเป้าถัดไป และหยุดก้นหอยค้างไว้ตรงจุดนี้
                                spiral = nil
                            elseif touchAssist(tg, os.clock() - tStart) == "giveup" then
                                log("dig", "หาไม่เจอในเป้านี้ ข้ามไปเป้าถัดไป")
                                break
                            end
                        elseif not glowSeen and os.clock() - tStart > 3 then
                            useInset = not useInset
                            log("dig", "ไม่เห็นแสงเรืองที่เป้า สลับค่าชดเชยพิกัดเป็น", curOff())
                            tStart, glowSeen = os.clock(), false
                        end
                    end
                    if useTouch and os.clock() - lastAssert > 0.1 then
                        ptr(c.X + searchOff.X, c.Y + curOff()) -- touch: re-assert; mouse mode is re-asserted every frame by the RenderStepped pump
                        lastAssert = os.clock()
                    end
                    if os.clock() - lastDiag > 1 then
                        lastDiag = os.clock()
                        local d = stats.drift
                        stats.drift = 0
                        if not useTouch and held and d >= 8 then
                            log("dig", "real cursor is overriding the injected pointer", d, "frames/s")
                            if not switchToTouch("cursor contention") and not warned then
                                warned = true
                                statusText = "เมาส์จริงรบกวนการทำงาน กรุณาเลื่อนเมาส์ออกนอกหน้าต่างเกม"
                            end
                        end
                        if dbg() then
                            local ml = UIS:GetMouseLocation()
                            local gr2 = tg:FindFirstChild("GlowRing")
                            local vp = RVXM.viewport()
                            log("diag", useTouch and "touch" or "mouse", "found", pf .. "/" .. pt, "light", tostring(lightOn()),
                                string.format("mouse=%.0f,%.0f target=%.0f,%.0f off=%.0f vp=%.0fx%.0f drift/s=%d glowT=%.2f",
                                    ml.X, ml.Y, c.X, c.Y, curOff(), vp.X, vp.Y, d, gr2 and gr2.BackgroundTransparency or -1),
                                "MB", tostring(UIS.MouseBehavior), "focus", tostring(not focusLost))
                        end
                    end
                    if spiral then RunService.Heartbeat:Wait() else task.wait(0.05) end -- [DIG-M4] ก้นหอยวิ่งทุกเฟรม
                end
            end
        end
        local outcome
        if pt > 0 and pf >= pt then outcome = "success"
        elseif miniDoneCount > miniDoneStart then outcome = "done-signal"
        elseif finished() then outcome = "closed"
        elseif not alive() then outcome = "cancelled"
        else outcome = "timeout" end
        cleanup()
        log("dig", "ส่องไฟจบ ใช้เวลา", string.format("%.1f", os.clock() - t0), "วิ แสงหลุด/กดใหม่", resumes, "ครั้ง",
            "outcome", outcome, "found", pf .. "/" .. pt, "drift", stats.driftTotal)
        return true
    end

    -- ===== คุ้ยขยะ 1 รอบ =====
    local function darkOpen()
        local g, d = findDark()
        if not (g and d and g.Enabled and d.AbsoluteSize.X > 50) then return false end
        local q = d
        while q and not q:IsA("ScreenGui") do
            if q:IsA("GuiObject") and not q.Visible then return false end
            q = q.Parent
        end
        return true
    end
    local playing = false
    local function runPlay()
        if playing then return false, "กำลังเล่นอยู่" end
        playing = true
        local ok, a, b = pcall(playDig)
        playing = false
        if activeRelease then pcall(activeRelease); activeRelease = nil end -- [INPUT-FIX] never leave a button/touch held after an error or cancel
        if not ok then log("dig", "playDig error", a); return false, tostring(a) end
        return a, b
    end
    task.spawn(function()
        while running do
            if on("Dig") and not playing and darkOpen() then
                log("dig", "ตัวเฝ้าเจอหน้าส่องไฟเปิด เริ่มเล่นทันที")
                runPlay()
            end
            task.wait(0.03) -- [DIG-M5] ตัวเฝ้าเช็กถี่ขึ้น เจอหน้าส่องไฟแล้วเริ่มทันที
        end
    end)
    local function doDig()
        if darkOpen() then
            log("dig", "พบหน้าส่องไฟเปิดอยู่แล้ว เล่นต่อทันที")
            local before = miniDoneCount
            statusText = "กำลังส่องไฟคุ้ยขยะ"
            waitFor(function() return playing or not darkOpen() end, 3)
            waitFor(function() return not playing and (miniDoneCount > before or not darkOpen()) end, 60)
            counts.dig += 1
            return true
        end
        rescan(false)
        local s = nearest(cache.dig, true)
        if not s then return false, "NONE" end
        local p = s.prompt
        if not walkTo(s, "กองขยะ") then
            lastTry[p] = os.clock() + 20
            return false, "เดินไปไม่ถึง"
        end
        local doneBefore, started = miniDoneCount, false
        trashActive = false
        statusText = "กำลังกดคุ้ยขยะ"
        local ok = holdPrompt(p, function() return trashActive end)
        if ok then waitFor(function() return trashActive or darkOpen() end, 3) end
        if not trashActive and not darkOpen() then
            lastTry[p] = os.clock() + 25
            return false, "กดแล้วเกมไม่เปิดมินิเกมคุ้ยขยะ"
        end
        lastTry[p] = os.clock() + 5
        statusText = "กำลังส่องไฟคุ้ยขยะ"
        waitFor(function() return playing or not darkOpen() end, 3)
        waitFor(function() return not playing end, 90)
        statusText = "รอเกมรับผลคุ้ยขยะ"
        waitFor(function() return miniDoneCount > doneBefore end, 25)
        trashActive = false
        counts.dig += 1
        log("dig", "คุ้ยเสร็จ รวม", counts.dig)
        task.wait(0.35)
        return true
    end

    -- ===== ผูกเหตุการณ์ของเกม =====
    local function hookEvents()
        local job = RS:WaitForChild("Job", 10)
        local cons = job and job:WaitForChild("Construction", 10)
        if not cons then log("hook", "ไม่พบ Job.Construction"); return end
        local mg, mgd = cons:WaitForChild("MiniGame", 5), cons:WaitForChild("MiniGameDone", 5)
        if mg then
            conns[#conns + 1] = mg.OnClientEvent:Connect(function(site)
                lastSite = site
                if site == "TrashDigSite" then trashActive = true end
                log("event", "MiniGame", tostring(site))
            end)
        end
        if mgd then
            conns[#conns + 1] = mgd.OnClientEvent:Connect(function()
                miniDoneCount += 1; trashActive = false
                log("event", "MiniGameDone")
            end)
        end
        -- บันทึกรีโมตฝั่งร้านขยะเพื่อใช้ตรวจสอบ (ไม่ยิงปลอมเอง)
        local tj = job:FindFirstChild("ขยะ")
        if tj then
            for _, r in ipairs(tj:GetChildren()) do
                if r:IsA("RemoteEvent") then
                    conns[#conns + 1] = r.OnClientEvent:Connect(function(...)
                        local a = {}
                        for i = 1, select("#", ...) do a[i] = tostring((select(i, ...))) end
                        log("remote<-", r.Name, table.concat(a, ", "))
                    end)
                end
                log("remote", r.ClassName, r.Name)
            end
        end
    end
    conns[#conns + 1] = PPS.PromptTriggered:Connect(function(_, who) if who == lp then triggered += 1 end end)
    task.spawn(function() pcall(hookEvents) end)

    -- ===== ลูปหลัก =====
    local api = {}
    function api.status() return statusText end
    function api.counts() return counts end
    function api.scan()
        rescan(true)
        local function brief(l)
            local t = {}
            for i, p in ipairs(l) do
                if i > 5 then break end
                t[#t + 1] = string.format("%s[%s/%s]", p.Parent and p.Parent.Name or "?", p.ActionText, p.ObjectText)
            end
            return table.concat(t, " ; ")
        end
        log("scan", "กองขยะ", #cache.dig, brief(cache.dig))
        return #cache.dig
    end
    function api.stop()
        running = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        runSet(false)
        pcall(stopMoving)
    end
    task.spawn(function()
        local fails = 0
        while running do
            if not alive() then
                if statusText ~= "หยุดทำงาน" then statusText = "หยุดทำงาน"; runSet(false) end
                task.wait(0.3)
            elseif deps.otherBusy and deps.otherBusy() then
                statusText = "รอให้ระบบอัตโนมัติอื่นทำงานเสร็จ (ช่าง ก่อสร้าง)"
                task.wait(1)
            elseif not getChar() then
                statusText = "รอตัวละคร"
                task.wait(1)
            else
                local did = false
                if on("Dig") then
                    local ok, why = doDig()
                    if ok then did, fails = true, 0
                    elseif why ~= "NONE" then
                        fails += 1; counts.fails += 1
                        statusText = "คุ้ยไม่สำเร็จ: " .. tostring(why)
                        log("auto", "คุ้ยพลาด", why, "ครั้งที่", fails)
                    end
                end
                if not did then
                    if on("Dig") and #cache.dig == 0 then
                        statusText = "ไม่พบกองขยะ"
                    end
                    task.wait(1.5)
                end
                if fails >= 8 then
                    -- ไม่ปิดออโต้: พักสั้น ๆ แล้วทำต่อ
                    statusText = "ไม่สำเร็จหลายครั้ง รอสักครู่แล้วดำเนินการต่อ"
                    fails = 0
                    task.wait(3)
                end
            end
        end
    end)
    return api
end

-- ============================================================
-- ออโต้เควสปืน [GUNQUEST-AUTO]  (ลูกซอง / Glock / Speed Loader / Kimber)
-- อ่านจากโค้ดเกมที่ดั้มมา: ไม่เรียกรีโมตเอง ไม่ hook อะไร ทำเฉพาะสิ่งที่ผู้เล่นกดเองได้
--   เดินไปหา NPC / จุดเก็บ -> กดค้าง prompt -> คลิกปุ่มบนหน้าจอเควส/บทสนทนา
--   สถานะเควสอ่านจากของที่ปรากฏบนจอ (จุดเก็บที่เปิด prompt อยู่ = ยังต้องเก็บ, แอตทริบิวต์ *QuestDone บนผู้เล่น = เสร็จแล้ว)
-- ไม่หาเงินหรือวัตถุดิบให้: ถ้าของ/เงินไม่พอจะรอ (ใช้ออโต้ฟาร์มอื่นหาให้) แล้วกลับมาทำต่อเมื่อพอ
-- ล็อกไฟล์: gunquest_auto_log.txt
-- ============================================================
local function CreateGunQuestEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local PathfindingService = game:GetService("PathfindingService")
    local okV, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
    if not okV then VIM = nil end
    local lp = Players.LocalPlayer
    local on, turnOff, notify, runEng = deps.on, deps.turnOff, deps.notify, deps.run

    local LOG = "gunquest_auto_log.txt"
    pcall(function() if writefile then writefile(LOG, "") end end)
    local function log(...)
        local parts = { string.format("[%.1f]", os.clock()) }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        if appendfile then pcall(appendfile, LOG, table.concat(parts, " ") .. "\n") end
    end

    local running, statusText = true, "หยุดทำงาน"
    local counts = { parts = 0, turned = 0, done = 0, sold = 0 }
    local conns, triggered = {}, 0
    local KEYS = { "Shotgun", "Glock", "Speed", "Kimber" }
    local function anyOn()
        for _, k in ipairs(KEYS) do if on(k) then return true end end
        return false
    end
    local function alive() return running and anyOn() end

    -- ===== ตัวช่วยทั่วไป =====
    local function waitFor(cond, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if not alive() then return false end
            if cond() then return true end
            task.wait(0.05)
        end
        return false
    end
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end
    local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then return inst:GetPivot().Position end
    end
    local function promptPos(p) return posOf(p.Parent) or posOf(p:FindFirstAncestorOfClass("Model")) end
    local function stopMoving()
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
    end
    local function runSet(v) if runEng and runEng.SetRun then pcall(runEng.SetRun, v) end end
    local function cash()
        local ls = lp:FindFirstChild("leaderstats")
        local c = ls and ls:FindFirstChild("Cash")
        return c and tonumber(c.Value) or 0
    end
    -- [STACK-FIX] ของในเกมซ้อนเป็นกอง (Tool เดียว มีแอตทริบิวต์ Amount) นับต้องรวม Amount ไม่ใช่นับจำนวนชิ้น
    local function inventoryCounts()
        local t = {}
        local function scan(c)
            if not c then return end
            for _, v in ipairs(c:GetChildren()) do
                if v:IsA("Tool") then
                    t[v.Name] = (t[v.Name] or 0) + (tonumber(v:GetAttribute("Amount")) or 1)
                end
            end
        end
        scan(lp:FindFirstChild("Backpack"))
        scan(lp.Character)
        return t
    end
    local function backpackCount(name) return inventoryCounts()[name] or 0 end
    local function findPath(path)
        local cur = workspace
        for _, nm in ipairs(path) do
            cur = cur and cur:FindFirstChild(nm)
            if not cur then return nil end
        end
        return cur
    end
    local function promptOf(inst)
        if not inst then return nil end
        if inst:IsA("ProximityPrompt") then return inst end
        return inst:FindFirstChildWhichIsA("ProximityPrompt", true)
    end

    -- ===== แมพโหลดเป็นช่วงๆ (StreamingEnabled): ขอให้เกมโหลดรอบพิกัดที่รู้จากดั้มก่อนหา =====
    local lastStream = {}
    local function streamTo(pos, tag)
        local now = os.clock()
        if lastStream[tag] and now - lastStream[tag] < 10 then return end
        lastStream[tag] = now
        pcall(function() lp:RequestStreamAroundAsync(pos, 2) end)
    end
    local NPC_POS = {
        Quest = Vector3.new(2211.63, 3.11, 859.18),
        Quest1 = Vector3.new(1816.79, 3.18, -1203.28),
        Quest2 = Vector3.new(2434.17, 3.58, -759.84),
    }
    local PART_POS = {
        glock = { ["1"] = Vector3.new(2378.22, 2.93, -1369.43), ["2"] = Vector3.new(2225.28, 5.28, -1153.73), ["3"] = Vector3.new(2437.47, 2.90, -146.55) },
        speedloader = { ["Speed Loader"] = Vector3.new(1823.12, 3.37, -1303.67) },
        Kimber = {
            ["1"] = Vector3.new(2222.05, 3.76, 584.37), ["2"] = Vector3.new(2416.25, 3.44, 314.66),
            ["3"] = Vector3.new(2229.93, 4.97, -230.18), ["4"] = Vector3.new(2403.45, 4.15, -669.45),
            ["5"] = Vector3.new(2396.58, 0.76, 953.10),
        },
    }
    -- หา prompt ของ NPC เควส: ตามพาธ -> ตามชื่อโมเดลใต้ Workspace.Quest -> ขอโหลดแมพรอบพิกัด -> เดาตัวที่ไม่รู้จัก (เผื่อ Quest3 ชื่อต่าง)
    local function findNpc(name)
        local function look()
            local p = promptOf(findPath({ "Quest", name }))
            if p then return p end
            local qf = workspace:FindFirstChild("Quest")
            if qf then
                for _, d in ipairs(qf:GetDescendants()) do
                    if d:IsA("ProximityPrompt") then
                        local m = d:FindFirstAncestorOfClass("Model")
                        if m and m.Name == name then return d end
                    end
                end
            end
        end
        local p = look()
        if p then return p end
        local pos = NPC_POS[name]
        if pos then
            streamTo(pos, "npc" .. name)
            task.wait(0.5)
            return look()
        end
        local qf = workspace:FindFirstChild("Quest")
        if qf then
            for _, d in ipairs(qf:GetDescendants()) do
                if d:IsA("ProximityPrompt") and (d.ActionText == "คุยด้วย" or d.ActionText == "พูดคุย") then
                    local m = d:FindFirstAncestorOfClass("Model")
                    if m and m.Parent == qf and not NPC_POS[m.Name] then
                        log("npc-guess", name, "->", m:GetFullName())
                        return d
                    end
                end
            end
        end
        return nil
    end

    -- ===== เดิน =====
    local function simpleWalk(goal, inRange, timeout)
        local t0 = os.clock()
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if inRange(root.Position) then return true end
            pcall(function() hum.AutoJumpEnabled = true end)
            local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4 })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            if ok and path.Status == Enum.PathStatus.Success then
                local wps = path:GetWaypoints()
                for i = 2, #wps do
                    if not alive() then break end
                    if wps[i].Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wps[i].Position)
                    local tw = os.clock()
                    while alive() and os.clock() - tw < 3 do
                        local _, r = getChar()
                        if not r then break end
                        runSet(flatDist(r.Position, goal) > 15)
                        if inRange(r.Position) then runSet(false) return true end
                        if flatDist(r.Position, wps[i].Position) <= 2.5 then break end
                        task.wait(0.05)
                    end
                end
            else
                hum:MoveTo(goal)
                task.wait(1)
            end
        end
        runSet(false)
        local _, root = getChar()
        return root ~= nil and inRange(root.Position)
    end
    local function goNear(pos, range, timeout)
        local function inRange(p) return (p - pos).Magnitude <= range end
        local _, r0 = getChar()
        if not r0 then return false end
        if inRange(r0.Position) then return true end
        local goal = pos
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), rp)
        if hit then goal = hit.Position + Vector3.new(0, 3, 0) end
        timeout = timeout or 60
        local tS = os.clock()
        if RVXNAV.Enabled then
            local r = RVXNAV.go({
                goal = goal, tol = 2, timeout = timeout * 0.75, isDone = inRange,
                alive = alive, getChar = getChar, log = log, stop = stopMoving,
                sprint = function(d) runSet(d and d > 15) end,
            })
            runSet(false)
            if r == true then stopMoving() return true end
            if not alive() then return false end
            local _, rr = getChar()
            if rr and inRange(rr.Position) then stopMoving() return true end
            timeout = math.max(5, timeout - (os.clock() - tS))
        end
        local ok = simpleWalk(goal, inRange, timeout)
        stopMoving()
        return ok
    end

    -- ===== กด prompt / คลิกปุ่มบนจอ =====
    local function usePrompt(p)
        local before = triggered
        pcall(function() p.RequiresLineOfSight = false end)
        local holdT = RVXHold.apply(p)
        p:InputHoldBegin()
        task.wait(holdT + 0.15 + math.random() * 0.1)
        p:InputHoldEnd()
        if waitFor(function() return triggered > before end, 1.5) then return true end
        if fireproximityprompt then
            pcall(fireproximityprompt, p)
            return waitFor(function() return triggered > before end, 1.5)
        end
        return false
    end
    local function whereStr(p)
        local pos = promptPos(p)
        return pos and string.format("(%.0f, %.0f, %.0f)", pos.X, pos.Y, pos.Z) or "(?)"
    end
    local function goPrompt(p, label)
        local pos = promptPos(p)
        if not pos then return false end
        local owner = p:FindFirstAncestorOfClass("Model")
        local nm = label or (owner and owner.Name) or p.Name
        RVXM.markSet(p, nm) -- เรืองแสงเป้าหมายทะลุกำแพง ให้เห็นว่ากำลังจะไปกดที่ไหน
        local ok = false
        if goNear(pos, math.max(2, p.MaxActivationDistance - 1.5)) then
            if p.Enabled then ok = usePrompt(p) end
        else
            local _, r = getChar()
            log("walkfail", nm, p:GetFullName(), string.format("เป้า (%.0f,%.0f,%.0f)", pos.X, pos.Y, pos.Z),
                r and string.format("ตัวเรา (%.0f,%.0f,%.0f) ห่าง %.1f", r.Position.X, r.Position.Y, r.Position.Z, (r.Position - pos).Magnitude) or "")
        end
        RVXM.markClear()
        return ok
    end
    local function clickGui(btn)
        if not (btn and btn.Parent) then return false end
        -- [TAP-FIX] มือถือ: แตะด้วยนิ้วจำลอง (เมาส์จำลองไม่ทำงานบนมือถือ)
        if VIM and RVXM.IS_MOBILE and RVXM.hasTouchVIM(VIM) and RVXM.click(VIM, btn, 0.06) then return true end
        local c = btn.AbsolutePosition + btn.AbsoluteSize / 2
        local y = c.Y + RVXM.offY(btn)
        if VIM then
            pcall(function()
                VIM:SendMouseMoveEvent(c.X, y, game)
                task.wait(0.06)
                VIM:SendMouseButtonEvent(c.X, y, 0, true, game, 1)
                task.wait(0.06)
                VIM:SendMouseButtonEvent(c.X, y, 0, false, game, 1)
            end)
            return true
        end
        if firesignal then pcall(firesignal, btn.MouseButton1Click) return true end
        return false
    end
    -- ปุ่มในหน้าร้าน/รายการที่อาจอยู่นอกกรอบเลื่อน: ใช้ firesignal ก่อน (ไม่ต้องให้ปุ่มอยู่บนจอ) ไม่มีค่อยคลิกจริง
    local function pressBtn(btn)
        if not (btn and btn.Parent) then return false end
        if firesignal then
            local ok = pcall(firesignal, btn.MouseButton1Click)
            if ok then return true end
        end
        return clickGui(btn)
    end
    local function pg() return lp:FindFirstChild("PlayerGui") end

    -- ===== ลูกซอง: หน้าเควส QuestGui (รับเควส / ส่งของ 3 รอบ) =====
    local function parseRow(txt)
        local a, b = tostring(txt or ""):match("(%d+)%s*/%s*(%d+)")
        return tonumber(a), tonumber(b)
    end
    local shotReq = nil -- { items = { [ชื่อ] = ที่ต้องส่งอีก }, money = จำนวน } อ่านจากหน้าต่างรอบปัจจุบัน
    local function readShotgunGui(f)
        local req = { items = {}, money = 0 }
        local itemsList = f:FindFirstChild("ItemsList")
        for _, row in ipairs(itemsList and itemsList:GetChildren() or {}) do
            if row.Name == "ItemRow" and row.Visible then
                local nm = row:FindFirstChild("Name")
                local ct = row:FindFirstChild("Count")
                local a, b = parseRow(ct and ct.Text)
                if nm and a and b and b > 0 then
                    local name = tostring(nm.Text)
                    if name:find("💰", 1, true) then req.money = b
                    elseif a < b then req.items[name] = b - a end
                end
            end
        end
        return req
    end
    local function reqMissing(req)
        local miss, inv = {}, inventoryCounts()
        for name, need in pairs(req.items) do
            local have = inv[name] or 0
            if have < need then miss[#miss + 1] = string.format("%s %d/%d", name, have, need) end
        end
        if req.money > cash() then miss[#miss + 1] = string.format("เงิน %d/%d", cash(), req.money) end
        table.sort(miss)
        return miss
    end
    local function shotgunStep()
        if lp:GetAttribute("ShotgunQuestDone") == true then return "DONE" end
        local p = findNpc("Quest")
        if not p then
            statusText = "ลูกซอง: ไม่พบ NPC เควส (แมพอาจยังโหลดไม่เสร็จ)"
            return "NONE"
        end
        if shotReq then
            local miss = reqMissing(shotReq)
            if #miss > 0 then
                statusText = "ลูกซอง: รอของหรือเงิน ขาด " .. table.concat(miss, ", ")
                return "WAIT"
            end
        end
        local g = pg() and pg():FindFirstChild("QuestGui")
        if not g then return "NONE" end
        if not g.Enabled then
            statusText = "ลูกซอง: กำลังเดินไปสนทนากับ NPC " .. whereStr(p)
            if not goPrompt(p, "NPC เควสลูกซอง") then
                statusText = "ลูกซอง: ไม่สามารถไปถึง NPC " .. whereStr(p) .. " (อาจอยู่หลังรั้วหรือกำแพง ดูไฟเรืองแสงประกอบ)"
                return "WALKFAIL"
            end
            if not waitFor(function() return g.Enabled end, 3) then return "NOUI" end
            task.wait(0.9) -- ให้กรอบเด้งเต็มและเกมโหลดข้อมูลเควสลงหน้าต่างก่อน
        end
        local f = g:FindFirstChild("Frame")
        if not f then return "NOUI" end
        local stage = f:FindFirstChild("StageLabel")
        local st = stage and stage.Text or ""
        local function closeGui()
            local cl = f:FindFirstChild("Close")
            if cl then clickGui(cl) end
            waitFor(function() return not g.Enabled end, 1.5)
        end
        if st:find("✅", 1, true) or st:find("ครบทุกรอบ", 1, true) then
            closeGui()
            return "DONE"
        end
        local acc, turn = f:FindFirstChild("AcceptBtn"), f:FindFirstChild("TurnInBtn")
        if acc and acc.Visible then
            statusText = "ลูกซอง: กำลังรับเควส"
            clickGui(acc)
            task.wait(1.2)
            return "OK"
        end
        if turn and turn.Visible then
            local req = readShotgunGui(f)
            shotReq = req
            local miss = reqMissing(req)
            if #miss == 0 then
                statusText = "ลูกซอง: กำลังส่งของ " .. st
                local before = st
                clickGui(turn)
                waitFor(function() return stage.Text ~= before or lp:GetAttribute("ShotgunQuestDone") == true end, 4)
                task.wait(0.6)
                counts.turned = counts.turned + 1
                shotReq = nil -- ของรอบเก่าส่งไปแล้ว ต้องอ่านโจทย์รอบใหม่
                log("shotgun", "ส่งของแล้ว", before, "->", stage.Text)
                return "TURNED"
            end
            statusText = "ลูกซอง: รอของหรือเงิน ขาด " .. table.concat(miss, ", ")
            log("shotgun", "ของไม่พอ", table.concat(miss, ", "))
            closeGui() -- ปิดหน้าต่างไว้ ไม่บังจอระหว่างรอ
            return "WAIT"
        end
        closeGui()
        return "WAIT"
    end

    -- ===== เควสปืนแบบบทสนทนา (Glock / Speed Loader / Kimber) =====
    local GQ_FALLBACK = {
        { id = "glock", npcName = "Quest1", startCost = 75000, collectFolderPath = { "Quest", "Quest Option", "Glock", "ชิ้นส่วน" },
            collectPointNames = { "1", "2", "3" }, deliverItems = { ["เหล็ก"] = 25, ["พิมเขียว"] = 18 } },
        { id = "speedloader", npcName = "Quest2", startCost = 50000, collectFolderPath = { "Quest", "Quest Option", "Magnum" },
            collectPointNames = { "Speed Loader" }, deliverItems = { ["เหล็ก"] = 12, ["Magnum.44"] = 2 } },
        { id = "Kimber", npcName = "Quest3", startCost = 90000, collectFolderPath = { "Quest", "Quest Option", "M1911", "ชิ้นส่วน" },
            collectPointNames = { "1", "2", "3", "4", "5" },
            deliverItems = { ["เหล็ก"] = 19, ["แหวนเพรช"] = 5, ["เศษทอง"] = 3, ["พิมเขียว"] = 8 } },
    }
    local GQ_ATTR = { glock = "glockQuestDone", speedloader = "speedloaderQuestDone", Kimber = "KimberQuestDone" }
    local GQ_KEY = { glock = "Glock", speedloader = "Speed", Kimber = "Kimber" }
    local gqCfg = GQ_FALLBACK
    pcall(function()
        local m = RS:FindFirstChild("Job") and RS.Job:FindFirstChild("GunQuest")
        local c = m and m:FindFirstChild("GunQuestConfig")
        local t = c and require(c)
        if type(t) == "table" and #t > 0 then gqCfg = t end
    end)
    local gqState = {}
    local function stateOf(q)
        local st = gqState[q.id]
        if not st then
            st = { deliverStage = false, paid = false, probed = false, cd = 0, progress = {} }
            gqState[q.id] = st
        end
        return st
    end

    -- ของที่ยังต้องส่ง = ที่ต้องการ - ที่ส่งไปแล้ว (อ่านจากข้อความ "- ชื่อ 5/25" ในบทสนทนาเกม)
    local function parseProgress(txt, st)
        if type(txt) ~= "string" then return end
        for line in txt:gmatch("[^\r\n]+") do
            local nm, a = line:match("^%s*%-%s*(.-)%s+(%d+)%s*/%s*%d+%s*$")
            if nm and a then st.progress[nm] = tonumber(a) end
        end
    end
    local function remainingItems(q)
        local st, out = stateOf(q), {}
        for name, need in pairs(q.deliverItems or {}) do
            local left = need - (st.progress[name] or 0)
            if left > 0 then out[name] = left end
        end
        return out
    end
    local function missingItems(q)
        local miss, inv = {}, inventoryCounts()
        for name, left in pairs(remainingItems(q)) do
            local have = inv[name] or 0
            if have < left then miss[#miss + 1] = string.format("%s %d/%d", name, have, left) end
        end
        table.sort(miss)
        return miss
    end
    local function itemsFull(q) return #missingItems(q) == 0 end

    local function pendingParts(q)
        local folder = findPath(q.collectFolderPath)
        local out = {}
        for _, nm in ipairs(q.collectPointNames) do
            local pr = promptOf(folder and folder:FindFirstChild(nm))
            if pr then
                if pr.Enabled then out[#out + 1] = pr end
            else
                local pos = PART_POS[q.id] and PART_POS[q.id][nm]
                if pos then streamTo(pos, q.id .. nm) end
            end
        end
        return out
    end
    local function nearestPrompt(list)
        local _, root = getChar()
        if not root then return nil end
        local best, bd
        for _, p in ipairs(list) do
            local pos = p.Parent and promptPos(p)
            if pos then
                local d = (root.Position - pos).Magnitude
                if not bd or d < bd then best, bd = p, d end
            end
        end
        return best
    end
    local function collectOne(list, label)
        local p = nearestPrompt(list)
        if not p then return "NONE" end
        statusText = label .. ": กำลังเดินไปเก็บชิ้นส่วน " .. whereStr(p) .. " (เหลืออีก " .. #list .. ")"
        local ok = goPrompt(p, label .. " (ชิ้นส่วน)")
        if ok then
            waitFor(function() return not p.Parent or not p.Enabled end, 3)
            counts.parts = counts.parts + 1
            log("collect", label, p:GetFullName())
            return "COLLECTED"
        end
        return "WALKFAIL"
    end

    local function readChoices(dg)
        local frame = dg:FindFirstChild("Frame")
        local cf = frame and frame:FindFirstChild("ChoicesFrame")
        local list = {}
        for _, b in ipairs(cf and cf:GetChildren() or {}) do
            if b:IsA("TextButton") and b.Visible and b.Name:sub(1, 7) == "Choice_" then
                list[#list + 1] = { id = b.Name:sub(8), btn = b, text = b.Text }
            end
        end
        return list, frame and frame:FindFirstChild("TextLabel")
    end
    local function choiceSig(list)
        local t = {}
        for _, c in ipairs(list) do t[#t + 1] = c.id .. ":" .. c.text end
        return table.concat(t, "|")
    end
    local function pickChoice(list, q, st)
        local byId = {}
        for _, c in ipairs(list) do byId[c.id] = c end
        if byId.openDeliver then
            st.deliverStage = true
            st.paid = true
            if itemsFull(q) then return byId.openDeliver, "deliver" end
            return byId.decline or byId.ok, "noitems"
        end
        for _, c in ipairs(list) do
            if c.id ~= "decline" and c.id ~= "ok" then
                if c.text:find("จ่าย", 1, true) and cash() < (q.startCost or 0) then
                    return byId.decline or byId.ok, "nocash"
                end
                return c, "advance"
            end
        end
        return byId.ok or byId.decline, "close"
    end
    local function dialogueRun(q, p)
        local dg = pg() and pg():FindFirstChild("GunQuestDialogueGui")
        if not dg then return "NONE" end
        local st = stateOf(q)
        statusText = q.gunName .. ": กำลังเดินไปสนทนากับ NPC " .. whereStr(p)
        if not dg.Enabled then
            if not goPrompt(p, "NPC เควส " .. tostring(q.gunName)) then
                statusText = q.gunName .. ": ไม่สามารถไปถึง NPC " .. whereStr(p) .. " (อาจอยู่หลังรั้วหรือกำแพง ดูไฟเรืองแสงประกอบ)"
                return "WALKFAIL"
            end
            if not waitFor(function() return dg.Enabled end, 3) then return "NOUI" end
            task.wait(0.8) -- รอกรอบบทสนทนาเด้งเต็ม (เกมใช้ Tween 0.3 วิ) ไม่งั้นคลิกพลาด
        end
        local lastSig, result = nil, "WAIT"
        for _ = 1, 10 do
            if not alive() then break end
            local list, label = readChoices(dg)
            if label then parseProgress(label.Text, st) end
            local sig = choiceSig(list)
            if #list == 0 or sig == lastSig then
                task.wait(0.4)
                list, label = readChoices(dg)
                if label then parseProgress(label.Text, st) end
                sig = choiceSig(list)
                if #list == 0 or sig == lastSig then break end
            end
            lastSig = sig
            local c, why = pickChoice(list, q, st)
            log("dialog", q.id, why, c and c.id or "-", c and c.text or "-", label and label.Text or "")
            if not c then break end
            statusText = q.gunName .. ": " .. tostring(c.text)
            local cashBefore = cash()
            clickGui(c.btn)
            if why == "deliver" then counts.turned = counts.turned + 1 result = "DELIVER" end
            if why == "noitems" then result = "NOITEMS" end
            if why == "nocash" then result = "NOCASH" end
            if why == "advance" and c.text:find("จ่าย", 1, true) then
                task.wait(1.0)
                if cash() < cashBefore then
                    st.paid = true
                    log("paid", q.id, cashBefore, "->", cash())
                end
            end
            if why == "deliver" or why == "close" or why == "noitems" or why == "nocash" then
                task.wait(1.2)
                if label then parseProgress(label.Text, st) end
                break
            end
            task.wait(0.9)
        end
        if dg.Enabled then -- ปิดบทสนทนาให้ตัวละครขยับได้อีก
            local list = readChoices(dg)
            for _, c in ipairs(list) do
                if c.id == "decline" or c.id == "ok" then clickGui(c.btn) break end
            end
            waitFor(function() return not dg.Enabled end, 1.5)
        end
        return result
    end
    local function gunQuestStep(q)
        local attr = GQ_ATTR[q.id]
        if attr and lp:GetAttribute(attr) == true then return "DONE" end
        q.gunName = q.gunName or q.id
        local st = stateOf(q)
        local pend = pendingParts(q)
        if #pend > 0 then
            st.paid = true -- มีจุดเก็บเปิดอยู่ = จ่ายเงินและเริ่มเควสแล้ว
            return collectOne(pend, q.gunName)
        end
        local p = findNpc(q.npcName)
        if not p then
            statusText = string.format("%s: ไม่พบ NPC %s (ยังไม่โหลด หรือชื่อไม่ตรงกับที่ระบบรู้จัก) กรุณาเดินเข้าใกล้เพื่อให้แมพโหลดก่อน", q.gunName, q.npcName)
            return "NONE"
        end
        if os.clock() < st.cd then
            statusText = q.gunName .. ": รอรอบถัดไป"
            return "WAIT"
        end
        if st.paid or st.deliverStage then
            if not itemsFull(q) then
                statusText = q.gunName .. ": รอวัตถุดิบ ขาด " .. table.concat(missingItems(q), ", ")
                return "WAIT"
            end
        elseif st.probed and cash() < (q.startCost or 0) then
            statusText = string.format("%s: รอเงินเริ่มเควส %d/%d", q.gunName, cash(), q.startCost or 0)
            return "WAIT"
        end
        local r = dialogueRun(q, p)
        st.probed = true -- คุยครั้งแรกเพื่อดูว่าเควสอยู่ขั้นไหน (กันกรณีรีโหลดสคริปต์กลางเควส)
        if r == "NOITEMS" or r == "NOCASH" or r == "WAIT" then st.cd = os.clock() + 20 end
        return r
    end

    -- ============================================================
    -- [SUPPLY] หาวัตถุดิบ/เงินให้เองเมื่อเควสติดขาด (ปิดได้ที่สวิตช์ "ช่วยหาวัตถุดิบและเงินเอง")
    --   ของ: เปิดออโต้คุ้ยขยะให้ จนครบแล้วปิด / เงิน: ขายของส่วนเกินที่ NPC รับซื้อ (ไม่ขายของที่เควสต้องใช้ และไม่ขายชิ้นส่วนปืน)
    --   Magnum.44 ไม่ได้มาจากกองขยะ ต้องซื้อเองที่ร้านปืน (บอกในสถานะ)
    -- ============================================================
    local TRASH_OK, PRICE = {}, {}
    pcall(function()
        local t = require(RS.Job["ขยะ"].SellConfig)
        for k, v in pairs(t) do TRASH_OK[k] = true PRICE[k] = (type(v) == "table" and v.base) or 0 end
    end)
    if next(TRASH_OK) == nil then
        local base = { ["ถุง"] = 15, ["ขวดน้ำ"] = 15, ["ก้อนหิน"] = 13, ["ไม้"] = 15, ["เหล็ก"] = 70, ["พิมเขียว"] = 100,
            ["ดินปืน"] = 15, ["นาฬิกา"] = 750, ["เศษทอง"] = 750, ["แหวนเพรช"] = 4000 }
        for k, v in pairs(base) do TRASH_OK[k] = true PRICE[k] = v end
    end
    local KEEP_ALWAYS = {
        ["ลำกล้อง"] = true, ["ตัวปืน"] = true, ["นกปืน"] = true, ["ไกปืนส่วนที่1"] = true, ["ไกปืนส่วนที่2"] = true,
        ["ตัวปืนลูกซอง"] = true, ["ลำกล้องลูกซอง"] = true, ["นกปืนลูกซอง"] = true,
    }
    local supply = { digging = false, sellCd = 0 }
    local function stopDig()
        if supply.digging then
            supply.digging = false
            if deps.farm then pcall(deps.farm, false) end
            log("supply", "หยุดคุ้ยขยะ")
        end
    end
    local function startDig()
        if not deps.farm then return end
        if not supply.digging then log("supply", "เปิดคุ้ยขยะ") end
        supply.digging = true
        if not (deps.digging and deps.digging()) then pcall(deps.farm, true) end
    end

    -- ความต้องการรวมของเควสที่เปิดอยู่ (ของ + เงินที่ต้องมีก่อนจะทำขั้นถัดไป)
    local function demand()
        local items, money = {}, 0
        local function add(t) for n, c in pairs(t) do items[n] = (items[n] or 0) + c end end
        if on("Shotgun") and lp:GetAttribute("ShotgunQuestDone") ~= true and shotReq then
            add(shotReq.items)
            money = math.max(money, shotReq.money)
        end
        for _, q in ipairs(gqCfg) do
            local key = GQ_KEY[q.id]
            if key and on(key) and lp:GetAttribute(GQ_ATTR[q.id]) ~= true then
                local st = stateOf(q)
                add(remainingItems(q))
                if not (st.paid or st.deliverStage) and #pendingParts(q) == 0 then
                    money = math.max(money, q.startCost or 0)
                end
            end
        end
        return items, money
    end
    local function shortage()
        local items, money = demand()
        local inv = inventoryCounts()
        local short, manual = {}, {}
        for n, need in pairs(items) do
            local have = inv[n] or 0
            if have < need then
                if TRASH_OK[n] then short[n] = need - have
                else manual[#manual + 1] = string.format("%s %d/%d", n, have, need) end
            end
        end
        table.sort(manual)
        return short, money, items, manual, inv
    end
    local function surplusValue(items, inv)
        local total = 0
        for n, have in pairs(inv) do
            if TRASH_OK[n] and not KEEP_ALWAYS[n] then
                local extra = have - (items[n] or 0)
                if extra > 0 then total = total + extra * (PRICE[n] or 0) end
            end
        end
        return total
    end

    local function sellSurplus(reserved)
        local folder = findPath({ "Job", "ขยะ", "NPC" })
        local list = {}
        for _, n in ipairs(folder and folder:GetChildren() or {}) do
            if n.Name == "Sell" then
                local pr = promptOf(n)
                if pr then list[#list + 1] = pr end
            end
        end
        local p = nearestPrompt(list)
        local g = pg() and pg():FindFirstChild("Shopsell")
        if not (p and g) then log("sell", "ไม่พบ NPC รับซื้อหรือหน้าต่างร้าน") return false end
        if not g.Enabled then
            statusText = "ขายของ: กำลังเดินไปหา NPC รับซื้อ"
            if not goPrompt(p, "NPC รับซื้อขยะ") then return false end
            if not waitFor(function() return g.Enabled end, 3) then return false end
            task.wait(0.9)
        end
        local fr = g:FindFirstChild("Frame")
        local inv = fr and fr:FindFirstChild("invantory") and fr.invantory:FindFirstChild("Items")
        local sellF = fr and fr:FindFirstChild("Sell")
        local sellItems = sellF and sellF:FindFirstChild("Items")
        local sellBtn = sellF and sellF:FindFirstChildOfClass("TextButton")
        local closeBtn = fr and fr:FindFirstChild("Close")
        if not (inv and sellItems and sellBtn) then
            log("sell", "โครงหน้าต่างร้านไม่ตรงที่คาด")
            if closeBtn then pressBtn(closeBtn) end
            return false
        end
        statusText = "ขายของ: กำลังเลือกของที่จะขาย"
        local have = inventoryCounts()
        local function rowOf(name)
            for _, r in ipairs(sellItems:GetChildren()) do
                if r:GetAttribute("ItemName") == name then return r end
            end
        end
        local picked = 0
        for _, it in ipairs(inv:GetChildren()) do
            if not alive() then break end
            if it:IsA("ImageLabel") and it:FindFirstChild("stock") then
                local name = it.Name
                local qty = (have[name] or 0) - (reserved[name] or 0)
                if KEEP_ALWAYS[name] or not TRASH_OK[name] then qty = 0 end
                local row = rowOf(name)
                if qty > 0 and it.Visible then
                    if not row then
                        pressBtn(it:FindFirstChild("ClickCatcher"))
                        task.wait(0.15)
                        row = rowOf(name)
                    end
                    if row then
                        local cur = 1
                        local num = row:FindFirstChild("number")
                        if num then cur = tonumber(num.Text) or 1 end
                        local plus = row:FindFirstChild("+")
                        for _ = cur + 1, qty do
                            if not alive() then break end
                            pressBtn(plus)
                            task.wait(0.03)
                        end
                        picked = picked + 1
                    end
                elseif row then
                    pressBtn(it:FindFirstChild("ClickCatcher")) -- เลือกค้างจากรอบก่อน แต่ไม่ควรขาย -> เอาออก
                    task.wait(0.1)
                end
            end
        end
        local ok = false
        if picked > 0 and alive() then
            local before = cash()
            statusText = "ขายของ: กำลังขาย"
            pressBtn(sellBtn)
            ok = waitFor(function() return cash() > before end, 5)
            log("sell", "ขาย", picked, "รายการ เงิน", before, "->", cash(), ok)
            if ok then counts.sold = counts.sold + 1 end
        end
        if closeBtn then pressBtn(closeBtn) end
        waitFor(function() return not g.Enabled end, 1.5)
        task.wait(0.3)
        return ok
    end

    -- คืน "dig" / "sell" / nil (nil = ไม่ต้องหาอะไรเพิ่ม)
    local function supplyTick()
        local short, money, items, manual, inv = shortage()
        if #manual > 0 then
            statusText = "ต้องจัดหาเอง (ซื้อที่ร้านปืน): " .. table.concat(manual, ", ")
        end
        local needMoney = money - cash()
        if needMoney > 0 then
            local sv = surplusValue(items, inv) * 0.8
            if sv >= needMoney and os.clock() >= supply.sellCd then
                stopDig()
                local ok = sellSurplus(items)
                if not ok then supply.sellCd = os.clock() + 30 end
                return "sell"
            end
            statusText = string.format("หาเงิน: คุ้ยขยะเพื่อเก็บของไปขาย (ขาดเงิน %d / มูลค่าของที่ขายได้ ~%d)", needMoney, math.floor(sv))
            startDig()
            return "dig"
        end
        if next(short) ~= nil then
            local t = {}
            for n, c in pairs(short) do t[#t + 1] = n .. " x" .. c end
            table.sort(t)
            statusText = "จัดหาวัตถุดิบ: คุ้ยขยะ ขาด " .. table.concat(t, ", ")
            startDig()
            return "dig"
        end
        stopDig()
        return nil
    end

    -- ===== ลูปหลัก =====
    conns[#conns + 1] = PPS.PromptTriggered:Connect(function(_, who) if who == lp then triggered = triggered + 1 end end)
    local api = {}
    function api.status() return statusText end
    function api.counts() return counts end
    function api.stop()
        running = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        stopDig()
        pcall(RVXM.markClear)
        runSet(false)
        pcall(stopMoving)
    end
    local function stepFor(key)
        if key == "Shotgun" then return shotgunStep() end
        for _, q in ipairs(gqCfg) do
            if GQ_KEY[q.id] == key then return gunQuestStep(q) end
        end
        return "NONE"
    end
    task.spawn(function()
        local fails = 0
        while running do
            if not alive() then
                if supply.digging then stopDig() end
                if statusText ~= "หยุดทำงาน" then statusText = "หยุดทำงาน"; runSet(false) end
                task.wait(0.3)
            elseif deps.otherBusy and deps.otherBusy() then
                statusText = "รอให้ระบบฟาร์มอื่นปิดก่อน (คุ้ยขยะ ช่าง ก่อสร้าง)"
                task.wait(1)
            elseif not getChar() then
                statusText = "รอตัวละคร"
                task.wait(1)
            elseif supply.digging then
                -- คุ้ยขยะอยู่ (เราเป็นคนเปิด): ไม่ขยับตัวละครเอง แค่เช็กว่าพอหรือยัง
                local ok, mode = pcall(supplyTick)
                if not ok then log("error", "supply", tostring(mode)) end
                task.wait(2)
            else
                local acted = false
                for _, key in ipairs(KEYS) do
                    if on(key) and alive() and not supply.digging then
                        local ok, r = pcall(stepFor, key)
                        if not ok then
                            log("error", key, tostring(r))
                            r = "ERR"
                        end
                        if r == "DONE" then
                            counts.done = counts.done + 1
                            log("done", key)
                            statusText = key .. ": ดำเนินการเสร็จสิ้น"
                            if notify then pcall(notify, "เควสปืนอัตโนมัติ", key .. " ดำเนินการเสร็จสิ้น") end
                            if turnOff then pcall(turnOff, key) end
                        elseif r == "COLLECTED" or r == "OK" or r == "TURNED" or r == "DELIVER" then
                            acted, fails = true, 0
                        elseif r == "WALKFAIL" or r == "NOUI" or r == "ERR" then
                            fails = fails + 1
                            statusText = key .. ": ไม่สำเร็จ (" .. r .. ")"
                            log("fail", key, r, fails)
                        end
                    end
                end
                -- ไม่มีอะไรให้ทำต่อ (ติดขาดของ/เงิน) และเปิดสวิตช์ช่วยหาของ -> หาให้
                if not acted and alive() and on("Supply") then
                    local ok, mode = pcall(supplyTick)
                    if not ok then log("error", "supply", tostring(mode)) elseif mode then acted = true end
                end
                if not acted then task.wait(fails >= 5 and 4 or 2) else task.wait(0.3) end
                if fails >= 5 then fails = 0 end
            end
        end
    end)
    return api
end

-- ส่วน "คุ้ยขยะ" ในแท็บ ออโต้ฟาร์ม (ไม่สร้างแท็บใหม่)
local function BuildTrashSection(Tab, Notify, runEng, switches)
    local function note(t, m) if Notify then pcall(Notify, t, m) end end
    local sw = { Dig = false, Shotgun = false, Glock = false, Speed = false, Kimber = false, Supply = true }
    local farmState = { byQuest = false } -- เปิดคุ้ยขยะโดยออโต้เควสปืน (ช่วยหาวัตถุดิบ) ไม่ใช่ผู้ใช้กดเอง
    local C = {
        DigKw = "คุ้ย,ขยะ,trash,garbage,dig,bin",
        TouchMode = true,
        DebugInput = false,
        PairHold = true, -- ส่องสองเป้าที่อยู่ใกล้กันพร้อมกัน (เร็วขึ้นเมื่อเป้าอยู่ใกล้กัน)
    }
    local DigToggle
    local okE, eng = pcall(CreateTrashEngine, {
        on = function(k) return sw[k] == true end,
        cfg = function() return C end,
        turnOff = function()
            sw.Dig = false
            if DigToggle then pcall(function() DigToggle:Set(false) end) end
        end,
        otherBusy = function()
            return switches ~= nil and (switches.MechFarm == true or switches.ConstFarm == true or switches.DrugFarm == true or switches.CleanFarm == true or switches.MixueFarm == true)
        end,
        notify = Notify,
        run = runEng,
    })
    if not okE then
        warn("[RVX] TrashEngine error:", eng)
        Tab:Section({ Title = "คุ้ยขยะ" })
        Tab:Paragraph({ Title = "ไม่สามารถเริ่มระบบคุ้ยขยะอัตโนมัติได้", Desc = tostring(eng) })
        return function() end
    end

    Tab:Section({ Title = "คุ้ยขยะ" })
    DigToggle = Tab:Toggle({
        Title = "คุ้ยขยะอัตโนมัติ",
        Desc = "เดินไปที่กองขยะ กดคุ้ย และส่องไฟหาของให้ครบทีละกอง ทำซ้ำอย่างต่อเนื่อง",
        Value = false,
        Callback = function(v) sw.Dig = v; switches.TrashDig = v; if v then note("คุ้ยขยะอัตโนมัติ", "เริ่มคุ้ยขยะ") end end,
    })
    Tab:Toggle({
        Title = "ส่องหลายเป้าพร้อมกัน",
        Desc = "เกมนับเวลาให้ทุกเป้าหมายในวงไฟพร้อมกัน หากมีเป้าหมายสองจุดอยู่ใกล้กัน ระบบจะวางไฟไว้ตรงกลางเพื่อให้ได้ทั้งสองจุดในรอบเดียว (ยังคงกดค้างตามปกติ ไม่ส่งข้อมูลเพิ่มเติม) รองรับทั้งคอมพิวเตอร์และมือถือ",
        Value = C.PairHold,
        Callback = function(v) C.PairHold = v end,
    })
    local para = Tab:Paragraph({ Title = "สถานะคุ้ยขยะ", Desc = "หยุดทำงาน" })

    -- ===== เควสปืน =====
    local gqToggles = {}
    local okG, gq = pcall(CreateGunQuestEngine, {
        on = function(k) return sw[k] == true end,
        turnOff = function(k)
            sw[k] = false
            if gqToggles[k] then pcall(function() gqToggles[k]:Set(false) end) end
        end,
        otherBusy = function()
            return (sw.Dig == true and not farmState.byQuest) or (switches ~= nil and (switches.MechFarm == true or switches.ConstFarm == true or switches.DrugFarm == true or switches.CleanFarm == true or switches.MixueFarm == true))
        end,
        farm = function(v)
            farmState.byQuest = v
            if sw.Dig ~= v then
                sw.Dig = v
                if DigToggle then pcall(function() DigToggle:Set(v) end) end
            end
        end,
        digging = function() return sw.Dig == true end,
        notify = Notify,
        run = runEng,
    })
    local gqPara
    if okG then
        Tab:Section({ Title = "เควสปืนอัตโนมัติ" })
        local function gqToggle(key, title, desc)
            gqToggles[key] = Tab:Toggle({
                Title = title, Desc = desc, Value = false,
                Callback = function(v) sw[key] = v; if v then note("เควสปืนอัตโนมัติ", "เริ่มดำเนินการ: " .. title) end end,
            })
        end
        Tab:Toggle({
            Title = "หาวัตถุดิบและเงินอัตโนมัติ",
            Desc = "เปิดใช้งาน: หากเควสขาดของหรือเงิน ระบบจะเปิดการคุ้ยขยะอัตโนมัติเพื่อเก็บของ และนำของส่วนเกินไปขายเพื่อหาเงิน (ไม่ขายของที่เควสต้องใช้และชิ้นส่วนปืน) เมื่อครบแล้วจะปิดการคุ้ยและทำเควสต่อ\nปิดใช้งาน: ระบบจะรอโดยไม่หาให้",
            Value = true,
            Callback = function(v) sw.Supply = v end,
        })
        gqToggle("Shotgun", "เควสลูกซองอัตโนมัติ", "สนทนากับ NPC รับเควส และส่งของครบ 3 รอบ (ต้องมีของและเงินครบ รวมเงิน 70,000) เมื่อจบแล้วต้องไปคราฟปืนที่โต๊ะด้วยตนเอง")
        gqToggle("Glock", "เควส Glock อัตโนมัติ", "จ่าย 75,000 จากนั้นเก็บชิ้นส่วน 3 จุด และส่งเหล็ก x25 กับพิมเขียว x18")
        gqToggle("Speed", "เควส Speed Loader อัตโนมัติ", "จ่าย 50,000 เก็บชิ้นส่วน และส่งเหล็ก x12 กับ Magnum.44 x2")
        gqToggle("Kimber", "เควส M1911 Kimber อัตโนมัติ", "จ่าย 90,000 เก็บชิ้นส่วน 5 จุด และส่งเหล็ก x19 แหวนเพชร x5 เศษทอง x3 พิมเขียว x8")
        local allBusy = false
        Tab:Toggle({
            Title = "ทำเควสปืนทั้งหมดต่อเนื่อง (ลูกซอง, Glock, Speed Loader, Kimber)",
            Desc = "เปิดครั้งเดียวเพื่อทำครบทุกเควสตามลำดับ ตั้งแต่รับเควส จ่ายเงิน เก็บชิ้นส่วน หาของ และส่งของ ทั้งนี้ Magnum.44 x2 (Speed Loader) ต้องซื้อเองที่ร้านปืน",
            Value = false,
            Callback = function(v)
                if allBusy then return end
                allBusy = true
                for _, k in ipairs({ "Shotgun", "Glock", "Speed", "Kimber" }) do
                    sw[k] = v
                    if gqToggles[k] then pcall(function() gqToggles[k]:Set(v) end) end
                end
                allBusy = false
                if v then note("เควสปืนอัตโนมัติ", "เริ่มทำเควสปืนทั้งหมด") end
            end,
        })
        gqPara = Tab:Paragraph({ Title = "สถานะเควสปืน", Desc = "หยุดทำงาน (ระบบไม่หาเงินหรือวัตถุดิบให้ โปรดใช้ระบบฟาร์มอัตโนมัติด้านบน และเปิดใช้ทีละระบบโดยปิดระบบฟาร์มอื่นก่อน)" })
    else
        warn("[RVX] GunQuestEngine error:", gq)
    end
    local alive = true
    task.spawn(function()
        while alive do
            pcall(function()
                local c = eng.counts()
                para:SetDesc(string.format("%s\nคุ้ยแล้ว %d กอง | ไม่สำเร็จ %d", eng.status(), c.dig, c.fails))
            end)
            if okG and gqPara then
                pcall(function()
                    local g = gq.counts()
                    gqPara:SetDesc(string.format("%s\nเก็บชิ้นส่วน %d | ส่งของ %d | ขายของ %d ครั้ง | เควสสำเร็จ %d", gq.status(), g.parts, g.turned, g.sold or 0, g.done))
                end)
            end
            task.wait(0.5)
        end
    end)
    -- (เอาปุ่มส่องไฟแบบสัมผัส / คำค้นกองขยะ / สแกนกองขยะ / บันทึกอินพุตละเอียด ออกจากหน้าจอแล้ว
    --  ค่าเดิมใน C ยังทำงานเหมือนเดิม: TouchMode = true (เปิดตลอด), DigKw = ค่าเริ่มต้น, DebugInput = false)

    return function()
        alive = false
        pcall(eng.stop)
        if okG then pcall(gq.stop) end
    end
end

-- ============================================================
-- [DRUG-AUTO] ออโต้งานขายยา: ซื้อถุง -> ซื้อยา -> แพ็ค -> เดินไปขายลูกค้า NPC (มินิเกมกดกล่องที่เรืองแสง เล่นอัตโนมัติทันที)
-- เขียนจากไฟล์ drug_dump.txt: Workspace.DrugSellerNPC / BagSellerNPC / PackingStation (ProximityPrompt กดค้าง 1 วิ)
--   ร้านยา DrugShop (ถือได้ชนิดละ 3 ชิ้นรวมยาที่แพ็คแล้ว) / ร้านถุง BagShop / หน้าต่างแพ็ค PackingUI / มินิเกม SaleUI
--   ของในกระเป๋าแยกด้วยแอตทริบิวต์ ItemType = Drug (ยา) / Bag (ถุง) / Packed (ยาแพ็คแล้ว ชื่อเครื่องมือ "<ยา>_Packed") + DrugID/BagName/Amount
--   ลูกค้า = โมเดล Workspace."ขายยา" (prompt "ขายยา" กดทันที) -> เกมเปิดหน้าต่าง SaleUI -> กดกล่องที่เรืองแสง (💊) ให้ครบ 10 กล่อง
-- ทำผ่านปุ่ม/prompt บนหน้าจอเท่านั้น: ไม่เรียก BuyDrug / BuyBag / PackDrug / SellDrug เอง (ให้โค้ดของเกมเรียกเองตามปกติ)
-- มินิเกมขาย: กดผิดกล่องหรือช้า = ลูกค้าแจ้งตำรวจ -> ออโต้จะหยุดทันทีเมื่อขายพลาด
-- ============================================================
local function CreateDrugEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local PathfindingService = game:GetService("PathfindingService")
    local okV, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
    if not okV then VIM = nil end
    local lp = Players.LocalPlayer
    local on, turnOff, notify, runEng = deps.on, deps.turnOff, deps.notify, deps.run

    local LOG = "drug_auto_log.txt"
    pcall(function() if writefile then writefile(LOG, "") end end)
    local function log(...)
        local parts = { string.format("[%.1f]", os.clock()) }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        if appendfile then pcall(appendfile, LOG, table.concat(parts, " ") .. "\n") end
    end

    local running, statusText = true, "หยุดทำงาน"
    local counts = { bags = 0, bought = 0, packed = 0, sold = 0, fails = 0, earned = 0 }
    local conns, triggered = {}, 0
    local function alive() return running and on("DrugFarm") end

    -- ===== ข้อมูลงานยา (ราคา/ชนิดถุงอ่านจาก ReplicatedStorage.Job.Config ถ้าอ่านได้ ไม่งั้นใช้ค่าจากดั้ม) =====
    -- ลำดับในตาราง = ลำดับความคุ้มที่ซื้อ/ขายก่อน (เขียวเหลืองขายได้ 7,000-10,500 / ผงไอซ์ 3,600-6,700 / ยาบ้า 2,200-3,300)
    local DRUGS = {
        { id = "เขียวเหลือง", key = "DrugGY",  price = 2500, bag = "ถุงใหญ่" },
        { id = "ผงไอซ์",      key = "DrugIce", price = 1500, bag = "ถุงเล็ก" },
        { id = "ยาบ้า",        key = "DrugMad", price = 800,  bag = "ถุงกลาง" },
    }
    local BAGPRICE = { ["ถุงใหญ่"] = 200, ["ถุงกลาง"] = 150, ["ถุงเล็ก"] = 100 }
    -- [BAG-PICK] เลือกชนิดถุงที่ "อนุญาตให้ซื้อ" ได้ (สวิตช์ BagBig/BagMid/BagSmall จากแท็บ) / ถุงที่ไม่ได้เลือก = ไม่ซื้อเพิ่ม (ใช้เฉพาะถุงที่มีอยู่)
    local BAGKEY = { ["ถุงใหญ่"] = "BagBig", ["ถุงกลาง"] = "BagMid", ["ถุงเล็ก"] = "BagSmall" }
    local function bagOn(bag) local k = BAGKEY[bag] return k == nil or on(k) end
    local MAXHOLD, RESTOCK = 3, 600
    pcall(function()
        local cfg = require(RS:WaitForChild("Job", 3):WaitForChild("Config", 3))
        for _, d in ipairs(cfg.Drugs or {}) do
            for _, x in ipairs(DRUGS) do
                if x.id == d.ID then x.price = d.BuyPrice or x.price x.bag = d.BagType or x.bag end
            end
        end
        for _, b in ipairs(cfg.Bags or {}) do BAGPRICE[b.Name] = b.Price end
        RESTOCK = cfg.RestockTime or RESTOCK
    end)
    local STATION = { -- พิกัดจาก Job.Config / ดั้ม (ใช้ขอให้เกมโหลดแมพรอบจุดนั้นก่อนหา)
        DrugSellerNPC = Vector3.new(2022.64, 3.19, -1005.12),
        BagSellerNPC = Vector3.new(2399.63, 3.60, -684.48),
        PackingStation = Vector3.new(2030.00, 2.65, -1012.54),
    }

    -- ===== ตัวช่วยทั่วไป =====
    local function waitFor(cond, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if not alive() then return false end
            if cond() then return true end
            task.wait(0.05)
        end
        return false
    end
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end
    local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then return inst:GetPivot().Position end
    end
    local function promptPos(p) return posOf(p.Parent) or posOf(p:FindFirstAncestorOfClass("Model")) end
    local function stopMoving()
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
    end
    local function runSet(v) if runEng and runEng.SetRun then pcall(runEng.SetRun, v) end end
    local function cash()
        local ls = lp:FindFirstChild("leaderstats")
        local c = ls and ls:FindFirstChild("Cash")
        return c and tonumber(c.Value) or 0
    end
    local function promptOf(inst)
        if not inst then return nil end
        if inst:IsA("ProximityPrompt") then return inst end
        return inst:FindFirstChildWhichIsA("ProximityPrompt", true)
    end
    local lastStream = {}
    local function streamTo(pos, tag)
        local now = os.clock()
        if lastStream[tag] and now - lastStream[tag] < 10 then return end
        lastStream[tag] = now
        pcall(function() lp:RequestStreamAroundAsync(pos, 2) end)
    end

    -- ===== เดิน: ใช้ระบบนำทางชุดเดียวกับออโต้ช่าง/ก่อสร้าง =====
    -- navigate = Pathfinding (เปลี่ยนขนาดตัวทุกครั้งที่ลองใหม่) + กระโดดข้ามของเตี้ย + ถอยหลบเมื่อติด + กันเดินวน
    -- ครอบด้วย NavAssist: NAV-PRO ทำก่อน แล้วค่อยระบบเดิม และถ้าชน/ติด/ไม่คืบหน้าจะสลับไปแผนสำรองกริด (A* ตรวจกำแพงจริงทีละช่อง) เดินอ้อมกำแพงได้
    local function sprintGuard(dist) runSet(dist ~= nil and dist > 15) end
    -- ===== นำทาง: วิ่งตามเส้นทางสั้นที่สุด (Pathfinding) + หลบสิ่งกีดขวางเอง =====
    -- ถูกขวาง/ติด -> กระโดด + ก้าวหลบข้าง + คำนวณเส้นทางใหม่ (เปลี่ยนขนาดตัวทุกครั้งที่ลองใหม่)
    local AGENT_RADII = { 2, 1.2, 3 }

    -- สร้างพารามิเตอร์ Raycast ที่ละเว้นตัวละครของผู้เล่น
    local function rayParams()
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        return rp
    end

    -- ไม่มีเส้นทาง: เดินเข้าหาเป้าหมายโดยยิงเรย์ดูข้างหน้า ถ้ามีของขวางเบนไปทางที่โล่ง
    local function steerTo(goal, tol, secs)
        local t0 = os.clock()
        local rp = rayParams()
        while alive() and os.clock() - t0 < secs do
            local hum, root = getChar()
            if not hum then return end
            local d = flatDist(root.Position, goal)
            if d <= tol then return end
            sprintGuard(d)
            local dir = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z).Unit
            local origin = root.Position - Vector3.new(0, 1, 0)
            local chosen = dir
            for _, ang in ipairs({ 0, 40, -40, 80, -80, 130, -130 }) do
                local rot = CFrame.Angles(0, math.rad(ang), 0)
                local try = rot:VectorToWorldSpace(dir)
                if not workspace:Raycast(origin, try * 5, rp) then chosen = try break end
            end
            hum:MoveTo(root.Position + chosen * 6)
            task.wait(0.1)
        end
    end

    -- กระโดดข้ามของเตี้ย ๆ (แม่แรง ยาง โต๊ะ): เรย์ระดับเท้าชนแต่ระดับหัวโล่ง -> กระโดด (เช็ค 3 ทิศข้างหน้า)
    local lastJump = 0
    -- กระโดดอัตโนมัติเมื่อตรวจพบสิ่งกีดขวางด้านหน้า (เว้นระยะอย่างน้อย 0.5 วินาที)
    local function autoJump(hum, r, toward)
        if os.clock() - lastJump < 0.5 then return end
        local md = hum.MoveDirection
        local dir
        if md.Magnitude > 0.1 then
            dir = Vector3.new(md.X, 0, md.Z).Unit
        elseif toward then
            local v = Vector3.new(toward.X - r.Position.X, 0, toward.Z - r.Position.Z)
            if v.Magnitude > 0.1 then dir = v.Unit end
        end
        if not dir then return end
        local rp = rayParams()
        local lowO = r.Position - Vector3.new(0, 2.2, 0)
        local highO = r.Position + Vector3.new(0, 2.5, 0)
        for _, ang in ipairs({ 0, 25, -25 }) do
            local dv = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(dir)
            if workspace:Raycast(lowO, dv * 3.5, rp) and not workspace:Raycast(highO, dv * 3.5, rp) then
                hum.Jump = true
                lastJump = os.clock()
                return
            end
        end
    end

    -- แกะตัวละครออกจากของที่ติด: เลือกทิศที่โล่ง (ซ้าย/ขวา/ถอยหลัง) แล้วถอยออกไป ยิ่งติดซ้ำยิ่งถอยไกล
    local function unstick(hum, r, toward, level)
        local rp = rayParams()
        local d = Vector3.new(toward.X - r.Position.X, 0, toward.Z - r.Position.Z)
        d = d.Magnitude > 0.1 and d.Unit or r.CFrame.LookVector
        local right = Vector3.new(-d.Z, 0, d.X)
        local dist = level >= 4 and 7 or (level >= 3 and 5.5 or 4)
        local cands = { right, -right, -d, (right - d).Unit, (-right - d).Unit }
        if math.random() < 0.5 then cands[1], cands[2] = cands[2], cands[1] end
        local pick
        for _, c in ipairs(cands) do
            if not workspace:Raycast(r.Position - Vector3.new(0, 2, 0), c * (dist + 1), rp)
                and not workspace:Raycast(r.Position, c * (dist + 1), rp) then
                pick = c
                break
            end
        end
        -- [CORNER-ESCAPE] เลือกทิศที่โล่งจริงที่สุดแทนการเดาซ้ายขวา (ติดมุมสองด้านจะไม่ถอยเข้ากำแพงอีก)
        local od, ofree = bestOpenDirection(r, toward, 12)
        if od then
            pick = od
            dist = math.clamp((ofree or dist) - 2, dist, 9)
        end
        pick = pick or -d
        log("nav", "หลบสิ่งกีดขวาง ระดับ", level)
        hum.Jump = true
        hum:MoveTo(r.Position + pick * dist)
        local t0, p0 = os.clock(), r.Position
        while alive() and os.clock() - t0 < 0.9 and flatDist(r.Position, p0) < dist * 0.7 do task.wait(0.05) end
    end

    local liveDraw = function() end -- ถูกตั้งเป็น NavAssist.live หลังสร้าง NavAssist
    -- [NAV-SMART] ตัดจุดทางเลี้ยวที่ไม่จำเป็น: ถ้าจากจุดก่อนหน้าไปจุดถัดไปโล่งทั้งระดับเข่า/หัว และมีพื้นรองรับตลอดทาง ก็ข้ามจุดกลาง
    -- ไม่ตัดจุด Jump / ต่างระดับเกิน 1.5 / ช่วงยาวเกิน 14 หน่วย / จุดสุดท้ายเสมอ -> เดินตรงลื่นขึ้น ไม่หยุดทุกจุด (ผิดพลาด = เก็บจุดไว้ตามเดิม)
    local function smoothWaypoints(wps)
        if type(wps) ~= "table" or #wps < 3 then return wps end
        local okS, res = pcall(function()
            local rp = rayParams()
            local JUMP = Enum.PathWaypointAction.Jump
            local out = { wps[1] }
            for i = 2, #wps do
                local cur, nxt, prev = wps[i], wps[i + 1], out[#out]
                local skip = false
                if nxt and cur.Action ~= JUMP and nxt.Action ~= JUMP then
                    local a, b = prev.Position, nxt.Position
                    local seg = b - a
                    if math.abs(b.Y - a.Y) < 1.5 and Vector3.new(seg.X, 0, seg.Z).Magnitude <= 14 then
                        local clear = true
                        for _, h in ipairs({ 1.5, 3.5 }) do
                            if workspace:Raycast(a + Vector3.new(0, h, 0), seg, rp) then clear = false break end
                        end
                        if clear then
                            for _, f in ipairs({ 0.25, 0.5, 0.75 }) do
                                local q = a + seg * f
                                local hit = workspace:Raycast(q + Vector3.new(0, 3, 0), Vector3.new(0, -10, 0), rp)
                                if not hit or math.abs(hit.Position.Y - q.Y) > 2 then clear = false break end
                            end
                        end
                        skip = clear
                    end
                end
                if not skip then out[#out + 1] = cur end
            end
            return out
        end)
        return (okS and type(res) == "table" and #res >= 2) and res or wps
    end
    -- นำทางไปยังเป้าหมายด้วย Pathfinding พร้อมกระโดดและหลบสิ่งกีดขวางเมื่อติด
    local function navigate(goal, tol, timeout, assist, isDone)
        tol = tol or 2
        -- ตรวจว่าตัวละครถึงเป้าหมายแล้วหรือไม่
        local function reached(pos)
            if isDone then return isDone(pos) end
            return flatDist(pos, goal) <= tol
        end
        timeout = timeout or 40
        local t0 = os.clock()
        local attempt = 0
        -- assist: ถ้าเข้าใกล้เป้าหมายไม่ได้เลยเกิน 3.5 วิ (เดินวน) -> ยอมแพ้จุดนี้ ไปจุดถัดไป
        -- เดินวน = ใน 4 วิ ตัวละครไม่ได้ออกห่างจากจุดเดิมเกิน 3 หน่วย (ไม่วัดระยะถึงเป้าหมาย เพราะต้องเดินอ้อมกำแพงได้)
        local anchorP, anchorT = nil, os.clock()
        local stuckN, stuckAnchor, circleN = 0, nil, 0
        -- ตรวจว่าตัวละครวนอยู่บริเวณเดิมนานเกิน 4 วินาทีหรือไม่
        local function circling(pos)
            if not anchorP or flatDist(pos, anchorP) > 3 then anchorP, anchorT = pos, os.clock() return false end
            return assist and os.clock() - anchorT > 4
        end
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if reached(root.Position) then return true end
            pcall(function() hum.AutoJumpEnabled = true end)
            attempt += 1

            local path = PathfindingService:CreatePath({
                AgentRadius = AGENT_RADII[(attempt - 1) % #AGENT_RADII + 1],
                AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
            })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            if assist then
                log("nav", "path", ok and tostring(path.Status) or "error", "ครั้งที่", attempt,
                    "เหลือ", string.format("%.1f", flatDist(root.Position, goal)))
            end
            local replan = false
            local giveUp = false

            if ok and path.Status == Enum.PathStatus.Success then
                local blocked = false
                local conn = path.Blocked:Connect(function() blocked = true end)
                local wps = smoothWaypoints(path:GetWaypoints())
                pcall(liveDraw, wps)
                for i = 2, #wps do
                    if not alive() or blocked then break end
                    local wp = wps[i]
                    if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wp.Position)
                    local tw, lastP, lastT = os.clock(), root.Position, os.clock()
                    while alive() and not blocked and os.clock() - tw < 3 do
                        local _, r = getChar()
                        if not r then break end
                        sprintGuard(flatDist(r.Position, goal))
                        autoJump(hum, r, wp.Position)
                        if circling(r.Position) then
                            circleN += 1
                            if circleN >= 2 then
                                log("nav", "เดินวนไม่เข้าใกล้เป้าหมาย -> ยอมแพ้จุดนี้", string.format("(%.0f,%.0f)", r.Position.X, r.Position.Z))
                                hum.Jump = true
                                giveUp = true
                                break
                            end
                            log("nav", "เดินวน -> ลองหลบแรง ๆ ก่อน")
                            unstick(hum, r, wp.Position, 4)
                            anchorP = nil
                            replan = true
                            break
                        end
                        if flatDist(r.Position, wp.Position) <= 2.5 then break end
                        if reached(r.Position) then break end
                        -- ติด: แทบไม่ขยับใน 0.45 วิ -> ครั้งแรกกระโดด / ครั้งต่อไปถอยหลบทีละขั้น แล้วคำนวณเส้นทางใหม่
                        if os.clock() - lastT > 0.45 then
                            if flatDist(r.Position, lastP) < 0.25 and flatDist(r.Position, wp.Position) > 2.5 then
                                if not stuckAnchor or flatDist(r.Position, stuckAnchor) > 4 then stuckN = 0 end
                                stuckAnchor = r.Position
                                stuckN += 1
                                log("nav", "ติด ครั้งที่", stuckN, string.format("(%.0f,%.0f)", r.Position.X, r.Position.Z))
                                if stuckN == 1 then
                                    hum.Jump = true
                                    hum:MoveTo(wp.Position)
                                else
                                    unstick(hum, r, wp.Position, stuckN)
                                    replan = true
                                    break
                                end
                            end
                            lastP, lastT = r.Position, os.clock()
                        end
                        task.wait(0.05)
                    end
                    if replan or giveUp then break end
                    local _, r = getChar()
                    if r and reached(r.Position) then break end
                end
                conn:Disconnect()
                if giveUp then return false end
                if blocked then log("nav", "เส้นทางถูกขวาง -> คำนวณใหม่") end
            else
                log("nav", "หาเส้นทางไม่ได้ ครั้งที่", attempt, "-> เดินหลบสิ่งกีดขวางเอง")
                steerTo(goal, isDone and 1.5 or tol, 3)
            end
        end
        local _, root = getChar()
        return root ~= nil and reached(root.Position)
    end

    -- [NAV-ASSIST] ครอบ navigate ด้วยตัวแสดงเส้นทาง + แผนสำรองกริด
    local NavAssist = CreateNavAssist({
        alive = alive, getChar = getChar, log = log,
        sprint = sprintGuard, autoJump = autoJump,
        stop = function()
            local h, r = getChar()
            if h and r then pcall(function() h:MoveTo(r.Position) end) end
        end,
    })
    navigate = NavAssist.wrap(navigate)
    liveDraw = NavAssist.live

    -- หาพื้นใต้จุดเป้าหมาย (กันจุดลอย/ฝังในพื้น)
    local function groundPoint(pos)
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), rp)
        if hit then return hit.Position + Vector3.new(0, 3, 0) end
        return pos
    end
    -- จุดอื่นรอบเป้า (วงรัศมี ~4-6 หน่วย) ที่มีพื้นจริง เรียงจากใกล้ตัวเราไปไกล ใช้เมื่อเดินเข้าจุดตรงเป้าไม่ได้
    local function approachPoints(pos, range, from)
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        local rad = math.clamp(range * 0.75, 3, 7)
        local out = {}
        for ang = 0, 315, 45 do
            local d = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(Vector3.new(0, 0, -1)) * rad
            local q = pos + d
            local hit = workspace:Raycast(q + Vector3.new(0, 8, 0), Vector3.new(0, -30, 0), rp)
            -- ไม่เอาจุดที่มีกำแพงกั้นระหว่างจุดนั้นกับเป้า (เกือบเป็นด้านหลังกำแพง)
            if hit and not workspace:Raycast(hit.Position + Vector3.new(0, 2.5, 0), (pos + Vector3.new(0, 2.5, 0)) - (hit.Position + Vector3.new(0, 2.5, 0)), rp) then
                out[#out + 1] = hit.Position + Vector3.new(0, 3, 0)
            end
        end
        table.sort(out, function(a, b) return (a - from).Magnitude < (b - from).Magnitude end)
        return out
    end
    local function goNear(pos, range, timeout)
        local _, r0 = getChar()
        if not r0 then return false end
        local function inRange(p) return (p - pos).Magnitude <= range end
        if inRange(r0.Position) then return true end
        timeout = timeout or 60
        streamTo(pos, "walk") -- ขอให้เกมโหลดแมพรอบเป้าก่อน (ระยะไกลมักยังไม่โหลดพื้น/กำแพง ทำให้หาเส้นทางไม่ได้)
        local ok = navigate(groundPoint(pos), 2, timeout, true, inRange)
        runSet(false)
        stopMoving()
        if ok or not alive() then return ok end
        -- ไม่ถึง: ลองเข้าทางอื่นรอบเป้า (จุดตรงเป้าอาจอยู่ในกำแพง/ถูกบัง)
        local tries = 0
        for _, q in ipairs(approachPoints(pos, range, r0.Position)) do
            if not alive() or tries >= 4 then break end
            local _, r = getChar()
            if not r then break end
            if inRange(r.Position) then return true end
            tries += 1
            log("walk", "ลองเข้าทางอื่นรอบเป้า", tries, string.format("(%.0f,%.0f,%.0f)", q.X, q.Y, q.Z))
            if navigate(q, 2, math.min(30, timeout), true, inRange) then
                runSet(false)
                stopMoving()
                return true
            end
        end
        runSet(false)
        stopMoving()
        local _, rr = getChar()
        return rr ~= nil and inRange(rr.Position)
    end

    -- ===== กด prompt / คลิกปุ่มบนจอ =====
    local function usePrompt(p)
        local before = triggered
        pcall(function() p.RequiresLineOfSight = false end)
        local holdT = RVXHold.apply(p)
        p:InputHoldBegin()
        task.wait(holdT + 0.15 + math.random() * 0.1)
        p:InputHoldEnd()
        if waitFor(function() return triggered > before end, 1.5) then return true end
        if fireproximityprompt then
            pcall(fireproximityprompt, p)
            return waitFor(function() return triggered > before end, 1.5)
        end
        return false
    end
    local function goPrompt(p, label)
        if not promptPos(p) then return false end
        RVXM.markSet(p, label or p.Name) -- เรืองแสงเป้าหมายทะลุกำแพง
        local reach = math.max(2, p.MaxActivationDistance - 1.5)
        local ok = false
        -- ตามตำแหน่งสดของเป้า: ลูกค้า NPC เดินได้ ถ้าเป้าขยับระหว่างทางให้คำนวณทางไปใหม่ (สูงสุด 4 รอบ)
        for attempt = 1, 4 do
            local pos = promptPos(p)
            if not pos or not alive() then break end
            if goNear(pos, reach, attempt == 1 and 60 or 35) then
                local _, r = getChar()
                local cur = promptPos(p)
                if r and cur and (r.Position - cur).Magnitude <= p.MaxActivationDistance + 0.5 then
                    if p.Enabled then ok = usePrompt(p) end
                    break
                end
            end
        end
        if not ok then
            local _, r = getChar()
            local cur = promptPos(p)
            log("walkfail", label or p.Name, r and cur and string.format("ห่าง %.1f", (r.Position - cur).Magnitude) or "")
        end
        RVXM.markClear()
        return ok
    end
    local tapId = 80
    -- คลิกจริงด้วยเมาส์/นิ้วจำลอง (ใช้กับมินิเกมจับเวลา)
    local function clickReal(btn)
        if not (btn and btn.Parent) then return false end
        -- [TAP-FIX] แตะกลางส่วนที่เห็นจริงของปุ่ม / ปุ่มถูกบัง-ซ่อน = ใช้สัญญาณปุ่มแทน ไม่แตะมั่ว
        if VIM and RVXM.click(VIM, btn) then return true end
        if firesignal then pcall(firesignal, btn.MouseButton1Click) return true end
        return false
    end
    -- ปุ่มในหน้าร้าน/รายการ: firesignal ก่อน (ปุ่มอยู่นอกกรอบเลื่อนได้) ไม่มีค่อยคลิกจริง
    local function pressBtn(btn)
        if not (btn and btn.Parent) then return false end
        if firesignal then
            local ok = pcall(firesignal, btn.MouseButton1Click)
            if ok then return true end
        end
        return clickReal(btn)
    end

    -- ===== หน้าต่าง / ของในกระเป๋า =====
    local function pg() return lp:FindFirstChild("PlayerGui") end
    local function guiOf(name) local p = pg() return p and p:FindFirstChild(name) end
    local function guiOpen(name) local g = guiOf(name) return g ~= nil and g.Enabled == true end
    local function closeGui(name)
        local g = guiOf(name)
        if not (g and g.Enabled) then return true end
        local b = g:FindFirstChild("CloseButton", true)
        if b then
            pressBtn(b)
            task.wait(0.4)
            if g.Enabled then local hit = b:FindFirstChild("Hit") if hit then pressBtn(hit) task.wait(0.4) end end
            if g.Enabled then clickReal(b) task.wait(0.5) end
        end
        return not g.Enabled
    end
    local function scanInv()
        local inv = { drug = {}, packed = {}, bag = {}, packedTool = {} }
        local function scan(c)
            if not c then return end
            for _, t in ipairs(c:GetChildren()) do
                if t:IsA("Tool") then
                    local it = t:GetAttribute("ItemType")
                    local n = tonumber(t:GetAttribute("Amount")) or 1
                    if it == "Drug" then
                        local id = t:GetAttribute("DrugID")
                        inv.drug[id] = (inv.drug[id] or 0) + n
                    elseif it == "Packed" then
                        local id = t:GetAttribute("DrugID")
                        inv.packed[id] = (inv.packed[id] or 0) + n
                        inv.packedTool[id] = inv.packedTool[id] or t
                    elseif it == "Bag" then
                        local b = t:GetAttribute("BagName")
                        inv.bag[b] = (inv.bag[b] or 0) + n
                    end
                end
            end
        end
        scan(lp:FindFirstChild("Backpack"))
        scan(lp.Character)
        return inv
    end
    local function sumOf(t) local n = 0 for _, v in pairs(t) do n += v end return n end
    local function selectedDrugs()
        local t = {}
        for _, d in ipairs(DRUGS) do if on(d.key) then t[#t + 1] = d end end
        return t
    end
    -- แถวในหน้าร้าน: ป้ายสต็อก "a/b" และปุ่มตามข้อความ
    local function rowStock(row)
        for _, d in ipairs(row:GetDescendants()) do
            if d:IsA("TextLabel") then
                local a, b = tostring(d.Text):match("^(%d+)%s*/%s*(%d+)$")
                if a then return tonumber(a), tonumber(b) end
            end
        end
    end
    local function rowBtn(row, text)
        for _, d in ipairs(row:GetDescendants()) do
            if d:IsA("TextButton") and d.Text == text then return d end
        end
    end
    local function itemsOf(guiName)
        local g = guiOf(guiName)
        local main = g and g:FindFirstChild("Main")
        return main and main:FindFirstChild("Items")
    end

    -- ===== จุดต่าง ๆ =====
    local function stationPrompt(name)
        local function look()
            local m = workspace:FindFirstChild(name)
            return m and promptOf(m)
        end
        local p = look()
        if p then return p end
        streamTo(STATION[name], name)
        task.wait(0.6)
        p = look()
        if p then return p end
        goNear(STATION[name], 14, 60) -- เดินเข้าไปใกล้ ๆ ให้เกมโหลดโมเดล
        task.wait(0.4)
        return look()
    end
    local function openStation(name, guiName, label)
        for _ = 1, 3 do
            if not alive() then return false end
            if guiOpen(guiName) then return true end
            local p = stationPrompt(name)
            if not p then
                log("nostation", name)
                task.wait(1)
            else
                goPrompt(p, label)
                if waitFor(function() return guiOpen(guiName) end, 3) then task.wait(0.5) return true end
            end
        end
        return false
    end

    -- ===== ซื้อยา (ร้านยา) =====
    local stockSeen = {} -- [ชื่อยา] = { n = สต็อกที่เห็นล่าสุด, t = เวลา }
    local function buyDrugs(plan)
        statusText = "เดินไปร้านยา"
        if not openStation("DrugSellerNPC", "DrugShop", "ร้านยา") then return "WALKFAIL" end
        local items = itemsOf("DrugShop")
        local gained = 0
        for _, it in ipairs(plan) do
            if not alive() then break end
            local row = items and items:FindFirstChild(it.d.id)
            if row then
                local n, mx
                waitFor(function() n, mx = rowStock(row) return mx ~= nil and mx > 0 end, 5) -- รอสต็อกโหลด (เริ่มที่ 0/0)
                stockSeen[it.d.id] = { n = n or 0, t = os.clock() }
                local want = math.min(it.qty, n or 0)
                local buy = row:FindFirstChild("BuyButton", true)
                log("shop", it.d.id, "สต็อก", tostring(n) .. "/" .. tostring(mx), "ต้องการ", it.qty, "ซื้อ", want, buy and buy.Text or "?")
                if want > 0 and buy then
                    statusText = "ซื้อยา " .. it.d.id .. " x" .. want
                    local before = scanInv().drug[it.d.id] or 0
                    local plus = rowBtn(row, "+")
                    for _ = 2, want do
                        if plus then pressBtn(plus) task.wait(0.18) end
                    end
                    task.wait(0.25)
                    if tostring(buy.Text):find("^ซื้อ") then
                        pressBtn(buy)
                        waitFor(function() return (scanInv().drug[it.d.id] or 0) >= before + want end, 6)
                        local got = (scanInv().drug[it.d.id] or 0) - before
                        gained += math.max(got, 0)
                        counts.bought += math.max(got, 0)
                        log("bought", it.d.id, "ได้", got)
                    else
                        log("ซื้อไม่ได้", it.d.id, buy.Text)
                    end
                    task.wait(0.4)
                end
            end
        end
        closeGui("DrugShop")
        return gained > 0 and "OK" or "NOBUY"
    end

    -- ===== ซื้อถุง (ร้านถุง) =====
    local function buyBags(need)
        statusText = "เดินไปร้านถุง"
        if not openStation("BagSellerNPC", "BagShop", "ร้านถุง") then return "WALKFAIL" end
        local items = itemsOf("BagShop")
        local gained = 0
        for bag, n in pairs(need) do
            if not alive() then break end
            local row = items and items:FindFirstChild(bag)
            local buy = row and row:FindFirstChild("BuyButton", true)
            if row and buy and n > 0 then
                statusText = "ซื้อ" .. bag .. " x" .. n
                local before = scanInv().bag[bag] or 0
                local x1 = rowBtn(row, "x1")
                if x1 then pressBtn(x1) task.wait(0.15) end
                local plus = rowBtn(row, "+")
                for _ = 2, n do
                    if plus then pressBtn(plus) task.wait(0.15) end
                end
                task.wait(0.25)
                pressBtn(buy)
                waitFor(function() return (scanInv().bag[bag] or 0) >= before + n end, 6)
                local got = (scanInv().bag[bag] or 0) - before
                gained += math.max(got, 0)
                counts.bags += math.max(got, 0)
                log("bag", bag, "ได้", got, buy.Text)
                task.wait(0.4)
            end
        end
        closeGui("BagShop")
        return gained > 0 and "OK" or "NOBUY"
    end

    -- ===== แพ็คยา (จุดแพ็ค) =====
    local function packAll()
        statusText = "เดินไปจุดแพ็ค"
        if not openStation("PackingStation", "PackingUI", "จุดแพ็ค") then return "WALKFAIL" end
        local packedAny = false
        for _, d in ipairs(DRUGS) do
            if not alive() then break end
            local inv = scanInv()
            local have, bags = inv.drug[d.id] or 0, inv.bag[d.bag] or 0
            local n = math.min(have, bags)
            if n > 0 then
                local g = guiOf("PackingUI")
                local main = g and g:FindFirstChild("Main")
                local list = main and main:FindFirstChild("ScrollingFrame")
                local panel = main and main:FindFirstChild("PackPanel")
                local row
                if list then
                    for _, f in ipairs(list:GetChildren()) do
                        if f:IsA("Frame") then
                            for _, t in ipairs(f:GetChildren()) do
                                if t:IsA("TextLabel") and t.Text == d.id then row = f end
                            end
                        end
                    end
                end
                local sel = row and rowBtn(row, "เลือก")
                local maxB = panel and panel:FindFirstChild("MaxButton")
                local craft = panel and panel:FindFirstChild("CraftButton")
                if sel and maxB and craft then
                    statusText = "แพ็ค " .. d.id .. " x" .. n
                    local before = inv.packed[d.id] or 0
                    pressBtn(sel) task.wait(0.3)
                    pressBtn(maxB) task.wait(0.3)
                    pressBtn(craft)
                    waitFor(function() return (scanInv().packed[d.id] or 0) >= before + n end, 14) -- แถบแพ็ค ~2 วิ + เซิร์ฟเวอร์
                    local got = (scanInv().packed[d.id] or 0) - before
                    packedAny = packedAny or got > 0
                    counts.packed += math.max(got, 0)
                    log("packed", d.id, "ได้", got, "จาก", n)
                    task.wait(1.2) -- รอหน้าต่างเด้งกลับ
                else
                    log("packui", d.id, "หาแถว/ปุ่มไม่เจอ", tostring(sel), tostring(maxB), tostring(craft))
                end
            end
        end
        closeGui("PackingUI")
        return packedAny and "OK" or "NOPACK"
    end

    -- ===== ลูกค้า NPC + มินิเกมขาย =====
    local badUntil = setmetatable({}, { __mode = "k" })
    local lastDeep = 0
    local function validCustomer(m)
        if not (m and m.Parent) then return nil end
        if (badUntil[m] or 0) > os.clock() then return nil end
        local p = promptOf(m)
        if p and p.Enabled and promptPos(p) then return p end
    end
    local function findCustomer()
        local _, root = getChar()
        local best, bd = nil, math.huge
        local function consider(m)
            local p = validCustomer(m)
            if p then
                local d = root and (promptPos(p) - root.Position).Magnitude or 0
                if d < bd then best, bd = p, d end
            end
        end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and m.Name == "ขายยา" then consider(m) end
        end
        if not best and os.clock() - lastDeep > 20 then -- เผื่ออยู่ในโฟลเดอร์ (สแกนลึกไม่บ่อย)
            lastDeep = os.clock()
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("ProximityPrompt") and d.ActionText == "ขายยา" then
                    local m = d:FindFirstAncestorOfClass("Model")
                    if m then consider(m) end
                end
            end
        end
        return best
    end
    -- [SALE-UI] อ่านหน้าต่างขายแบบยืดหยุ่น: หา GameArea ได้ทุกชั้น / ไอคอนอ่านได้ทั้งจากตัวปุ่มเองและ TextLabel ลูก
    --   (ถ้าชื่อ/ชั้นของ UI ต่างจากที่คาดไว้ ก็ยังหากล่องที่เรืองแสงเจอ)
    local litLabel = setmetatable({}, { __mode = "k" }) -- ปุ่ม -> ข้อความไอคอนที่ใช้ตรวจว่ากดติดไหม
    local litText = setmetatable({}, { __mode = "k" })  -- ปุ่ม -> ข้อความไอคอนตอนที่เรืองแสง
    local function saleArea()
        local g = guiOf("SaleUI")
        if not g then return nil, nil, nil end
        local card = g:FindFirstChild("Card")
        local area = (card and card:FindFirstChild("GameArea")) or g:FindFirstChild("GameArea", true)
        return g, area, card
    end
    local function saleOpen()
        local g, area, card = saleArea()
        if not (g and g.Enabled == true) then return false end
        if card and card:IsA("GuiObject") and not card.Visible then return false end
        return area ~= nil and area:IsA("GuiObject") and area.Visible
    end
    local function isTextObj(d) return d:IsA("TextLabel") or d:IsA("TextButton") end
    local function iconLabel(b)
        if isTextObj(b) and b.Text ~= "" then return b end
        for _, d in ipairs(b:GetDescendants()) do
            if isTextObj(d) and d.Text ~= "" then return d end
        end
        return nil
    end
    local function iconText(b)
        local l = iconLabel(b)
        return l and l.Text or ""
    end
    local function hasIcon(text, icon) return text:find(icon, 1, true) ~= nil end
    -- ตัวที่ต้องคลิกจริง: ปุ่มที่ครอบไอคอนอยู่ (ถ้าไม่มีปุ่มครอบ ใช้กรอบที่ถือไอคอนแทน)
    local function buttonOf(d, area)
        local x = d
        while x and x ~= area do
            if x:IsA("GuiButton") then return x end
            x = x.Parent
        end
        local holder = d.Parent
        if holder and holder ~= area then
            local hit = holder:FindFirstChildWhichIsA("GuiButton", true)
            if hit then return hit end
            if holder:IsA("GuiObject") then return holder end
        end
        return d:IsA("GuiObject") and d or nil
    end
    -- กล่องที่ถูก = กล่องที่ไอคอนเป็น 💊 (กล่องปกติ 📦 / กดแล้ว ✔️ / กดผิด ❌)
    -- ถ้าหา 💊 ไม่เจอ (เกมเปลี่ยนไอคอน) ใช้กล่องที่ไอคอน "ไม่เหมือนใครเพื่อน" เป็นตัวสำรอง
    local function correctBox()
        local _, area = saleArea()
        if not area then return nil, nil end
        local target, bad
        local cands = {}
        for _, d in ipairs(area:GetDescendants()) do
            if isTextObj(d) and d.Text ~= "" then
                if hasIcon(d.Text, "💊") then
                    if not target then
                        local b = buttonOf(d, area)
                        if b and b.Parent then
                            target = b
                            litLabel[b], litText[b] = d, d.Text
                        end
                    end
                elseif hasIcon(d.Text, "❌") then
                    bad = bad or buttonOf(d, area) or d
                end
            end
        end
        if not target then
            -- สำรอง: ปุ่มที่เห็นอยู่ทั้งหมด จัดกลุ่มตามไอคอน แล้วเอากลุ่มที่มีปุ่มเดียวและไม่ใช่ไอคอน "เสร็จแล้ว/ผิด"
            local groups, buttons = {}, {}
            for _, b in ipairs(area:GetChildren()) do
                if b:IsA("GuiButton") and b.Visible then
                    local l = iconLabel(b)
                    if l and not (hasIcon(l.Text, "✔") or hasIcon(l.Text, "✅") or hasIcon(l.Text, "❌") or hasIcon(l.Text, "🚨")) then
                        groups[l.Text] = (groups[l.Text] or 0) + 1
                        buttons[#buttons + 1] = { b = b, l = l }
                    end
                end
            end
            if #buttons >= 3 then
                local uniq, count = nil, 0
                for _, e in ipairs(buttons) do
                    if groups[e.l.Text] == 1 then uniq, count = e, count + 1 end
                end
                if count == 1 then
                    target = uniq.b
                    litLabel[target], litText[target] = uniq.l, uniq.l.Text
                end
            end
        end
        local res = area:FindFirstChild("Result", true)
        if res and res:IsA("GuiObject") and res.Visible then
            if isTextObj(res) and hasIcon(res.Text, "🚨") then bad = bad or res end
            for _, d in ipairs(res:GetDescendants()) do
                if isTextObj(d) and hasIcon(d.Text, "🚨") then bad = bad or res break end
            end
        end
        return target, bad
    end
    local function equipPacked(id)
        local hum = getChar()
        local inv = scanInv()
        local tool = inv.packedTool[id]
        if not (hum and tool) then return false end
        if tool.Parent ~= lp.Character then
            pcall(function() hum:EquipTool(tool) end)
            waitFor(function() return tool.Parent == lp.Character end, 2)
        end
        return tool.Parent == lp.Character
    end
    local function pickSellDrug()
        local inv = scanInv()
        for _, d in ipairs(DRUGS) do
            if (inv.packed[d.id] or 0) > 0 then return d end
        end
    end
    -- [SALE-CLICK] คลิกกล่องมินิเกมขายให้เกมรับจริง (แก้จากดั้ม sale_dump):
    --   เกมรับคลิกตอน Click/Activated (กดค้างราว 70 มิลลิวิ แล้วไอคอนกล่องเปลี่ยน 💊 -> ✔️ ทันที)
    --   1) เมาส์จริง (กด-ปล่อยห่างกัน ~70ms เหมือนคน) -> เช็กว่ากล่องเปลี่ยนเป็น ✔️ ภายใน 0.25 วิ
    --   2) ไม่รับ (เช่น หน้าต่างเกมไม่โฟกัส VIM ไม่ทำงาน) -> ยิงสัญญาณปุ่มครบชุด Down/Up/Click/Activated
    --   3) ถ้าเมาส์ไม่ติด 2 กล่องติด จะเปลี่ยนไปใช้สัญญาณปุ่มก่อนตลอดรอบนั้น (เหลือเวลาต่อกล่องแค่ ~1.0-1.5 วิ)
    local function boxAccepted(box)
        if not (box and box.Parent) then return true end -- กล่องถูกลบ = เกมเดินต่อแล้ว
        if box:IsA("GuiObject") and not box.Visible then return true end
        local l = litLabel[box]
        if l and not l.Parent then return true end
        local cur = l and l.Text or iconText(box)
        return cur ~= (litText[box] or "💊") -- ไอคอนเปลี่ยนจากตอนเรืองแสง = เกมรับคลิกแล้ว
    end
    local sigFirst, vimMiss, offIdx, offGood, diagN = false, 0, 1, nil, 0
    local GS_ = game:GetService("GuiService")
    -- ค่าชดเชยแกน Y ที่เป็นไปได้ (อ่านสดทุกครั้ง: ขนาดจอ/แถบบน/มือถือต่างกัน) ตัวที่เคยติดอยู่หน้าสุด
    -- [FIX-OFFSET] ค่าชดเชยแกน Y ที่ลองตามลำดับ
    --   AbsolutePosition วัดจากเส้นใต้แถบบนเสมอ แม้ ScreenGui จะ IgnoreGuiInset (SaleUI วางที่ y=-58 ตามดั้ม sale_dump)
    --   พิกัดจอจริงของ VirtualInputManager = AbsolutePosition + ความสูงแถบบน เสมอ จึงลองค่านี้ก่อน
    --   (เดิมใช้ 0 กับ ScreenGui แบบ IgnoreGuiInset ทำให้คลิกลอยเหนือกล่องราว 58px)
    -- [FIX-NIL] ห้ามใช้ ipairs กับตารางที่มี nil นำหน้า (offGood ยังว่างตอนเริ่ม ทำให้รายการว่างและ off = nil แล้วพังทุกครั้งที่คลิก)
    local function offCandidates(box)
        local ins = 0
        pcall(function() ins = GS_:GetGuiInset().Y end)
        local list, seen = {}, {}
        local function add(v)
            if type(v) == "number" and not seen[v] then seen[v] = true list[#list + 1] = v end
        end
        add(offGood)
        add(ins)
        add(RVXM.offY(box))
        add(0)
        return list
    end
    -- จุดคลิกกลางกล่อง อ่านตำแหน่ง/ขนาดจริงตอนนี้ (รวม UIScale/ขนาดจอ) สุ่มเล็กน้อยตามขนาดกล่อง และไม่ให้หลุดจอ
    local function clickPoint(box, off)
        off = off or 0
        local sz = box.AbsoluteSize
        if sz.X < 4 or sz.Y < 4 then return nil end
        local c = box.AbsolutePosition + sz / 2
        local jr = math.max(1, math.min(sz.X, sz.Y) * 0.12)
        local vp = RVXM.viewport()
        local x = math.clamp(c.X + (math.random() - 0.5) * 2 * jr, 2, vp.X - 2)
        local y = math.clamp(c.Y + (math.random() - 0.5) * 2 * jr + off, 2, vp.Y + math.max(off, 0) - 2)
        return x, y
    end
    local function boxAcceptedWait(box, t) return waitFor(function() return boxAccepted(box) end, t) end
    local function clickViaVIM(box, off)
        if not VIM then return false, nil end
        local x, y = clickPoint(box, off)
        if not x then return false, nil end
        if RVXM.IS_MOBILE and RVXM.hasTouchVIM(VIM) then
            tapId += 1
            local id = tapId
            pcall(function() VIM:SendTouchEvent(id, 0, x, y) end)
            task.wait(0.04)
            pcall(function() VIM:SendTouchEvent(id, 1, x + 0.5, y + 0.5) end)
            task.wait(0.03)
            pcall(function() VIM:SendTouchEvent(id, 2, x + 0.5, y + 0.5) end)
            return true, "touch"
        end
        if diagN < 8 then
            diagN += 1
            local ap, asz = box.AbsolutePosition, box.AbsoluteSize
            log("saleclick", string.format("vim abs=(%.0f,%.0f) size=%.0f click=(%.0f,%.0f) off=%s", ap.X, ap.Y, asz.X, x, y, tostring(off)))
        end
        pcall(function()
            VIM:SendMouseMoveEvent(x, y, game)
            task.wait(0.03)
            VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
            task.wait(0.06 + math.random() * 0.03)
            VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
        end)
        return true, "mouse"
    end
    local function sigOf(box, name)
        local ok, s = pcall(function() return box[name] end)
        return ok and s or nil
    end
    local function clickViaSignal(box, off)
        if not firesignal then return false end
        local x, y = clickPoint(box, off)
        x, y = x or 0, y or 0
        local d, u, c, a = sigOf(box, "MouseButton1Down"), sigOf(box, "MouseButton1Up"), sigOf(box, "MouseButton1Click"), sigOf(box, "Activated")
        if not (d or u or c or a) then return false end
        if d then pcall(firesignal, d, x, y) end
        task.wait(0.06)
        if u then pcall(firesignal, u, x, y) end
        if c then pcall(firesignal, c) end
        if a then pcall(firesignal, a) end
        return true
    end
    -- สำรอง: เรียกฟังก์ชันที่เกมผูกไว้กับปุ่มโดยตรง (ใช้ได้แม้ executor ไม่มี firesignal)
    local function clickViaConns(box, off)
        if not getconnections then return false end
        local x, y = clickPoint(box, off)
        x, y = x or 0, y or 0
        local n = 0
        for _, nm in ipairs({ "MouseButton1Down", "MouseButton1Up", "MouseButton1Click", "Activated" }) do
            local sig = sigOf(box, nm)
            local okL, list = false, nil
            if sig then okL, list = pcall(getconnections, sig) end
            if okL and list then
                for _, c in ipairs(list) do
                    local pos = (nm == "MouseButton1Down" or nm == "MouseButton1Up")
                    local okF = pcall(function() if pos then c:Fire(x, y) else c:Fire() end end)
                    if not okF and c.Function then pcall(c.Function, pos and x or nil, pos and y or nil) end
                    n += 1
                end
            end
            if nm == "MouseButton1Down" then task.wait(0.06) end
        end
        return n > 0
    end
    -- [SALE-CLICK v3] ลองหลายวิธีสลับกัน แล้วเช็กว่าไอคอนกล่องเปลี่ยนจริง (เกมให้เวลาต่อกล่องแค่ ~1.5 วิ จึงต้องเร็ว)
    --   ลำดับเริ่มต้น: เมาส์จำลอง (ลองค่าชดเชยหลายค่า) > ยิงสัญญาณปุ่ม > เรียกฟังก์ชันที่ผูกไว้ > เลือกปุ่มแล้วกด Enter
    --   วิธีที่เคยติดจะถูกลองก่อนเสมอ / วิธีที่พลาดบ่อยจะถูกลดลำดับ
    local function clickViaSelect(box)
        if not VIM then return false end
        local ok = pcall(function() GS_.SelectedObject = box end)
        if not ok then return false end
        task.wait(0.03)
        pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.Return, false, game) end)
        task.wait(0.05)
        pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.Return, false, game) end)
        task.wait(0.02)
        pcall(function() GS_.SelectedObject = nil end)
        return true
    end
    local METHODS = { "vim", "signal", "conns", "select" }
    local missCount, goodMethod = {}, nil
    local function methodOrder()
        local rank = {}
        for i, m in ipairs(METHODS) do rank[m] = i end
        local order = {}
        for i, m in ipairs(METHODS) do order[i] = m end
        table.sort(order, function(a, b)
            if a == goodMethod then return b ~= goodMethod end
            if b == goodMethod then return false end
            local ma, mb = missCount[a] or 0, missCount[b] or 0
            if ma ~= mb then return ma < mb end
            return rank[a] < rank[b] -- เท่ากันให้ตามลำดับที่ตั้งไว้ (เดิมเรียงตามตัวอักษร ทำให้ vim ไปอยู่ท้ายสุด)
        end)
        return order
    end
    local function clickBox(box)
        if not (box and box.Parent) then return false, "gone" end
        for _, m in ipairs(methodOrder()) do
            if not (box and box.Parent) then return true, "gone" end
            if m == "vim" then
                for _, off in ipairs(offCandidates(box)) do
                    if not (box and box.Parent) then return true, "gone" end
                    local sent = clickViaVIM(box, off)
                    -- [SALE-M] มือถือ: นิ้วจำลองรับช้ากว่าเมาส์ รอนานขึ้น ไม่งั้นคิดว่าไม่ติดแล้วยิงซ้ำด้วยวิธีอื่น (กล่องสุดท้ายโดนคลิกซ้อนจน UI ค้าง)
                    if sent and boxAcceptedWait(box, RVXM.IS_MOBILE and 0.4 or 0.12) then
                        goodMethod, missCount.vim, offGood = "vim", 0, off
                        return true, "vim@" .. tostring(off)
                    end
                end
                missCount.vim = (missCount.vim or 0) + 1
            else
                local sent = false
                if m == "signal" then sent = clickViaSignal(box, 0)
                elseif m == "conns" then sent = clickViaConns(box, 0)
                else sent = clickViaSelect(box) end
                if sent and boxAcceptedWait(box, RVXM.IS_MOBILE and 0.4 or 0.12) then
                    goodMethod, missCount[m] = m, 0
                    return true, m
                end
                missCount[m] = (missCount[m] or 0) + 1
            end
        end
        return false, "nohit"
    end
    -- บันทึกโครงหน้าต่างขายลงล็อก (ใช้ไล่ปัญหาถ้าหน้าตาเกมเปลี่ยน)
    local function dumpSale(why)
        log("sale", "บันทึกโครงหน้าต่างขาย:", why)
        local g = guiOf("SaleUI")
        if not g then log("saledump", "ไม่พบ SaleUI") return end
        local n = 0
        for _, d in ipairs(g:GetDescendants()) do
            if d:IsA("GuiObject") then
                n += 1
                if n > 70 then break end
                local txt = isTextObj(d) and d.Text or ""
                local name = d:GetFullName():gsub("^.-SaleUI", "SaleUI")
                log("saledump", name, d.ClassName, d.Visible and "vis" or "hid",
                    string.format("%.0fx%.0f", d.AbsoluteSize.X, d.AbsoluteSize.Y), txt)
            end
        end
    end
    local dumpedOnce = false
    -- [SALE-M] กดครบแล้ว (เช่น 10/10) แต่หน้าต่างขายยังค้าง: ปล่อยนิ้วค้าง/ล้างการเลือกปุ่ม > กดปุ่มปิด/ตกลง (ถ้ามี) > ซ่อนหน้าต่างเป็นทางสุดท้าย
    local function saleProgressFull()
        local g = guiOf("SaleUI")
        if not g then return false end
        for _, d in ipairs(g:GetDescendants()) do
            if isTextObj(d) and d.Visible then
                local a, b = d.Text:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
                if a and b and tonumber(b) > 0 and tonumber(a) >= tonumber(b) then return true end
            end
        end
        return false
    end
    local function saleUnstick()
        local g, area = saleArea()
        if not g then return end
        log("sale", "หน้าต่างขายค้างหลังกดครบ -> ล้างอินพุตค้าง + หาปุ่มปิด")
        pcall(function() GS_.SelectedObject = nil end)
        if VIM and RVXM.IS_MOBILE and RVXM.hasTouchVIM(VIM) then
            local vp = RVXM.viewport()
            for id = 80, tapId + 1 do pcall(function() VIM:SendTouchEvent(id, 2, vp.X / 2, vp.Y / 2) end) end
        end
        local closeBtn
        for _, d in ipairs(g:GetDescendants()) do
            if d:IsA("GuiButton") and d.Visible and not (area and d:IsDescendantOf(area)) then
                local t = (isTextObj(d) and d.Text or "") .. "|" .. d.Name
                for _, x in ipairs(d:GetDescendants()) do if isTextObj(x) then t = t .. "|" .. x.Text end end
                if t:lower():find("close", 1, true) or t:find("ปิด", 1, true) or t:find("ตกลง", 1, true) or t:find("✕", 1, true) or t:find("✖", 1, true) or t:find("OK", 1, true) then
                    closeBtn = d break
                end
            end
        end
        if closeBtn then
            log("sale", "กดปุ่มปิด", closeBtn:GetFullName())
            if not (VIM and RVXM.click(VIM, closeBtn)) and firesignal then pcall(firesignal, closeBtn.MouseButton1Click) end
            waitFor(function() return not saleOpen() end, 1.5)
        end
        if saleOpen() then
            log("sale", "ยังค้าง -> ซ่อนหน้าต่างขายฝั่งเรา (วิธีสุดท้าย)")
            pcall(function() g.Enabled = false end)
        end
    end
    local function playSale()
        local t0, lastBox, clickedAt, clicks, retry = os.clock(), nil, 0, 0, 0
        local wasLit, noBoxSince, dumped, unstuck = false, nil, false, false
        missCount, offIdx = {}, 1
        do
            local g = guiOf("SaleUI")
            local vp = RVXM.viewport()
            log("sale", "จอ", string.format("%.0fx%.0f", vp.X, vp.Y), "ชดเชยที่จำไว้", tostring(offGood), "วิธีที่เคยติด", tostring(goodMethod),
                "VIM=" .. tostring(VIM ~= nil), "firesignal=" .. tostring(firesignal ~= nil), "getconnections=" .. tostring(getconnections ~= nil),
                "mobile=" .. tostring(RVXM.IS_MOBILE), "offY=" .. tostring(g and RVXM.offY(g)))
            if not dumpedOnce then dumpedOnce = true dumpSale("ครั้งแรกของรอบนี้") end
        end
        while alive() and saleOpen() and os.clock() - t0 < 60 do
            local box, bad = correctBox()
            if bad then return "FAIL", clicks end
            if box then
                noBoxSince = nil
                -- กล่องใหม่ หรือกล่องเดิมที่ดับไปแล้วเรืองอีกรอบ = คลิกใหม่
                local fresh = (box ~= lastBox) or (not wasLit and os.clock() - clickedAt > 0.2)
                if fresh then
                    -- ดีเลย์สั้นแบบคน (เกมให้ ~1.5 วิ/กล่อง และ ~1.0 วิ หลังกล่องที่ 5) แล้วค่อยคลิก
                    task.wait(0.04 + math.random() * 0.08)
                    local b2 = correctBox()
                    if b2 == box and saleOpen() then
                        local tc = os.clock()
                        local ok, how = clickBox(box)
                        clicks = clicks + 1
                        lastBox, clickedAt, retry = box, os.clock(), 0
                        log("sale", "คลิกกล่อง", clicks, how, ok and "ติด" or "ไม่ติด", string.format("%.2f วิ", os.clock() - tc))
                    end
                elseif os.clock() - clickedAt > 0.25 and not boxAccepted(box) and retry < 6 then
                    -- กล่องเดิมยังเรืองอยู่ = คลิกก่อนหน้าไม่ติด: ลองใหม่ทันที (ไม่เกิน 6 ครั้งต่อกล่อง)
                    retry = retry + 1
                    local ok, how = clickBox(box)
                    clickedAt = os.clock()
                    log("sale", "คลิกซ้ำ", retry, how, ok and "ติด" or "ไม่ติด")
                end
                wasLit = true
            else
                wasLit = false
                noBoxSince = noBoxSince or os.clock()
                if clicks >= 1 and not unstuck and os.clock() - noBoxSince > 2.5 and saleProgressFull() then
                    unstuck = true
                    saleUnstick()
                    if not saleOpen() then return "OK", clicks end
                end
                if not dumped and clicks == 0 and os.clock() - noBoxSince > 4 then
                    dumped = true
                    dumpSale("เปิดหน้าต่างแล้วแต่หากล่องที่เรืองแสงไม่เจอเกิน 4 วิ")
                end
            end
            task.wait(0.03)
        end
        if not saleOpen() then return (clicks > 0) and "OK" or "TIMEOUT", clicks end
        return "TIMEOUT", clicks
    end

    -- [SALE-WATCH] ตัวเฝ้ามินิเกม: หน้าต่างขายขึ้นเมื่อไหร่ เล่นทันทีเมื่อนั้น ไม่ต้องรอลูปหลักว่างก่อน (กันนิ่งจนลูกค้าแจ้งตำรวจ)
    --   runSale มีตัวล็อกกันเล่นซ้อน: ถ้าตัวเฝ้ากำลังเล่นอยู่ ลูปหลักจะรอผลของมันแทน
    local sale = { playing = false, last = nil, seq = 0 }
    local function runSale(src)
        if sale.playing then
            waitFor(function() return not sale.playing end, 80)
            local l = sale.last
            return l and l.r or "TIMEOUT", l and l.clicks or 0
        end
        sale.playing = true
        local ok, r, clicks = pcall(playSale)
        sale.playing = false
        if not ok then
            log("error", "playSale", tostring(r))
            r, clicks = "ERR", 0
        end
        sale.last = { r = r, clicks = clicks or 0 }
        sale.seq += 1
        log("sale", "จบมินิเกม", r, "คลิก", tostring(clicks), "โดย", src)
        if r == "FAIL" then
            counts.fails += 1
            statusText = "ขายพลาด ลูกค้าแจ้งตำรวจ: หยุดออโต้"
            log("STOP", "ขายพลาด")
            if notify then pcall(notify, "งานขายยาอัตโนมัติ", "ขายพลาด (ลูกค้าแจ้งตำรวจ) หยุดออโต้ให้แล้ว") end
            if turnOff then pcall(turnOff) end
        end
        return r, clicks or 0
    end
    task.spawn(function()
        while running do
            if alive() and not sale.playing and saleOpen() then
                statusText = "ขายยา: มินิเกมขึ้นแล้ว กดอัตโนมัติทันที"
                log("sale", "ตัวเฝ้าเห็นหน้าต่างขายเปิด -> เล่นทันที")
                runSale("watch")
            end
            task.wait()
        end
    end)

    local function sellStep(p)
        local d = pickSellDrug()
        if not d then return "NOITEM" end
        statusText = "ขั้น 4/4: เดินไปหาลูกค้าเพื่อขาย " .. d.id
        local cashBefore = cash()
        local owner = p:FindFirstAncestorOfClass("Model")
        equipPacked(d.id)
        local opened = saleOpen()
        for attempt = 1, 3 do
            if opened then break end
            if not alive() then return "STOP" end
            goPrompt(p, "ลูกค้า")
            if waitFor(saleOpen, 4) then opened = true break end
            log("ลูกค้าไม่เปิดหน้าต่างขาย ครั้งที่", attempt, owner and owner.Name or "?", "ถือ", tostring(lp.Character and lp.Character:FindFirstChildOfClass("Tool")))
            if not (p.Parent and p.Enabled) then break end
            equipPacked(d.id)
        end
        if not opened then
            if owner then badUntil[owner] = os.clock() + 60 end
            return "NOUI"
        end
        statusText = "ขายยา: มินิเกมขึ้นแล้ว กดอัตโนมัติทันที"
        local r, clicks = runSale("sell") -- ถ้าตัวเฝ้าเล่นอยู่แล้ว จะรอผลของมัน
        log("sale", d.id, r, "คลิก", tostring(clicks))
        if r == "FAIL" then return "FAIL" end
        waitFor(function() return not saleOpen() end, 6)
        local gain = cash() - cashBefore
        if r == "OK" then
            counts.sold += 1
            if gain > 0 then counts.earned += gain end
            log("sold", d.id, "ได้เงิน", gain)
            return "SOLD"
        end
        return "TIMEOUT"
    end

    -- ===== วางแผนซื้อ =====
    -- ซื้อตามลำดับความคุ้ม: ชนิดละไม่เกิน 3 (นับรวมยาที่แพ็คแล้ว) และต้องเหลือเงินพอซื้อถุงของยาตัวนั้นด้วย
    local function buyPlan(inv)
        local budget = cash()
        local plan = {}
        for _, d in ipairs(selectedDrugs()) do
            local held = (inv.drug[d.id] or 0) + (inv.packed[d.id] or 0)
            local cap = MAXHOLD - held
            local seen = stockSeen[d.id]
            local soldOut = seen and seen.n == 0 and os.clock() - seen.t < RESTOCK
            if cap > 0 and not soldOut then
                local bagHave = math.max(0, (inv.bag[d.bag] or 0) - (inv.drug[d.id] or 0))
                -- [BAG-PICK] ถุงชนิดนี้ไม่ได้เลือก = ซื้อยาได้เท่าจำนวนถุงที่มีเหลือเท่านั้น
                local limit = bagOn(d.bag) and cap or math.min(cap, bagHave)
                local qty = 0
                for k = 1, limit do
                    local cost = d.price + ((k > bagHave) and (BAGPRICE[d.bag] or 150) or 0)
                    if budget >= cost then budget -= cost qty += 1 else break end
                end
                if qty > 0 then plan[#plan + 1] = { d = d, qty = qty } end
            end
        end
        return #plan > 0 and plan or nil
    end
    -- ถุงที่ต้องซื้อเพิ่ม = (ยาที่ถืออยู่ยังไม่แพ็ค + ยาที่กำลังจะซื้อรอบนี้ตามแผน) - ถุงที่มีอยู่ (แยกตามชนิดถุง)
    local function bagNeeds(inv, plan)
        local demand = {}
        for _, d in ipairs(DRUGS) do
            local want = inv.drug[d.id] or 0
            for _, it in ipairs(plan or {}) do
                if it.d == d then want += it.qty end
            end
            if want > 0 then demand[d.bag] = (demand[d.bag] or 0) + want end
        end
        local need = {}
        for bag, n in pairs(demand) do
            local lack = n - (inv.bag[bag] or 0)
            if lack > 0 and bagOn(bag) then need[bag] = lack end -- [BAG-PICK] ไม่ซื้อถุงชนิดที่ไม่ได้เลือก
        end
        return need
    end
    -- มียาที่แพ็คได้ทันทีหรือไม่ (มีทั้งยาและถุงของยาชนิดนั้น)
    local function packableNow(inv)
        for _, d in ipairs(DRUGS) do
            if math.min(inv.drug[d.id] or 0, inv.bag[d.bag] or 0) > 0 then return true end
        end
        return false
    end

    -- ===== ลูปหลัก =====
    conns[#conns + 1] = PPS.PromptTriggered:Connect(function(_, who) if who == lp then triggered += 1 end end)
    local api = {}
    function api.status() return statusText end
    function api.counts() return counts end
    function api.stop()
        running = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        pcall(RVXM.markClear)
        pcall(NavAssist.clear)
        pcall(NavAssist.destroy)
        runSet(false)
        pcall(stopMoving)
    end
    -- ลำดับงาน: 1) ซื้อถุง (ถุงมี 3 แบบตามชนิดยา) > 2) ซื้อยา > 3) แพ็ค > 4) ขาย (มินิเกมเล่นอัตโนมัติ) แล้ววนซ้ำ
    local function cycle()
        -- ปิดหน้าต่างที่ค้างอยู่ก่อน (เปิดหน้าต่างอยู่ตัวละครจะเดินไม่ได้)
        for _, nm in ipairs({ "DrugShop", "BagShop", "PackingUI" }) do
            if guiOpen(nm) then closeGui(nm) end
        end
        local inv = scanInv()
        local sel = selectedDrugs()
        if #sel == 0 then statusText = "ยังไม่ได้เลือกยา" return "IDLE" end

        local packedTotal = sumOf(inv.packed)
        -- ขั้น 4: มียาแพ็คแล้ว + มีลูกค้า -> ไปขาย (เจอมินิเกมแล้วตัวเฝ้ากดให้ทันที)
        if packedTotal > 0 then
            local cust = findCustomer()
            if cust then return sellStep(cust) end
        end
        -- ขั้น 3: มียาที่ยังไม่แพ็ค -> ให้ถุงครบก่อน แล้วไปแพ็ค
        -- [BAG-PICK] ข้ามขั้นนี้ถ้ายาที่ค้างอยู่ไม่มีถุงให้แพ็คและไม่ได้เลือกซื้อถุงชนิดนั้น (ไม่ให้ติดวนอยู่ที่จุดแพ็ค)
        if sumOf(inv.drug) > 0 and (packableNow(inv) or next(bagNeeds(inv, nil)) ~= nil) then
            local need = bagNeeds(inv, nil)
            if next(need) ~= nil then
                local total = 0
                for b, n in pairs(need) do total += (BAGPRICE[b] or 150) * n end
                if cash() < total then statusText = "เงินไม่พอซื้อถุง (ต้องใช้ " .. total .. ")" return "POOR" end
                statusText = "ขั้น 1/4: ซื้อถุงให้ครบก่อนแพ็ค"
                local r = buyBags(need)
                if r ~= "OK" then return r end
            end
            statusText = "ขั้น 3/4: แพ็คยา"
            return packAll()
        end
        -- ขั้น 1-2: ซื้อถุงก่อน แล้วค่อยซื้อยา
        local plan = buyPlan(inv)
        if plan then
            local need = bagNeeds(inv, plan)
            if next(need) ~= nil then
                statusText = "ขั้น 1/4: ซื้อถุง"
                local r = buyBags(need)
                if r ~= "OK" then return r end
            end
            statusText = "ขั้น 2/4: ซื้อยา"
            return buyDrugs(plan)
        end
        -- ไม่มีอะไรให้เตรียม: รอลูกค้า / รอสต็อกร้านรีสต็อก
        if packedTotal > 0 then
            statusText = string.format("รอลูกค้า (ถือยาแพ็คแล้ว %d ชิ้น) ลูกค้าเกิดเป็นระยะ", packedTotal)
        else
            local oldest = nil
            for _, d in ipairs(sel) do
                local s0 = stockSeen[d.id]
                if s0 and s0.n == 0 then oldest = math.min(oldest or math.huge, RESTOCK - (os.clock() - s0.t)) end
            end
            if oldest then statusText = string.format("สต็อกร้านหมด รอรีสต็อกอีก ~%d วิ", math.max(0, math.floor(oldest)))
            else
                local anyBag = false
                for _, d in ipairs(sel) do if bagOn(d.bag) or (inv.bag[d.bag] or 0) > 0 then anyBag = true end end
                if anyBag then statusText = "เงินไม่พอซื้อยา/ไม่มีของให้ทำ"
                else statusText = "ถุงที่เลือกไม่ตรงกับยาที่เลือก (เขียวเหลือง=ถุงใหญ่ ผงไอซ์=ถุงเล็ก ยาบ้า=ถุงกลาง)" end
            end
        end
        return "IDLE"
    end
    task.spawn(function()
        local fails = 0
        while running do
            if not alive() then
                if statusText ~= "หยุดทำงาน" then
                    statusText = "หยุดทำงาน"
                    runSet(false)
                    for _, nm in ipairs({ "DrugShop", "BagShop", "PackingUI" }) do pcall(closeGui, nm) end
                end
                task.wait(0.3)
            elseif deps.otherBusy and deps.otherBusy() then
                statusText = "รอให้ระบบฟาร์มอื่นปิดก่อน (ช่าง ก่อสร้าง)"
                task.wait(1)
            elseif not getChar() then
                statusText = "รอตัวละคร"
                task.wait(1)
            else
                local ok, r = pcall(cycle)
                if not ok then log("error", tostring(r)) r = "ERR" end
                if r == "FAIL" then
                    task.wait(0.5) -- runSale จัดการนับพลาด/แจ้งเตือน/ปิดออโต้ไปแล้ว
                elseif r == "OK" or r == "SOLD" then
                    fails = 0
                    task.wait(0.4)
                elseif r == "WALKFAIL" or r == "NOUI" or r == "NOBUY" or r == "NOPACK" or r == "ERR" or r == "TIMEOUT" then
                    fails += 1
                    log("fail", r, fails)
                    if fails >= 5 then statusText = "ไม่สำเร็จติดกัน " .. fails .. " ครั้ง (" .. r .. ") รอสักครู่" task.wait(8) fails = 0 else task.wait(1.5) end
                else
                    task.wait(2) -- IDLE / POOR / NOITEM / STOP
                end
            end
        end
    end)
    return api
end

-- ส่อง "งานขายยา" ในแท็บ ออโต้ฟาร์ม (ไม่สร้างแท็บใหม่)
local function BuildDrugSection(Tab, Notify, runEng, switches)
    local function note(t, m) if Notify then pcall(Notify, t, m) end end
    switches.DrugFarm = false
    switches.DrugGY, switches.DrugIce, switches.DrugMad = true, true, true
    switches.BagBig, switches.BagMid, switches.BagSmall = true, true, true
    local DrugToggle
    local okE, eng = pcall(CreateDrugEngine, {
        on = function(k) return switches[k] == true end,
        turnOff = function()
            switches.DrugFarm = false
            if DrugToggle then pcall(function() DrugToggle:Set(false) end) end
        end,
        otherBusy = function()
            return switches.MechFarm == true or switches.ConstFarm == true or switches.TrashDig == true or switches.CleanFarm == true or switches.MixueFarm == true
        end,
        notify = Notify,
        run = runEng,
    })
    if not okE then
        warn("[RVX] DrugEngine error:", eng)
        Tab:Section({ Title = "งานขายยา" })
        Tab:Paragraph({ Title = "ไม่สามารถเริ่มระบบงานขายยาอัตโนมัติได้", Desc = tostring(eng) })
        return function() end
    end
    Tab:Section({ Title = "งานขายยา" })
    DrugToggle = Tab:Toggle({
        Title = "งานขายยาอัตโนมัติ",
        Desc = "ลำดับ: 1) ซื้อถุง 2) ซื้อยา 3) แพ็ค 4) เดินไปขายลูกค้า แล้ววนซ้ำเอง / พอมินิเกมขึ้นจะกดกล่องที่เรืองแสงให้ทันที (มีตัวเฝ้าตลอด ไม่ปล่อยนิ่ง) / ถ้าขายพลาดจะหยุดทันที",
        Value = false,
        Callback = function(v)
            switches.DrugFarm = v
            if v then note("งานขายยาอัตโนมัติ", "เริ่มงานขายยา") end
        end,
    })
    local DRUG_MAP = { ["เขียวเหลือง"] = "DrugGY", ["ผงไอซ์"] = "DrugIce", ["ยาบ้า"] = "DrugMad" }
    Tab:Dropdown({
        Title = "ยาที่จะทำ",
        Desc = "เลือกได้หลายชนิด (ถือได้ชนิดละ 3 ชิ้น) / ถุงที่ซื้อให้ตามชนิดยา: เขียวเหลือง=ถุงใหญ่ ผงไอซ์=ถุงเล็ก ยาบ้า=ถุงกลาง / ลำดับที่ซื้อ: เขียวเหลือง > ผงไอซ์ > ยาบ้า",
        Values = { "เขียวเหลือง", "ผงไอซ์", "ยาบ้า" },
        Value = { "เขียวเหลือง", "ผงไอซ์", "ยาบ้า" },
        Multi = true,
        AllowNone = true,
        Callback = function(sel)
            local set = {}
            if type(sel) == "table" then
                for k, v in pairs(sel) do
                    if type(v) == "string" then set[v] = true
                    elseif type(k) == "string" and v == true then set[k] = true
                    elseif type(v) == "table" and type(v.Title) == "string" then set[v.Title] = true end
                end
            elseif type(sel) == "string" then
                set[sel] = true
            end
            for name, key in pairs(DRUG_MAP) do switches[key] = set[name] == true end
        end,
    })
    -- [BAG-PICK] เลือกชนิดถุงที่จะซื้อ (เลือกได้หลายชนิด เหมือนเลือกยา)
    local BAG_MAP = { ["ถุงใหญ่"] = "BagBig", ["ถุงกลาง"] = "BagMid", ["ถุงเล็ก"] = "BagSmall" }
    Tab:Dropdown({
        Title = "ถุงที่จะซื้อ",
        Desc = "เลือกได้หลายชนิด / ยาแต่ละตัวใช้ถุงของมันเอง: เขียวเหลือง=ถุงใหญ่ ผงไอซ์=ถุงเล็ก ยาบ้า=ถุงกลาง / ถุงที่ไม่เลือกจะไม่ซื้อเพิ่ม (ยาที่ต้องใช้ถุงนั้นจะซื้อได้เท่าถุงที่มีอยู่เท่านั้น)",
        Values = { "ถุงใหญ่", "ถุงกลาง", "ถุงเล็ก" },
        Value = { "ถุงใหญ่", "ถุงกลาง", "ถุงเล็ก" },
        Multi = true,
        AllowNone = true,
        Callback = function(sel)
            local set = {}
            if type(sel) == "table" then
                for k, v in pairs(sel) do
                    if type(v) == "string" then set[v] = true
                    elseif type(k) == "string" and v == true then set[k] = true
                    elseif type(v) == "table" and type(v.Title) == "string" then set[v.Title] = true end
                end
            elseif type(sel) == "string" then
                set[sel] = true
            end
            for name, key in pairs(BAG_MAP) do switches[key] = set[name] == true end
        end,
    })
    local para = Tab:Paragraph({ Title = "สถานะงานขายยา", Desc = "หยุดทำงาน" })
    local alive = true
    task.spawn(function()
        while alive and not Module.Dead do
            pcall(function()
                local c = eng.counts()
                para:SetDesc(string.format("%s\nซื้อถุง %d | ซื้อยา %d | แพ็ค %d | ขายแล้ว %d ครั้ง | ได้เงิน %d | พลาด %d",
                    eng.status(), c.bags, c.bought, c.packed, c.sold, c.earned, c.fails))
            end)
            task.wait(0.5)
        end
    end)
    return function()
        alive = false
        pcall(eng.stop)
    end
end

-- ============================================================
-- [CLEAN-AUTO] ออโต้งานกวาดขยะ (งานทำความสะอาด: Workspace.Job.ทำความสะอาด.DirtySpot)
-- เดินไปจุดสกปรกที่ว่าง -> กดค้าง prompt "sweep floor" -> เล่นมินิเกมกวาด (ลากกวาดทั้งพื้นที่) -> ไปจุดถัดไป วนซ้ำเอง
-- ทำผ่าน prompt / การลากบนหน้าจอเหมือนผู้เล่นเท่านั้น ไม่เรียกรีโมตของเกมเอง
-- ล็อกไฟล์: clean_auto_log.txt
-- ============================================================
local function CreateCleanEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local PathfindingService = game:GetService("PathfindingService")
    local GuiService = game:GetService("GuiService")
    local okV, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
    if not okV then VIM = nil end
    local lp = Players.LocalPlayer
    local on, runEng = deps.on, deps.run

    local LOG = "clean_auto_log.txt"
    pcall(function() if writefile then writefile(LOG, "") end end)
    local function log(...)
        local parts = { string.format("[%.1f]", os.clock()) }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        if appendfile then pcall(appendfile, LOG, table.concat(parts, " ") .. "\n") end
    end

    local running = true
    local statusText = "หยุดทำงาน"
    local counts = { done = 0, fails = 0, earned = 0 }
    local conns = {}
    local triggered = 0
    local ev = { mini = 0, done = 0, paid = 0, bar = -1e9, notif = "" }
    local lastTry = setmetatable({}, { __mode = "k" })
    local cache = { at = -1e9, list = {} }
    local playing = false

    local function alive() return running and on("CleanFarm") end

    local function waitFor(cond, timeout)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if not alive() then return false end
            if cond() then return true end
            task.wait(0.05)
        end
        return false
    end
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end
    local function flatDist(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Attachment") then return inst.WorldPosition end
        if inst:IsA("Model") then return inst:GetPivot().Position end
    end
    local function promptPos(p) return posOf(p.Parent) or posOf(p:FindFirstAncestorOfClass("Model")) end
    local function stopMoving()
        local h, r = getChar()
        if h and r then pcall(function() h:MoveTo(r.Position) end) end
    end
    local function runSet(v) if runEng and runEng.SetRun then pcall(runEng.SetRun, v) end end

    local RADII = { 2, 1.2, 3 }
    local function navigate(goal, inRange, timeout)
        local t0, attempt = os.clock(), 0
        while alive() and os.clock() - t0 < timeout do
            local hum, root = getChar()
            if not hum then return false end
            if inRange(root.Position) then return true end
            attempt += 1
            pcall(function() hum.AutoJumpEnabled = true end)
            local path = PathfindingService:CreatePath({
                AgentRadius = RADII[(attempt - 1) % #RADII + 1], AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4,
            })
            local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
            if ok and path.Status == Enum.PathStatus.Success then
                local blocked = false
                local bc = path.Blocked:Connect(function() blocked = true end)
                local wps = path:GetWaypoints()
                for i = 2, #wps do
                    if not alive() or blocked then break end
                    local wp = wps[i]
                    if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wp.Position)
                    local tw, lastP, lastT = os.clock(), root.Position, os.clock()
                    while alive() and not blocked and os.clock() - tw < 3 do
                        local _, r = getChar()
                        if not r then break end
                        runSet(flatDist(r.Position, goal) > 15)
                        if inRange(r.Position) then bc:Disconnect(); runSet(false); return true end
                        if flatDist(r.Position, wp.Position) <= 2.5 then break end
                        if os.clock() - lastT > 0.5 then
                            if flatDist(r.Position, lastP) < 0.3 then hum.Jump = true; break end
                            lastP, lastT = r.Position, os.clock()
                        end
                        task.wait(0.05)
                    end
                end
                bc:Disconnect()
            else
                hum:MoveTo(goal)
                task.wait(1)
            end
        end
        runSet(false)
        local _, root = getChar()
        return root ~= nil and inRange(root.Position)
    end

    -- [NAV-PRO] ระบบนำทางใหม่ก่อน ล้มเหลวค่อยใช้ระบบเดิม / ไม่ทะลุ
    local navigateLegacyT = navigate
    navigate = function(goal, inRange, timeout)
        if RVXNAV.Enabled then
            local tS = os.clock()
            local rN = RVXNAV.go({
                goal = goal, tol = 2, timeout = timeout * 0.75, isDone = inRange,
                alive = alive, getChar = getChar, log = log, stop = stopMoving,
            })
            runSet(false)
            if rN == true then return true end
            if not alive() then return false end
            local _, rr = getChar()
            if rr and inRange(rr.Position) then return true end
            timeout = math.max(5, timeout - (os.clock() - tS))
        end
        return navigateLegacyT(goal, inRange, timeout)
    end


    -- [NAV-SHOW] ให้เส้นทางที่คำนวณได้แสดงบนจอ (ตามสวิตช์ "แสดงเส้นทางล่วงหน้า" ในแท็บตั้งค่า)
    -- เดิมเอนจินนี้ใช้ navigate ของตัวเองที่ไม่ได้ผูกกับตัวแสดงเส้นทาง จึงไม่เห็นเส้นเลย
    local NAShow = CreateNavAssist({
        alive = alive, getChar = getChar, log = function() end,
        sprint = function() end, autoJump = function() end,
        stop = function() pcall(stopMoving) end,
    })
    local navRawShow = navigate
    navigate = function(goal, inRange, timeout)
        local _, root0 = getChar()
        local show = NavOpts.ShowPath and root0 ~= nil
        if show then pcall(function() NAShow.clear(); NAShow.preview(root0, goal) end) end
        local res = navRawShow(goal, inRange, timeout)
        if show then pcall(function() NAShow.clear() end) end
        return res
    end
    -- ===== จุดสกปรก =====
    local function rescan(force)
        if not force and os.clock() - cache.at < 8 then return end
        cache.at = os.clock()
        local list = {}
        local j = workspace:FindFirstChild("Job")
        local root = j and j:FindFirstChild("ทำความสะอาด")
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("ProximityPrompt") then list[#list + 1] = d end
            end
        end
        cache.list = list
    end
    local function nearest()
        local _, root = getChar()
        if not root then return nil end
        local best, bd, now = nil, math.huge, os.clock()
        for _, p in ipairs(cache.list) do
            if p.Parent and p.Enabled and (lastTry[p] or 0) < now then
                local pos = promptPos(p)
                if pos then
                    local d = (root.Position - pos).Magnitude
                    if d < bd then best, bd = { prompt = p, pos = pos }, d end
                end
            end
        end
        return best
    end
    local function walkTo(s)
        local p = s.prompt
        local range = p.MaxActivationDistance
        local function inRange(pos) return (pos - s.pos).Magnitude <= math.max(2, range - 1) or not p.Enabled end
        local _, r0 = getChar()
        if not r0 then return false end
        statusText = "กำลังเดินไปจุดกวาด"
        local goal = s.pos
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { lp.Character }
        local hit = workspace:Raycast(s.pos + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), rp)
        if hit then goal = hit.Position + Vector3.new(0, 3, 0) end
        local ok = navigate(goal, inRange, 45)
        stopMoving()
        return ok and p.Enabled
    end
    -- กดค้างตามเวลาจริงของเกม (ไม่ลดเวลา)
    local function holdPrompt(p)
        local before = triggered
        pcall(function() p.RequiresLineOfSight = false end)
        local holdT = tonumber(p.HoldDuration) or 5
        p:InputHoldBegin()
        local t0 = os.clock()
        while alive() and os.clock() - t0 < holdT + 0.25 do task.wait(0.05) end
        p:InputHoldEnd()
        if waitFor(function() return triggered > before end, 1.5) then return true end
        if fireproximityprompt then
            pcall(fireproximityprompt, p)
            return waitFor(function() return triggered > before end, 1.5)
        end
        return false
    end

    -- ===== มินิเกมกวาด (ลากกวาดทั้งพื้นที่ เหมือนมินิเกมเช็ดกระจก) =====
    local function fire(signal)
        if not getconnections then return false end
        local n = 0
        for _, c in ipairs(getconnections(signal)) do
            pcall(function() c:Fire() end)
            n += 1
        end
        return n > 0
    end
    local function moveMouse(x, y)
        if VIM then
            local ok = pcall(function() VIM:SendMouseMoveEvent(x, y, game) end)
            if ok then return true end
        end
        if mousemoveabs then return pcall(mousemoveabs, x, y) end
        return false
    end
    local function tri(p) -- คลื่นสามเหลี่ยม 0..1
        p = p % 1
        return p < 0.5 and p * 2 or (2 - p * 2)
    end
    local FOCUS = {
        { 0.00, 1.00, 0.00, 0.14 }, { 0.00, 1.00, 0.86, 1.00 },
        { 0.00, 0.14, 0.00, 1.00 }, { 0.86, 1.00, 0.00, 1.00 },
        { 0.25, 0.75, 0.00, 0.07 },
    }
    local function sweepFrame()
        local pg = lp:FindFirstChild("PlayerGui")
        local g = pg and pg:FindFirstChild("MiniGameUI")
        if not (g and g.Enabled) then return nil end
        for _, n in ipairs({ "SweepFrame", "Sweep" }) do
            local f = g:FindFirstChild(n)
            if f and f:IsA("GuiObject") and f.Visible and f.AbsoluteSize.X > 50 and f.AbsoluteSize.Y > 50 then
                return f, g
            end
        end
        return nil
    end
    local function playSweep()
        local f, g = sweepFrame()
        if not f then return false, "ไม่พบหน้ามินิเกมกวาด" end
        log("sweep", "เปิดมินิเกม", f.Name)
        task.wait(0.6)
        local catcher = f:FindFirstChild("_InputCatcher", true)
        local floor = f:FindFirstChild("FloorBg", true) or (catcher and catcher.Parent) or f
        local fill = g:FindFirstChild("ProgressFill", true)
        local pcInset = GuiService:GetGuiInset()
        local useTouch = RVXM.IS_MOBILE and RVXM.hasTouchVIM(VIM)
        local touchOn, lx, ly = false, 0, 0
        local function touch(st, x, y) return pcall(function() VIM:SendTouchEvent(1, st, x, y) end) end
        local function releaseTouch()
            if touchOn then touchOn = false; touch(2, lx, ly) end
        end
        local doneBefore = ev.done
        local failMsg
        local t0, lastProg, lastProgT = os.clock(), 0, os.clock()
        log("sweep", "เริ่มกวาด", useTouch and "touch" or "mouse", "mobile", tostring(RVXM.IS_MOBILE), "fill", tostring(fill ~= nil), "catcher", tostring(catcher ~= nil))
        if catcher then fire(catcher.MouseButton1Down) end
        while alive() and os.clock() - t0 < 45 and ev.done <= doneBefore and f.Parent and f.Visible and g.Enabled do
            local pos, size = floor.AbsolutePosition, floor.AbsoluteSize
            local t = os.clock() - t0
            -- กวาดเต็มพื้นที่ 0..100% แถวต่อแถว / ถ้าหลอดค้างจะไล่กวาดขอบและมุมซ้ำจนครบ
            local fx, fy
            if os.clock() - lastProgT > 1.2 and lastProg > 0.05 then
                local z = FOCUS[(math.floor(t / 0.8) % #FOCUS) + 1]
                fx = z[1] + (z[2] - z[1]) * tri(t * 2.4)
                fy = z[3] + (z[4] - z[3]) * tri(t * 3.3)
            else
                fx = tri(t * 1.6)
                fy = tri(t * 0.2)
            end
            local x = pos.X + size.X * math.clamp(fx, 0.004, 0.996)
            local y = pos.Y + size.Y * math.clamp(fy, 0.004, 0.996)
            if RVXM.IS_MOBILE then
                local vp = RVXM.viewport()
                y = y + RVXM.offY(floor)
                x, y = math.clamp(x, 1, math.max(2, vp.X - 1)), math.clamp(y, 1, math.max(2, vp.Y - 1))
            else
                y = y + pcInset.Y
            end
            if useTouch then
                lx, ly = x, y
                if touchOn then touch(1, x, y) else touchOn = true; touch(0, x, y) end
            elseif not moveMouse(x, y) then
                failMsg = "ไม่สามารถจำลองเมาส์ได้ (VIM หรือ mousemoveabs ไม่รองรับ)"
                break
            end
            if fill then
                local prog = fill.Size.X.Scale
                if prog > lastProg + 0.01 then lastProg, lastProgT = prog, os.clock() end
                if prog >= 0.99 then break end
                local stall = os.clock() - lastProgT
                if useTouch and stall > 2.5 and lastProg < 0.05 then
                    releaseTouch()
                    useTouch = false
                    lastProgT = os.clock()
                    log("sweep", "touch ไม่ถูกนับ -> ลองเมาส์")
                elseif stall > (lastProg < 0.05 and 5 or 14) then
                    failMsg = "การกวาดไม่ตอบสนอง (เกมไม่รับอินพุตจำลอง)"
                    break
                end
            end
            if (t % 1) < 0.05 and catcher then fire(catcher.MouseButton1Down) end
            task.wait(0.03)
        end
        releaseTouch()
        if catcher then fire(catcher.MouseButton1Up) end
        if failMsg then return false, failMsg end
        return true
    end
    local function runPlay()
        if playing then return false, "กำลังเล่นอยู่" end
        playing = true
        local ok, a, b = pcall(playSweep)
        playing = false
        if not ok then log("sweep", "error", a); return false, tostring(a) end
        return a, b
    end
    -- ตัวเฝ้า: หน้ามินิเกมกวาดเปิดเมื่อไหร่ เล่นทันที
    task.spawn(function()
        while running do
            if on("CleanFarm") and not playing and sweepFrame() and not (deps.otherBusy and deps.otherBusy()) then
                local ok = runPlay()
                task.wait(ok and 0.5 or 1.5)
            end
            task.wait(0.05)
        end
    end)

    -- ===== ทำ 1 จุด =====
    local function doSpot()
        rescan(false)
        local s = nearest()
        if not s then return false, "NONE" end
        local p = s.prompt
        if not walkTo(s) then
            lastTry[p] = os.clock() + 20
            return false, "เดินไปไม่ถึงจุดกวาด"
        end
        local b0 = { done = ev.done, paid = ev.paid }
        statusText = "กำลังกดกวาดพื้น"
        if not holdPrompt(p) then
            lastTry[p] = os.clock() + 20
            return false, "กดกวาดไม่ติด"
        end
        lastTry[p] = os.clock() + 8
        statusText = "รอมินิเกมกวาด"
        local started = false
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 30 do
            if playing or sweepFrame() then started = true break end
            if ev.done > b0.done or ev.paid > b0.paid then break end
            task.wait(0.05)
        end
        if started then
            statusText = "กำลังกวาดพื้น"
            waitFor(function() return not playing and not sweepFrame() end, 60)
            statusText = "รอเกมรับผลการกวาด"
            waitFor(function() return ev.done > b0.done or ev.paid > b0.paid end, 12)
        end
        if not (started or ev.done > b0.done or ev.paid > b0.paid) then
            lastTry[p] = os.clock() + 25
            return false, "กดแล้วเกมไม่เริ่มมินิเกมกวาด" .. (ev.notif ~= "" and (" (" .. ev.notif .. ")") or "")
        end
        lastTry[p] = os.clock() + 15
        counts.done += 1
        log("spot", "กวาดเสร็จ รวม", counts.done)
        task.wait(0.35)
        return true
    end

    -- ===== ผูกเหตุการณ์ของเกม =====
    local function hookEvents()
        local job = RS:WaitForChild("Job", 10)
        if not job then log("hook", "ไม่พบ Job") return end
        local function hookFolder(folder, isClean)
            for _, r in ipairs(folder:GetChildren()) do
                if r:IsA("RemoteEvent") then
                    conns[#conns + 1] = r.OnClientEvent:Connect(function(...)
                        local first = ...
                        local a = {}
                        for i = 1, select("#", ...) do a[i] = tostring((select(i, ...))) end
                        log("remote<-", folder.Name .. "." .. r.Name, table.concat(a, ", "))
                        local n = r.Name
                        if n == "MiniGame" then ev.mini += 1
                        elseif n == "MiniGameDone" then ev.done += 1
                        elseif isClean and n == "GivePay" then
                            ev.paid += 1
                            local amt = tonumber(first)
                            if amt then counts.earned += amt end
                        elseif isClean and n == "LoadBar" then ev.bar = os.clock()
                        elseif isClean and n == "ShowNotif" then ev.notif = tostring(first) end
                    end)
                end
            end
        end
        local cl = job:WaitForChild("Cleaning", 10)
        if cl then hookFolder(cl, true) else log("hook", "ไม่พบ Job.Cleaning") end
        -- มินิเกมบางตัวของเกมส่งสัญญาณผ่านโฟลเดอร์ก่อสร้าง จึงฟังไว้ด้วย (นับแค่เริ่ม/จบ)
        local cons = job:FindFirstChild("Construction")
        if cons then
            for _, nm in ipairs({ "MiniGame", "MiniGameDone" }) do
                local r = cons:FindFirstChild(nm)
                if r and r:IsA("RemoteEvent") then
                    conns[#conns + 1] = r.OnClientEvent:Connect(function(...)
                        log("remote<-", "Construction." .. nm, tostring((...)))
                        if nm == "MiniGame" then ev.mini += 1 else ev.done += 1 end
                    end)
                end
            end
        end
    end
    conns[#conns + 1] = PPS.PromptTriggered:Connect(function(_, who) if who == lp then triggered += 1 end end)
    task.spawn(function() pcall(hookEvents) end)

    -- ===== ลูปหลัก =====
    local api = {}
    function api.status() return statusText end
    function api.counts() return counts end
    function api.stop()
        running = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        runSet(false)
        pcall(stopMoving)
    end
    task.spawn(function()
        local fails = 0
        while running do
            if not alive() then
                if statusText ~= "หยุดทำงาน" then statusText = "หยุดทำงาน"; runSet(false) end
                task.wait(0.3)
            elseif deps.otherBusy and deps.otherBusy() then
                statusText = "รอให้ระบบอัตโนมัติอื่นทำงานเสร็จ (ช่าง ก่อสร้าง ขายยา คุ้ยขยะ)"
                task.wait(1)
            elseif not getChar() then
                statusText = "รอตัวละคร"
                task.wait(1)
            else
                local ok, why = doSpot()
                if ok then
                    fails = 0
                elseif why == "NONE" then
                    rescan(true)
                    statusText = "รอจุดกวาดว่าง"
                    task.wait(2)
                else
                    fails += 1; counts.fails += 1
                    statusText = "กวาดไม่สำเร็จ: " .. tostring(why)
                    log("auto", "กวาดพลาด", why, "ครั้งที่", fails)
                    task.wait(0.5)
                end
                if fails >= 8 then
                    statusText = "ไม่สำเร็จหลายครั้ง รอสักครู่แล้วดำเนินการต่อ"
                    fails = 0
                    task.wait(3)
                end
            end
        end
    end)
    return api
end

local function BuildCleanSection(Tab, Notify, runEng, switches)
    local function note(t, m) if Notify then pcall(Notify, t, m) end end
    switches.CleanFarm = false
    local CleanToggle
    local okE, eng = pcall(CreateCleanEngine, {
        on = function(k) return switches[k] == true end,
        turnOff = function()
            switches.CleanFarm = false
            if CleanToggle then pcall(function() CleanToggle:Set(false) end) end
        end,
        otherBusy = function()
            return switches.MechFarm == true or switches.ConstFarm == true or switches.DrugFarm == true or switches.TrashDig == true or switches.MixueFarm == true
        end,
        notify = Notify,
        run = runEng,
    })
    if not okE then
        warn("[RVX] CleanEngine error:", eng)
        Tab:Section({ Title = "งานกวาดขยะ" })
        Tab:Paragraph({ Title = "ไม่สามารถเริ่มระบบงานกวาดขยะอัตโนมัติได้", Desc = tostring(eng) })
        return function() end
    end
    Tab:Section({ Title = "งานกวาดขยะ" })
    CleanToggle = Tab:Toggle({
        Title = "กวาดขยะอัตโนมัติ",
        Desc = "เดินไปจุดสกปรกที่ว่างที่ใกล้ที่สุด กดกวาดพื้น เล่นมินิเกมกวาดให้ แล้วไปจุดถัดไปวนซ้ำเอง / รองรับทั้งคอมพิวเตอร์และมือถือ",
        Value = false,
        Callback = function(v)
            switches.CleanFarm = v
            if v then note("กวาดขยะอัตโนมัติ", "เริ่มงานกวาดขยะ") end
        end,
    })
    local para = Tab:Paragraph({ Title = "สถานะงานกวาดขยะ", Desc = "หยุดทำงาน" })
    local alive = true
    task.spawn(function()
        while alive and not Module.Dead do
            pcall(function()
                local c = eng.counts()
                para:SetDesc(string.format("%s\nกวาดแล้ว %d จุด | ได้เงิน %d | พลาด %d", eng.status(), c.done, c.earned, c.fails))
            end)
            task.wait(0.5)
        end
    end)
    return function()
        alive = false
        pcall(eng.stop)
    end
end

-- ============================================================
-- [MIXUE] งานร้านไอติม/เครื่องดื่ม Mixue (CreateMixueEngine / BuildMixueSection)
-- ย้ายมาจากสคริปต์ Mixue แยก: เดินไปรับออเดอร์ ทำตามเมนู (หยิบโคน/แก้ว กดไอติม ตักไข่มุก/ผลไม้ กดน้ำ) แล้วเสิร์ฟลูกค้า วนซ้ำเอง
-- ใช้ switches.MixueFarm เป็นสวิตช์หลัก / ไม่มีหน้าต่างคอนโซลแยกแล้ว ดูสถานะที่แท็บ ออโต้ฟาร์ม
-- ไม่พบ ReplicatedStorage.Job.Mixue จะไม่ทำให้ระบบอื่นพัง (แสดงสถานะว่าไม่พบงาน)
-- ============================================================
local function CreateMixueEngine(deps)
    local Players = game:GetService("Players")
    local RS = game:GetService("ReplicatedStorage")
    local PPS = game:GetService("ProximityPromptService")
    local lp = Players.LocalPlayer
    local on, runEng = deps.on, deps.run

    local STATIONS = {
        Cone = { stand = Vector3.new(2419.5, 3.5, -987.7) },
        Cup = { stand = Vector3.new(2419.5, 3.5, -986.6) },
        Vanilla1 = { stand = Vector3.new(2419.5, 3.5, -1000.9) },
        Vanilla2 = { stand = Vector3.new(2419.5, 3.5, -998.7) },
        Choco = { stand = Vector3.new(2419.5, 3.5, -996.5) },
        TapLemon = { stand = Vector3.new(2419.5, 3.5, -994.1) },
        TapMilkTea = { stand = Vector3.new(2419.5, 3.5, -992.1) },
        TapFruit = { stand = Vector3.new(2419.5, 3.5, -990.3) },
        Pearl = { stand = Vector3.new(2419.5, 3.5, -984.7) },
        FruitLemon = { stand = Vector3.new(2419.5, 3.5, -983.1) },
        FruitOrange = { stand = Vector3.new(2419.5, 3.5, -981.6) },
        FruitStrawberry = { stand = Vector3.new(2419.5, 3.5, -980.3) },
    }
    local MENUS = {
        cone_vanilla = { name = "ไอติมโคนวานิลลา", steps = { "cone", "ice_vanilla", "serve" } },
        cone_choco = { name = "ไอติมโคนช็อกโกแลต", steps = { "cone", "ice_choco", "serve" } },
        cup_vanilla = { name = "ไอติมถ้วยวานิลลาไข่มุก", steps = { "cup", "ice_vanilla", "pearl", "serve" } },
        cup_choco = { name = "ไอติมถ้วยช็อกโกแลตไข่มุก", steps = { "cup", "ice_choco", "pearl", "serve" } },
        lemon = { name = "น้ำมะนาว", steps = { "cup", "fruit_lemon", "tap_lemon", "serve" } },
        milktea = { name = "ชานมไข่มุก", steps = { "cup", "pearl", "tap_milktea", "serve" } },
        orange = { name = "น้ำส้ม", steps = { "cup", "fruit_orange", "tap_fruit", "serve" } },
        strawberry = { name = "น้ำสตรอว์เบอร์รี่", steps = { "cup", "fruit_strawberry", "tap_fruit", "serve" } },
    }
    local STEPS_DEF = {
        cone = { kind = "pick", station = "Cone", label = "หยิบโคน" },
        cup = { kind = "pick", station = "Cup", label = "หยิบแก้ว" },
        ice_vanilla = { kind = "icecream", station = "Vanilla1", label = "กดไอติมวานิลลา" },
        ice_choco = { kind = "icecream", station = "Choco", label = "กดไอติมช็อกโกแลต" },
        pearl = { kind = "topping", station = "Pearl", label = "ตักไข่มุก", count = 3 },
        fruit_lemon = { kind = "topping", station = "FruitLemon", label = "ใส่มะนาว", count = 2 },
        fruit_orange = { kind = "topping", station = "FruitOrange", label = "ใส่ส้ม", count = 2 },
        fruit_strawberry = { kind = "topping", station = "FruitStrawberry", label = "ใส่สตรอว์เบอร์รี่", count = 3 },
        tap_lemon = { kind = "tap", station = "TapLemon", label = "กดน้ำมะนาว" },
        tap_milktea = { kind = "tap", station = "TapMilkTea", label = "กดชานม" },
        tap_fruit = { kind = "tap", station = "TapFruit", label = "กดน้ำผลไม้" },
        serve = { kind = "serve", label = "เสิร์ฟให้ลูกค้า" },
    }
    local BEHIND_COUNTER = Vector3.new(2417.0, 3.5, -991.0)

    local running = true
    local statusText = "หยุดทำงาน"
    local conns = {}
    local counts = { served = 0, earned = 0, level = 1, exp = 0 }
    local opt = { AutoHire = true, Delay = 1.0 }
    local S = { working = false, order = nil, stepInfo = nil, token = nil }
    local remotes, ready, missing = {}, false, nil
    local usedBefore = false

    local LOG = "mixue_auto_log.txt"
    pcall(function() if writefile then writefile(LOG, "") end end)
    local function log(...)
        local parts = { string.format("[%.1f]", os.clock()) }
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        if appendfile then pcall(appendfile, LOG, table.concat(parts, " ") .. "\n") end
    end

    local function alive() return running and on("MixueFarm") end
    local function getChar()
        local c = lp.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local root = c and c:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 then return hum, root end
    end
    local function mixueWorld() local m = workspace:FindFirstChild("Mixue") return m end

    -- ===== โหลด Remote (ไม่บล็อกการสร้างเมนู) =====
    task.spawn(function()
        local job = RS:WaitForChild("Job", 10)
        local folder = job and job:WaitForChild("Mixue", 10)
        if not folder then missing = "ไม่พบ ReplicatedStorage.Job.Mixue (แมพนี้ไม่มีงาน Mixue หรือเกมอัปเดต)"; return end
        for _, n in ipairs({ "Hire", "Collect", "State", "Notify", "MiniStart", "MiniDone", "MiniInput" }) do
            remotes[n] = folder:WaitForChild(n, 10)
        end
        if not (remotes.MiniInput and remotes.MiniDone) then missing = "ไม่พบ Remote มินิเกมของ Mixue"; return end
        if remotes.State then
            conns[#conns + 1] = remotes.State.OnClientEvent:Connect(function(data)
                if type(data) ~= "table" then return end
                if data.working ~= nil then S.working = data.working end
                if data.order then
                    S.order = data.order
                    local cfg = MENUS[data.order.menuId]
                    local sn = cfg and data.order.step and cfg.steps[data.order.step]
                    S.stepInfo = sn and STEPS_DEF[sn] or nil
                else
                    S.order, S.stepInfo = nil, nil
                end
                if data.level then counts.level = data.level end
                if data.exp then counts.exp = data.exp end
            end)
        end
        if remotes.MiniStart then
            conns[#conns + 1] = remotes.MiniStart.OnClientEvent:Connect(function(token)
                S.token = token
            end)
        end
        if remotes.Notify then
            conns[#conns + 1] = remotes.Notify.OnClientEvent:Connect(function(msg, kind)
                if kind == "good" then
                    counts.served += 1
                    local cash = tostring(msg):match("%+(%d+)")
                    counts.earned += tonumber(cash) or 300
                    log("EARN", tostring(msg))
                elseif kind == "level" then
                    log("LEVEL", tostring(msg))
                else
                    log(kind or "INFO", tostring(msg))
                end
            end)
        end
        ready = true
    end)

    -- ===== ตัวช่วย =====
    local function walkTo(target, reach, timeout)
        reach, timeout = reach or 3.2, timeout or 7
        local hum, root = getChar()
        if not hum then return false end
        target = Vector3.new(target.X, root.Position.Y, target.Z)
        local t0, last, stuck = os.clock(), root.Position, 0
        hum:MoveTo(target)
        while alive() do
            local h, r = getChar()
            if not h then return false end
            local cur = r.Position
            if Vector2.new(cur.X - target.X, cur.Z - target.Z).Magnitude <= reach then return true end
            if (cur - last).Magnitude < 0.2 then
                stuck += 1
                if stuck >= 10 then h.Jump = true; h:MoveTo(target); stuck = 0 end
            else
                stuck = 0
            end
            last = cur
            if os.clock() - t0 >= timeout then return false end
            h:MoveTo(target)
            task.wait(0.1)
        end
        return false
    end

    local function triggerPrompt(p)
        if not p or not p.Parent then return false end
        pcall(function()
            p.Enabled = true
            p.RequiresLineOfSight = false
            if p.MaxActivationDistance < 25 then p.MaxActivationDistance = 25 end
        end)
        if fireproximityprompt then
            local ok = pcall(fireproximityprompt, p)
            return ok
        end
        return false
    end

    local function isServePrompt(p)
        if not (p and p:IsA("ProximityPrompt")) then return false end
        if p.Name == "ServePrompt" or p:GetAttribute("MixuePrompt") == "serve" then return true end
        local act = p.ActionText or ""
        return act:find("เสิร์ฟ") ~= nil or act:find("Serve") ~= nil
    end
    local function isTakePrompt(p)
        if not (p and p:IsA("ProximityPrompt")) then return false end
        if p.Name == "TakePrompt" or p:GetAttribute("MixuePrompt") == "take" then return true end
        local act = p.ActionText or ""
        return act:find("รับ") ~= nil or act:find("Take") ~= nil
    end
    local function customersFolder()
        local m = mixueWorld()
        return m and m:FindFirstChild("Customers")
    end

    local function findWaitingCustomer()
        local folder = customersFolder()
        if not folder then return nil end
        for _, c in ipairs(folder:GetChildren()) do
            if c:IsA("Model") and c:FindFirstChild("Head") then
                for _, d in ipairs(c:GetDescendants()) do
                    if isTakePrompt(d) and d.Enabled then return c, d end
                end
                if c:GetAttribute("State") == "waiting" then
                    for _, d in ipairs(c:GetDescendants()) do
                        if isTakePrompt(d) then return c, d end
                    end
                end
            end
        end
    end

    local function findCustomerToServe(customerId)
        local folder = customersFolder()
        if not folder then return nil end
        if customerId then
            local idNum, idStr = tonumber(customerId), tostring(customerId)
            for _, c in ipairs(folder:GetChildren()) do
                local cid = c:GetAttribute("CustomerId")
                if cid == idNum or tostring(cid) == idStr or c.Name == ("Customer_" .. idStr) then
                    for _, p in ipairs(c:GetDescendants()) do
                        if isServePrompt(p) then return c, p end
                    end
                end
            end
        end
        for _, c in ipairs(folder:GetChildren()) do
            if c:FindFirstChildOfClass("Highlight") and c:FindFirstChild("Head") then
                for _, p in ipairs(c:GetDescendants()) do
                    if isServePrompt(p) then return c, p end
                end
            end
        end
        for _, requireEnabled in ipairs({ true, false }) do
            for _, c in ipairs(folder:GetChildren()) do
                if c:IsA("Model") and c:FindFirstChild("Head") then
                    for _, d in ipairs(c:GetDescendants()) do
                        if isServePrompt(d) and (d.Enabled or not requireEnabled) then return c, d end
                    end
                end
            end
        end
    end

    local function getStationPrompt(name)
        local m = mixueWorld()
        local job = m and m:FindFirstChild("MixueJob")
        local stations = job and job:FindFirstChild("Stations")
        local st = stations and stations:FindFirstChild(name)
        if not st then return nil end
        for _, d in ipairs(st:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then return d end
        end
        return st:FindFirstChildWhichIsA("ProximityPrompt", true)
    end

    local function mixueGui(...)
        local pg = lp:FindFirstChild("PlayerGui")
        local cur = pg and pg:FindFirstChild("MixueUI")
        for _, n in ipairs({ ... }) do
            cur = cur and cur:FindFirstChild(n)
        end
        return cur
    end

    local function restoreClientState()
        pcall(function()
            local mini = mixueGui("Mini")
            if mini then
                if getconnections and mini:FindFirstChild("BackBtn") then
                    local list = getconnections(mini.BackBtn.Activated)
                    if #list > 0 and debug and debug.getupvalue then
                        local fn = list[1].Function
                        for i = 1, 10 do
                            local ok, val = pcall(debug.getupvalue, fn, i)
                            if ok and type(val) == "function" then pcall(val, false) break end
                        end
                    end
                end
                mini.Visible = false
            end
            if getgc then
                for _, v in ipairs(getgc(true)) do
                    if type(v) == "table" and rawget(v, "token") and rawget(v, "finished") ~= nil then v.finished = true end
                end
            end
            local cam = workspace.CurrentCamera
            if cam then
                cam.CameraType = Enum.CameraType.Custom
                local hum = getChar()
                if hum then cam.CameraSubject = hum end
            end
            PPS.Enabled = true
            local hud = mixueGui("HUD")
            if hud then hud.Visible = true end
        end)
    end

    local function realOrderActive()
        local inner = mixueGui("HUD", "Card", "Inner")
        if not inner then return false end
        local ticket, cancel, idle = inner:FindFirstChild("Ticket"), inner:FindFirstChild("CancelBtn"), inner:FindFirstChild("Idle")
        if ticket and ticket.Visible then return true end
        if cancel and cancel.Visible then return true end
        if idle and idle.Visible then return false end
        return false
    end

    local function syncOrderFromUI()
        if not realOrderActive() then S.order, S.stepInfo = nil, nil return end
        local inner = mixueGui("HUD", "Card", "Inner")
        local ticket = inner and inner:FindFirstChild("Ticket")
        if not (ticket and ticket.Visible) then return end
        local menuLabel = ticket:FindFirstChild("Menu")
        local menuName = menuLabel and menuLabel.Text or ""
        local matched
        for id, cfg in pairs(MENUS) do
            if cfg.name == menuName or menuName:find(cfg.name, 1, true) then matched = id break end
        end
        if not matched then return end
        local stepNum = 1
        local stepsFrame = inner:FindFirstChild("Steps")
        if stepsFrame then
            local checked = 0
            for _, child in ipairs(stepsFrame:GetChildren()) do
                if child:IsA("GuiObject") then
                    local node = child:FindFirstChild("Node")
                    local check = node and node:FindFirstChild("Check")
                    if check and check.Visible then checked += 1 end
                end
            end
            stepNum = checked + 1
        end
        local who = ticket:FindFirstChild("Who")
        local customerId = who and who.Text:match("ลูกค้า:%s*(.+)") or nil
        local cfg = MENUS[matched]
        stepNum = math.clamp(stepNum, 1, #cfg.steps)
        local stepName = cfg.steps[stepNum]
        S.order = { menuId = matched, step = stepNum, customerId = customerId }
        S.working = true
        S.stepInfo = STEPS_DEF[stepName]
    end

    local function findToken()
        if S.token then return S.token end
        if getgc then
            for _, v in ipairs(getgc(true)) do
                if type(v) == "table" and rawget(v, "token") and rawget(v, "startedAt") and not v.finished then
                    S.token = v.token
                    return S.token
                end
            end
        end
    end

    local function sleep(t) -- รอแบบหยุดได้ทันทีเมื่อปิดสวิตช์
        local t0 = os.clock()
        while os.clock() - t0 < t do
            if not alive() then return false end
            task.wait(math.min(0.05, t))
        end
        return true
    end

    local function playMinigame(def)
        local m = opt.Delay
        statusText = "เล่นมินิเกม: " .. def.label
        local token
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 4 do
            token = findToken()
            if token then break end
            task.wait(0.05)
        end
        if not token then log("WARN", "ไม่ได้รับ token มินิเกมจากเซิร์ฟเวอร์") end
        local input, done = remotes.MiniInput, remotes.MiniDone
        local function fire(...) if token and input then pcall(input.FireServer, input, token, ...) end end
        local function finish() if token and done then pcall(done.FireServer, done, token) end end

        if def.kind == "icecream" then
            for i = 1, 3 do
                if not sleep(0.65 * m) then break end
                fire("trace", i)
            end
            sleep(0.4 * m)
            finish()
        elseif def.kind == "tap" then
            fire("grab")
            sleep(3.8 * m)
            fire("release")
            sleep(0.3 * m)
            finish()
        elseif def.kind == "topping" then
            local n = def.count or 3
            for i = 1, n do
                if not sleep(0.55 * m) then break end
                fire("drop", i)
            end
            sleep(0.4 * m)
            finish()
        end
        S.token = nil
        restoreClientState()
        sleep(0.4)
    end

    local function serveAt(customer, prompt, order)
        local head = customer:FindFirstChild("Head")
        local pos = head and head.Position or customer:GetPivot().Position
        local seated = customer:GetAttribute("Seated") == true or pos.X < 2405
        local function pressServe()
            local p = prompt
            if not p or not isServePrompt(p) then
                p = nil
                for _, d in ipairs(customer:GetDescendants()) do
                    if isServePrompt(d) then p = d break end
                end
            end
            if p then triggerPrompt(p) else log("WARN", "ไม่พบปุ่มเสิร์ฟที่ลูกค้า") end
        end
        if not seated then
            if walkTo(Vector3.new(2415.5, 3.5, pos.Z), 3.5, 6) and alive() then
                sleep(0.2); pressServe(); sleep(1.0)
            end
        else
            walkTo(Vector3.new(2416.5, 3.5, -983.0), 3.0, 4)
            walkTo(Vector3.new(2408.0, 3.5, -983.0), 3.0, 4)
            if walkTo(Vector3.new(pos.X + 2.8, 3.5, pos.Z), 3.5, 6) and alive() then
                sleep(0.2); pressServe(); sleep(0.8)
            end
            walkTo(Vector3.new(2408.0, 3.5, -983.0), 3.0, 4)
            walkTo(Vector3.new(2416.5, 3.5, -983.0), 3.0, 4)
            walkTo(BEHIND_COUNTER, 3.0, 4)
        end
    end

    -- ===== หนึ่งรอบการทำงาน =====
    local function tick()
        local hum, root = getChar()
        if not hum then statusText = "รอตัวละคร"; task.wait(1.5) return end
        local far = Vector2.new(root.Position.X - BEHIND_COUNTER.X, root.Position.Z - BEHIND_COUNTER.Z).Magnitude
        if far > 80 then
            statusText = string.format("อยู่ไกลร้าน Mixue (%.0f เมตร) กรุณาเดินไปที่ร้านก่อน", far)
            task.wait(3)
            return
        end
        if opt.AutoHire and not S.working and remotes.Hire then
            statusText = "สมัครงาน Mixue"
            pcall(function() remotes.Hire:InvokeServer() end)
            task.wait(0.8)
        end
        if not realOrderActive() then
            S.order, S.stepInfo = nil, nil
        elseif not S.order then
            syncOrderFromUI()
        end

        if not S.order then
            statusText = "รอลูกค้าสั่งที่เคาน์เตอร์"
            local customer, prompt = findWaitingCustomer()
            if customer and prompt then
                local head = customer:FindFirstChild("Head")
                local pos = head and head.Position or customer:GetPivot().Position
                statusText = "เดินไปรับออเดอร์: " .. customer.Name
                if walkTo(Vector3.new(2415.5, 3.5, pos.Z), 3.5, 6) and alive() then
                    sleep(0.2)
                    triggerPrompt(prompt)
                    local t0 = os.clock()
                    while alive() and os.clock() - t0 < 2.5 do
                        if realOrderActive() or S.order then break end
                        task.wait(0.15)
                    end
                end
            else
                if (root.Position - BEHIND_COUNTER).Magnitude > 6 then walkTo(BEHIND_COUNTER, 3.0, 4) end
                sleep(0.6)
            end
            return
        end

        local order = S.order
        local cfg = MENUS[order.menuId]
        if not cfg then log("WARN", "ไม่รู้จักเมนู", order.menuId); task.wait(1) return end
        local def = STEPS_DEF[cfg.steps[order.step]]
        if not def then log("WARN", "ไม่รู้จักขั้นตอน", order.step); task.wait(1) return end
        local menuText = string.format("%s (%d/%d)", cfg.name, order.step or 1, #cfg.steps)

        if def.kind == "serve" then
            statusText = menuText .. " | เสิร์ฟลูกค้า"
            local customer, prompt = findCustomerToServe(order.customerId)
            if customer then
                serveAt(customer, prompt, order)
            else
                statusText = menuText .. " | ไม่พบลูกค้าที่จะเสิร์ฟ รออยู่หลังเคาน์เตอร์"
                walkTo(BEHIND_COUNTER, 3.0, 4)
                task.wait(1)
            end
            return
        end

        local st = STATIONS[def.station]
        local target = st and st.stand or Vector3.new(2419.5, 3.5, -987.0)
        statusText = menuText .. " | " .. def.label
        if not (walkTo(target, 3.0, 6) and alive()) then return end
        if not realOrderActive() then S.order = nil return end
        local prompt = getStationPrompt(def.station)
        if def.kind == "pick" then
            if prompt then triggerPrompt(prompt) end
            sleep(0.5)
        else
            if prompt then
                triggerPrompt(prompt)
                sleep(0.3)
                playMinigame(def)
            else
                log("WARN", "ไม่พบปุ่มที่สถานี", def.station)
                task.wait(0.8)
            end
        end
    end

    -- ===== API =====
    local api = {}
    function api.status() return statusText end
    function api.counts() return counts end
    function api.setDelay(v) opt.Delay = math.clamp(tonumber(v) or 1, 1, 3) end
    function api.setAutoHire(v) opt.AutoHire = v == true end
    function api.collect()
        if not remotes.Collect then return false, "ไม่พบ Remote Collect" end
        local ok, res = pcall(function() return remotes.Collect:InvokeServer() end)
        return ok, res
    end
    function api.walkCounter()
        local hum = getChar()
        if hum then pcall(function() hum:MoveTo(BEHIND_COUNTER) end) end
    end
    function api.stop()
        running = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        if usedBefore then pcall(restoreClientState) end
        local hum = getChar()
        if hum then pcall(function() hum:MoveTo(select(2, getChar()).Position) end) end
    end

    task.spawn(function()
        while running do
            if not alive() then
                if usedBefore then
                    usedBefore = false
                    statusText = "หยุดทำงาน"
                    pcall(restoreClientState)
                end
                task.wait(0.3)
            elseif deps.otherBusy and deps.otherBusy() then
                statusText = "รอให้ระบบอัตโนมัติอื่นทำงานเสร็จ (ช่าง ก่อสร้าง ขายยา คุ้ยขยะ กวาดขยะ)"
                task.wait(1)
            elseif missing then
                statusText = missing
                task.wait(2)
            elseif not ready then
                statusText = "กำลังโหลดระบบงาน Mixue"
                task.wait(0.5)
            else
                usedBefore = true
                local ok, err = pcall(tick)
                if not ok then
                    log("ERROR", tostring(err))
                    statusText = "ผิดพลาด: " .. tostring(err)
                    task.wait(1)
                end
                task.wait(0.2)
            end
        end
    end)
    return api
end

local function BuildMixueSection(Tab, Notify, runEng, switches)
    local function note(t, m) if Notify then pcall(Notify, t, m) end end
    switches.MixueFarm = false
    local MixueToggle
    local okE, eng = pcall(CreateMixueEngine, {
        on = function(k) return switches[k] == true end,
        turnOff = function()
            switches.MixueFarm = false
            if MixueToggle then pcall(function() MixueToggle:Set(false) end) end
        end,
        otherBusy = function()
            return switches.MechFarm == true or switches.ConstFarm == true or switches.DrugFarm == true
                or switches.TrashDig == true or switches.CleanFarm == true
        end,
        notify = Notify,
        run = runEng,
    })
    if not okE then
        warn("[RVX] MixueEngine error:", eng)
        Tab:Section({ Title = "งานร้าน Mixue" })
        Tab:Paragraph({ Title = "ไม่สามารถเริ่มระบบงาน Mixue อัตโนมัติได้", Desc = tostring(eng) })
        return function() end
    end
    Tab:Section({ Title = "งานร้าน Mixue" })
    MixueToggle = Tab:Toggle({
        Title = "ทำงาน Mixue อัตโนมัติ",
        Desc = "สมัครงาน รับออเดอร์ลูกค้า ทำตามเมนู (โคน/แก้ว ไอติม ไข่มุก ผลไม้ กดน้ำ) แล้วเสิร์ฟเอง วนซ้ำ / ต้องยืนอยู่ในร้าน Mixue",
        Value = false,
        Callback = function(v)
            switches.MixueFarm = v
            if v then note("Mixue อัตโนมัติ", "เริ่มงานร้าน Mixue") end
        end,
    })
    Tab:Toggle({
        Title = "สมัครงานอัตโนมัติ",
        Desc = "ถ้ายังไม่ได้เป็นพนักงาน Mixue ให้สมัครงานให้เอง",
        Value = true,
        Callback = function(v) pcall(eng.setAutoHire, v) end,
    })
    Tab:Dropdown({
        Title = "ความเร็วมินิเกม",
        Values = { "ปกติ (1.0x)", "ช้าลงนิดหน่อย (1.2x)", "ช้าปลอดภัย (1.5x)" },
        Value = "ปกติ (1.0x)",
        Callback = function(v)
            local mult = ({ ["ปกติ (1.0x)"] = 1.0, ["ช้าลงนิดหน่อย (1.2x)"] = 1.2, ["ช้าปลอดภัย (1.5x)"] = 1.5 })[v] or 1.0
            pcall(eng.setDelay, mult)
        end,
    })
    Tab:Button({
        Title = "เก็บเงินจากร้าน Mixue",
        Callback = function()
            task.spawn(function()
                local ok, res = eng.collect()
                note("Mixue", ok and ("เก็บเงินแล้ว: " .. tostring(res)) or tostring(res))
            end)
        end,
    })
    Tab:Button({
        Title = "เดินไปหลังเคาน์เตอร์",
        Callback = function() pcall(eng.walkCounter) end,
    })
    local para = Tab:Paragraph({ Title = "สถานะงาน Mixue", Desc = "หยุดทำงาน" })
    local alive = true
    task.spawn(function()
        while alive and not Module.Dead do
            pcall(function()
                local c = eng.counts()
                para:SetDesc(string.format("%s\nเสิร์ฟแล้ว %d ออเดอร์ | ได้เงิน %d | เลเวลงาน %d (EXP %d)", eng.status(), c.served, c.earned, c.level, c.exp))
            end)
            task.wait(0.5)
        end
    end)
    return function()
        alive = false
        pcall(eng.stop)
    end
end

-- ============================================================
-- [FPS-BOOST] บูสเฟรมเรต: ลดกราฟิก + ลบเอฟเฟกต์/ของตกแต่ง + ภาพดินน้ำมัน + ซ่อนผู้เล่นอื่น (ทำฝั่งเราเท่านั้น)
-- ห้ามแตะ: NPC/ตัวละคร (มี Humanoid/AnimationController), prompt (ปุ่ม E) และโมเดลที่มันอยู่, พื้นที่ชน (CanCollide=true),
--          Terrain, พื้นที่ทริกเกอร์ที่มองไม่เห็น (Transparency สูง), ป้าย/จอ (SurfaceGui/BillboardGui), ภาพเส้นทางของสคริปต์นี้
-- ส่วนที่ย้อนกลับได้เมื่อปิด: คุณภาพกราฟิก แสง/เงา โพสต์เอฟเฟกต์ น้ำ ซ่อนผู้เล่นอื่น โหมดโล่ง
-- [STRIP] โหมดโล่ง: ถอดทุกชิ้นที่ไม่ใช่ "พื้น" ออกจากแมพ (กำแพง ต้นไม้ เสา กล่อง ก้อนหิน ฯลฯ) ด้วยการตั้ง Parent = nil แล้วจดไว้ ใส่คืนได้ตอนปิด
--   พื้น = ชิ้นแบนที่ด้านบางชี้ขึ้น (พื้น/แผ่น/ขั้นบันได) + WedgePart (ทางลาด) + Terrain  / เก็บไว้ทั้งหมด
--   ห้ามถอด: ชิ้นที่มี ProximityPrompt/ClickDetector/Gui/Script ลูก, ที่นั่ง, NPC/ตัวละคร, ของที่มองไม่เห็น, ของของสคริปต์นี้ (ชื่อขึ้นต้น RVX), พื้นที่ยืนอยู่ตอนเริ่ม
-- ส่วนที่ย้อนกลับไม่ได้จนกว่าจะเข้าเกมใหม่: ลบเอฟเฟกต์, ลบ Decal/Texture, ลบของตกแต่ง, เปลี่ยนวัสดุเป็นดินน้ำมัน
-- ============================================================
local function BuildBoostTab(Parent, Notify)
    local Players = game:GetService("Players")
    local Lighting = game:GetService("Lighting")
    local lp = Players.LocalPlayer
    local Tab = Parent:Tab({ Title = "ปรับปรุงเฟรมเรต", Icon = "zap" })

    local S = {
        Quality = true, -- กราฟิกต่ำสุด ปิดเงา/โพสต์เอฟเฟกต์/น้ำ
        Effects = true, -- ลบ Particle/Trail/Beam/Smoke/Fire/Sparkles/Explosion
        Clay = true, -- ภาพดินน้ำมัน: วัสดุเรียบ ไม่มี Texture/Decal/ลายพื้นผิว
        Decor = true, -- ลบของตกแต่งที่ไม่มีการชน (ไม่ใช่ของใช้งาน)
        HideOthers = true, -- เห็นแค่ตัวเรา
        Strip = true, -- โหมดโล่ง: ถอดทุกอย่างยกเว้นพื้น/ของที่มีปุ่ม (ใส่คืนได้ตอนปิด)
    }
    local EFFECT = {
        ParticleEmitter = true, Trail = true, Beam = true, Smoke = true,
        Fire = true, Sparkles = true, Explosion = true,
    }
    local BLOCKER = { -- ถ้าโมเดลมีของพวกนี้ ถือว่ามีหน้าที่ ห้ามลบ
        Humanoid = true, AnimationController = true, ProximityPrompt = true, ClickDetector = true,
        Seat = true, VehicleSeat = true, Script = true, LocalScript = true, ModuleScript = true,
        Tool = true, SurfaceGui = true, BillboardGui = true,
    }

    local active, token, scanToken = false, 0, 0
    local saved = nil -- ค่าเดิมของกราฟิก (เอาไว้คืนตอนปิด)
    local keep = setmetatable({}, { __mode = "k" }) -- วัตถุที่ห้ามลบ (ที่อยู่ของ prompt)
    local fxHidden = setmetatable({}, { __mode = "k" }) -- เอฟเฟกต์/ป้ายของผู้เล่นอื่นที่เราปิดไว้ -> ค่าเดิม
    local conn = nil
    local qI, qT, qHead, qTail = {}, {}, 1, 0 -- คิวของใหม่ (เก็บเวลาที่พร้อมประมวลผลไว้คู่กัน)
    local stripped = {} -- โหมดโล่ง: { ชิ้นที่ถอดออก, ที่อยู่เดิม } เอาไว้ใส่คืนตอนปิด
    local keepS = setmetatable({}, { __mode = "k" }) -- โหมดโล่ง: ของที่ห้ามถอด
    local modSize = setmetatable({}, { __mode = "k" }) -- จำจำนวนชิ้นของโมเดล ไม่ต้องนับซ้ำ
    local status -- [BOOST-ALL] ประกาศไว้ก่อน fullScan จะได้อัปเดตสถานะหลังสแกนจบได้
    local stat = { fx = 0, clay = 0, decor = 0, strip = 0, scanned = 0, scanning = false }

    -- ===== ตัวช่วยตรวจว่าแตะได้ไหม =====
    -- ตัวละคร/NPC: เป็น Model ที่มี Humanoid หรือ AnimationController หรือเป็นตัวละครของผู้เล่น
    local function inActor(inst)
        local p = inst
        while p and p ~= workspace do
            if p:IsA("Model") then
                if p:FindFirstChildOfClass("Humanoid") or p:FindFirstChildOfClass("AnimationController") then return true end
                if Players:GetPlayerFromCharacter(p) then return true end
            end
            p = p.Parent
        end
        return false
    end
    local function isKept(inst)
        local p = inst
        while p and p ~= workspace do
            if keep[p] then return true end
            p = p.Parent
        end
        return false
    end
    local function excluded(inst)
        local cam = workspace.CurrentCamera
        if cam and inst:IsDescendantOf(cam) then return true end
        if inst.Name == "RVX_PathVis" or inst:FindFirstAncestor("RVX_PathVis") then return true end
        return false
    end
    -- จดว่า prompt นี้ (และโมเดลเล็กที่มันอยู่) ห้ามลบ
    local function descCount(m)
        local n = modSize[m]
        if n == nil then
            local ok, c = pcall(function() return #m:GetDescendants() end)
            n = ok and c or math.huge
            modSize[m] = n
        end
        return n
    end
    local function markKeep(prompt)
        local par = prompt.Parent
        if par then keep[par] = true end
        local m = prompt:FindFirstAncestorOfClass("Model")
        if m and m ~= workspace and descCount(m) <= 1500 then keep[m] = true end
    end
    -- โมเดลที่เป็นของตกแต่งล้วน: ไม่มีชิ้นไหนชน ไม่มีของที่มีหน้าที่ และไม่ใหญ่เกินไป
    local function isDecorModel(m)
        if keep[m] or isKept(m) then return false end
        local n, parts = 0, 0
        for _, d in ipairs(m:GetDescendants()) do
            n += 1
            if n > 300 then return false end
            if BLOCKER[d.ClassName] then return false end
            if d:IsA("BasePart") then
                if d:IsA("Terrain") or d.CanCollide then return false end
                parts += 1
            end
        end
        if parts == 0 then return false end
        local ok, ext = pcall(function() return m:GetExtentsSize() end)
        if not ok or ext.Magnitude > 80 then return false end
        return true
    end
    local function decorPart(p)
        if p:IsA("Terrain") or p.CanCollide or p.Transparency >= 0.95 then return false end
        local s = p.Size
        if math.max(s.X, s.Y, s.Z) > 6 then return false end
        if keep[p] or isKept(p) then return false end
        if p:FindFirstChildWhichIsA("ProximityPrompt") or p:FindFirstChildWhichIsA("ClickDetector") then return false end
        if p:FindFirstChildWhichIsA("GuiBase3d") then return false end
        return true
    end


    -- ===== [STRIP] โหมดโล่ง: ถอดทุกอย่างยกเว้นพื้นและของที่มีปุ่ม =====
    local STRIP_KEEP_MODEL = 120 -- โมเดลที่มีปุ่มอยู่ ถ้าเล็กกว่านี้เก็บทั้งโมเดล ถ้าใหญ่กว่า (เช่นบ้านทั้งหลัง) เก็บแค่ชิ้นที่มีปุ่ม
    local function rvxOwned(inst)
        local p = inst
        while p and p ~= workspace do
            if string.sub(p.Name, 1, 3) == "RVX" then return true end
            p = p.Parent
        end
        return false
    end
    local function isKeptS(inst)
        local p = inst
        while p and p ~= workspace do
            if keepS[p] then return true end
            p = p.Parent
        end
        return false
    end
    -- จดว่าของนี้ (ปุ่ม/ที่นั่ง) ห้ามถอด: ชิ้นที่มันอยู่ + โมเดลเล็กรอบมัน (limit = ขนาดโมเดลสูงสุดที่เก็บทั้งโมเดล)
    local function markKeepS(inst, limit)
        local base = inst
        if inst:IsA("ProximityPrompt") or inst:IsA("ClickDetector") then base = inst.Parent end
        if base and base:IsA("Attachment") then base = base.Parent end
        if base and base:IsA("BasePart") then keepS[base] = true end
        local m = inst:FindFirstAncestorOfClass("Model")
        if m and m ~= workspace and descCount(m) <= limit then keepS[m] = true end
    end
    -- "พื้น" = ชิ้นแบน: ด้านที่บางที่สุดชี้ขึ้น/ลงเป็นหลัก และบางกว่าด้านกลางอย่างน้อย 1.5 เท่า
    -- (ผนัง/เสา/ลำต้นไม้ ด้านบางชี้ไปด้านข้าง, ก้อนทึบ/พุ่ม/หินไม่แบน -> ไม่นับเป็นพื้น)
    local function isFlat(p)
        local s, cf = p.Size, p.CFrame
        local axis, thick, mid
        if s.X <= s.Y and s.X <= s.Z then
            axis, thick, mid = cf.RightVector, s.X, math.min(s.Y, s.Z)
        elseif s.Y <= s.X and s.Y <= s.Z then
            axis, thick, mid = cf.UpVector, s.Y, math.min(s.X, s.Z)
        else
            axis, thick, mid = cf.LookVector, s.Z, math.min(s.X, s.Y)
        end
        return math.abs(axis.Y) >= 0.7 and thick <= 0.67 * mid
    end
    -- ถอดชิ้นนี้ออกถ้าไม่ใช่พื้น/ของสำคัญ (Parent = nil แล้วจดไว้) คืน true ถ้าถอดแล้ว
    local function stripPart(p)
        if p:IsA("Terrain") or p:IsA("Seat") or p:IsA("VehicleSeat") then return false end
        if p:IsA("WedgePart") or p:IsA("CornerWedgePart") then return false end -- ทางลาด/บันไดเฉียง
        if p.Transparency >= 0.95 then return false end -- มองไม่เห็น: ไม่กินเฟรมอยู่แล้ว มักเป็นโซนทริกเกอร์
        if keepS[p] or isKeptS(p) or rvxOwned(p) then return false end
        for _, c in ipairs(p:GetChildren()) do
            if BLOCKER[c.ClassName] then return false end -- ปุ่ม/ClickDetector/Gui/สคริปต์ที่ติดชิ้นนี้
        end
        if isFlat(p) then return false end
        local par = p.Parent
        if not par then return false end
        if not pcall(function() p.Parent = nil end) then return false end
        stripped[#stripped + 1] = { p, par }
        stat.strip += 1
        return true
    end
    -- กันตกโลก: จดพื้นที่ยืนอยู่ตอนนี้ไว้ ห้ามถอด
    local function keepFloorUnderMe()
        local ch = lp.Character
        local root = ch and ch:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { ch }
        local res = workspace:Raycast(root.Position, Vector3.new(0, -25, 0), rp)
        if res and res.Instance and not res.Instance:IsA("Terrain") then keepS[res.Instance] = true end
    end
    -- ใส่ของที่ถอดไว้คืนที่เดิม (ทยอยทีละชุด ไม่ให้เฟรมสะดุด)
    local function restoreStripped()
        local list = stripped
        stripped = {}
        stat.strip = 0
        if #list == 0 then return end
        task.spawn(function()
            for i = #list, 1, -1 do
                local e = list[i]
                pcall(function()
                    local par = e[2]
                    if par and par.Parent then e[1].Parent = par end
                end)
                if i % 300 == 0 then task.wait() end
            end
        end)
    end

    -- ===== คิวของใหม่: ประมวลผลทีละเฟรมแบบจำกัดเวลา (กันเฟรมสะดุดตอนเดินแล้วของสตรีมเข้ามา) =====
    local function qReset()
        qI, qT, qHead, qTail = {}, {}, 1, 0
    end
    local function qPush(d)
        if qTail - qHead >= 8000 then return end
        qTail += 1
        qI[qTail] = d
        qT[qTail] = os.clock() + 0.3 -- รอให้ตัวละคร/NPC ประกอบเสร็จก่อน
    end

    -- ===== ประมวลผลทีละชิ้น (ใช้ทั้งตอนสแกนครั้งแรกและตอนมีของใหม่เข้ามา) =====
    local function processInst(d)
        if not d.Parent or not d:IsDescendantOf(workspace) or d:IsA("Terrain") then return end
        if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
            markKeep(d)
            markKeepS(d, STRIP_KEEP_MODEL)
            return
        end
        if d:IsA("Seat") or d:IsA("VehicleSeat") then markKeepS(d, 1500) end
        if excluded(d) or inActor(d) then return end
        if EFFECT[d.ClassName] then
            if S.Effects and pcall(d.Destroy, d) then stat.fx += 1 end
            return
        end
        if S.Strip and d:IsA("BasePart") and stripPart(d) then return end
        if S.Clay then
            if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance") then
                if pcall(d.Destroy, d) then stat.clay += 1 end
                return
            elseif d:IsA("BasePart") then
                pcall(function()
                    if d.Material ~= Enum.Material.SmoothPlastic then d.Material = Enum.Material.SmoothPlastic end
                    if d.Reflectance ~= 0 then d.Reflectance = 0 end
                    if d.CastShadow then d.CastShadow = false end
                    if d:IsA("MeshPart") and d.TextureID ~= "" then d.TextureID = "" end
                end)
                stat.clay += 1
            elseif d:IsA("SpecialMesh") then
                pcall(function() if d.TextureId ~= "" then d.TextureId = "" end end)
            end
        end
        if S.Decor then
            if d:IsA("Model") then
                if d ~= workspace and isDecorModel(d) and pcall(d.Destroy, d) then stat.decor += 1 end
            elseif d:IsA("BasePart") and d.Parent and decorPart(d) then
                if pcall(d.Destroy, d) then stat.decor += 1 end
            end
        end
    end

    local function qPump(budget)
        local t0 = os.clock()
        while qHead <= qTail do
            if qT[qHead] > t0 then break end
            local d = qI[qHead]
            qI[qHead], qT[qHead] = nil, nil
            qHead += 1
            pcall(processInst, d)
            if os.clock() - t0 > budget then break end
        end
        if qHead > qTail then qI, qT, qHead, qTail = {}, {}, 1, 0 end
    end
    local function statusLine(head)
        return string.format("%s\nเอฟเฟกต์ที่ลบ: %d | พื้นผิวที่ปรับ: %d | ของตกแต่งที่ลบ: %d | วัตถุอื่นที่ถอด: %d",
            head, stat.fx, stat.clay, stat.decor, stat.strip)
    end

    -- [BOOST-ALL] สแกนทั้งแมพ: ทำเป็นชุดละ ~10ms แล้วพักเฟรม (เดิมรวดเดียวจอค้าง/กระตุก)
    -- เริ่มใหม่ทุกครั้งที่เรียก ตัวเก่าจะหยุดเอง
    local SLICE = 0.010
    local function fullScan()
        scanToken += 1
        local my, myTok = scanToken, token
        stat.scanning = true
        table.clear(modSize)
        task.spawn(function()
            if S.Strip then pcall(keepFloorUnderMe) end
            local list = workspace:GetDescendants()
            local t0 = os.clock()
            -- รอบแรก: จดตำแหน่งปุ่ม/ที่นั่งทั้งหมดก่อน เพื่อไม่ให้ลบของที่เกี่ยวข้องไปก่อน
            for _, d in ipairs(list) do
                if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                    pcall(markKeep, d)
                    pcall(markKeepS, d, STRIP_KEEP_MODEL)
                elseif d:IsA("Seat") or d:IsA("VehicleSeat") then
                    pcall(markKeepS, d, 1500)
                end
                if os.clock() - t0 > 0.02 then
                    task.wait()
                    t0 = os.clock()
                    if my ~= scanToken or myTok ~= token then return end
                end
            end
            -- รอบสอง: ประมวลผลทุกชิ้นเป็นชุดๆ
            t0 = os.clock()
            for i, d in ipairs(list) do
                if my ~= scanToken or myTok ~= token then return end
                pcall(processInst, d)
                stat.scanned = i
                if os.clock() - t0 > SLICE then
                    task.wait()
                    t0 = os.clock()
                end
            end
            if my == scanToken then stat.scanning = false end
            if status then
                pcall(function()
                    status:SetDesc(statusLine(string.format("พร้อมใช้งาน (สแกนแล้ว %d ชิ้น)", stat.scanned)))
                end)
            end
        end)
    end

    -- ===== กราฟิก (ย้อนกลับได้) =====
    local function applyQuality()
        if not saved then
            saved = { post = setmetatable({}, { __mode = "k" }) }
            pcall(function() saved.level = settings().Rendering.QualityLevel end)
            pcall(function() saved.shadows = Lighting.GlobalShadows end)
            pcall(function() saved.soft = Lighting.ShadowSoftness end)
            for _, c in ipairs(Lighting:GetChildren()) do
                if c:IsA("PostEffect") then saved.post[c] = c.Enabled end
            end
            local t = workspace:FindFirstChildOfClass("Terrain")
            if t then
                saved.terrain = t
                pcall(function() saved.wsz = t.WaterWaveSize end)
                pcall(function() saved.wsp = t.WaterWaveSpeed end)
                pcall(function() saved.wrf = t.WaterReflectance end)
                pcall(function() saved.deco = t.Decoration end)
                local cl = t:FindFirstChildOfClass("Clouds")
                if cl then saved.clouds = cl; saved.cloudsOn = cl.Enabled end
            end
        end
        pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
        pcall(function() Lighting.GlobalShadows = false end)
        pcall(function() Lighting.ShadowSoftness = 0 end)
        for c in pairs(saved.post) do pcall(function() c.Enabled = false end) end
        local t = saved.terrain
        if t then
            pcall(function() t.WaterWaveSize = 0 end)
            pcall(function() t.WaterWaveSpeed = 0 end)
            pcall(function() t.WaterReflectance = 0 end)
            if not pcall(function() t.Decoration = false end) and sethiddenproperty then
                pcall(sethiddenproperty, t, "Decoration", false)
            end
            if saved.clouds then pcall(function() saved.clouds.Enabled = false end) end
        end
    end
    local function restoreQuality()
        local q = saved
        if not q then return end
        saved = nil
        if q.level ~= nil then pcall(function() settings().Rendering.QualityLevel = q.level end) end
        if q.shadows ~= nil then pcall(function() Lighting.GlobalShadows = q.shadows end) end
        if q.soft ~= nil then pcall(function() Lighting.ShadowSoftness = q.soft end) end
        for c, on in pairs(q.post) do pcall(function() c.Enabled = on end) end
        local t = q.terrain
        if t then
            if q.wsz ~= nil then pcall(function() t.WaterWaveSize = q.wsz end) end
            if q.wsp ~= nil then pcall(function() t.WaterWaveSpeed = q.wsp end) end
            if q.wrf ~= nil then pcall(function() t.WaterReflectance = q.wrf end) end
            if q.deco ~= nil then
                if not pcall(function() t.Decoration = q.deco end) and sethiddenproperty then
                    pcall(sethiddenproperty, t, "Decoration", q.deco)
                end
            end
            if q.clouds then pcall(function() q.clouds.Enabled = q.cloudsOn end) end
        end
    end

    -- ===== ซ่อนผู้เล่นอื่น (ฝั่งเราเท่านั้น ไม่ลบอะไร: ใช้ LocalTransparencyModifier) =====
    local function hideStep(on)
        for _, pl in ipairs(Players:GetPlayers()) do
            local ch = pl ~= lp and pl.Character
            if ch then
                local v = on and 1 or 0
                for _, d in ipairs(ch:GetDescendants()) do
                    if d:IsA("BasePart") then
                        if d.LocalTransparencyModifier ~= v then d.LocalTransparencyModifier = v end
                    elseif EFFECT[d.ClassName] or d:IsA("BillboardGui") then
                        pcall(function()
                            if on then
                                if fxHidden[d] == nil then fxHidden[d] = d.Enabled end
                                d.Enabled = false
                            elseif fxHidden[d] ~= nil then
                                d.Enabled = fxHidden[d]
                                fxHidden[d] = nil
                            end
                        end)
                    end
                end
                local hum = ch:FindFirstChildOfClass("Humanoid")
                if hum then
                    local want = on and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
                    if hum.DisplayDistanceType ~= want then hum.DisplayDistanceType = want end
                end
            end
        end
    end

    -- ===== เริ่ม/หยุด =====
    local function start()
        if active then return end
        active = true
        token += 1
        local my = token
        stat.fx, stat.clay, stat.decor, stat.strip, stat.scanned = 0, 0, 0, 0, 0
        if S.Quality then applyQuality() end
        fullScan()
        -- ของใหม่ที่โผล่เข้ามาในแมพ: ปุ่ม/ที่นั่งจดห้ามถอดทันที ส่วนที่เหลือเข้าคิวรอ 0.3 วิ แล้วทยอยทำทีละเฟรม (งบ 3ms ต่อเฟรม)
        conn = workspace.DescendantAdded:Connect(function(d)
            if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                pcall(markKeep, d)
                pcall(markKeepS, d, STRIP_KEEP_MODEL)
            elseif d:IsA("Seat") or d:IsA("VehicleSeat") then
                pcall(markKeepS, d, 1500)
            end
            qPush(d)
        end)
        task.spawn(function()
            local tick, last = 0, os.clock()
            while active and token == my and not Module.Dead do
                task.wait()
                qPump(0.003)
                local now = os.clock()
                if now - last >= 0.3 then
                    last = now
                    tick += 1
                    if S.HideOthers and tick % 2 == 0 then pcall(hideStep, true) end
                    if tick % 3 == 0 and status then
                        pcall(function()
                            status:SetDesc(statusLine(stat.scanning and ("กำลังสแกน " .. stat.scanned) or "พร้อม"))
                        end)
                    end
                end
            end
        end)
        Notify("ปรับปรุงเฟรมเรต", "เริ่มทำงานแล้ว ระบบจะล้างแมพทีละเฟรม")
    end
    local function stop()
        if not active then return end
        active = false
        token += 1
        scanToken += 1
        if conn then pcall(function() conn:Disconnect() end) conn = nil end
        qReset()
        pcall(hideStep, false)
        restoreQuality()
        restoreStripped()
        if status then pcall(function() status:SetDesc("ปิดใช้งาน (วัตถุที่ถอดในโหมดโล่งถูกคืนแล้ว ส่วนเอฟเฟกต์และวัตถุที่ลบถาวรจะกลับมาเมื่อเข้าเกมใหม่)") end) end
    end

    -- ===== UI =====
    Tab:Section({ Title = "ปรับปรุงประสิทธิภาพ (FPS)" })
    Tab:Toggle({
        Title = "เปิดใช้งานการปรับปรุง FPS",
        Desc = "มีผลเฉพาะในเครื่องของคุณ ไม่ส่งผลต่อเซิร์ฟเวอร์หรือผู้เล่นอื่น",
        Value = false,
        Callback = function(v)
            if v then start() else stop() end
        end,
    })
    status = Tab:Paragraph({ Title = "สถานะ", Desc = "ปิดใช้งาน" })
    Tab:Section({ Title = "ตัวเลือก" })
    Tab:Toggle({
        Title = "กราฟิกต่ำสุด",
        Desc = "ลดคุณภาพกราฟิก ปิดเงา โพสต์เอฟเฟกต์ คลื่นน้ำ และหญ้า เมื่อปิดใช้งานจะคืนค่าเดิม",
        Value = S.Quality,
        Callback = function(v)
            S.Quality = v
            if active then
                if v then applyQuality() else restoreQuality() end
            end
        end,
    })
    Tab:Toggle({
        Title = "ลบเอฟเฟกต์",
        Desc = "ลบควัน ไฟ ประกาย อนุภาค และรอยลาก ไม่สามารถย้อนกลับได้จนกว่าจะเข้าเกมใหม่",
        Value = S.Effects,
        Callback = function(v)
            S.Effects = v
            if active and v then fullScan() end
        end,
    })
    Tab:Toggle({
        Title = "พื้นผิวแบบเรียบ",
        Desc = "ใช้วัสดุแบบเรียบ ไม่มีลายพื้นผิวและ Decal ไม่สามารถย้อนกลับได้จนกว่าจะเข้าเกมใหม่",
        Value = S.Clay,
        Callback = function(v)
            S.Clay = v
            if active and v then fullScan() end
        end,
    })
    Tab:Toggle({
        Title = "ลบของตกแต่งในแมพ",
        Desc = "ลบเฉพาะวัตถุที่ไม่มีการชนและไม่มีหน้าที่ (ไม่ลบ NPC จุดกด E พื้น และกำแพง) ไม่สามารถย้อนกลับได้จนกว่าจะเข้าเกมใหม่",
        Value = S.Decor,
        Callback = function(v)
            S.Decor = v
            if active and v then fullScan() end
        end,
    })
    Tab:Toggle({
        Title = "โหมดโล่ง (ลบทุกอย่างยกเว้นพื้น)",
        Desc = "ถอดกำแพง ต้นไม้ เสา กล่อง และวัตถุอื่นในแมพออกทั้งหมด เหลือเพียงพื้น บันได ทางลาด และวัตถุที่มีปุ่ม E, NPC, ที่นั่ง และป้าย เมื่อปิดใช้งานวัตถุจะกลับมาเอง หากเดินทะลุผนังแล้วถูกดึงกลับ ให้ปิดตัวเลือกนี้",
        Value = S.Strip,
        Callback = function(v)
            S.Strip = v
            if active then
                if v then fullScan() else restoreStripped() end
            end
        end,
    })
    Tab:Toggle({
        Title = "ซ่อนผู้เล่นอื่น",
        Desc = "ซ่อนตัวละครและป้ายชื่อของผู้เล่นอื่นในเครื่องของคุณ เมื่อปิดใช้งานจะแสดงตามปกติ",
        Value = S.HideOthers,
        Callback = function(v)
            S.HideOthers = v
            if active and not v then pcall(hideStep, false) end
        end,
    })
    Tab:Button({
        Title = "สแกนและล้างแมพอีกครั้ง",
        Callback = function()
            if active then fullScan() else Notify("ปรับปรุงเฟรมเรต", "กรุณาเปิดใช้งานการปรับปรุง FPS ก่อน") end
        end,
    })

    return function()
        stop()
    end
end

-- ============================================================
-- [NPC-FINDER] แท็บ "หา NPC": ป้ายชื่อ NPC มองทะลุกำแพง + รายชื่อเรียงตามระยะ (พร้อมพิกัด) + เดินไปหา
-- NPC = โมเดลที่มี Humanoid และไม่ใช่ผู้เล่น  หรือโมเดลที่มี ProximityPrompt ชื่อ/ข้อความบ่งว่าเป็น NPC (NPC, JobNPC, Quest, คุย ฯลฯ)
-- ตัววาดเป็นฝั่งเราเท่านั้น (BillboardGui AlwaysOnTop) ไม่แก้ค่าอะไรของเกม
-- ============================================================
local function BuildNpcTab(Parent, Notify)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local PathfindingService = game:GetService("PathfindingService")
    local lp = Players.LocalPlayer
    local Tab = Parent:Tab({ Title = "ค้นหา NPC", Icon = "map-pin" })

    local S = { Esp = false, Highlight = false, MaxDist = 2000, Filter = "" }
    local alive = true
    local found = {}      -- { { name, model, part, pos } ... } เรียงตามระยะ
    local marks = {}      -- [model] = { gui, hl }
    local selectedKey = nil
    local walkToken = 0

    local holder = Instance.new("Folder")
    holder.Name = "RVX_NPC"
    pcall(function() holder.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    if not holder.Parent then holder.Parent = lp:WaitForChild("PlayerGui") end

    local function isPlayerChar(m)
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character == m then return true end
        end
        return false
    end
    local function rootOf(m)
        return m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
    end
    local NPC_HINT = { "npc", "quest", "เควส", "คุย", "สมัคร", "talk", "shop", "ร้าน" }
    local function hinted(p)
        local ok, t = pcall(function()
            return string.lower(tostring(p.ActionText) .. " " .. tostring(p.ObjectText) .. " " .. p.Name .. " " .. (p.Parent and p.Parent.Name or ""))
        end)
        if not ok then return false end
        for _, w in ipairs(NPC_HINT) do
            if string.find(t, w, 1, true) then return true end
        end
        return false
    end
    local function displayName(m, prompt)
        local h = m:FindFirstChildOfClass("Humanoid")
        local n = h and h.DisplayName ~= "" and h.DisplayName or m.Name
        if prompt then
            local okO, obj = pcall(function() return prompt.ObjectText end)
            if okO and type(obj) == "string" and obj ~= "" then n = obj end
        end
        return n
    end

    -- สแกนหา NPC ทั้งแมพ
    local function scan()
        local seen, list = {}, {}
        local function add(m, prompt)
            if seen[m] or not m or m == lp.Character or isPlayerChar(m) then return end
            local part = rootOf(m)
            if not part then return end
            seen[m] = true
            list[#list + 1] = { name = displayName(m, prompt), model = m, part = part }
        end
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("Humanoid") then
                local m = d.Parent
                if m and m:IsA("Model") then add(m, nil) end
            elseif d:IsA("ProximityPrompt") and hinted(d) then
                local m = d:FindFirstAncestorOfClass("Model")
                if m then add(m, d) end
            end
        end
        local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        local f = string.lower(S.Filter or "")
        local out = {}
        for _, e in ipairs(list) do
            e.pos = e.part.Position
            e.dist = root and (root.Position - e.pos).Magnitude or 0
            if e.dist <= S.MaxDist and (f == "" or string.find(string.lower(e.name), f, 1, true)) then
                out[#out + 1] = e
            end
        end
        table.sort(out, function(a, b) return a.dist < b.dist end)
        found = out
    end

    local function clearMarks()
        for m, r in pairs(marks) do
            pcall(function() if r.gui then r.gui:Destroy() end end)
            pcall(function() if r.hl then r.hl:Destroy() end end)
            marks[m] = nil
        end
    end

    local function makeMark(e)
        local gui = Instance.new("BillboardGui")
        gui.Name = "RVX_NPCTag"
        gui.Adornee = e.part
        gui.AlwaysOnTop = true
        gui.Size = UDim2.fromOffset(180, 40)
        gui.StudsOffset = Vector3.new(0, 3.5, 0)
        gui.MaxDistance = math.huge
        local lbl = Instance.new("TextLabel")
        lbl.Name = "L"
        lbl.BackgroundTransparency = 1
        lbl.Size = UDim2.fromScale(1, 1)
        lbl.TextScaled = false
        lbl.TextSize = 15
        lbl.Font = Enum.Font.GothamBold
        lbl.TextColor3 = Color3.fromRGB(255, 220, 90)
        lbl.TextStrokeTransparency = 0.3
        lbl.Parent = gui
        gui.Parent = holder
        local r = { gui = gui, lbl = lbl }
        if S.Highlight then
            local ok, hl = pcall(function()
                local h = Instance.new("Highlight")
                h.Adornee = e.model
                h.FillColor = Color3.fromRGB(255, 220, 90)
                h.FillTransparency = 0.7
                h.OutlineColor = Color3.fromRGB(255, 220, 90)
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = holder
                return h
            end)
            if ok then r.hl = hl end
        end
        return r
    end

    -- อัปเดตป้ายชื่อ (ทุก 0.25 วิ)
    local function refreshMarks()
        if not S.Esp then clearMarks() return end
        local keep = {}
        local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        for _, e in ipairs(found) do
            keep[e.model] = true
            local r = marks[e.model]
            if r and (r.gui.Adornee ~= e.part or (S.Highlight and not r.hl) or (not S.Highlight and r.hl)) then
                pcall(function() r.gui:Destroy() end)
                pcall(function() if r.hl then r.hl:Destroy() end end)
                marks[e.model] = nil
                r = nil
            end
            if not r then r = makeMark(e); marks[e.model] = r end
            local d = root and (root.Position - e.part.Position).Magnitude or e.dist
            r.lbl.Text = string.format("%s\n[%d m]", e.name, math.floor(d))
        end
        for m, r in pairs(marks) do
            if not keep[m] then
                pcall(function() r.gui:Destroy() end)
                pcall(function() if r.hl then r.hl:Destroy() end end)
                marks[m] = nil
            end
        end
    end

    -- ===== UI =====
    Tab:Section({ Title = "มองทะลุ NPC" })
    Tab:Toggle({
        Title = "แสดงชื่อ NPC ทะลุสิ่งกีดขวาง",
        Desc = "แสดงป้ายชื่อและระยะทางเหนือศีรษะ NPC ทุกตัว มองเห็นได้แม้อยู่หลังกำแพง",
        Value = false,
        Callback = function(v) S.Esp = v; scan(); refreshMarks() end,
    })
    Tab:Toggle({
        Title = "ไฮไลต์ตัว NPC",
        Desc = "ใส่สีให้ตัว NPC เพื่อให้มองเห็นทะลุกำแพง",
        Value = false,
        Callback = function(v) S.Highlight = v; clearMarks(); refreshMarks() end,
    })
    Tab:Slider({
        Title = "ระยะสแกนสูงสุด (studs)",
        Step = 50,
        Value = { Min = 100, Max = 5000, Default = S.MaxDist },
        Callback = function(v) S.MaxDist = tonumber(v) or 2000 end,
    })
    Tab:Input({
        Title = "กรองชื่อ NPC",
        Desc = "พิมพ์ชื่อบางส่วนเพื่อกรอง หากเว้นว่างจะแสดงทั้งหมด",
        Value = "",
        Placeholder = "ตัวอย่าง: เควส",
        Callback = function(v) S.Filter = tostring(v or ""); scan(); refreshMarks() end,
    })

    Tab:Section({ Title = "รายชื่อ NPC (เรียงตามระยะใกล้สุด)" })
    local listPara = Tab:Paragraph({ Title = "กำลังสแกน", Desc = "-" })

    local function listText()
        if #found == 0 then return "ยังไม่พบ NPC ในระยะนี้ (ลองเพิ่มระยะสแกน หรือเดินเข้าใกล้เพื่อให้แมพโหลดก่อน)" end
        local t = {}
        for i = 1, math.min(#found, 20) do
            local e = found[i]
            t[#t + 1] = string.format("%d. %s | %d m | (%.0f, %.0f, %.0f)", i, e.name, math.floor(e.dist), e.pos.X, e.pos.Y, e.pos.Z)
        end
        if #found > 20 then t[#t + 1] = string.format("... และอีก %d ตัว", #found - 20) end
        return table.concat(t, "\n")
    end

    Tab:Section({ Title = "เดินทางไปยัง NPC" })
    local function options()
        local o, keys = {}, {}
        for i = 1, math.min(#found, 30) do
            local e = found[i]
            local k = string.format("%s (%d m)", e.name, math.floor(e.dist))
            o[#o + 1] = k
            keys[k] = e.model
        end
        return o, keys
    end
    local optList, optKeys = options()
    local dd
    local okDD = pcall(function()
        dd = Tab:Dropdown({
            Title = "เลือก NPC",
            Values = #optList > 0 and optList or { "(ยังไม่พบ)" },
            Value = optList[1],
            Callback = function(sel)
                if type(sel) == "table" then sel = sel[1] end
                selectedKey = optKeys[sel]
            end,
        })
    end)
    local function selectedEntry()
        if selectedKey then
            for _, e in ipairs(found) do if e.model == selectedKey then return e end end
        end
        return found[1]
    end

    Tab:Button({
        Title = "รีเฟรชรายชื่อ NPC",
        Callback = function()
            scan()
            optList, optKeys = options()
            if dd and dd.Refresh then pcall(function() dd:Refresh(#optList > 0 and optList or { "(ยังไม่พบ)" }) end) end
            pcall(function() listPara:SetTitle("พบ NPC " .. #found .. " ตัว") listPara:SetDesc(listText()) end)
            refreshMarks()
        end,
    })
    Tab:Button({
        Title = "เดินทางไปยัง NPC ที่เลือก (Pathfinding)",
        Desc = "เดินตามเส้นทางจริงโดยไม่ทะลุกำแพง หากกดซ้ำจะยกเลิกคำสั่งก่อนหน้า",
        Callback = function()
            local e = selectedEntry()
            local c = lp.Character
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            local root = c and c:FindFirstChild("HumanoidRootPart")
            if not (e and hum and root) then Notify("ค้นหา NPC", "ยังไม่พบ NPC หรือตัวละครยังไม่พร้อม") return end
            walkToken += 1
            local my = walkToken
            task.spawn(function()
                local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
                local ok = pcall(function() path:ComputeAsync(root.Position, e.part.Position) end)
                if not ok or path.Status ~= Enum.PathStatus.Success then
                    Notify("ค้นหา NPC", "ไม่สามารถหาเส้นทางไปยัง " .. e.name .. " ได้ (ลองเดินเข้าใกล้ก่อน)")
                    return
                end
                Notify("ค้นหา NPC", "กำลังเดินไปยัง " .. e.name)
                for _, wp in ipairs(path:GetWaypoints()) do
                    if not alive or my ~= walkToken then return end
                    if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                    hum:MoveTo(wp.Position)
                    hum.MoveToFinished:Wait()
                    if (root.Position - e.part.Position).Magnitude < 6 then break end
                end
                if alive and my == walkToken then Notify("ค้นหา NPC", "ถึง " .. e.name .. " แล้ว") end
            end)
        end,
    })
    Tab:Button({
        Title = "คัดลอกรายชื่อและพิกัดทั้งหมด",
        Callback = function()
            local t = {}
            for _, e in ipairs(found) do
                t[#t + 1] = string.format("%s | %.2f, %.2f, %.2f", e.name, e.pos.X, e.pos.Y, e.pos.Z)
            end
            if setclipboard and #t > 0 then
                setclipboard(table.concat(t, "\n"))
                Notify("ค้นหา NPC", "คัดลอก " .. #t .. " รายการเรียบร้อยแล้ว")
            else
                Notify("ค้นหา NPC", "Executor ไม่รองรับ setclipboard หรือยังไม่พบ NPC")
            end
        end,
    })

    -- ลูปอัปเดต
    task.spawn(function()
        local n = 0
        while alive and not Module.Dead do
            n += 1
            if n % 8 == 1 then
                pcall(scan)
                pcall(function() listPara:SetTitle("พบ NPC " .. #found .. " ตัว") listPara:SetDesc(listText()) end)
            end
            pcall(refreshMarks)
            task.wait(0.25)
        end
    end)

    return function()
        alive = false
        walkToken += 1
        clearMarks()
        pcall(function() holder:Destroy() end)
    end
end

-- จุดเริ่มต้นของโมดูล: สร้างแท็บ UI และเอนจินทั้งหมด
function Module.Init(Window, WindUI)
    -- แสดงการแจ้งเตือนผ่าน WindUI
    local function Notify(title, content)
        pcall(function()
            WindUI:Notify({ Title = title, Content = content, Duration = 4 })
        end)
    end

    Module.Dead = false
    local realParent = Window.RVXGameSection or Window
    -- [RELOAD-UI] จำแท็บและทุกปุ่มที่สร้างไว้ในตัวแปรกลาง: รีโหลดแล้ว "ใช้แท็บเดิมซ้ำ" ล้างปุ่มเก่าทิ้ง แท็บจะไม่เพิ่ม
    local G = (getgenv and getgenv()) or _G
    G.RVX_LineageUI = G.RVX_LineageUI or { gen = 0, tabs = {} }
    local UI = G.RVX_LineageUI
    -- [RERUN-FIX] รันซ้ำหลังปิดหน้าต่าง: ปิดการทำงานของรอบก่อน และทิ้งแท็บเดิมที่ผูกกับหน้าต่างเก่า
    -- (ถ้าไม่ทิ้ง ระบบจะนำแท็บของหน้าต่างที่ถูกทำลายไปใช้ซ้ำ ทำให้หมวดแมพว่างเปล่า)
    if UI.cleanup then
        pcall(UI.cleanup)
        UI.cleanup = nil
    end
    if UI.window ~= Window then UI.tabs = {} end
    UI.window = Window
    UI.gen += 1
    local myGen = UI.gen

    -- ทำลายองค์ประกอบ UI และ Instance ที่เกี่ยวข้อง
    local function kill(o)
        if o == nil then return end
        for _, m in ipairs({ "Destroy", "Remove" }) do
            local f = nil
            pcall(function() f = o[m] end)
            if type(f) == "function" then
                if pcall(f, o) then break end
            end
        end
        for _, field in ipairs({ "ElementFrame", "Frame", "Instance" }) do
            pcall(function()
                local v = o[field]
                if typeof(v) == "Instance" then v:Destroy() end
            end)
        end
        pcall(function()
            local ue = o.UIElements
            if type(ue) == "table" then
                for _, v in pairs(ue) do
                    if typeof(v) == "Instance" then pcall(function() v:Destroy() end) end
                end
            end
        end)
    end

    -- [PERSIST] ชนิดองค์ประกอบที่เก็บค่าได้ และชื่อที่ไม่ต้องจำ
    local FLAG_METHODS = { Toggle = true, Slider = true, Dropdown = true, Input = true, Colorpicker = true, Keybind = true }
    local NO_FLAG = { ["ลิงก์สคริปต์ (raw)"] = true }
    -- [PERSIST-COMPAT] ชื่อหัวข้อ/แท็บใหม่ -> ชื่อเดิม ใช้สร้างคีย์ Flag ให้ตรงกับค่าที่เคยบันทึกไว้ (ปรับข้อความแล้วค่าที่เซฟไว้ไม่หาย)
    local LEGACY_TITLE = {
        ["Chams (ไฮไลต์ตัวละคร)"] = "Chams (ไฮไลท์ตัว)",
        ["กระสุนติดตามเป้าหมาย"] = "กระสุนติดตาม",
        ["กระสุนวิถีตรงและความเร็วสูง"] = "กระสุนวิ่งตรงและเร็ว",
        ["กำลังสแกน"] = "กำลังสแกน...",
        ["ความนุ่มนวล"] = "ความเนียน",
        ["ความนุ่มนวลในการเล็ง"] = "ความนุ่มนวลของการเล็ง",
        ["คัดลอกรายชื่อและพิกัดทั้งหมด"] = "คัดลอกรายชื่อ + พิกัดทั้งหมด",
        ["คืนค่าอาวุธเป็นค่าเดิมทั้งหมด"] = "คืนค่าปืนเดิมทั้งหมด",
        ["คุ้ยขยะอัตโนมัติ"] = "ออโต้คุ้ยขยะ",
        ["ค่าพลังชีวิต (ตัวเลข)"] = "ตัวเลขเลือด",
        ["ค้นหา NPC"] = "หา NPC",
        ["งานก่อสร้างอัตโนมัติ"] = "ออโต้งานก่อสร้าง",
        ["จุดงานที่ต้องการทำ"] = "จุดงานที่จะทำ",
        ["ชดเชยการเคลื่อนที่ของเป้าหมาย"] = "ดักทางเป้าที่วิ่ง",
        ["ช่างซ่อมรถอัตโนมัติ"] = "ออโต้ช่าง",
        ["ซ่อนผู้เล่นอื่น"] = "เห็นแค่ตัวเรา (ซ่อนผู้เล่นอื่น)",
        ["ตำแหน่งที่เล็ง"] = "จุดที่เล็ง",
        ["ตำแหน่งเริ่มต้นของเส้นโยง"] = "จุดเริ่มเส้นโยง",
        ["ทดสอบการเคาะ 1 หลัง"] = "ทดสอบเคาะ 1 หลัง",
        ["ทำภารกิจที่รับได้ในขณะนี้"] = "ทำภารกิจที่รับได้ตอนนี้",
        ["ทำเควสปืนทั้งหมดต่อเนื่อง (ลูกซอง, Glock, Speed Loader, Kimber)"] = "ทำเควสปืนทั้งหมดให้ครบ (ลูกซอง + Glock + Speed Loader + Kimber)",
        ["ทีมในเซิร์ฟเวอร์"] = "ทีมในเซิร์ฟ",
        ["ปรับปรุงประสิทธิภาพ (FPS)"] = "บูส FPS",
        ["ปรับปรุงเฟรมเรต"] = "บูสเฟรมเรต",
        ["ปิดแรงผลักขณะยิง"] = "ปิดแรงผลักตอนยิง",
        ["พื้นผิวแบบเรียบ"] = "ภาพดินน้ำมัน",
        ["ฟาร์มอัตโนมัติ"] = "ออโต้ฟาร์ม",
        ["ยิงต่อเนื่องแบบอัตโนมัติ"] = "ยิงค้างได้ (ออโต้)",
        ["รวมบ้านที่ปิดการเคาะอยู่"] = "ไปบ้านที่ prompt ปิดอยู่ด้วย",
        ["ระดับการลดการกระจาย (%)"] = "ลดกระสุนกระจาย (%)",
        ["ระบบเดินสำรองแบบกริด"] = "แผนสำรองเดินแบบกริด",
        ["ระยะล็อกสูงสุด"] = "ระยะล็อคสูงสุด",
        ["รับเงินอัตโนมัติ (ช่างและก่อสร้าง)"] = "รับเงินออโต้ (ช่าง + ก่อสร้าง)",
        ["รายการแสดงผล"] = "สิ่งที่แสดง",
        ["รายชื่อ NPC (เรียงตามระยะใกล้สุด)"] = "รายชื่อ NPC (ใกล้สุดก่อน)",
        ["รูปแบบการแสดงผล"] = "โหมดแสดงผล",
        ["รูปแบบสี"] = "โหมดสี",
        ["ลดการกระจายของกระสุน"] = "ลดกระสุนกระจาย",
        ["ลดเวลากดค้างของระบบฟาร์มอัตโนมัติ"] = "ลดเวลากดค้างของออโต้ฟาร์ม",
        ["ล็อกเฉพาะผู้เล่นในวง FOV"] = "ล็อคเฉพาะคนในวง FOV",
        ["ล็อกเป้าหมาย"] = "ล็อคเป้า",
        ["วง FOV และเส้นนำเล็ง"] = "วง FOV และเส้นเล็ง",
        ["วิ่งไม่จำกัดพลังงาน"] = "วิ่งไม่เหนื่อย",
        ["สถานะงานก่อสร้าง"] = "สถานะก่อสร้าง",
        ["สถานะช่างซ่อมรถ"] = "สถานะช่าง",
        ["สมัครงานก่อสร้างทันที"] = "สมัครงานก่อสร้างตอนนี้",
        ["สมัครงานช่างซ่อมรถทันที"] = "สมัครงานช่างตอนนี้",
        ["สีผู้เล่นไม่มีทีม"] = "สีคนไม่มีทีม",
        ["สีฝ่ายเดียวกัน"] = "สีพวกเดียวกัน",
        ["สุ่มจังหวะการยิง"] = "ยิงรัวไม่เป๊ะ (สุ่มจังหวะ)",
        ["สแกนและล้างแมพอีกครั้ง"] = "สแกนล้างแมพอีกครั้ง",
        ["หน่วงเวลาเมื่อพบเป้าหมายใหม่ (มิลลิวินาที)"] = "หน่วงตอนเจอเป้าใหม่ (มิลลิวินาที)",
        ["หาวัตถุดิบและเงินอัตโนมัติ"] = "ช่วยหาวัตถุดิบและเงินเอง",
        ["อัตราการโดนเป้าหมาย (%)"] = "โอกาสโดน (%)",
        ["เก็บของรวดเร็ว"] = "เก็บของเร็ว",
        ["เควส Glock อัตโนมัติ"] = "ออโต้เควส Glock",
        ["เควส M1911 Kimber อัตโนมัติ"] = "ออโต้เควส M1911 Kimber",
        ["เควส Speed Loader อัตโนมัติ"] = "ออโต้เควส Speed Loader",
        ["เควสปืนอัตโนมัติ"] = "เควสปืน (ออโต้)",
        ["เควสลูกซองอัตโนมัติ"] = "ออโต้เควสลูกซอง",
        ["เควสอัตโนมัติ (ทดลอง)"] = "ออโต้เควส (ทดลอง)",
        ["เดินทางไปยัง NPC"] = "เดินไปหา",
        ["เดินทางไปยัง NPC ที่เลือก (Pathfinding)"] = "เดินไปหา NPC ที่เลือก (Pathfinding)",
        ["เปิดใช้งานกระสุนติดตาม"] = "เปิดกระสุนติดตาม",
        ["เปิดใช้งานการปรับปรุง FPS"] = "เปิดบูส FPS",
        ["เพิ่มความเร็วในการรีโหลด"] = "รีโหลดไว",
        ["เพิ่มความเร็วในการหยิบอาวุธ"] = "หยิบปืนไว",
        ["เพิ่มอัตราการยิง"] = "ยิงรัวขึ้น",
        ["เล่นมินิเกมขุดอัตโนมัติ"] = "เล่นมินิเกมขุดให้เอง (ลาก + กดสู้ผี)",
        ["เวลากดค้างสูงสุดขณะเก็บของ (วินาที)"] = "เวลากดค้างตอนเก็บของสูงสุด (วินาที)",
        ["เส้นเชื่อมไปยังเป้าหมาย"] = "เส้นไปหาเป้า",
        ["แถบพลังชีวิต"] = "หลอดเลือด",
        ["แสดงชื่อ NPC ทะลุสิ่งกีดขวาง"] = "แสดงชื่อ NPC ทะลุกำแพง",
        ["แสดงผู้เล่นในทีมเดียวกัน"] = "แสดงคนทีมเดียวกัน",
        ["โหมดโล่ง (ลบทุกอย่างยกเว้นพื้น)"] = "โหมดโล่ง: ลบทุกอย่างยกเว้นพื้น",
        ["ไม่สามารถเริ่มระบบ ESP ได้"] = "ESP เริ่มไม่ได้",
        ["ไม่สามารถเริ่มระบบคุ้ยขยะอัตโนมัติได้"] = "ออโต้คุ้ยขยะเริ่มไม่ได้",
        ["ไฮไลต์เป้าหมายของระบบอัตโนมัติ"] = "เรืองแสงเป้าหมายที่ออโต้กำลังเดินไปทำ",
    }
    Window.RVXFlagged = {}

    -- [TAB-MERGE] ชื่อแท็บเดิม -> แท็บที่รวมแล้ว (8 แท็บ -> 6 แท็บ)
    --   การมองเห็น = ESP + ค้นหา NPC / การต่อสู้ = กระสุนติดตาม + FOV (แยกแท็บของตัวเอง)
    --   ผู้เล่น            = การเคลื่อนที่ + ภาพและมุมมอง + ปรับปรุงเฟรมเรต (ทุกอย่างที่ปรับ "ตัวเรา/เครื่องเรา")
    local TAB_MERGE = {
        ["มองทะลุ (ESP)"] = { Title = "การมองเห็น", Icon = "eye" },
        ["ค้นหา NPC"] = { Title = "การมองเห็น", Icon = "eye" },
        ["ล็อกเป้าหมาย"] = { Title = "การต่อสู้", Icon = "swords" },
        ["ผู้เล่น"] = { Title = "ผู้เล่น", Icon = "user" },
        ["ปรับปรุงเฟรมเรต"] = { Title = "ผู้เล่น", Icon = "user" },
    }

    -- ห่อแท็บเพื่อเก็บรายการองค์ประกอบที่สร้าง สำหรับล้างเมื่อรีโหลด
    local function wrapTab(rec, flagTitle)
        flagTitle = flagTitle or rec.title
        return setmetatable({}, {
            __index = function(_, k)
                local v = rec.tab[k]
                if type(v) ~= "function" then return v end
                return function(_, ...)
                    -- [PERSIST] ใส่ Flag ให้ทุกสวิตช์/สไลเดอร์/ดรอปดาวน์ อัตโนมัติ -> WindUI Config จะเซฟ/โหลดค่าให้
                    local flag
                    if FLAG_METHODS[k] then
                        local c = ...
                        if type(c) == "table" and c.Flag == nil and not NO_FLAG[c.Title] then
                            rec.seen = rec.seen or {}
                            local base = "LN|" .. tostring(LEGACY_TITLE[flagTitle] or flagTitle) .. "|" .. tostring(c.Title and (LEGACY_TITLE[c.Title] or c.Title) or k)
                            local n = (rec.seen[base] or 0) + 1
                            rec.seen[base] = n
                            flag = n == 1 and base or (base .. "#" .. n)
                            c.Flag = flag
                        end
                    end
                    local r = v(rec.tab, ...)
                    if type(r) == "table" or typeof(r) == "Instance" then
                        rec.items[#rec.items + 1] = r
                        if flag and type(r) == "table" then
                            Window.RVXFlagged = Window.RVXFlagged or {}
                            Window.RVXFlagged[flag] = r
                        end
                    end
                    return r
                end
            end,
        })
    end

    local Parent = setmetatable({
        -- ใช้แท็บเดิมซ้ำ (ล้างองค์ประกอบเก่า) หรือสร้างแท็บใหม่หากยังไม่มี
        Tab = function(_, cfg)
            -- [TAB-MERGE] รวมหลายแท็บเดิมเป็นแท็บเดียว: Build*Tab ยังเรียก Parent:Tab({Title = ชื่อเดิม}) เหมือนเดิม
            -- แต่ได้แท็บที่รวมแล้วกลับไป  flagTitle = ชื่อแท็บเดิม เพื่อให้คีย์ Flag ของค่าที่เคยบันทึกไว้ยังตรงกัน
            local mg = TAB_MERGE[cfg.Title]
            local key = mg and mg.Title or cfg.Title
            local realCfg = mg or cfg
            local rec = UI.tabs[key]
            -- แท็บเดิมถูกทำลายไปแล้ว (หน้าต่างเก่าถูกปิด) ให้สร้างแท็บใหม่แทนการใช้ซ้ำ
            if rec then
                local okA, dead = pcall(function()
                    local main = rec.tab and rec.tab.UIElements and rec.tab.UIElements.Main
                    return typeof(main) == "Instance" and not main:IsDescendantOf(game)
                end)
                if okA and dead then
                    UI.tabs[key] = nil
                    rec = nil
                end
            end
            if rec then
                -- ล้างองค์ประกอบเก่าเฉพาะครั้งแรกของรอบนี้ (แท็บที่รวมกันถูกเรียกหลายครั้งในรอบเดียว ห้ามล้างซ้ำ)
                if rec.gen ~= myGen then
                    for _, it in ipairs(rec.items) do kill(it) end
                    rec.items = {}
                    rec.seen = {}
                end
            else
                rec = { tab = realParent:Tab(realCfg), items = {}, seen = {} }
                UI.tabs[key] = rec
            end
            rec.gen = myGen
            rec.title = key
            return wrapTab(rec, cfg.Title)
        end,
    }, { __index = realParent })
    local Tab = Parent:Tab({ Title = "ฟาร์มอัตโนมัติ", Icon = "tractor" })

    -- สถานะสวิตช์ (อ่านโดย engine ผ่าน deps.on)
    local switches = {
        MechFarm = false,
        MechEngine = true,
        MechOil = true,
        MechWheel = true,
        MechSweep = true,
        MechCollect = true, -- รับเงินออโต้ (ช่าง)
        ConstFarm = false,
        ConstNail = true,
        ConstWeld = true,
        ConstDrill = true,
        ConstCollect = true, -- รับเงินออโต้ (ก่อสร้าง)
    }
    local MechToggle, ConstToggle
    local runEng = select(2, pcall(CreateRunEngine))
    if type(runEng) ~= "table" then runEng = nil end

    local engine = CreateMechanicEngine({
        on = function(key)
            return switches[key] == true
        end,
        turnOff = function()
            switches.MechFarm = false
            if MechToggle then
                pcall(function() MechToggle:Set(false) end)
            end
        end,
    })

    Tab:Section({ Title = "ช่างซ่อมรถ" })

    MechToggle = Tab:Toggle({
        Title = "ช่างซ่อมรถอัตโนมัติ",
        Value = switches.MechFarm,
        Callback = function(v)
            switches.MechFarm = v
            if v then
                if switches.ConstFarm then
                    switches.ConstFarm = false
                    if ConstToggle then pcall(function() ConstToggle:Set(false) end) end
                end
            end
        end,
    })

    -- ปุ่มเดียวใช้รวมทั้งงานช่างและงานก่อสร้าง
    Tab:Toggle({
        Title = "รับเงินอัตโนมัติ (ช่างและก่อสร้าง)",
        Desc = "เปิดใช้งาน: เก็บเงินให้อัตโนมัติทุก 3 งาน\nปิดใช้งาน: ไม่เก็บให้ (ต้องไปรับเองที่ NPC)",
        Value = switches.MechCollect,
        Callback = function(v)
            switches.MechCollect = v
            switches.ConstCollect = v
        end,
    })

    -- เลือกจุดงานแบบดรอปดาวน์ (เลือกได้หลายอัน) แทนสวิตช์แยกทีละจุด
    local function applySel(sel, map)
        local set = {}
        if type(sel) == "table" then
            for k, v in pairs(sel) do
                if type(v) == "string" then set[v] = true
                elseif type(k) == "string" and v == true then set[k] = true
                elseif type(v) == "table" and type(v.Title) == "string" then set[v.Title] = true end
            end
        elseif type(sel) == "string" then
            set[sel] = true
        end
        for name, key in pairs(map) do switches[key] = set[name] == true end
    end
    local MECH_MAP = {
        ["เครื่องยนต์"] = "MechEngine", ["เติมน้ำมัน"] = "MechOil",
        ["ล้อ"] = "MechWheel", ["เช็ดกระจก"] = "MechSweep",
    }
    Tab:Dropdown({
        Title = "จุดงานที่ต้องการทำ",
        Desc = "เลือกได้หลายจุด หากไม่เลือกจะไม่ทำจุดใด",
        Values = { "เครื่องยนต์", "เติมน้ำมัน", "ล้อ", "เช็ดกระจก" },
        Value = { "เครื่องยนต์", "เติมน้ำมัน", "ล้อ", "เช็ดกระจก" },
        Multi = true,
        AllowNone = true,
        Callback = function(sel) applySel(sel, MECH_MAP) end,
    })

    local statusPara = Tab:Paragraph({
        Title = "สถานะช่างซ่อมรถ",
        Desc = "พร้อมใช้งาน",
    })

    task.spawn(function()
        while not Module.Dead do
            local text = string.format("%s | จำนวนงานที่ทำ: %d", engine.status(), engine.jobs())
            pcall(function() statusPara:SetDesc(text) end)
            task.wait(0.5)
        end
    end)

    Tab:Button({
        Title = "สมัครงานช่างซ่อมรถทันที",
        Callback = function()
            task.spawn(engine.hire)
        end,
    })

    -- ออโต้งานก่อสร้าง (หมวดเดียวกับออโต้ช่าง ไม่เพิ่มแท็บ)
    local okC, cEngine = pcall(CreateConstructionEngine, {
        on = function(key) return switches[key] == true end,
        turnOff = function()
            switches.ConstFarm = false
            if ConstToggle then pcall(function() ConstToggle:Set(false) end) end
        end,
        notify = Notify,
        run = runEng,
    })
    if okC then
        Tab:Section({ Title = "งานก่อสร้าง" })
        ConstToggle = Tab:Toggle({
            Title = "งานก่อสร้างอัตโนมัติ",
            Value = false,
            Callback = function(v)
                switches.ConstFarm = v
                if v then
                    if switches.MechFarm then
                        switches.MechFarm = false
                        if MechToggle then pcall(function() MechToggle:Set(false) end) end
                    end
                end
            end,
        })
        local CONST_MAP = { ["ตอกตะปู"] = "ConstNail", ["เชื่อมเหล็ก"] = "ConstWeld", ["เจาะหิน"] = "ConstDrill" }
        Tab:Dropdown({
            Title = "จุดงานที่ต้องการทำ",
            Desc = "เลือกได้หลายจุด หากไม่เลือกจะไม่ทำจุดใด",
            Values = { "ตอกตะปู", "เชื่อมเหล็ก", "เจาะหิน" },
            Value = { "ตอกตะปู", "เชื่อมเหล็ก", "เจาะหิน" },
            Multi = true,
            AllowNone = true,
            Callback = function(sel) applySel(sel, CONST_MAP) end,
        })
        local cPara = Tab:Paragraph({ Title = "สถานะงานก่อสร้าง", Desc = "หยุดทำงาน" })
        task.spawn(function()
            while okC and cEngine and not Module.Dead do
                pcall(function()
                    cPara:SetDesc(string.format("%s | จำนวนงานที่ทำ: %d", cEngine.status(), cEngine.jobs()))
                end)
                task.wait(0.5)
            end
        end)
        Tab:Button({
            Title = "สมัครงานก่อสร้างทันที",
            Callback = function() task.spawn(cEngine.hire) end,
        })
    else
        warn("[RVX] ConstructionEngine error:", cEngine)
        Notify("ข้อผิดพลาด: งานก่อสร้างอัตโนมัติ", tostring(cEngine))
        cEngine = nil
    end

    -- แท็บ มองทะลุ (ESP) + ล็อคเป้า
    local okTab, espCleanup, addVisuals = pcall(BuildESPTab, Window, WindUI, Parent, Notify)
    if not okTab then
        addVisuals = nil
        warn("[RVX] BuildESPTab error:", espCleanup)
        Notify("ข้อผิดพลาด: ESP", tostring(espCleanup))
        espCleanup = function() end
    end

    -- แท็บ ผู้เล่น (วิ่งไม่เหนื่อย + ภาพและมุมมอง)
    local okRun, runCleanup = pcall(BuildRunTab, Parent, Notify, runEng or CreateRunEngine(), addVisuals)
    if not okRun then
        warn("[RVX] BuildRunTab error:", runCleanup)
        Notify("ข้อผิดพลาด: ผู้เล่น", tostring(runCleanup))
        runCleanup = function() end
    end

    -- ส่องไฟคุ้ยขยะ อยู่ในแท็บ ออโต้ฟาร์ม
    local okTR, trCleanup = pcall(BuildTrashSection, Tab, Notify, runEng, switches)
    if not okTR then
        warn("[RVX] BuildTrashSection error:", trCleanup)
        Notify("ข้อผิดพลาด: คุ้ยขยะ", tostring(trCleanup))
        trCleanup = function() end
    end

    -- งานขายยา อยู่ในแท็บ ออโต้ฟาร์ม (ต่อจากส่วนคุ้ยขยะ)
    local okDR, drCleanup = pcall(BuildDrugSection, Tab, Notify, runEng, switches)
    if not okDR then
        warn("[RVX] BuildDrugSection error:", drCleanup)
        Notify("ข้อผิดพลาด: งานขายยา", tostring(drCleanup))
        drCleanup = function() end
    end

    -- งานกวาดขยะ อยู่ในแท็บ ออโต้ฟาร์ม (ต่อจากงานขายยา)
    local okCL, clCleanup = pcall(BuildCleanSection, Tab, Notify, runEng, switches)
    if not okCL then
        warn("[RVX] BuildCleanSection error:", clCleanup)
        Notify("ข้อผิดพลาด: งานกวาดขยะ", tostring(clCleanup))
        clCleanup = function() end
    end

    -- งานร้าน Mixue อยู่ในแท็บ ออโต้ฟาร์ม (ต่อจากงานกวาดขยะ)
    local okMX, mxCleanup = pcall(BuildMixueSection, Tab, Notify, runEng, switches)
    if not okMX then
        warn("[RVX] BuildMixueSection error:", mxCleanup)
        Notify("ข้อผิดพลาด: งาน Mixue", tostring(mxCleanup))
        mxCleanup = function() end
    end

    -- แท็บ หา NPC
    local okNP, npCleanup = pcall(BuildNpcTab, Parent, Notify)
    if not okNP then
        warn("[RVX] BuildNpcTab error:", npCleanup)
        Notify("ข้อผิดพลาด: ค้นหา NPC", tostring(npCleanup))
        npCleanup = function() end
    end

    -- แท็บ บูสเฟรมเรต
    local okBO, boCleanup = pcall(BuildBoostTab, Parent, Notify)
    if not okBO then
        warn("[RVX] BuildBoostTab error:", boCleanup)
        Notify("ข้อผิดพลาด: ปรับปรุงเฟรมเรต", tostring(boCleanup))
        boCleanup = function() end
    end

    -- [RELOAD] รีเซ็ตสคริปต์: ปิดของเดิม ลบแท็บเดิม โหลดโค้ดล่าสุด แล้วสร้างใหม่ ไม่ต้องออกเกม
    -- ที่มาของโค้ด: (1) ลิงก์ที่วางในช่องด้านล่าง (จำไว้ในไฟล์) (2) ไฟล์ lineage.lua ในโฟลเดอร์ workspace ของ executor
    local URL_FILE = "RVX_lineage_url.txt"
    local LOCAL_FILE = "lineage.lua"
    local reloadUrl = ""
    pcall(function()
        if isfile and isfile(URL_FILE) then reloadUrl = (readfile(URL_FILE) or ""):gsub("%s+", "") end
    end)

    local reloading = false
    -- ดึงซอร์สโค้ดล่าสุดจากลิงก์ที่ตั้งไว้ หรือจากไฟล์ในเครื่อง
    local function fetchSource()
        if reloadUrl ~= "" then
            local sep = reloadUrl:find("?", 1, true) and "&" or "?"
            local ok, body = pcall(game.HttpGet, game, reloadUrl .. sep .. "rvx=" .. tostring(os.time()) .. tostring(math.random(1000, 9999)), true)
            if ok and type(body) == "string" and #body > 100 then return body, "ลิงก์" end
            return nil, "ไม่สามารถโหลดจากลิงก์ได้: " .. tostring(body)
        end
        local ok, body = pcall(function() return readfile(LOCAL_FILE) end)
        if ok and type(body) == "string" and #body > 100 then return body, "ไฟล์ " .. LOCAL_FILE end
        return nil, "ยังไม่ได้ตั้งลิงก์ และไม่พบไฟล์ " .. LOCAL_FILE .. " ใน workspace"
    end

    -- รีโหลดสคริปต์: ตรวจโค้ดใหม่ ปิดของเดิม แล้วสร้างใหม่
    local function doReload()
        if reloading then return end
        reloading = true
        local src, how = fetchSource()
        if not src then
            reloading = false
            Notify("รีโหลดสคริปต์", tostring(how))
            return
        end
        local fn, err = loadstring(src, "=lineage")
        if not fn then
            reloading = false
            Notify("รีโหลดไม่สำเร็จ", "ไม่สามารถคอมไพล์โค้ดใหม่ได้: " .. tostring(err) .. " (ใช้เวอร์ชันเดิมต่อ)")
            return
        end
        -- โค้ดใหม่ผ่านการคอมไพล์แล้ว ค่อยปิดของเดิม
        pcall(Module.Cleanup)
        local okRun, newMod = pcall(fn)
        if okRun and type(newMod) == "table" and newMod.Init then
            local okInit, e = pcall(newMod.Init, Window, WindUI)
            if okInit then
                pcall(function()
                    WindUI:Notify({ Title = "รีโหลดสคริปต์", Content = "โหลดเวอร์ชันล่าสุดเรียบร้อยแล้ว", Duration = 4 })
                end)
                return
            end
            warn("[RVX] reload Init error:", e)
            Notify("ข้อผิดพลาดขณะรีโหลด (Init)", tostring(e))
        else
            warn("[RVX] reload run error:", newMod)
            Notify("รีโหลดไม่สำเร็จ", tostring(newMod))
        end
        reloading = false
    end

    local RTab = Parent:Tab({ Title = "สคริปต์", Icon = "settings" })
    RTab:Section({ Title = "นำทาง" })
    RTab:Toggle({
        Title = "แสดงเส้นทางล่วงหน้า",
        Value = NavOpts.ShowPath,
        Callback = function(v) NavOpts.ShowPath = v end,
    })
    RTab:Toggle({
        Title = "ระบบเดินสำรองแบบกริด",
        Value = NavOpts.GridFallback,
        Callback = function(v) NavOpts.GridFallback = v end,
    })
    RTab:Section({ Title = "ไฮไลต์เป้าหมาย" })
    RTab:Toggle({
        Title = "ไฮไลต์เป้าหมายของระบบอัตโนมัติ",
        Desc = "เปิดใช้งาน: NPC ชิ้นส่วน และจุดขายที่ระบบเควสปืนอัตโนมัติกำลังเดินไปหา จะเรืองแสงสีทองทะลุกำแพง พร้อมแสดงชื่อและระยะทาง\nปิดใช้งาน: ไม่แสดง",
        Value = RVXM.Mark.Enabled,
        Callback = function(v)
            RVXM.Mark.Enabled = v
            if not v then RVXM.markClear() end
        end,
    })
    RTab:Section({ Title = "กดค้าง (ปุ่ม E)" })
    RTab:Toggle({
        Title = "ลดเวลากดค้างของระบบฟาร์มอัตโนมัติ",
        Desc = "จำกัดเวลากดค้างของ prompt ที่ระบบฟาร์มกด (ไม่เพิ่มเวลา หาก prompt สั้นกว่าค่าที่ตั้งอยู่แล้ว)",
        Value = RVXHold.Enabled,
        Callback = function(v)
            RVXHold.Enabled = v
            if not v then RVXHold.restore() end
            RVXHold.sync()
            RVXHold.refresh()
        end,
    })
    RTab:Toggle({
        Title = "เก็บของรวดเร็ว",
        Desc = "เปิดใช้งาน: จำกัดเวลากดค้างขณะเก็บของไม่เกินค่าที่ตั้งไว้ด้านล่าง (ค่าเริ่มต้น 2.5 วินาที)\nปิดใช้งาน: ใช้ความเร็วปกติของเกม\nหากเก็บของไม่ติด ให้ปิดตัวเลือกนี้หรือเพิ่มเวลา",
        Value = RVXHold.Manual,
        Callback = function(v)
            RVXHold.Manual = v
            if not v then RVXHold.restore() end
            RVXHold.sync()
            RVXHold.refresh()
        end,
    })
    RTab:Slider({
        Title = "เวลากดค้างสูงสุด (วินาที)",
        Step = 0.1,
        Value = { Min = 0.1, Max = 3, Default = RVXHold.Seconds },
        Callback = function(v)
            RVXHold.Seconds = tonumber(v) or 0.4
            RVXHold.refresh()
        end,
    })
    RTab:Slider({
        Title = "เวลากดค้างสูงสุดขณะเก็บของ (วินาที)",
        Step = 0.1,
        Value = { Min = 0.5, Max = 5, Default = RVXHold.PickupSeconds },
        Callback = function(v)
            RVXHold.PickupSeconds = tonumber(v) or 2.5
            RVXHold.refresh()
        end,
    })
    RVXHold.sync() -- ค่าเริ่มต้นปิดอยู่ จึงไม่ต่อ PromptShown จนกว่าผู้ใช้จะเปิดสวิตช์เก็บของเร็ว
    RTab:Section({ Title = "อัปเดตสคริปต์" })
    RTab:Input({
        Title = "ลิงก์สคริปต์ (raw)",
        Desc = "หากเว้นว่าง ระบบจะอ่านไฟล์ lineage.lua จาก workspace",
        Value = reloadUrl,
        Placeholder = "https://raw.githubusercontent.com/.../lineage.lua",
        Callback = function(v)
            reloadUrl = tostring(v or ""):gsub("%s+", "")
            pcall(function() if writefile then writefile(URL_FILE, reloadUrl) end end)
        end,
    })
    RTab:Button({
        Title = "รีเซ็ตและโหลดใหม่",
        Desc = "โหลดเวอร์ชันล่าสุดโดยไม่ต้องออกจากเกม",
        Callback = function() task.spawn(doReload) end,
    })

    for title, rec in pairs(UI.tabs) do
        if rec.gen ~= myGen then
            -- แท็บที่เลิกใช้แล้ว: ลบเฉพาะปุ่มข้างในออก แล้วซ่อนปุ่มแท็บ (ไม่ Destroy ตัวแท็บ)
            -- ห้ามทำลายส่วนในของแท็บ (kill) เพราะ WindUI SelectTab ยังวนอ่าน Frame ของทุกแท็บ จะ error ทุกครั้งที่กดแท็บ
            for _, it in ipairs(rec.items) do kill(it) end
            rec.items = {}
            pcall(function()
                local main = rec.tab.UIElements and rec.tab.UIElements.Main
                if main then main.Visible = false end
            end)
            UI.tabs[title] = nil
        end
    end

    -- ปิดการทำงานและล้างทรัพยากรทั้งหมดของโมดูล
    Module.Cleanup = function()
        Module.Dead = true
        pcall(engine.stop)
        pcall(espCleanup)
        pcall(runCleanup)
        pcall(trCleanup)
        pcall(drCleanup)
        pcall(clCleanup)
        pcall(mxCleanup)
        pcall(boCleanup)
        pcall(npCleanup)
        pcall(RVXM.markClear)
        RVXHold.Enabled = false
        RVXHold.Manual = false
        pcall(RVXHold.sync)
        pcall(RVXHold.restore)
        if cEngine then pcall(cEngine.stop) end
    end
    UI.cleanup = Module.Cleanup -- ให้การรันรอบถัดไปปิดรอบนี้ก่อนเริ่มทำงาน

    -- [PERSIST] โหลดค่าที่ "ผู้ใช้กดบันทึกเอง" ไว้ใน ตั้งค่า > บันทึก Config กลับเข้าสวิตช์ทุกตัว (Set -> เรียก Callback)
    -- ไม่มีการบันทึกอัตโนมัติ: ถ้าไม่ได้กดบันทึก ออกแล้วเข้าใหม่จะเป็นค่าเริ่มต้น
    do
        local cfg = Window.CurrentConfig
        if cfg and cfg.Load then
            task.spawn(function()
                task.wait(1) -- รอให้ UI ทุกตัวสร้างและลงทะเบียนครบก่อน
                if Module.Dead or UI.gen ~= myGen then return end
                pcall(cfg.Load, cfg)
            end)
        end
    end

    return true
end

return Module
end)()
return RVXPort.run(__RVX_MODULE, "Lineage I")
