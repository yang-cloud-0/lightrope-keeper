-- Gfx.lua  NanoVG 绘图与即时模式按钮的小工具
local G = {}

---@type NVGContextWrapper
G.vg = nil
G.W, G.H = 720, 1280      -- 虚拟画布尺寸（设计空间）
G.scale = 1
G.safeTop, G.safeBottom = 0, 0   -- 刘海 / TapTap 胶囊 / 底部手势条的避让（设计像素）
G.t = 0                   -- 全局时间
G.ptr = { x = 0, y = 0, down = false, pressed = false, released = false, px = 0, py = 0, pressTime = 0 }
G.minPressTime = 0      -- 早于该时刻按下的点击不算（切换界面时防误触）
G.uiBlocked = false       -- 本帧已有按钮消费了点击

local floor, max, min = math.floor, math.max, math.min

local function ci(v)
    v = floor(v + 0.5)
    if v < 0 then return 0 elseif v > 255 then return 255 end
    return v
end

-- 主题色映射：界面颜色都走这里；G.raw = true 时按原色输出（暗影、灯笼等实体）
local RAW_RGBA = nvgRGBA
G.raw = false
G.theme = nil
function G.tc(r, g, b, a)
    local th = G.theme
    if G.raw or not th or not th.map then return RAW_RGBA(r, g, b, a) end
    local x, y, z = th.map(r, g, b)
    return RAW_RGBA(ci(x), ci(y), ci(z), a)
end
local nvgRGBA = G.tc

function G.rgba(r, g, b, a)
    return nvgRGBA(ci(r), ci(g), ci(b), ci(a or 255))
end

--- c = {r,g,b}，a 为 0..255
function G.col(c, a)
    return nvgRGBA(ci(c[1]), ci(c[2]), ci(c[3]), ci(a or 255))
end

function G.circle(x, y, r, color)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgCircle(vg, x, y, r)
    nvgFillColor(vg, color)
    nvgFill(vg)
end

function G.ring(x, y, r, color, w)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgCircle(vg, x, y, r)
    nvgStrokeColor(vg, color)
    nvgStrokeWidth(vg, w or 2)
    nvgStroke(vg)
end

--- 柔光：径向渐变，从 c(alpha) 到透明
function G.glow(x, y, r, c, alpha, inner)
    local vg = G.vg
    local paint = nvgRadialGradient(vg, x, y, inner or 0, r, G.col(c, alpha), G.col(c, 0))
    nvgBeginPath(vg)
    nvgCircle(vg, x, y, r)
    nvgFillPaint(vg, paint)
    nvgFill(vg)
end

function G.rrect(x, y, w, h, rad, fill, stroke, sw)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgRoundedRect(vg, x, y, w, h, rad)
    if fill then
        nvgFillColor(vg, fill)
        nvgFill(vg)
    end
    if stroke then
        nvgStrokeColor(vg, stroke)
        nvgStrokeWidth(vg, sw or 2)
        nvgStroke(vg)
    end
end

function G.line(x1, y1, x2, y2, color, w)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgMoveTo(vg, x1, y1)
    nvgLineTo(vg, x2, y2)
    nvgStrokeColor(vg, color)
    nvgStrokeWidth(vg, w or 2)
    nvgStroke(vg)
end

local ALIGN = nil
local function align(a)
    if not ALIGN then
        ALIGN = {
            c = NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE,
            l = NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE,
            r = NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE,
            ct = NVG_ALIGN_CENTER + NVG_ALIGN_TOP,
            lt = NVG_ALIGN_LEFT + NVG_ALIGN_TOP,
        }
    end
    return ALIGN[a or "c"] or ALIGN.c
end

--- 文本。color 为 NVGcolor；a: "c" 居中 / "l" 左 / "r" 右 / "ct" / "lt"
function G.text(str, x, y, size, color, a, shadow)
    local vg = G.vg
    nvgFontFace(vg, "sans")
    nvgFontSize(vg, size)
    nvgTextAlign(vg, align(a))
    if shadow ~= false and not (G.theme and G.theme.light and not G.raw) then
        nvgFillColor(vg, nvgRGBA(0, 0, 0, 150))
        nvgText(vg, x + 1.5, y + 2, str, nil)
    end
    nvgFillColor(vg, color)
    nvgText(vg, x, y, str, nil)
