GH_UI = GH_UI or {}
GH_UI.is_open = false
GH_UI.panel = nil
GH_UI.map_bg = nil
GH_UI.map_canvas = nil
GH_UI.markers = {}
GH_UI.marker_meta = {}
GH_UI.filtered_timeline = {}
GH_UI.map_x = 0
GH_UI.map_y = 0

-- 줌 / 팬 상태 (100% ~ 400%)
local ZOOM_LEVELS = { 1.0, 1.5, 2.0, 3.0, 4.0 }
GH_UI.zoom_idx = 1
GH_UI.zoom = 1.0
GH_UI.pan_x = 0
GH_UI.pan_y = 0
GH_UI.last_canvas_x = 0
GH_UI.last_canvas_y = 0
GH_UI.is_dragging = false
GH_UI.drag_idle_ticks = 0

-- 클릭-센터링 투명 격자 (드래그 대신 안정적인 위치 이동)
local CLICK_GRID_COLS = 8
local CLICK_GRID_ROWS = 5
GH_UI.click_tiles = {}

-- 재생 및 필터 상태 (0: 전체, 1: 내 세력만, 2: 내 세력 + 동맹/봉신, 3: 태그된 중요 이벤트)
GH_UI.is_playing = false
GH_UI.play_index = 0
GH_UI.play_interval_ms = 250
GH_UI.filter_mode = 0
-- 인게임 표시 턴 범위 (기본 직전 30턴, 버튼으로 30 -> 60 -> 100 -> 전체 전환)
local TURN_WINDOWS = { 30, 60, 100, 0 }
GH_UI.turn_window_idx = 1

-- 퀵 태그 바 상태
GH_UI.quick_tag_bar = nil
GH_UI.quick_tag_event_idx = nil
GH_UI.quick_tag_last_ev = nil

-- 언어 상태 ("ko" | "en")
GH_UI.lang = "en"

local MOD_PREFIX = "[GeneralHistory UI] "
local PANEL_W, PANEL_H = 1100, 760
local MAP_PAD_X, MAP_PAD_Y = 30, 60
local MAP_W, MAP_H = PANEL_W - (MAP_PAD_X * 2), 610

-- 한/영 다국어 사전
local I18N = {
    ko = {
        hud_tooltip = "장군 연대기 지도 (타임라인 보기)\n※ 게임 저장(수동 저장 / Ctrl+S / 턴 종료 자동 저장) 시 워해머 3 설치 폴더에 gh_history_export.json이 자동 생성됩니다.",
        close_tooltip = "닫기",
        btn_play = "재생",
        btn_pause = "일시정지",
        btn_reset = "초기화",
        btn_show_all = "전체 보기",
        btn_lang = "언어: 한",
        btn_zoom_out = "축소 -",
        btn_zoom_in = "확대 +",
        btn_pan_left = "좌",
        btn_pan_up = "상",
        btn_pan_down = "하",
        btn_pan_right = "우",
        btn_focus = "최근 위치",
        zoom_in_tip = "확대 (확대 후 지도 아무 곳이나 클릭하면 해당 위치가 중앙으로 이동)",
        zoom_out_tip = "축소",
        zoom_reset_tip = "100%로 초기화",
        focus_tip = "최근 이벤트 위치로 확대 이동",
        filter_all = "필터: 전체",
        filter_mine = "필터: 내 세력",
        filter_allies = "필터: 동맹 포함",
        filter_tagged = "필터: 태그 ★",
        range_turns = "기간: 최근 %d턴",
        range_all = "기간: 전체 턴",
        status_ready_init = "준비",
        status_no_data = "타임라인 데이터 없음",
        status_all = "전체 이벤트 (%d / %d)",
        status_ready = "준비 (0 / %d)",
        status_finished = "완료 (%d / %d)",
        status_step = "턴 %d | #%d/%d | %s",
        tooltip_base = "[#%d] %d턴 - %s\n세력: %s\n좌표: (%d, %d)",
        tooltip_tag = "\n태그: ★ %s",
        tooltip_info = "\n정보: %s",
        tooltip_note = "\n메모: %s",
        qtag_title = "%d턴 | %s | 태그를 선택하세요",
        tag_IMPORTANT = "★ 중요",
        tag_DECISIVE = "결전",
        tag_CRISIS = "위기",
        tag_COUNTER = "반격",
        tag_EXPANSION = "확장"
    },
    en = {
        hud_tooltip = "General History Map (View Timeline)\n* Saving the game (Manual / Ctrl+S / End-of-Turn Autosave) automatically creates gh_history_export.json in your WH3 install folder.",
        close_tooltip = "Close",
        btn_play = "Play",
        btn_pause = "Pause",
        btn_reset = "Reset",
        btn_show_all = "Show All",
        btn_lang = "Lang: EN",
        btn_zoom_out = "Zoom -",
        btn_zoom_in = "Zoom +",
        btn_pan_left = "Left",
        btn_pan_up = "Up",
        btn_pan_down = "Down",
        btn_pan_right = "Right",
        btn_focus = "Focus",
        zoom_in_tip = "Zoom In (click anywhere on the map to recenter there)",
        zoom_out_tip = "Zoom Out",
        zoom_reset_tip = "Reset Zoom (100%)",
        focus_tip = "Zoom & center on latest event",
        filter_all = "Filter: All",
        filter_mine = "Filter: Mine",
        filter_allies = "Filter: Allies",
        filter_tagged = "Filter: Tagged ★",
        range_turns = "Range: %dT",
        range_all = "Range: All",
        status_ready_init = "Ready",
        status_no_data = "No Timeline Data",
        status_all = "All Events (%d / %d)",
        status_ready = "Ready (0 / %d)",
        status_finished = "Finished (%d / %d)",
        status_step = "Turn %d | #%d/%d | %s",
        tooltip_base = "[#%d] Turn %d - %s\nFaction: %s\nPos: (%d, %d)",
        tooltip_tag = "\nTag: ★ %s",
        tooltip_info = "\nInfo: %s",
        tooltip_note = "\nNote: %s",
        qtag_title = "Turn %d | %s | Select a tag",
        tag_IMPORTANT = "★ Key",
        tag_DECISIVE = "Decisive",
        tag_CRISIS = "Crisis",
        tag_COUNTER = "Counter",
        tag_EXPANSION = "Expand"
    }
}

local QUICK_TAG_PRESETS = {
    { btn = "gh_qtag_important", key = "IMPORTANT", label_key = "tag_IMPORTANT" },
    { btn = "gh_qtag_decisive",  key = "DECISIVE",  label_key = "tag_DECISIVE" },
    { btn = "gh_qtag_crisis",    key = "CRISIS",    label_key = "tag_CRISIS" },
    { btn = "gh_qtag_counter",   key = "COUNTER",   label_key = "tag_COUNTER" },
    { btn = "gh_qtag_expansion", key = "EXPANSION", label_key = "tag_EXPANSION" }
}

