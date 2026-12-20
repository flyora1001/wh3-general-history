-- 전역 네임스페이스 (추후 UI/애니메이션 스크립트에서 직접 참조)
GH_History = GH_History or {}
GH_History.state = GH_History.state or {
    initialized = false,
    start_turn = 1,
    lang = "",            -- UI 언어 설정 ("ko" | "en", 비어 있으면 자동 감지)
    initial_regions = {}, -- [region_key] = { faction = "...", x = 0, y = 0 }
    generals = {},        -- [cqi_str] = { cqi = 0, faction = "...", subtype = "...", is_human = false }
    last_pos = {},        -- [cqi_str] = { x = 0, y = 0 } (중복 이동 필터링용)
    timeline = {}         -- 시간순 통합 이벤트 배열
}

local MOD_PREFIX = "[GeneralHistory] "

-- 1. 추적 대상 판별 (영웅 제외, 플레이어 / 동맹·봉신 / 전쟁 중인 적 군주)
local function should_track_character(character)
    if not character or character:is_null_interface() then
        return false
    end

    if not cm:char_is_general_with_army(character) then
        return false
    end

    local char_faction = character:faction()
    if char_faction:is_human() then
        return true
    end

    local player_faction = cm:get_local_faction(true)
    if player_faction then
        -- 전쟁 중인 적, 군사/방어 동맹, 봉신 모두 추적
        if player_faction:at_war_with(char_faction)
            or player_faction:allied_with(char_faction)
            or char_faction:is_vassal_of(player_faction) then
            return true
        end
    end

    return false
end

-- 2. 최초 1회: 전체 지역 초기 소유권 및 정착지 좌표 스냅샷
local function capture_initial_regions()
    if GH_History.state.initialized then
        return
    end

    local region_list = cm:model():world():region_manager():region_list()
    local count = 0

    for i = 0, region_list:num_items() - 1 do
        local region = region_list:item_at(i)
        local r_key = region:name()
        local owner = region:is_abandoned() and "abandoned" or region:owning_faction():name()
        local settlement = region:settlement()

        GH_History.state.initial_regions[r_key] = {
            faction = owner,
            x = settlement:logical_position_x(),
            y = settlement:logical_position_y()
        }
        count = count + 1
    end

    GH_History.state.start_turn = cm:turn_number()
    GH_History.state.initialized = true

    out(string.format(
        "%s초기 맵 스냅샷 완료! (시작 턴: %d | 기록된 지역: %d개)",
        MOD_PREFIX, GH_History.state.start_turn, count
    ))
end

-- 3. 군주 이벤트 기록 (SPAWN, MOVE, BATTLE, WAR_START)
local function record_char_event(event_type, character, extra)
    local cqi = character:command_queue_index()
    local cqi_key = tostring(cqi)
    local x = character:logical_position_x()
    local y = character:logical_position_y()
    local turn = cm:turn_number()

    -- 장군 메타데이터 최초 등록
    if not GH_History.state.generals[cqi_key] then
        GH_History.state.generals[cqi_key] = {
            cqi = cqi,
            faction = character:faction():name(),
            subtype = character:character_subtype_key(),
            is_human = character:faction():is_human()
        }
    end

    -- 직전 좌표와 동일한 연속 MOVE 중복 생략
    local prev = GH_History.state.last_pos[cqi_key]
    if event_type == "MOVE" and prev and prev.x == x and prev.y == y then
        return
    end
    GH_History.state.last_pos[cqi_key] = { x = x, y = y }

    local ev = {
        turn = turn,
        type = event_type,
        cqi = cqi,
        faction = character:faction():name(),
        x = x,
        y = y
    }
    if extra and extra ~= "" then
        ev.extra = extra
    end
    table.insert(GH_History.state.timeline, ev)
    local idx = #GH_History.state.timeline

    out(string.format(
        "%s[타임라인 #%d] Turn %d | %s | CQI:%d | Pos:(%d, %d) %s",
        MOD_PREFIX, idx, turn, event_type, cqi, x, y, extra or ""
    ))
    return idx, ev
end