end

--- 自动换行文本（左上对齐或居中顶对齐）
function G.textBox(str, x, y, w, size, color, a)
    local vg = G.vg
    nvgFontFace(vg, "sans")
    nvgFontSize(vg, size)
    nvgTextAlign(vg, align(a or "lt"))
    nvgTextLineHeight(vg, 1.35)
    nvgFillColor(vg, color)
    nvgTextBox(vg, x, y, w, str, nil)
end

function G.inRect(px, py, x, y, w, h)
    return px >= x and px <= x + w and py >= y and py <= y + h
end

--- 即时模式按钮。返回 true 表示本帧被点击。
--- opts: { color={r,g,b}, size=字号, sub=副标题, disabled=bool, ghost=bool }
function G.button(label, x, y, w, h, opts)
    opts = opts or {}
    local vg = G.vg
    local p = G.ptr
    local c = opts.color or { 255, 200, 110 }
    local hover = G.inRect(p.x, p.y, x, y, w, h)
    local held = hover and p.down and G.inRect(p.px, p.py, x, y, w, h)
    local clicked = false
    if not opts.disabled and not G.uiBlocked and p.released and hover and G.inRect(p.px, p.py, x, y, w, h) and p.pressTime >= G.minPressTime then
        clicked = true
        G.uiBlocked = true
    end
    local off = held and 3 or 0
    local rad = opts.radius or min(h * 0.5, 26)
    local alpha = opts.disabled and 90 or 255
    local borderAlpha = (hover and not opts.disabled and not held) and 235 or 150
    if opts.ghost then
        local fillAlpha = (hover and not opts.disabled) and 205 or 170
        G.rrect(x, y + off, w, h, rad, G.rgba(20, 28, 52, fillAlpha * alpha / 255), G.col(c, borderAlpha * alpha / 255), hover and not opts.disabled and 2.5 or 2)
    else
        -- 外发光
        nvgBeginPath(vg)
        nvgRoundedRect(vg, x - 14, y - 14 + off, w + 28, h + 28, rad + 14)
        nvgFillPaint(vg, nvgBoxGradient(vg, x, y + off, w, h, rad, 22, G.col(c, (hover and not opts.disabled and 95 or 70) * alpha / 255), G.col(c, 0)))
        nvgFill(vg)
        nvgBeginPath(vg)
        nvgRoundedRect(vg, x, y + off, w, h, rad)
        if G.theme and G.theme.light then
            nvgFillPaint(vg, nvgLinearGradient(vg, x, y + off, x, y + h + off,
                RAW_RGBA(252, 248, 238, alpha), RAW_RGBA(238, 230, 212, alpha)))
        else
            local boost = (hover and not opts.disabled and not held) and 14 or 0
            nvgFillPaint(vg, nvgLinearGradient(vg, x, y + off, x, y + h + off,
                G.rgba(c[1] * 0.55 + 20 + boost, c[2] * 0.55 + 20 + boost, c[3] * 0.55 + 30 + boost, alpha),
                G.rgba(c[1] * 0.28 + 10 + boost * 0.5, c[2] * 0.28 + 12 + boost * 0.5, c[3] * 0.28 + 26 + boost * 0.5, alpha)))
        end
        nvgFill(vg)
        nvgStrokeColor(vg, G.col(c, (hover and not opts.disabled and 255 or 220) * alpha / 255))
        nvgStrokeWidth(vg, (G.theme and G.theme.light) and 3 or (hover and not opts.disabled and 2.5 or 2))
        nvgStroke(vg)
    end
    local size = opts.size or 30
    if opts.sub then
        G.text(label, x + w / 2, y + h / 2 - 12 + off, size, G.rgba(255, 250, 235, alpha))
        G.text(opts.sub, x + w / 2, y + h / 2 + 20 + off, 19, G.rgba(220, 225, 245, alpha * 0.8))
    else
        G.text(label, x + w / 2, y + h / 2 + off, size, G.rgba(255, 250, 235, alpha))
    end
    return clicked
end

--- 半透明遮罩
function G.dim(a)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgRect(vg, 0, 0, G.W, G.H)
    nvgFillColor(vg, nvgRGBA(4, 6, 16, ci(a)))
    nvgFill(vg)
end

function G.clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end

function G.lerp(a, b, t) return a + (b - a) * t end

return G