local function tr(key)
    local dict = I18N[GH_UI.lang] or I18N.en
    return dict[key] or I18N.en[key] or key
end

local function format_tag_label(tag_key)
    if not tag_key or tag_key == "" then return "" end
    local dict = I18N[GH_UI.lang] or I18N.en
    return dict["tag_" .. tostring(tag_key)] or tostring(tag_key)
end

-- 게임 UI 텍스트의 한글 바이트(UTF-8 0xEA~0xED) 여부로 언어 자동 감지
local function detect_initial_language()
    if GH_History and GH_History.state and (GH_History.state.lang == "ko" or GH_History.state.lang == "en") then
        GH_UI.lang = GH_History.state.lang
        return
    end

    local detected = "en"
    pcall(function()
        local ui_root = core:get_ui_root()
        local end_turn = find_uicomponent(ui_root, "hud_campaign", "faction_buttons_docker", "button_end_turn")
        if is_uicomponent(end_turn) then
            local tip = end_turn:GetTooltipText() or ""
            if string.find(tip, "[\234-\237][\128-\191][\128-\191]") then
                detected = "ko"
            end
        end
    end)

    GH_UI.lang = detected
    if GH_History and GH_History.state then
        GH_History.state.lang = detected
    end
end

-- 버튼 텍스트 헬퍼
local function set_btn_text(btn, text)
    if not is_uicomponent(btn) then return end
    local txt = find_uicomponent(btn, "button_txt")
    if is_uicomponent(txt) then
        txt:SetStateText(text)
    else
        btn:SetStateText(text)
    end
end

-- 상태 표시줄 갱신
local function update_status_text(msg)
    if not is_uicomponent(GH_UI.panel) then return end
    local status_bar = find_uicomponent(GH_UI.panel, "gh_status_bar")
    if is_uicomponent(status_bar) then
        set_btn_text(status_bar, msg)
    end
end

local function get_filter_label()
    if GH_UI.filter_mode == 1 then
        return tr("filter_mine")
    elseif GH_UI.filter_mode == 2 then
        return tr("filter_allies")
    elseif GH_UI.filter_mode == 3 then
        return tr("filter_tagged")
    end
    return tr("filter_all")
end

-- 현재 캠페인에 맞는 배경 지도 이미지 경로 자동 선택
local function get_campaign_map_image_path()
    local campaign = cm:get_campaign_name() or ""
    local map_by_campaign = {
        main_warhammer = "ui/gh_history/ie_map.png",
        wh3_main_chaos = "ui/gh_history/roc_map.png",
        wh3_main_prologue = "ui/gh_history/prologue_map.png"
    }
    local path = map_by_campaign[campaign]
    if not path then
        if campaign ~= "" then
            path = "ui/gh_history/" .. campaign .. "_map.png"
        else
            path = "ui/gh_history/ie_map.png"
        end
    end
    out(MOD_PREFIX .. "캠페인 지도 선택: " .. tostring(campaign) .. " -> " .. path)
    return path
end

-- 이벤트가 플레이어 세력과 관련 있는지 판별
local function is_event_player_related(ev)
    local player_faction = cm:get_local_faction_name(true)
    if not player_faction or player_faction == "" then return false end

    if ev.faction == player_faction or ev.prev_faction == player_faction then
        return true
    end
    if ev.extra and string.find(tostring(ev.extra), "PLAYER") then
        return true
    end
    return false
end

-- 이벤트가 플레이어 또는 동맹/봉신과 관련 있는지 판별
local function is_event_ally_related(ev)
    if is_event_player_related(ev) then
        return true
    end

    local player_faction = cm:get_local_faction(true)
    if not player_faction then return false end

    local function check_faction(f_name)
        if not f_name or f_name == "" or f_name == "abandoned" then return false end
        local f = cm:get_faction(f_name)
        if f and not f:is_null_interface() then
            return player_faction:allied_with(f) or f:is_vassal_of(player_faction)
        end
        return false
    end

    return check_faction(ev.faction) or check_faction(ev.prev_faction)
end

-- 턴 범위 라벨 반환
local function get_turn_range_label()
    local win = TURN_WINDOWS[GH_UI.turn_window_idx] or 30
    if win <= 0 then
        return tr("range_all")
    end
    return string.format(tr("range_turns"), win)
end

-- 현재 필터 모드 + 턴 범위 통과 여부
local function passes_current_filter(ev)
    local win = TURN_WINDOWS[GH_UI.turn_window_idx] or 30
    if win > 0 then
        local cur_turn = cm:turn_number() or 1
        local min_turn = cur_turn - win + 1
        if (ev.turn or 0) < min_turn then
            return false
        end
    end

    if GH_UI.filter_mode == 0 then
        return true
    elseif GH_UI.filter_mode == 1 then
        return is_event_player_related(ev)
    elseif GH_UI.filter_mode == 2 then
        return is_event_ally_related(ev)
    else
        return ev.tag ~= nil and ev.tag ~= ""
    end
end

-- 캠페인 맵 논리 좌표 범위 계산 (공식 룩업 마스크 1/2 그리드: 불멸의 제국들 1440x970.5, 카오스의 영역 1108x834)
local function get_map_bounds()
    local campaign = cm:get_campaign_name() or ""
    if campaign == "main_warhammer" then
        return 0, 1440, 0, 970.5
    elseif campaign == "wh3_main_chaos" then
        return 0, 1108, 0, 834
    end

    local min_x, max_x = 99999, -99999
    local min_y, max_y = 99999, -99999
    local found = false

    if GH_History and GH_History.state and GH_History.state.initial_regions then
        for _, reg in pairs(GH_History.state.initial_regions) do
            if reg.x and reg.y then
                if reg.x < min_x then min_x = reg.x end
                if reg.x > max_x then max_x = reg.x end
                if reg.y < min_y then min_y = reg.y end
                if reg.y > max_y then max_y = reg.y end
                found = true
            end
        end
    end

    if not found or max_x <= min_x or max_y <= min_y then
        return 0, 1440, 0, 970.5
    end

    return 0, max_x + 40, 0, max_y + 25
end

-- 재생 정지
local function stop_playback()
    GH_UI.is_playing = false
    cm:remove_real_callback("gh_playback_timer")
    if is_uicomponent(GH_UI.panel) then
        local play_btn = find_uicomponent(GH_UI.panel, "gh_play_btn")
        set_btn_text(play_btn, tr("btn_play"))
    end
end

-- 실제 뷰포트 원점 좌표 조회 (해상도/UI 스케일 오차 방지)
local function get_viewport_origin()
    if is_uicomponent(GH_UI.map_bg) then
        local bx, by = GH_UI.map_bg:Position()
        if bx and by then
            GH_UI.map_x = bx
            GH_UI.map_y = by
        end
    end
    return GH_UI.map_x, GH_UI.map_y
