# 光绳守夜人

竖屏、单指操作的画圈封印 Roguelike，用 TapTap 制造（Lua + NanoVG）开发，已在 TapTap 上线测试：https://www.taptap.cn/app/1049641

按住屏幕拖出一条光绳，首尾交叉成圈，圈内的暗影被封印，守住屏幕中央的灯笼。

## 玩法内容（以 `scripts/Data.lua`、`scripts/Fight.lua` 为准）

- 模式：守夜（12 波，最后一波是首领夜魇）、长夜（无尽）、行灯、破阵、每日一夜（每天固定种子和词条）。
- 10 种暗影（含首领夜魇），各有应对方式：剪影会剪断光绳，甲影只怕小圈，隐影要等它现形。
- 18 种祝福，每种 3 级，升级时随机三选一；5 盏可解锁的灯笼，开局特性不同；6 种每日词条。
- 拔剑（墨斗格斗）：8 名对手的单挑关卡，有红招预警、弹反和弹反追击斩。
- 四套心情主题（水墨、冰蓝、雨夜、萤火），18 条守夜手记成就，守夜榜和长夜榜。
- 画面全部由代码矢量绘制，没有第三方图片；点击音效来自 Kenney Interface Sounds（CC0），其余音效与音乐由脚本合成。

## 代码结构

| 文件 | 作用 |
| --- | --- |
| `scripts/main.lua` | 入口、输入、分辨率与安全区适配、菜单和各界面 |
| `scripts/Game.lua` | 对局逻辑：光绳采样与闭合判定、封印、波次、祝福、破阵模式 |
| `scripts/GameDraw.lua` | 对局画面、HUD、祝福选择、结算 |
| `scripts/Fight.lua` | 墨斗格斗关卡 |
| `scripts/Theme.lua` | 四套主题的动态背景与配色映射 |
| `scripts/Data.lua` | 所有数值与文案 |
| `scripts/Save.lua` / `Sfx.lua` / `Gfx.lua` / `Goals.lua` | 存档与云存档镜像、音效音乐、绘图工具、成就 |

## 验证

`scripts/RainMenuChecks.lua` 是运行时校验脚本（主按钮防误触、主题切换、破阵引爆、弹反追击），用 TapTap 制造运行时的 `-validate-test=RainMenuChecks.lua` 运行，当前 9/9 断言通过、0 个 Lua 错误。`devtests/_bot.lua` 是自动画圈的机器人入口，用来跑整局流程。
