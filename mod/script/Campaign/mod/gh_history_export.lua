GH_Export = GH_Export or {}
local EXPORT_PATH = "gh_history_export.json"
local MOD_PREFIX = "[GeneralHistory Export] "

local function escape_json(str)
    str = tostring(str or "")
    str = str:gsub("\\", "\\\\")
    str = str:gsub("\"", "\\\"")
    str = str:gsub("\n", "\\n")
    str = str:gsub("\r", "\\r")
    str = str:gsub("\t", "\\t")
    str = str:gsub("[%z\1-\31]", function(c)
        return string.format("\\u%04x", string.byte(c))
    end)
    return str
end

-- 평탄 버퍼 기반 안전한 JSON 직렬화 (WH3 Lua 5.1 호환: math.huge 미사용)
local function encode_value_into(val, buf, seen, depth)
    local t = type(val)
    if t == "nil" then
        buf[#buf + 1] = "null"
        return
    elseif t == "boolean" then
        buf[#buf + 1] = val and "true" or "false"
        return
    elseif t == "number" then
        -- NaN(val ~= val) 또는 +/-Infinity((val - val) ~= 0) 안전 판별
        if val ~= val or (val - val) ~= 0 then
            buf[#buf + 1] = "null"
        else
            buf[#buf + 1] = tostring(val)
        end
        return
    elseif t == "string" then
        buf[#buf + 1] = "\""
        buf[#buf + 1] = escape_json(val)
        buf[#buf + 1] = "\""
        return
    elseif t ~= "table" then
        buf[#buf + 1] = "\""
        buf[#buf + 1] = escape_json(tostring(val))
        buf[#buf + 1] = "\""
        return
    end

    if depth > 16 or seen[val] then
        buf[#buf + 1] = "null"
        return
    end
    seen[val] = true

    -- 배열 판별 (math.floor 대신 k % 1 ~= 0 사용)
    local is_array = true
    local max_n = 0
    local count = 0
    for k, _ in pairs(val) do
        count = count + 1
        if type(k) ~= "number" or k <= 0 or (k % 1) ~= 0 then
            is_array = false
            break
        end
        if k > max_n then max_n = k end
    end
    if is_array and max_n > count * 2 + 10 then
        -- 희소(sparse) 숫자 키 테이블은 객체로 처리
        is_array = false
    end

    if is_array then
        buf[#buf + 1] = "["
        for i = 1, max_n do
            if i > 1 then buf[#buf + 1] = "," end
            encode_value_into(val[i], buf, seen, depth + 1)
        end
        buf[#buf + 1] = "]"
    else
        buf[#buf + 1] = "{"
        local first = true
        for k, v in pairs(val) do
            if not first then buf[#buf + 1] = "," end
            first = false
            buf[#buf + 1] = "\""
            buf[#buf + 1] = escape_json(tostring(k))
            buf[#buf + 1] = "\":"
            encode_value_into(v, buf, seen, depth + 1)
        end
        buf[#buf + 1] = "}"
    end

    seen[val] = nil
end

local function encode_json(val)
    local buf = {}
    encode_value_into(val, buf, {}, 0)
    return table.concat(buf)
end

local function collect_ally_factions()
    local allies = {}
    local ok_pf, player_faction = pcall(function() return cm:get_local_faction(true) end)
    if not ok_pf or not player_faction or player_faction:is_null_interface() then
        return allies
    end

    local pf_name = ""
    pcall(function() pf_name = player_faction:name() end)

    local ok_fl, faction_list = pcall(function() return cm:model():world():faction_list() end)
    if not ok_fl or not faction_list then
        return allies
    end

    for i = 0, faction_list:num_items() - 1 do
        local f = faction_list:item_at(i)
        if f and not f:is_null_interface() then
            local ok_item, fname = pcall(function()
                if f:is_dead() then return nil end
                local n = f:name()
                if n == pf_name then return nil end
                if player_faction:allied_with(f) or f:is_vassal_of(player_faction) then
                    return n
                end
                return nil
            end)
            if ok_item and type(fname) == "string" and fname ~= "" then
                allies[#allies + 1] = fname
            end
        end
    end
    return allies
end

local function collect_faction_flags()
    local flags = {}
    local ok_fl, faction_list = pcall(function() return cm:model():world():faction_list() end)
    if not ok_fl or not faction_list then
        return flags
    end
    for i = 0, faction_list:num_items() - 1 do
        local f = faction_list:item_at(i)
        if f and not f:is_null_interface() then
            pcall(function()
                local fname = f:name()
                local fp = f:flag_path()
                if type(fname) == "string" and fname ~= "" and type(fp) == "string" and fp ~= "" then
                    flags[fname] = fp
                end
            end)
        end
    end
    return flags
end

local function sanitize_filename_part(str)
    str = tostring(str or "")
    -- wh3_main_vmp_caravan_of_blue_roses -> caravan_of_blue 형태로 간결화 (최대 18자)
    str = str:gsub("^wh%d?_[%w]+_[%a]+_", "")
    str = str:gsub("[^%w_%-]", "_")
    str = str:gsub("_+", "_")
    str = str:gsub("^_+", ""):gsub("_+$", "")
    if str == "" then str = "unknown" end
    if #str > 18 then
        str = str:sub(1, 18):gsub("_+$", "")
    end
    return str
end

local function build_archive_filename(faction_name, turn_num)
    local stamp = ""
    local ok_date, res = pcall(function()
        if os and type(os.date) == "function" then
            return os.date("%y%m%d_%H%M%S")
        end
        return ""
    end)
    if ok_date and type(res) == "string" and res ~= "" then
        stamp = res .. "_"
    end
    local f_slug = sanitize_filename_part(faction_name)
    local t_num = tonumber(turn_num) or 0
    return string.format("gh_%s%s_T%d.json", stamp, f_slug, t_num)
end

local function write_text_file(path, text)
    if not io or type(io.open) ~= "function" then
        return false, "Lua io.open을 사용할 수 없습니다"
    end
    local ok, err = pcall(function()
        local f, open_err = io.open(path, "w")
        if not f then
            error("파일 오픈 실패(" .. tostring(path) .. "): " .. tostring(open_err))
        end
        f:write(text)
        f:close()
    end)
    return ok, err
end

function GH_Export.export_json()
    out(MOD_PREFIX .. "JSON 내보내기 시작...")

    local ok_all, res_or_err = pcall(function()
        if not GH_History or not GH_History.state then
            out(MOD_PREFIX .. "내보낼 GH_History.state가 없습니다.")
            return false
        end

        -- 저장 직전 실제 캠페인 영토 소유권과 타임라인을 동기화해 누락된 점령/파괴 자동 보완
        if type(GH_History.sync_current_regions) == "function" then
            local ok_sync, err_sync = pcall(GH_History.sync_current_regions)
            if not ok_sync then
                out(MOD_PREFIX .. "영토 동기화 중 경고: " .. tostring(err_sync))
            end
        end

        local player_faction = ""
        pcall(function() player_faction = cm:get_local_faction_name(true) or "" end)

        local current_turn = 0
        pcall(function() current_turn = cm:turn_number() or 0 end)

        local campaign_name = ""
        pcall(function() campaign_name = cm:get_campaign_name() or "" end)

        -- 캠페인 난이도 (cm:get_difficulty(true) 공식 API)
        local campaign_difficulty = ""
        pcall(function()
            local d = cm:get_difficulty(true)
            if type(d) == "string" and d ~= "" then
                campaign_difficulty = d
            end
        end)

        -- 전투 난이도 (엔진 버전에 따라 노출되는 경우 안전하게 수집)
        local battle_difficulty = ""
        pcall(function()
            if cm.model and type(cm:model().battle_difficulty) == "function" then
                battle_difficulty = tostring(cm:model():battle_difficulty() or "")
            end
        end)

        local payload = {
            campaign_name = campaign_name,
            campaign_difficulty = campaign_difficulty,
            battle_difficulty = battle_difficulty,
            player_faction = player_faction,
            ally_factions = collect_ally_factions(),
            faction_flags = collect_faction_flags(),
            current_turn = current_turn,
            state = GH_History.state
        }

        local ok_enc, json_text = pcall(encode_json, payload)
        if not ok_enc or type(json_text) ~= "string" then
            out(MOD_PREFIX .. "JSON 직렬화 실패: " .. tostring(json_text))
            return false
        end
        out(MOD_PREFIX .. string.format("JSON 직렬화 완료 (%d bytes)", #json_text))

        -- 1. YYMMDD_HHMMSS + 세력 약칭 + 턴수 누적 아카이브 저장
        local archive_path = build_archive_filename(player_faction, current_turn)
        local ok_arc, err_arc = write_text_file(archive_path, json_text)
        if ok_arc then
            out(MOD_PREFIX .. "누적 JSON 저장 완료 -> " .. archive_path)
        else
            out(MOD_PREFIX .. "누적 JSON 저장 실패: " .. tostring(err_arc))
        end

        -- 2. 최신본 고정 파일(gh_history_export.json)도 함께 갱신
        local ok_latest, err_latest = write_text_file(EXPORT_PATH, json_text)
        if ok_latest then
            out(MOD_PREFIX .. "최신 JSON 내보내기 완료 -> " .. EXPORT_PATH)
            return true
        else
            out(MOD_PREFIX .. "최신 JSON 내보내기 실패: " .. tostring(err_latest))
            return ok_arc
        end
    end)

    if not ok_all then
        out(MOD_PREFIX .. "JSON 내보내기 치명적 오류: " .. tostring(res_or_err))
        return false
    end
    return res_or_err
end

cm:add_saving_game_callback(function()
    GH_Export.export_json()
end)

out(MOD_PREFIX .. "스크립트 로드 완료 (SavingGame 자동 내보내기 콜백 등록됨)")