end

-- 팬 좌표 경계 보정
local function clamp_pan()
    local cw = math.floor(MAP_W * GH_UI.zoom)
    local ch = math.floor(MAP_H * GH_UI.zoom)
    local min_px = MAP_W - cw
    local min_py = MAP_H - ch
    if GH_UI.pan_x > 0 then GH_UI.pan_x = 0 end
    if GH_UI.pan_x < min_px then GH_UI.pan_x = min_px end
    if GH_UI.pan_y > 0 then GH_UI.pan_y = 0 end
    if GH_UI.pan_y < min_py then GH_UI.pan_y = min_py end
end

-- 마커 위치 및 뷰포트 경계 가시성 갱신
local function refresh_marker_positions()
    local vx, vy = get_viewport_origin()
    local cw = math.floor(MAP_W * GH_UI.zoom)
    local ch = math.floor(MAP_H * GH_UI.zoom)
    for i, meta in ipairs(GH_UI.marker_meta) do
        local m = meta.uic
        if is_uicomponent(m) then
            local mx = vx + math.floor(GH_UI.pan_x + meta.norm_x * cw) - math.floor(meta.size / 2)
            local my = vy + math.floor(GH_UI.pan_y + meta.norm_y * ch) - math.floor(meta.size / 2)
            m:MoveTo(mx, my)
            local in_bounds = (mx + meta.size > vx) and (mx < vx + MAP_W)
                and (my + meta.size > vy) and (my < vy + MAP_H)
            m:SetVisible(in_bounds and (i <= GH_UI.play_index))
        end
    end
end

-- 드래그 도중 가시성만 가볍게 갱신 (자식 마커는 캔버스와 함께 자동 이동)
local function refresh_marker_visibility_only()
    local vx, vy = get_viewport_origin()
    local cw = math.floor(MAP_W * GH_UI.zoom)
    local ch = math.floor(MAP_H * GH_UI.zoom)
    for i, meta in ipairs(GH_UI.marker_meta) do
        local m = meta.uic
        if is_uicomponent(m) then
            local mx = vx + math.floor(GH_UI.pan_x + meta.norm_x * cw) - math.floor(meta.size / 2)
            local my = vy + math.floor(GH_UI.pan_y + meta.norm_y * ch) - math.floor(meta.size / 2)
            local in_bounds = (mx + meta.size > vx) and (mx < vx + MAP_W)
                and (my + meta.size > vy) and (my < vy + MAP_H)
            m:SetVisible(in_bounds and (i <= GH_UI.play_index))
        end
    end
end

-- 캔버스 위치 확정 적용 (경계 보정 + 스냅백 방지 기준점 갱신)
local function apply_canvas_position()
    if not is_uicomponent(GH_UI.map_canvas) then return end
    local vx, vy = get_viewport_origin()
    clamp_pan()
    local target_x = vx + math.floor(GH_UI.pan_x)
    local target_y = vy + math.floor(GH_UI.pan_y)
    GH_UI.map_canvas:SetDockingPoint(0)
    GH_UI.map_canvas:MoveTo(target_x, target_y)
    GH_UI.last_canvas_x = target_x
    GH_UI.last_canvas_y = target_y
    refresh_marker_positions()
end

-- 현재 줌/팬 상태로 지도 캔버스 및 마커 일괄 재배치
local function update_map_viewport()
    local vx, vy = get_viewport_origin()
    clamp_pan()
    local cw = math.floor(MAP_W * GH_UI.zoom)
    local ch = math.floor(MAP_H * GH_UI.zoom)

    if is_uicomponent(GH_UI.map_canvas) then
        GH_UI.map_canvas:SetDockingPoint(0)
        GH_UI.map_canvas:Resize(cw, ch)
        local target_x = vx + math.floor(GH_UI.pan_x)
        local target_y = vy + math.floor(GH_UI.pan_y)
        GH_UI.map_canvas:MoveTo(target_x, target_y)
        GH_UI.last_canvas_x = target_x
        GH_UI.last_canvas_y = target_y
        GH_UI.is_dragging = false
        GH_UI.drag_idle_ticks = 0
        pcall(function() GH_UI.map_canvas:ResizeCurrentStateImage(0, cw, ch) end)
        pcall(function() GH_UI.map_canvas:SetMoveable(false) end)
    end

    refresh_marker_positions()

    if is_uicomponent(GH_UI.panel) then
        local z_btn = find_uicomponent(GH_UI.panel, "gh_zoom_reset_btn")
        set_btn_text(z_btn, string.format("%d%%", math.floor(GH_UI.zoom * 100 + 0.5)))
    end
end

-- TWUI 엔진의 원위치 스냅백 여부 판별
local function is_engine_snapback(cur_pan_x, cur_pan_y)
    return (cur_pan_x == 0 and cur_pan_y == 0)
        and (math.abs(GH_UI.pan_x) > 25 or math.abs(GH_UI.pan_y) > 25)
end

-- 드래그 종료 확정 (경계 클램프 + 마커 정렬)
local function finalize_drag_position()
    if not GH_UI.is_open or not is_uicomponent(GH_UI.map_canvas) then return end
    local vx, vy = get_viewport_origin()
    local cx, cy = GH_UI.map_canvas:Position()
    local cur_pan_x = cx - vx
    local cur_pan_y = cy - vy

    if not is_engine_snapback(cur_pan_x, cur_pan_y) then
        GH_UI.pan_x = cur_pan_x
        GH_UI.pan_y = cur_pan_y
    end

    GH_UI.is_dragging = false
    GH_UI.drag_idle_ticks = 0
    apply_canvas_position()
end

-- 마우스 드래그 이동 동기화 (드래그 중 간섭 최소화 + 스냅백 복구)
local function sync_drag_position()
    if not GH_UI.is_open or not is_uicomponent(GH_UI.map_canvas) then return end
    if GH_UI.zoom <= 1.0 then return end

    local vx, vy = get_viewport_origin()
    local cx, cy = GH_UI.map_canvas:Position()

    if cx ~= GH_UI.last_canvas_x or cy ~= GH_UI.last_canvas_y then
        local cur_pan_x = cx - vx
        local cur_pan_y = cy - vy

        -- TWUI가 원점(0,0)으로 강제 스냅백한 경우 직전 드래그 위치로 즉시 복원
        if is_engine_snapback(cur_pan_x, cur_pan_y) then
            apply_canvas_position()
            return
        end

        GH_UI.is_dragging = true
        GH_UI.drag_idle_ticks = 0
        GH_UI.pan_x = cur_pan_x
        GH_UI.pan_y = cur_pan_y
        GH_UI.last_canvas_x = cx
        GH_UI.last_canvas_y = cy
        refresh_marker_visibility_only()
    elseif GH_UI.is_dragging then
        GH_UI.drag_idle_ticks = GH_UI.drag_idle_ticks + 1
        if GH_UI.drag_idle_ticks >= 3 then
            finalize_drag_position()
        end
    end