-- 4. 지역 소유권 변경 기록 (REGION_CHANGE: OCCUPY / RAZE 구분, 동일 턴 중복 방지)
local function record_region_event(region, prev_faction, reason)
    if not region or region:is_null_interface() then return nil, nil end
    local r_key = region:name()
    local is_razed = region:is_abandoned()
    local new_owner = is_razed and "abandoned" or region:owning_faction():name()
    local prev_owner = "abandoned"
    if type(prev_faction) == "string" and prev_faction ~= "" then
        prev_owner = prev_faction
    elseif prev_faction and type(prev_faction) ~= "string" then
        pcall(function()
            if not prev_faction:is_null_interface() then
                prev_owner = prev_faction:name()
            end
        end)
    end

    local turn = cm:turn_number()
    -- 동일 턴에 같은 지역의 같은 소유자로 이미 기록되어 있으면 중복 생략
    local tl = GH_History.state.timeline
    for i = #tl, 1, -1 do
        local old = tl[i]
        if old.turn ~= turn then break end
        if old.type == "REGION_CHANGE" and old.region == r_key and old.faction == new_owner then
            return i, old
        end
    end

    local x, y = 0, 0
    pcall(function()
        local settlement = region:settlement()
        if settlement and not settlement:is_null_interface() then
            x = settlement:logical_position_x()
            y = settlement:logical_position_y()
        end
    end)

    local action_tag = is_razed and "RAZE" or "OCCUPY"
    local extra_str = (reason and reason ~= "") and (action_tag .. "|" .. tostring(reason)) or action_tag

    local ev = {
        turn = turn,
        type = "REGION_CHANGE",
        region = r_key,
        prev_faction = prev_owner,
        faction = new_owner,
        x = x,
        y = y
    }
    if extra_str and extra_str ~= "" then
        ev.extra = extra_str
    end
    table.insert(GH_History.state.timeline, ev)
    local idx = #GH_History.state.timeline

    out(string.format(
        "%s[타임라인 #%d] Turn %d | REGION_CHANGE (%s) | %s: %s -> %s | Pos:(%d, %d)",
        MOD_PREFIX, idx, turn, extra_str, r_key, prev_owner, new_owner, x, y
    ))
    return idx, ev
end

-- 4-a. 현재 캠페인 전체 영토 소유권을 타임라인과 동기화 (누락된 점령/파괴/연방 자동 보완)
function GH_History.sync_current_regions()
    if not GH_History.state or not GH_History.state.initial_regions then return 0 end

    local expected = {}
    for r_key, reg in pairs(GH_History.state.initial_regions) do
        expected[r_key] = reg.faction or "abandoned"
    end
    for _, ev in ipairs(GH_History.state.timeline or {}) do
        if ev.type == "REGION_CHANGE" and ev.region then
            expected[ev.region] = ev.faction or "abandoned"
        end
    end

    local added = 0
    local ok, region_list = pcall(function() return cm:model():world():region_manager():region_list() end)
    if not ok or not region_list then return 0 end

    for i = 0, region_list:num_items() - 1 do
        local region = region_list:item_at(i)
        if region and not region:is_null_interface() then
            local r_key = region:name()
            local live_owner = region:is_abandoned() and "abandoned" or region:owning_faction():name()
            local prev_owner = expected[r_key]
            if prev_owner ~= nil and prev_owner ~= live_owner then
                record_region_event(region, prev_owner, "sync")
                expected[r_key] = live_owner
                added = added + 1
            end
        end
    end

    if added > 0 then
        out(string.format("%s영토 동기화: 누락된 점령/변경 %d건 자동 보완 완료", MOD_PREFIX, added))
    end
    return added
end

-- 4-0. 정착지 약탈 기록 (SACK: 소유권 변경 없이 약탈만 발생)
local function record_sack_event(character, garrison_residence)
    if not character or character:is_null_interface() then return nil, nil end
    local region = garrison_residence and garrison_residence:region() or nil
    local r_key = region and region:name() or ""
    local victim = "abandoned"
    if region and not region:is_abandoned() then
        victim = region:owning_faction():name()
    end

    local x = character:logical_position_x()
    local y = character:logical_position_y()
    if region then
        local settlement = region:settlement()
        if settlement and not settlement:is_null_interface() then
            x = settlement:logical_position_x()
            y = settlement:logical_position_y()
        end
    end

    local turn = cm:turn_number()
    local ev = {
        turn = turn,
        type = "SACK",
        cqi = character:command_queue_index(),
        region = r_key,
        prev_faction = victim,
        faction = character:faction():name(),
        x = x,
        y = y,
        extra = "SACK"
    }
    table.insert(GH_History.state.timeline, ev)
    local idx = #GH_History.state.timeline

    out(string.format(
        "%s[타임라인 #%d] Turn %d | SACK | %s sacked %s (%s) | Pos:(%d, %d)",
        MOD_PREFIX, idx, turn, ev.faction, r_key, victim, x, y
    ))
    return idx, ev
