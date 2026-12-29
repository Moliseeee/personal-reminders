-- 在 Mac「脚本编辑器」点 ▶。先预览再勾选，脚本不发起网络请求、不删除、不修改旧提醒。
-- 提醒时间按北京时间显示。默认账户若开启 iCloud，会按系统设置同步。
-- 校历仅作辅助，最终请以学校教务系统为准。
property planName : "学习与选课 · 2027 春"
property sourcePage : "https://civil.bjtu.edu.cn/cms/item/24062.html"
property portal : "https://mis.bjtu.edu.cn/"

on pad2(n)
	return text -2 thru -1 of ("0" & (n as string))
end pad2

on stamp(d)
	return (year of d as string) & "-" & my pad2(month of d as integer) & "-" & my pad2(day of d) & "  " & my pad2(hours of d) & ":" & my pad2(minutes of d)
end stamp

on bjDate(y, m, d, h, minutePart)
	set x to current date
	set day of x to 1
	set year of x to y
	set month of x to m
	set day of x to d
	set time of x to h * hours + minutePart * minutes
	return x
end bjDate

on buildPlan(nowBJ)
	set infoText to "北京交通大学本科生选课，2026–2027 学年第二学期。时间按北京时间。请核对所在学院通知与本人培养方案。" & return & "教务入口（32.教务系统） " & portal & return & "时间表 " & sourcePage
	-- 每一行依次为提醒时间、标题、备注、去重标记、截止或开始时间。
	set planRows to {}
	repeat with r in {¬
		{2026, 12, 29, 17, 60, "提交任选课等志愿 · 17:00 截止", "第 3 阶段，任选课、其他专业课程和本研互选课程。志愿不分先后。"}, ¬
		{2026, 12, 30, 13, 15, "登录教务系统 · 13:00 开始补退选", "第 4 阶段，任选课、其他专业课程和本研互选课程，时间优先。"}, ¬
		{2026, 12, 31, 17, 60, "核对选课结果 · 17:00 本轮结束", "第 4 阶段结束。检查是否有漏选、误选或课表冲突。"}, ¬
		{2027, 3, 1, 13, 15, "春季补退选 · 13:00 开始", "第 7 阶段，本科生课程和本研互选课程。可补可退。"}, ¬
		{2027, 3, 5, 17, 120, "最后核对退课 · 17:00 退选截止", "第 7 阶段结束。下一阶段只可补选。"}, ¬
		{2027, 3, 8, 13, 15, "春季第二周 · 13:00 起仅补选", "第 8 阶段，不可退选。"}, ¬
		{2027, 3, 12, 17, 60, "确认最终课表 · 17:00 补选截止", "第 8 阶段结束。对照培养方案确认学分和上课时间。"}}
		set eventAt to my bjDate(item 1 of r, item 2 of r, item 3 of r, item 4 of r, 0)
		if eventAt > nowBJ then
			set alertAt to eventAt - (item 5 of r) * minutes
			if alertAt ≤ nowBJ then set alertAt to nowBJ + 30
			if alertAt ≥ eventAt then set alertAt to eventAt
			set end of planRows to {alertAt, item 6 of r, (item 7 of r) & return & infoText, "[BJTU-" & (my stamp(eventAt)) & "]", eventAt}
		end if
	end repeat
	return planRows
end buildPlan

on previewRows(planRows)
	set rowNames to {}
	repeat with r in planRows
		set end of rowNames to (my stamp(item 1 of r)) & "   " & (item 2 of r)
	end repeat
	return rowNames
end previewRows

on run
	if (time to GMT) is not 28800 then
		display dialog "本版计划按北京时间（UTC+8）编排。当前系统时区不同，未写入任何提醒。" buttons {"知道了"} default button 1
		return
	end if
	set planRows to my buildPlan(current date)
	if planRows is {} then
		display dialog "本期选课节点均已结束，无需导入。" buttons {"完成"} default button 1
		return
	end if
	set rowNames to my previewRows(planRows)
	set chosenRows to choose from list rowNames with title "北交大选课 · 北京时间" with prompt "左侧为提醒时间，标题中为学校时间。按住 ⌘ 多选，⌘A 全选。已过期的选课节点已隐藏。" OK button name "下一步" cancel button name "取消" with multiple selections allowed
	if chosenRows is false then return
	set targetName to planName
	display dialog "将把所选 " & (count chosenRows) & " 条写入默认账户的「" & targetName & "」列表。首次运行会新建列表。已导入的项目按备注标记跳过，不修改旧任务。请避免使用同名共享列表。" buttons {"取消", "确认导入"} default button "确认导入" cancel button "取消"
	set addedCount to 0
	set skipCount to 0
	try
		tell application "/System/Applications/Reminders.app"
			set acct to default account
			set matchesFound to (every list of acct whose name is targetName)
			if (count matchesFound) > 1 then error "默认账户中有多个同名列表，请先区分列表名称。"
			if (count matchesFound) = 0 then
				set dest to make new list at end of lists of acct with properties {name:targetName}
			else
				set dest to item 1 of matchesFound
			end if
			set existingBodies to (get body of every reminder of dest)
		end tell
		repeat with k from 1 to count planRows
			if (item k of rowNames) is in chosenRows then
				set {alertAt, taskTitle, taskNotes, taskID, eventAt} to item k of planRows
				set alreadyAdded to false
				repeat with oldNote in existingBodies
					if (contents of oldNote) is not missing value then
						if (oldNote as text) contains taskID then set alreadyAdded to true
					end if
				end repeat
				if alreadyAdded or eventAt ≤ (current date) then
					set skipCount to skipCount + 1
				else
					if alertAt ≤ (current date) then
						set alertAt to (current date) + 15
						if alertAt > eventAt then set alertAt to eventAt
					end if
					set noteText to taskNotes & return & taskID
					tell application "/System/Applications/Reminders.app"
						make new reminder at end of reminders of dest with properties {name:taskTitle, body:noteText, due date:eventAt, remind me date:alertAt}
					end tell
					set addedCount to addedCount + 1
				end if
			end if
		end repeat
	on error errText number errNo
		display dialog "已新增 " & addedCount & " 条，导入中止。" & return & errText & " (" & errNo & ")" & return & "如果授权被拒绝，请检查系统设置 → 隐私与安全性 → 自动化 → 脚本编辑器。重试时会跳过已有标记。" buttons {"关闭"} default button 1
		return
	end try
	display dialog "新增 " & addedCount & " 条，跳过重复或过期 " & skipCount & " 条。请在「提醒事项」中核对时间，并确认已允许通知。" buttons {"完成"} default button 1
end run