end

local function stop_drag_sync()
    cm:remove_real_callback("gh_map_drag_sync")
    cm:remove_real_callback("gh_map_drag_settle")
    GH_UI.is_dragging = false
    GH_UI.drag_idle_ticks = 0
end

local function start_drag_sync()
    stop_drag_sync()
    cm:repeat_real_callback(function()
        sync_drag_position()
    end, 30, "gh_map_drag_sync")
end

-- 줌 단계 변경 (현재 화면 중앙 기준)
local function set_zoom_index(new_idx)
    if new_idx < 1 then new_idx = 1 end
    if new_idx > #ZOOM_LEVELS then new_idx = #ZOOM_LEVELS end
    local old_zoom = GH_UI.zoom
    local new_zoom = ZOOM_LEVELS[new_idx]
    if new_zoom == old_zoom then return end

    local cx = (MAP_W * 0.5 - GH_UI.pan_x) / (MAP_W * old_zoom)
    local cy = (MAP_H * 0.5 - GH_UI.pan_y) / (MAP_H * old_zoom)

    GH_UI.zoom_idx = new_idx
    GH_UI.zoom = new_zoom
    GH_UI.pan_x = MAP_W * 0.5 - cx * (MAP_W * new_zoom)
    GH_UI.pan_y = MAP_H * 0.5 - cy * (MAP_H * new_zoom)
    update_map_viewport()
end

local function reset_zoom()
    GH_UI.zoom_idx = 1
    GH_UI.zoom = 1.0
    GH_UI.pan_x = 0
    GH_UI.pan_y = 0
    update_map_viewport()
end

local function pan_viewport(dx_ratio, dy_ratio)
    if GH_UI.zoom <= 1.0 then return end
    GH_UI.pan_x = GH_UI.pan_x + math.floor(MAP_W * dx_ratio)
    GH_UI.pan_y = GH_UI.pan_y + math.floor(MAP_H * dy_ratio)
    update_map_viewport()
end

-- 정규화 좌표(0~1)를 뷰포트 중앙으로 이동 (100% 상태면 자동으로 150% 확대)
local function center_on_norm_point(norm_x, norm_y, min_zoom_idx)
    if norm_x < 0 then norm_x = 0 end
    if norm_x > 1 then norm_x = 1 end
    if norm_y < 0 then norm_y = 0 end
    if norm_y > 1 then norm_y = 1 end

    if min_zoom_idx and GH_UI.zoom_idx < min_zoom_idx then
        GH_UI.zoom_idx = min_zoom_idx
        GH_UI.zoom = ZOOM_LEVELS[min_zoom_idx]
    end
    GH_UI.pan_x = MAP_W * 0.5 - norm_x * (MAP_W * GH_UI.zoom)
    GH_UI.pan_y = MAP_H * 0.5 - norm_y * (MAP_H * GH_UI.zoom)
    update_map_viewport()
end

-- 투명 격자 셀 클릭 시 해당 화면 지점의 지도 좌표를 뷰포트 중앙으로 이동
local function center_on_grid_cell(row, col)
    local cell_w = MAP_W / CLICK_GRID_COLS
    local cell_h = MAP_H / CLICK_GRID_ROWS
    local click_x = (col - 0.5) * cell_w
    local click_y = (row - 0.5) * cell_h

    local cw = MAP_W * GH_UI.zoom
    local ch = MAP_H * GH_UI.zoom
    local norm_x = (click_x - GH_UI.pan_x) / cw
    local norm_y = (click_y - GH_UI.pan_y) / ch

    -- 100% 줌 상태에서 클릭하면 자동으로 150%로 확대하며 해당 위치 중앙 이동
    center_on_norm_point(norm_x, norm_y, 2)
end

-- 지도 뷰포트 위에 투명 클릭 격자 생성 (마커 250 / 버튼 260 보다 낮은 priority 220)
local function create_click_grid(parent)
    GH_UI.click_tiles = {}
    if not is_uicomponent(parent) then return end

    local vx, vy = get_viewport_origin()
    local cell_w = math.floor(MAP_W / CLICK_GRID_COLS)
    local cell_h = math.floor(MAP_H / CLICK_GRID_ROWS)

    for r = 1, CLICK_GRID_ROWS do
        for c = 1, CLICK_GRID_COLS do
            local t_name = string.format("gh_click_tile_%d_%d", r, c)
            local tile = core:get_or_create_component(t_name, "ui/templates/square_medium_text_button", parent)
            if is_uicomponent(tile) then
                local tx = vx + (c - 1) * cell_w
                local ty = vy + (r - 1) * cell_h
                local tw = (c == CLICK_GRID_COLS) and (MAP_W - (c - 1) * cell_w) or cell_w
                local th = (r == CLICK_GRID_ROWS) and (MAP_H - (r - 1) * cell_h) or cell_h

                tile:SetDockingPoint(0)
                tile:SetCanResizeWidth(true)
                tile:SetCanResizeHeight(true)
                tile:Resize(tw, th)
                tile:MoveTo(tx, ty)
                tile:PropagatePriority(220)
                tile:SetInteractive(true)
                set_btn_text(tile, "")

                local num_imgs = 4
                pcall(function()
                    local n = tile:NumImages()
                    if n and n > 0 then num_imgs = n end
                end)
                for _, st in ipairs({ "active", "hover", "down", "selected", "selected_hover", "selected_down", "inactive" }) do
                    local ok = pcall(function() tile:SetState(st) end)
                    if ok then
                        pcall(function() tile:SetOpacity(0) end)
                        for img_idx = 0, num_imgs - 1 do
                            pcall(function() tile:SetCurrentStateImageOpacity(img_idx, 0) end)
                        end
                    end
                end
                pcall(function() tile:SetState("active") end)
                pcall(function() tile:SetOpacity(0) end)

                GH_UI.click_tiles[t_name] = { row = r, col = c, uic = tile }
            end
        end
    end
end

local function focus_latest_event()
    local target_idx = GH_UI.play_index
    if target_idx < 1 or target_idx > #GH_UI.marker_meta then
        target_idx = #GH_UI.marker_meta
    end
    local meta = GH_UI.marker_meta[target_idx]
    if not meta then return end

    if GH_UI.zoom_idx < 3 then
        GH_UI.zoom_idx = 3 -- 200%
        GH_UI.zoom = ZOOM_LEVELS[3]
    end
    GH_UI.pan_x = MAP_W * 0.5 - meta.norm_x * (MAP_W * GH_UI.zoom)
    GH_UI.pan_y = MAP_H * 0.5 - meta.norm_y * (MAP_H * GH_UI.zoom)
    update_map_viewport()