end

-- 4-1. 이벤트 태그 설정 API (UI 퀵 태그 바에서 호출)
function GH_History.set_event_tag(event_idx, tag_value)
    if not GH_History.state or not GH_History.state.timeline then return false end
    local ev = GH_History.state.timeline[event_idx]
    if not ev then return false end
    local val = tostring(tag_value or "")
    ev.tag = (val ~= "") and val or nil
    out(string.format("%s[태그 지정] 타임라인 #%d -> %s", MOD_PREFIX, event_idx, val))
    return true
end

local function notify_quick_tag(event_idx, ev)
    if event_idx and ev and GH_UI and type(GH_UI.show_quick_tag_bar) == "function" then
        pcall(function()
            GH_UI.show_quick_tag_bar(event_idx, ev)
        end)
    end
end

-- 4-2. 최초 1회: 시작 시점 추적 대상 군주 초기 위치 스냅샷
local function capture_initial_generals()
    local faction_list = cm:model():world():faction_list()
    local count = 0

    for i = 0, faction_list:num_items() - 1 do
        local faction = faction_list:item_at(i)
        if faction and not faction:is_null_interface() and not faction:is_dead() then
            local char_list = faction:character_list()
            for j = 0, char_list:num_items() - 1 do
                local char = char_list:item_at(j)
                if should_track_character(char) then
                    record_char_event("SPAWN", char, "INITIAL")
                    count = count + 1
                end
            end
        end
    end

    out(string.format("%s초기 군주 스냅샷 완료! (기록된 군주: %d명)", MOD_PREFIX, count))
end