end

-- 기존 마커 정리
local function clear_markers()
    for _, marker in ipairs(GH_UI.markers) do
        if is_uicomponent(marker) then
            marker:Destroy()
        end
    end
    GH_UI.markers = {}
    GH_UI.marker_meta = {}
    GH_UI.filtered_timeline = {}
end

-- 모든 버튼 상태(active/hover/selected 등)와 이미지 레이어 크기를 균일하게 강제 축소
local MARKER_STATES = { "active", "hover", "down", "selected", "selected_hover", "selected_down", "inactive" }

local function apply_marker_size(marker, size, final_state)
    marker:SetCanResizeWidth(true)
    marker:SetCanResizeHeight(true)

    local num_imgs = 4
    pcall(function()
        local n = marker:NumImages()
        if n and n > 0 then num_imgs = n end
    end)

    for _, st in ipairs(MARKER_STATES) do
        local ok = pcall(function() marker:SetState(st) end)
        if ok then
            pcall(function() marker:Resize(size, size) end)
            for img_idx = 0, num_imgs - 1 do
                pcall(function() marker:ResizeCurrentStateImage(img_idx, size, size) end)
            end
        end
    end

    pcall(function() marker:SetState(final_state or "active") end)
    pcall(function() marker:Resize(size, size) end)
    for img_idx = 0, num_imgs - 1 do
        pcall(function() marker:ResizeCurrentStateImage(img_idx, size, size) end)
    end
end

-- 마커 아이콘 및 승패 색상 스타일 적용 (최종 상태 반환)
local function style_marker(marker, ev)
    local is_player = is_event_player_related(ev)
    local extra = tostring(ev.extra or "")
    local final_state = "active"

    if ev.type == "BATTLE" then
        if string.find(extra, "SIEGE") then
            marker:SetImagePath("ui/skins/default/icon_siege_defence.png", 0)
        else
            marker:SetImagePath("ui/skins/default/icon_battle_land.png", 0)
        end
    elseif ev.type == "REGION_CHANGE" then
        marker:SetImagePath("ui/skins/default/icon_settlement.png", 0)
    end

    if ev.type == "BATTLE" and is_player then
        if string.find(extra, "VICTORY") then
            pcall(function() marker:ShaderVarsSet(0.2, 1.0, 0.2, 1.0) end)
            final_state = "selected"
        elseif string.find(extra, "DEFEAT") then
            pcall(function() marker:ShaderVarsSet(1.0, 0.2, 0.2, 1.0) end)
        end
    end

    return final_state
end

-- 타임라인 마커 생성
local function build_timeline_markers(show_all)
    clear_markers()

    if not is_uicomponent(GH_UI.panel) then return end
    if not GH_History or not GH_History.state or not GH_History.state.timeline then
        update_status_text(tr("status_no_data"))
        return
    end

    local timeline = GH_History.state.timeline
    local min_x, max_x, min_y, max_y = get_map_bounds()
    local span_x = max_x - min_x
    local span_y = max_y - min_y

    local idx = 0
    for i, ev in ipairs(timeline) do
        local pass_filter = passes_current_filter(ev)

        if pass_filter and ev.x and ev.y then
            idx = idx + 1
            table.insert(GH_UI.filtered_timeline, ev)

            local norm_x = (ev.x - min_x) / span_x
            local norm_y = 1.0 - ((ev.y - min_y) / span_y)

            -- 기존 큰 아이콘(~45~50px) 기준 약 1/5 크기로 균일하게 축소 (8~10px)
            local size = 8
            if ev.type == "BATTLE" then size = 10
            elseif ev.type == "REGION_CHANGE" then size = 9
            elseif ev.type == "WAR_START" then size = 9 end

            local m_name = "gh_marker_" .. tostring(idx)
            local marker_parent = is_uicomponent(GH_UI.map_canvas) and GH_UI.map_canvas or (is_uicomponent(GH_UI.map_bg) and GH_UI.map_bg or GH_UI.panel)
            local marker = core:get_or_create_component(m_name, "ui/templates/round_small_button", marker_parent)

            if is_uicomponent(marker) then
                marker:SetDockingPoint(0)
                marker:PropagatePriority(250)
                local final_state = style_marker(marker, ev)

                local tooltip = string.format(
                    tr("tooltip_base"),
                    i, ev.turn or 0, ev.type or "UNKNOWN", ev.faction or "?", ev.x, ev.y
                )
                if ev.tag and ev.tag ~= "" then
                    tooltip = tooltip .. string.format(tr("tooltip_tag"), format_tag_label(ev.tag))
                    final_state = "selected"
                end
                if ev.extra and ev.extra ~= "" then
                    tooltip = tooltip .. string.format(tr("tooltip_info"), tostring(ev.extra))
                end
                if ev.note and ev.note ~= "" then
                    tooltip = tooltip .. string.format(tr("tooltip_note"), tostring(ev.note))
                end
                marker:SetTooltipText(tooltip, true)

                apply_marker_size(marker, size, final_state)
                marker:SetVisible(false)

                table.insert(GH_UI.markers, marker)
                table.insert(GH_UI.marker_meta, { uic = marker, norm_x = norm_x, norm_y = norm_y, size = size })
            end
        end
    end

    local total = #GH_UI.markers
    if show_all then
        GH_UI.play_index = total
        update_status_text(string.format(tr("status_all"), total, total))
    else
        GH_UI.play_index = 0
        update_status_text(string.format(tr("status_ready"), total))
    end
    update_map_viewport()
end

-- 언어 변경 시 모든 UI 라벨 즉시 갱신
local function refresh_ui_labels()
    local ui_root = core:get_ui_root()
    local hud_btn = find_uicomponent(ui_root, "menu_bar", "buttongroup", "gh_open_history_btn")
        or find_uicomponent(ui_root, "gh_open_history_btn")
    if is_uicomponent(hud_btn) then
        hud_btn:SetTooltipText(tr("hud_tooltip"), true)
    end

    if is_uicomponent(GH_UI.panel) then
        local close_btn = find_uicomponent(GH_UI.panel, "gh_close_btn")
        if is_uicomponent(close_btn) then close_btn:SetTooltipText(tr("close_tooltip"), true) end

        set_btn_text(find_uicomponent(GH_UI.panel, "gh_play_btn"), GH_UI.is_playing and tr("btn_pause") or tr("btn_play"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_reset_btn"), tr("btn_reset"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_all_btn"), tr("btn_show_all"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_filter_btn"), get_filter_label())
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_range_btn"), get_turn_range_label())
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_lang_btn"), tr("btn_lang"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_zoom_out_btn"), tr("btn_zoom_out"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_zoom_in_btn"), tr("btn_zoom_in"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_pan_left_btn"), tr("btn_pan_left"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_pan_up_btn"), tr("btn_pan_up"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_pan_down_btn"), tr("btn_pan_down"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_pan_right_btn"), tr("btn_pan_right"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_focus_btn"), tr("btn_focus"))
        set_btn_text(find_uicomponent(GH_UI.panel, "gh_zoom_reset_btn"), string.format("%d%%", math.floor(GH_UI.zoom * 100 + 0.5)))

        local zi = find_uicomponent(GH_UI.panel, "gh_zoom_in_btn")
        if is_uicomponent(zi) then zi:SetTooltipText(tr("zoom_in_tip"), true) end
        local zo = find_uicomponent(GH_UI.panel, "gh_zoom_out_btn")
        if is_uicomponent(zo) then zo:SetTooltipText(tr("zoom_out_tip"), true) end
        local zr = find_uicomponent(GH_UI.panel, "gh_zoom_reset_btn")
        if is_uicomponent(zr) then zr:SetTooltipText(tr("zoom_reset_tip"), true) end
        local fb = find_uicomponent(GH_UI.panel, "gh_focus_btn")
        if is_uicomponent(fb) then fb:SetTooltipText(tr("focus_tip"), true) end
    end

    if is_uicomponent(GH_UI.quick_tag_bar) then
        local qclose = find_uicomponent(GH_UI.quick_tag_bar, "gh_qtag_close")
        if is_uicomponent(qclose) then qclose:SetTooltipText(tr("close_tooltip"), true) end
        for _, preset in ipairs(QUICK_TAG_PRESETS) do
            set_btn_text(find_uicomponent(GH_UI.quick_tag_bar, preset.btn), tr(preset.label_key))
        end
        if GH_UI.quick_tag_last_ev then
            local ev = GH_UI.quick_tag_last_ev
            set_btn_text(
                find_uicomponent(GH_UI.quick_tag_bar, "gh_qtag_title"),
                string.format(tr("qtag_title"), ev.turn or 0, ev.type or "EVENT")
            )
        end
    end
end

-- 언어 토글 (KO <-> EN)
local function toggle_language()
    GH_UI.lang = (GH_UI.lang == "ko") and "en" or "ko"
    if GH_History and GH_History.state then
        GH_History.state.lang = GH_UI.lang
    end
    refresh_ui_labels()
    if GH_UI.is_open then
        build_timeline_markers(true)
    end
end

-- 애니메이션 1스텝 재생 루프
local function play_next_step()
    if not GH_UI.is_playing or not GH_UI.is_open then
        stop_playback()
        return
    end

    local total = #GH_UI.markers
    if GH_UI.play_index >= total then
        stop_playback()
        update_status_text(string.format(tr("status_finished"), total, total))
        return
    end

    GH_UI.play_index = GH_UI.play_index + 1
    local ev = GH_UI.filtered_timeline[GH_UI.play_index]
    refresh_marker_positions()

    if ev then
        update_status_text(string.format(
            tr("status_step"),
            ev.turn or 0, GH_UI.play_index, total, ev.type or ""
        ))
    end

    cm:real_callback(function()
        play_next_step()
    end, GH_UI.play_interval_ms, "gh_playback_timer")
end

-- 재생 / 일시정지 토글
local function toggle_playback()
    if GH_UI.is_playing then
        stop_playback()
        return
    end

    local total = #GH_UI.markers
    if total == 0 then return end

    if GH_UI.play_index >= total then
        for _, m in ipairs(GH_UI.markers) do
            if is_uicomponent(m) then m:SetVisible(false) end
        end
        GH_UI.play_index = 0
    end

    GH_UI.is_playing = true
    local play_btn = find_uicomponent(GH_UI.panel, "gh_play_btn")
    set_btn_text(play_btn, tr("btn_pause"))
    play_next_step()
end