-- 5. 이벤트 리스너 등록
local function setup_listeners()
    local was_initialized = GH_History.state.initialized
    capture_initial_regions()
    if not was_initialized then
        capture_initial_generals()
    end

    out(string.format(
        "%s초기화 완료! (현재 턴: %d | 누적 타임라인 이벤트: %d건)",
        MOD_PREFIX, cm:turn_number(), #GH_History.state.timeline
    ))

    -- 군주 생성/모집
    core:add_listener(
        "GH_CharacterCreated",
        "CharacterCreated",
        function(context) return should_track_character(context:character()) end,
        function(context) record_char_event("SPAWN", context:character()) end,
        true
    )

    -- 군주 이동 종료
    core:add_listener(
        "GH_CharacterMoved",
        "CharacterFinishedMovingEvent",
        function(context) return should_track_character(context:character()) end,
        function(context) record_char_event("MOVE", context:character()) end,
        true
    )

    -- 전투 완료 (전투당 1회만 기록, 승자/패자 명시 — 거리 기반 중복 필터 불필요)
    core:add_listener(
        "GH_BattleCompleted",
        "BattleCompleted",
        true,
        function()
            local pb = cm:model():pending_battle()
            if not pb then return end

            local att_char, def_char = nil, nil
            local att_faction, def_faction = nil, nil
            local att_cqi, def_cqi = nil, nil
            local att_x, att_y, def_x, def_y = nil, nil, nil, nil

            pcall(function()
                if pb:has_attacker() then
                    att_char = pb:attacker()
                    if att_char and not att_char:is_null_interface() then
                        att_faction = att_char:faction():name()
                        att_cqi = att_char:command_queue_index()
                        att_x = att_char:logical_position_x()
                        att_y = att_char:logical_position_y()
                    end
                end
            end)
            pcall(function()
                if pb:has_defender() then
                    def_char = pb:defender()
                    if def_char and not def_char:is_null_interface() then
                        def_faction = def_char:faction():name()
                        def_cqi = def_char:command_queue_index()
                        def_x = def_char:logical_position_x()
                        def_y = def_char:logical_position_y()
                    end
                end
            end)

            -- 전멸 등으로 pb:attacker()/defender()가 비어 있을 때 캐시 폴백
            if not att_faction then
                pcall(function()
                    local cqi, _, f_name = cm:pending_battle_cache_get_attacker(1)
                    if f_name and f_name ~= "" then
                        att_faction = f_name
                        att_cqi = att_cqi or cqi
                    end
                end)
            end
            if not def_faction then
                pcall(function()
                    local cqi, _, f_name = cm:pending_battle_cache_get_defender(1)
                    if f_name and f_name ~= "" then
                        def_faction = f_name
                        def_cqi = def_cqi or cqi
                    end
                end)
            end

            if not att_faction and not def_faction then return end

            -- 전투 좌표 (공격자 우선, 없으면 방어자)
            local bx = att_x or def_x
            local by = att_y or def_y
            if not bx or not by then return end

            -- 승자/패자 판정
            local att_won = false
            local def_won = false
            pcall(function() att_won = cm:pending_battle_cache_attacker_victory() end)
            pcall(function() def_won = cm:pending_battle_cache_defender_victory() end)
            if not att_won and not def_won then
                pcall(function() att_won = pb:attacker_won() end)
                pcall(function() def_won = pb:defender_won() end)
            end
            if not att_won and not def_won then
                if att_char then pcall(function() att_won = att_char:won_battle() end) end
                if def_char then pcall(function() def_won = def_char:won_battle() end) end
            end

            local winner_faction = att_won and att_faction or (def_won and def_faction or att_faction)
            local loser_faction = att_won and def_faction or (def_won and att_faction or def_faction)

            -- 전투 유형 판정
            local is_siege = false
            local is_ambush = false
            pcall(function()
                is_siege = pb:has_contested_garrison() or (pb:battle_type() == "settlement_standard")
                if type(pb.ambush_battle) == "function" then
                    is_ambush = pb:ambush_battle()
                end
            end)
            local battle_tag = is_siege and "SIEGE" or (is_ambush and "AMBUSH" or "FIELD")

            -- 플레이어 / 동맹 관점 우선 선택 (전투당 대표 1건)
            local player_name = cm:get_local_faction_name(true) or ""
            local player_fac = cm:get_local_faction(true)
            local function is_ally_name(fname)
                if not fname or fname == "" or not player_fac then return false end
                local f = cm:get_faction(fname)
                if f and not f:is_null_interface() then
                    return player_fac:allied_with(f) or f:is_vassal_of(player_fac)
                end
                return false
            end

            local primary_faction, primary_cqi, primary_char, result_tag, side_tag
            if att_faction == player_name or def_faction == player_name then
                primary_faction = player_name
                primary_cqi = (att_faction == player_name) and att_cqi or def_cqi
                primary_char = (att_faction == player_name) and att_char or def_char
                result_tag = (winner_faction == player_name) and "VICTORY" or "DEFEAT"
                side_tag = "PLAYER"
            elseif is_ally_name(att_faction) or is_ally_name(def_faction) then
                local ally_is_att = is_ally_name(att_faction)
                primary_faction = ally_is_att and att_faction or def_faction
                primary_cqi = ally_is_att and att_cqi or def_cqi
                primary_char = ally_is_att and att_char or def_char
                result_tag = (winner_faction == primary_faction) and "VICTORY" or "DEFEAT"
                side_tag = "ALLY"
            else
                local win_is_att = (winner_faction == att_faction)
                primary_faction = winner_faction or att_faction
                primary_cqi = win_is_att and att_cqi or def_cqi
                primary_char = win_is_att and att_char or def_char
                result_tag = "VICTORY"
                side_tag = "AI"
            end

            if primary_char and not primary_char:is_null_interface() and primary_cqi then
                local cqi_key = tostring(primary_cqi)
                if not GH_History.state.generals[cqi_key] then
                    GH_History.state.generals[cqi_key] = {
                        cqi = primary_cqi,
                        faction = primary_char:faction():name(),
                        subtype = primary_char:character_subtype_key(),
                        is_human = primary_char:faction():is_human()
                    }
                end
            end

            local ev = {
                turn = cm:turn_number(),
                type = "BATTLE",
                cqi = primary_cqi,
                faction = primary_faction,
                winner = winner_faction,
                loser = loser_faction,
                x = bx,
                y = by,
                extra = string.format("%s|%s|%s", battle_tag, result_tag, side_tag)
            }
            table.insert(GH_History.state.timeline, ev)
            local idx = #GH_History.state.timeline

            if side_tag == "PLAYER" then
                notify_quick_tag(idx, ev)
            end
        end,
        true
    )

    -- 전쟁 선포 시 적 군주 위치 스냅샷
    core:add_listener(
        "GH_WarDeclared",
        "NegativeDiplomaticEvent",
        function(context) return context:is_war() end,
        function(context)
            local proposer = context:proposer()
            local recipient = context:recipient()
            local enemy = nil

            if proposer:is_human() then enemy = recipient
            elseif recipient:is_human() then enemy = proposer end

            if enemy then
                local char_list = enemy:character_list()
                local notified = false
                for i = 0, char_list:num_items() - 1 do
                    local char = char_list:item_at(i)
                    if cm:char_is_general_with_army(char) then
                        local idx, ev = record_char_event("WAR_START", char)
                        if not notified then
                            notify_quick_tag(idx, ev)
                            notified = true
                        end
                    end
                end
            end
        end,
        true
    )

    -- 지역 소유권 변경 (점령, 파괴, 연방 등)
    core:add_listener(
        "GH_RegionFactionChange",
        "RegionFactionChangeEvent",
        true,
        function(context)
            local reg, prev_fac, reason = nil, nil, ""
            pcall(function() reg = context:region() end)
            pcall(function() prev_fac = context:previous_faction() end)
            pcall(function() reason = context:reason() end)
            if not reg or reg:is_null_interface() then return end

            local idx, ev = record_region_event(reg, prev_fac, reason)
            local pf = cm:get_local_faction_name(true)
            if pf and pf ~= "" and ev and (ev.faction == pf or ev.prev_faction == pf) then
                notify_quick_tag(idx, ev)
            end
        end,
        true
    )

    -- 정착지 점령 보조 리스너 (RegionFactionChangeEvent 누락 방지)
    core:add_listener(
        "GH_GarrisonOccupied",
        "GarrisonOccupiedEvent",
        true,
        function(context)
            local reg = nil
            pcall(function() reg = context:garrison_residence():region() end)
            if not reg or reg:is_null_interface() then return end

            local idx, ev = record_region_event(reg, nil, "occupied")
            local pf = cm:get_local_faction_name(true)
            if pf and pf ~= "" and ev and (ev.faction == pf or ev.prev_faction == pf) then
                notify_quick_tag(idx, ev)
            end
        end,
        true
    )

    -- 정착지 약탈 (소유권 변동 없는 약탈 기록)
    core:add_listener(
        "GH_SettlementSacked",
        "CharacterSackedSettlement",
        function(context) return should_track_character(context:character()) end,
        function(context)
            local idx, ev = record_sack_event(context:character(), context:garrison_residence())
            local pf = cm:get_local_faction_name(true)
            if pf and pf ~= "" and ev and (ev.faction == pf or ev.prev_faction == pf) then
                notify_quick_tag(idx, ev)
            end
        end,
        true
    )
end

-- 6. 세이브/로드 영속화
cm:add_saving_game_callback(function(context)
    cm:save_named_value("GH_History_State", GH_History.state, context)
end)

-- 기본값으로 nil 대신 GH_History.state 테이블 자체를 전달하고 누락 필드 보정
cm:add_loading_game_callback(function(context)
    local loaded = cm:load_named_value("GH_History_State", GH_History.state, context)
    if type(loaded) == "table" then
        GH_History.state = loaded
    end
    GH_History.state.initial_regions = GH_History.state.initial_regions or {}
    GH_History.state.generals = GH_History.state.generals or {}
    GH_History.state.last_pos = GH_History.state.last_pos or {}
    GH_History.state.timeline = GH_History.state.timeline or {}
end)

cm:add_first_tick_callback(function()
    setup_listeners()
end)