-- 초기화
local function reset_playback()
    stop_playback()
    GH_UI.play_index = 0
    update_map_viewport()
    update_status_text(string.format(tr("status_ready"), #GH_UI.markers))
end

-- 전체 보기
local function show_all_markers()
    stop_playback()
    local total = #GH_UI.markers
    GH_UI.play_index = total
    update_map_viewport()
    update_status_text(string.format(tr("status_all"), total, total))
end

-- 세력 필터 전환 (All -> Mine -> Allies -> Tagged)
local function toggle_faction_filter()
    stop_playback()
    GH_UI.filter_mode = (GH_UI.filter_mode + 1) % 4

    local filter_btn = find_uicomponent(GH_UI.panel, "gh_filter_btn")
    set_btn_text(filter_btn, get_filter_label())
    build_timeline_markers(true)
end

-- 턴 범위 필터 전환 (최근 30턴 -> 60턴 -> 100턴 -> 전체)
local function toggle_turn_window()
    stop_playback()
    GH_UI.turn_window_idx = (GH_UI.turn_window_idx % #TURN_WINDOWS) + 1

    local range_btn = find_uicomponent(GH_UI.panel, "gh_range_btn")
    set_btn_text(range_btn, get_turn_range_label())
    build_timeline_markers(true)
end

-- 팝업 창 생성 및 토글
local function toggle_history_panel()
    local ui_root = core:get_ui_root()

    if GH_UI.is_open and is_uicomponent(GH_UI.panel) then
        stop_playback()
        stop_drag_sync()
        GH_UI.panel:SetVisible(false)
        GH_UI.is_open = false
        return
    end

    if not is_uicomponent(GH_UI.panel) then
        local root_w, root_h = ui_root:Dimensions()
        local panel_x = math.floor((root_w - PANEL_W) / 2)
        local panel_y = math.floor((root_h - PANEL_H) / 2)

        GH_UI.map_x = panel_x + MAP_PAD_X
        GH_UI.map_y = panel_y + MAP_PAD_Y

        -- 메인 팝업 프레임
        local panel = core:get_or_create_component("gh_history_panel", "ui/templates/panel_frame", ui_root)
        panel:SetDockingPoint(0)
        panel:SetCanResizeWidth(true)
        panel:SetCanResizeHeight(true)
        panel:Resize(PANEL_W, PANEL_H)
        panel:MoveTo(panel_x, panel_y)
        panel:PropagatePriority(200)
        GH_UI.panel = panel

        -- 클리핑 뷰포트 + 줌 가능 지도 캔버스 (gh_map_frame.twui.xml)
        local map_bg = core:get_or_create_component("gh_map_bg", "ui/gh_history/gh_map_frame", panel)
        if not is_uicomponent(map_bg) then
            map_bg = core:get_or_create_component("gh_map_bg", "ui/templates/panel_frame", panel)
        end
        map_bg:SetDockingPoint(0)
        map_bg:SetCanResizeWidth(true)
        map_bg:SetCanResizeHeight(true)
        map_bg:Resize(MAP_W, MAP_H)
        map_bg:MoveTo(GH_UI.map_x, GH_UI.map_y)
        map_bg:PropagatePriority(210)
        map_bg:SetInteractive(false)
        GH_UI.map_bg = map_bg

        local map_canvas = find_uicomponent(map_bg, "gh_map_canvas")
        if not is_uicomponent(map_canvas) then
            map_canvas = map_bg
        end
        map_canvas:SetDockingPoint(0)
        map_canvas:SetCanResizeWidth(true)
        map_canvas:SetCanResizeHeight(true)
        map_canvas:Resize(MAP_W, MAP_H)
        map_canvas:MoveTo(GH_UI.map_x, GH_UI.map_y)
        map_canvas:SetInteractive(true)
        pcall(function() map_canvas:SetMoveable(false) end)
        map_canvas:SetImagePath(get_campaign_map_image_path(), 0)
        pcall(function() map_canvas:ResizeCurrentStateImage(0, MAP_W, MAP_H) end)
        GH_UI.map_canvas = map_canvas

        -- 클릭-센터링 투명 격자 생성 (마커보다 아래, 캔버스보다 위)
        create_click_grid(panel)

        -- 상단 줌 / 팬 컨트롤 바 (버튼 테두리·텍스트 잘림 방지용 넉넉한 너비)
        local top_y = panel_y + 10
        local function make_top_btn(id, x, w, label, tip)
            local b = core:get_or_create_component(id, "ui/templates/square_medium_text_button", panel)
            b:SetDockingPoint(0)
            b:SetCanResizeWidth(true)
            b:Resize(w, 40)
            b:MoveTo(x, top_y)
            b:PropagatePriority(260)
            set_btn_text(b, label)
            if tip then b:SetTooltipText(tip, true) end
            return b
        end

        make_top_btn("gh_zoom_out_btn",   GH_UI.map_x,       132, tr("btn_zoom_out"),  tr("zoom_out_tip"))
        make_top_btn("gh_zoom_reset_btn", GH_UI.map_x + 138, 108, "100%",              tr("zoom_reset_tip"))
        make_top_btn("gh_zoom_in_btn",    GH_UI.map_x + 252, 132, tr("btn_zoom_in"),   tr("zoom_in_tip"))
        make_top_btn("gh_pan_left_btn",   GH_UI.map_x + 398, 106, tr("btn_pan_left"),  nil)
        make_top_btn("gh_pan_up_btn",     GH_UI.map_x + 510, 100, tr("btn_pan_up"),    nil)
        make_top_btn("gh_pan_down_btn",   GH_UI.map_x + 616, 108, tr("btn_pan_down"),  nil)
        make_top_btn("gh_pan_right_btn",  GH_UI.map_x + 730, 112, tr("btn_pan_right"), nil)
        make_top_btn("gh_focus_btn",      GH_UI.map_x + 852, 138, tr("btn_focus"),     tr("focus_tip"))

        -- 우측 상단 닫기 버튼
        local close_btn = core:get_or_create_component("gh_close_btn", "ui/templates/round_small_button", panel)
        close_btn:SetDockingPoint(0)
        close_btn:Resize(36, 36)
        close_btn:MoveTo(panel_x + PANEL_W - 48, panel_y + 12)
        close_btn:PropagatePriority(260)
        close_btn:SetTooltipText(tr("close_tooltip"), true)

        -- 하단 컨트롤 바
        local ctrl_y = GH_UI.map_y + MAP_H + 15

        local play_btn = core:get_or_create_component("gh_play_btn", "ui/templates/square_medium_text_button", panel)
        play_btn:SetDockingPoint(0)
        play_btn:SetCanResizeWidth(true)
        play_btn:Resize(90, 42)
        play_btn:MoveTo(GH_UI.map_x, ctrl_y)
        play_btn:PropagatePriority(260)
        set_btn_text(play_btn, tr("btn_play"))

        local reset_btn = core:get_or_create_component("gh_reset_btn", "ui/templates/square_medium_text_button", panel)
        reset_btn:SetDockingPoint(0)
        reset_btn:SetCanResizeWidth(true)
        reset_btn:Resize(98, 42)
        reset_btn:MoveTo(GH_UI.map_x + 96, ctrl_y)
        reset_btn:PropagatePriority(260)
        set_btn_text(reset_btn, tr("btn_reset"))

        local all_btn = core:get_or_create_component("gh_all_btn", "ui/templates/square_medium_text_button", panel)
        all_btn:SetDockingPoint(0)
        all_btn:SetCanResizeWidth(true)
        all_btn:Resize(115, 42)
        all_btn:MoveTo(GH_UI.map_x + 200, ctrl_y)
        all_btn:PropagatePriority(260)
        set_btn_text(all_btn, tr("btn_show_all"))

        local filter_btn = core:get_or_create_component("gh_filter_btn", "ui/templates/square_medium_text_button", panel)
        filter_btn:SetDockingPoint(0)
        filter_btn:SetCanResizeWidth(true)
        filter_btn:Resize(145, 42)
        filter_btn:MoveTo(GH_UI.map_x + 321, ctrl_y)
        filter_btn:PropagatePriority(260)
        set_btn_text(filter_btn, get_filter_label())

        local range_btn = core:get_or_create_component("gh_range_btn", "ui/templates/square_medium_text_button", panel)
        range_btn:SetDockingPoint(0)
        range_btn:SetCanResizeWidth(true)
        range_btn:Resize(138, 42)
        range_btn:MoveTo(GH_UI.map_x + 472, ctrl_y)
        range_btn:PropagatePriority(260)
        set_btn_text(range_btn, get_turn_range_label())

        local lang_btn = core:get_or_create_component("gh_lang_btn", "ui/templates/square_medium_text_button", panel)
        lang_btn:SetDockingPoint(0)
        lang_btn:SetCanResizeWidth(true)
        lang_btn:Resize(108, 42)
        lang_btn:MoveTo(GH_UI.map_x + 616, ctrl_y)
        lang_btn:PropagatePriority(260)
        set_btn_text(lang_btn, tr("btn_lang"))

        local status_bar = core:get_or_create_component("gh_status_bar", "ui/templates/square_medium_text_button", panel)
        status_bar:SetDockingPoint(0)
        status_bar:SetCanResizeWidth(true)
        status_bar:Resize(310, 42)
        status_bar:MoveTo(GH_UI.map_x + 730, ctrl_y)
        status_bar:PropagatePriority(260)
        status_bar:SetInteractive(false)
        set_btn_text(status_bar, tr("status_ready_init"))
    end

    GH_UI.panel:SetVisible(true)
    GH_UI.is_open = true
    refresh_ui_labels()
    build_timeline_markers(true)
    stop_drag_sync()
end

-- HUD 버튼 생성
local function create_hud_button()
    local ui_root = core:get_ui_root()
    local menu_bar = find_uicomponent(ui_root, "menu_bar", "buttongroup")
    local parent = is_uicomponent(menu_bar) and menu_bar or ui_root

    local btn = core:get_or_create_component("gh_open_history_btn", "ui/templates/round_small_button", parent)
    if is_uicomponent(btn) then
        btn:SetTooltipText(tr("hud_tooltip"), true)
        if not is_uicomponent(menu_bar) then
            btn:SetDockingPoint(0)
            btn:MoveTo(20, 80)
        end
    end
end

-- 퀵 태그 바 숨김
local function hide_quick_tag_bar()
    cm:remove_real_callback("gh_quick_tag_hide")
    if is_uicomponent(GH_UI.quick_tag_bar) then
        GH_UI.quick_tag_bar:SetVisible(false)
    end
    GH_UI.quick_tag_event_idx = nil
    GH_UI.quick_tag_last_ev = nil
end

-- 중요 이벤트 직후 원클릭 퀵 태그 바 표시
function GH_UI.show_quick_tag_bar(event_idx, ev)
    local ui_root = core:get_ui_root()
    if not is_uicomponent(ui_root) then return end

    local bar_w, bar_h = 620, 92
    local root_w, root_h = ui_root:Dimensions()
    local bar_x = math.floor((root_w - bar_w) / 2)
    local bar_y = 95

    if not is_uicomponent(GH_UI.quick_tag_bar) then
        local bar = core:get_or_create_component("gh_quick_tag_bar", "ui/templates/panel_frame", ui_root)
        bar:SetDockingPoint(0)
        bar:SetCanResizeWidth(true)
        bar:SetCanResizeHeight(true)
        bar:Resize(bar_w, bar_h)
        bar:MoveTo(bar_x, bar_y)
        bar:PropagatePriority(280)
        GH_UI.quick_tag_bar = bar

        local title = core:get_or_create_component("gh_qtag_title", "ui/templates/square_medium_text_button", bar)
        title:SetDockingPoint(0)
        title:SetCanResizeWidth(true)
        title:Resize(bar_w - 64, 30)
        title:MoveTo(bar_x + 12, bar_y + 8)
        title:PropagatePriority(290)
        title:SetInteractive(false)

        local close_btn = core:get_or_create_component("gh_qtag_close", "ui/templates/round_small_button", bar)
        close_btn:SetDockingPoint(0)
        close_btn:Resize(30, 30)
        close_btn:MoveTo(bar_x + bar_w - 42, bar_y + 8)
        close_btn:PropagatePriority(295)
        close_btn:SetTooltipText(tr("close_tooltip"), true)

        local btn_w = 110
        local gap = 10
        local start_x = bar_x + 15
        local btn_y = bar_y + 44

        for i, preset in ipairs(QUICK_TAG_PRESETS) do
            local b = core:get_or_create_component(preset.btn, "ui/templates/square_medium_text_button", bar)
            b:SetDockingPoint(0)
            b:SetCanResizeWidth(true)
            b:Resize(btn_w, 36)
            b:MoveTo(start_x + (i - 1) * (btn_w + gap), btn_y)
            b:PropagatePriority(295)
            set_btn_text(b, tr(preset.label_key))
        end
    end

    GH_UI.quick_tag_event_idx = event_idx
    GH_UI.quick_tag_last_ev = ev
    refresh_ui_labels()

    local title_comp = find_uicomponent(GH_UI.quick_tag_bar, "gh_qtag_title")
    set_btn_text(title_comp, string.format(tr("qtag_title"), ev.turn or 0, ev.type or "EVENT"))

    GH_UI.quick_tag_bar:SetVisible(true)
    cm:remove_real_callback("gh_quick_tag_hide")
    cm:real_callback(function()
        hide_quick_tag_bar()
    end, 12000, "gh_quick_tag_hide")
end

-- 클릭 리스너
local function setup_ui_listeners()
    detect_initial_language()
    create_hud_button()

    core:add_listener(
        "GH_UI_ButtonClick",
        "ComponentLClickUp",
        true,
        function(context)
            local name = context.string
            if name == "gh_open_history_btn" or name == "gh_close_btn" then
                toggle_history_panel()
            elseif name == "gh_play_btn" then
                toggle_playback()
            elseif name == "gh_reset_btn" then
                reset_playback()
            elseif name == "gh_all_btn" then
                show_all_markers()
            elseif name == "gh_filter_btn" then
                toggle_faction_filter()
            elseif name == "gh_range_btn" then
                toggle_turn_window()
            elseif name == "gh_lang_btn" then
                toggle_language()
            elseif name == "gh_zoom_in_btn" then
                set_zoom_index(GH_UI.zoom_idx + 1)
            elseif name == "gh_zoom_out_btn" then
                set_zoom_index(GH_UI.zoom_idx - 1)
            elseif name == "gh_zoom_reset_btn" then
                reset_zoom()
            elseif name == "gh_pan_left_btn" then
                pan_viewport(0.25, 0)
            elseif name == "gh_pan_right_btn" then
                pan_viewport(-0.25, 0)
            elseif name == "gh_pan_up_btn" then
                pan_viewport(0, 0.25)
            elseif name == "gh_pan_down_btn" then
                pan_viewport(0, -0.25)
            elseif name == "gh_focus_btn" then
                focus_latest_event()
            elseif GH_UI.click_tiles and GH_UI.click_tiles[name] then
                local tile_info = GH_UI.click_tiles[name]
                center_on_grid_cell(tile_info.row, tile_info.col)
            elseif string.sub(name, 1, 10) == "gh_marker_" then
                for _, meta in ipairs(GH_UI.marker_meta) do
                    if is_uicomponent(meta.uic) then
                        local ok_id, mid = pcall(function() return meta.uic:Id() end)
                        if ok_id and mid == name then
                            center_on_norm_point(meta.norm_x, meta.norm_y, 2)
                            break
                        end
                    end
                end
            elseif name == "gh_qtag_close" then
                hide_quick_tag_bar()
            else
                for _, preset in ipairs(QUICK_TAG_PRESETS) do
                    if name == preset.btn and GH_UI.quick_tag_event_idx then
                        if GH_History and type(GH_History.set_event_tag) == "function" then
                            GH_History.set_event_tag(GH_UI.quick_tag_event_idx, preset.key)
                        end
                        hide_quick_tag_bar()
                        if GH_UI.is_open then
                            build_timeline_markers(true)
                        end
                        break
                    end
                end
            end
        end,
        true
    )
end

cm:add_first_tick_callback(function()
    setup_ui_listeners()
end)
